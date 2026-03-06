import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// MARK: - Image Optimization
// From Post 39: The #1 memory issue — full-resolution images in a thumbnail grid.
// This optimizer downsizes images to display size, implements progressive loading,
// and enforces a memory-bounded cache.

/// Configuration for image optimization.
public struct ImageOptimizationConfig: Sendable {
    public let maxCacheMemoryBytes: UInt64
    public let thumbnailMaxDimension: Int
    public let jpegCompressionQuality: Double
    public let enableProgressiveLoading: Bool

    public init(
        maxCacheMemoryBytes: UInt64 = 100_000_000, // 100MB
        thumbnailMaxDimension: Int = 200,
        jpegCompressionQuality: Double = 0.7,
        enableProgressiveLoading: Bool = true
    ) {
        self.maxCacheMemoryBytes = maxCacheMemoryBytes
        self.thumbnailMaxDimension = thumbnailMaxDimension
        self.jpegCompressionQuality = jpegCompressionQuality
        self.enableProgressiveLoading = enableProgressiveLoading
    }
}

/// Result of an image optimization pass.
public struct ImageOptimizationResult: Sendable {
    public let originalBytes: Int
    public let optimizedBytes: Int
    public let originalDimensions: (width: Int, height: Int)
    public let optimizedDimensions: (width: Int, height: Int)

    public var compressionRatio: Double {
        guard originalBytes > 0 else { return 0 }
        return 1.0 - (Double(optimizedBytes) / Double(originalBytes))
    }

    public var memorySavedBytes: Int {
        max(0, originalBytes - optimizedBytes)
    }
}

/// Memory-bounded LRU cache for decoded images.
/// Evicts least-recently-used entries when the memory budget is exceeded.
public final class ImageCache {
    private struct CacheEntry {
        let key: String
        let data: Data
        let byteSize: Int
        var lastAccessed: Date
    }

    private let maxBytes: UInt64
    private var entries: [String: CacheEntry] = [:]
    private var currentBytes: UInt64 = 0

    public init(maxBytes: UInt64) {
        self.maxBytes = maxBytes
    }

    public func get(_ key: String) -> Data? {
        guard var entry = entries[key] else { return nil }
        entry.lastAccessed = Date()
        entries[key] = entry
        return entry.data
    }

    public func set(_ key: String, data: Data) {
        let byteSize = data.count

        // Evict if needed to make room
        while currentBytes + UInt64(byteSize) > maxBytes, !entries.isEmpty {
            evictLeastRecentlyUsed()
        }

        // Remove existing entry if present
        if let existing = entries[key] {
            currentBytes -= UInt64(existing.byteSize)
        }

        entries[key] = CacheEntry(
            key: key,
            data: data,
            byteSize: byteSize,
            lastAccessed: Date()
        )
        currentBytes += UInt64(byteSize)
    }

    public func remove(_ key: String) {
        if let entry = entries.removeValue(forKey: key) {
            currentBytes -= UInt64(entry.byteSize)
        }
    }

    public func clear() {
        entries.removeAll()
        currentBytes = 0
    }

    public var count: Int { entries.count }
    public var usedBytes: UInt64 { currentBytes }

    private func evictLeastRecentlyUsed() {
        guard let oldest = entries.values.min(by: { $0.lastAccessed < $1.lastAccessed }) else {
            return
        }
        remove(oldest.key)
    }
}

/// Image optimizer that downsizes images to display dimensions.
/// The core fix from Post 39: never decode a full-resolution image
/// when you only need a thumbnail.
public struct ImageOptimizer {
    public let config: ImageOptimizationConfig

    public init(config: ImageOptimizationConfig = .init()) {
        self.config = config
    }

    /// Calculates the optimal thumbnail dimensions while preserving aspect ratio.
    public func thumbnailDimensions(
        originalWidth: Int,
        originalHeight: Int,
        maxDimension: Int? = nil
    ) -> (width: Int, height: Int) {
        let maxDim = maxDimension ?? config.thumbnailMaxDimension
        let aspect = Double(originalWidth) / Double(originalHeight)

        if originalWidth >= originalHeight {
            let width = min(originalWidth, maxDim)
            let height = Int(Double(width) / aspect)
            return (width, max(1, height))
        } else {
            let height = min(originalHeight, maxDim)
            let width = Int(Double(height) * aspect)
            return (max(1, width), height)
        }
    }

    /// Estimates memory savings from downsizing an image.
    /// Each pixel uses 4 bytes (RGBA) in memory when decoded.
    public func estimateMemorySavings(
        originalWidth: Int,
        originalHeight: Int,
        targetWidth: Int,
        targetHeight: Int
    ) -> Int {
        let bytesPerPixel = 4
        let originalMemory = originalWidth * originalHeight * bytesPerPixel
        let targetMemory = targetWidth * targetHeight * bytesPerPixel
        return originalMemory - targetMemory
    }

    /// Reports whether an image needs optimization based on display size.
    public func needsOptimization(
        imageWidth: Int,
        imageHeight: Int,
        displayWidth: Int,
        displayHeight: Int
    ) -> Bool {
        // If the image is more than 2x the display size, it needs downsizing
        return imageWidth > displayWidth * 2 || imageHeight > displayHeight * 2
    }
}
