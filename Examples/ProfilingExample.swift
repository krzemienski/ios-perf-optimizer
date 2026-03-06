/// Example: Using the performance optimization toolkit.

import Foundation
import PerfOptimizer

// 1. Memory Profiling
let profiler = MemoryProfiler()

let baseline = profiler.captureSnapshot(label: "baseline")
print("Baseline memory: \(baseline.residentMB) MB")

// Profile a specific operation
let result = profiler.profile(label: "image-loading") {
    // Simulate loading images
    var buffers: [Data] = []
    for _ in 0..<100 {
        buffers.append(Data(repeating: 0, count: 1_000_000)) // 1MB each
    }
    // buffers are released when the closure returns
}

print("Image loading: \(result.memoryDeltaMB) MB delta, \(result.duration)s")
print("Issues found: \(result.issues.count)")

// 2. Image Optimization
let optimizer = ImageOptimizer(config: ImageOptimizationConfig(
    maxCacheMemoryBytes: 100_000_000,  // 100MB cache
    thumbnailMaxDimension: 200,
    jpegCompressionQuality: 0.7
))

// Check if a 4K image needs optimization for a 100x100 cell
let needsOpt = optimizer.needsOptimization(
    imageWidth: 3840, imageHeight: 2160,
    displayWidth: 100, displayHeight: 100
)
print("\n4K image in 100x100 cell needs optimization: \(needsOpt)")

let thumbSize = optimizer.thumbnailDimensions(
    originalWidth: 3840, originalHeight: 2160
)
print("Optimal thumbnail: \(thumbSize.width)x\(thumbSize.height)")

let savings = optimizer.estimateMemorySavings(
    originalWidth: 3840, originalHeight: 2160,
    targetWidth: thumbSize.width, targetHeight: thumbSize.height
)
print("Memory saved: \(savings / 1_048_576) MB per image")

// 3. Image Cache
let cache = ImageCache(maxBytes: 50_000_000) // 50MB
cache.set("photo-1", data: Data(repeating: 0, count: 1_000_000))
cache.set("photo-2", data: Data(repeating: 0, count: 2_000_000))
print("\nCache: \(cache.count) items, \(cache.usedBytes / 1024) KB used")

// 4. Scroll Performance
let monitor = ScrollPerformanceMonitor(targetFPS: 60)

// Simulate frame timings
var time = 0.0
for i in 0..<120 {
    let jitter = (i % 20 == 0) ? 0.05 : 0.0  // Simulate hitches every 20 frames
    time += (1.0 / 60.0) + jitter
    monitor.recordFrame(timestamp: time)
}

let report = monitor.generateReport()
print("\nScroll Performance:")
print("  Frames: \(report.totalFrames)")
print("  Hitches: \(report.hitchCount) (\(String(format: "%.1f", report.hitchRatio * 100))%)")
print("  Effective FPS: \(String(format: "%.1f", report.effectiveFPS))")
print("  Smooth: \(report.isSmooth)")
