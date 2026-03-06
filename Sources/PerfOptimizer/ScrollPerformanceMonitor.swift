import Foundation

// MARK: - Scroll Performance Monitor
// From Post 39: A scrolling hitch every time the user opened their media library.
// This monitor measures frame drops and identifies hitch-causing operations.

/// A single frame timing measurement.
public struct FrameTiming: Sendable {
    public let frameIndex: Int
    public let displayLinkTimestamp: TimeInterval
    public let frameDuration: TimeInterval  // Actual time between frames
    public let targetDuration: TimeInterval // Expected time (1/60 or 1/120)
    public let isHitch: Bool

    public var droppedFrames: Int {
        guard targetDuration > 0 else { return 0 }
        return max(0, Int((frameDuration / targetDuration).rounded(.down)) - 1)
    }
}

/// Summary of scroll performance over a measurement window.
public struct ScrollPerformanceReport: Sendable {
    public let totalFrames: Int
    public let hitchCount: Int
    public let droppedFrameCount: Int
    public let averageFrameDuration: TimeInterval
    public let maxFrameDuration: TimeInterval
    public let p95FrameDuration: TimeInterval
    public let hitchRatio: Double // Percentage of frames that were hitches
    public let effectiveFPS: Double
    public let measurementDuration: TimeInterval

    public var isSmooth: Bool {
        hitchRatio < 0.01 // Less than 1% hitches = smooth
    }
}

/// Monitors scroll performance by tracking frame timing.
/// Detects hitches (frames that take >2x the expected duration).
public final class ScrollPerformanceMonitor {
    private let targetFPS: Double
    private let targetFrameDuration: TimeInterval
    private let hitchThresholdMultiplier: Double
    private var frameTimings: [FrameTiming] = []
    private var lastTimestamp: TimeInterval?
    private var frameIndex: Int = 0
    private var measurementStart: Date?

    public init(targetFPS: Double = 60.0, hitchThresholdMultiplier: Double = 2.0) {
        self.targetFPS = targetFPS
        self.targetFrameDuration = 1.0 / targetFPS
        self.hitchThresholdMultiplier = hitchThresholdMultiplier
    }

    /// Call this from a CADisplayLink callback to record frame timing.
    public func recordFrame(timestamp: TimeInterval) {
        if measurementStart == nil {
            measurementStart = Date()
        }

        defer {
            lastTimestamp = timestamp
            frameIndex += 1
        }

        guard let last = lastTimestamp else { return }

        let duration = timestamp - last
        let isHitch = duration > targetFrameDuration * hitchThresholdMultiplier

        let timing = FrameTiming(
            frameIndex: frameIndex,
            displayLinkTimestamp: timestamp,
            frameDuration: duration,
            targetDuration: targetFrameDuration,
            isHitch: isHitch
        )
        frameTimings.append(timing)
    }

    /// Generates a performance report from collected frame timings.
    public func generateReport() -> ScrollPerformanceReport {
        guard !frameTimings.isEmpty else {
            return ScrollPerformanceReport(
                totalFrames: 0, hitchCount: 0, droppedFrameCount: 0,
                averageFrameDuration: 0, maxFrameDuration: 0,
                p95FrameDuration: 0, hitchRatio: 0, effectiveFPS: 0,
                measurementDuration: 0
            )
        }

        let durations = frameTimings.map(\.frameDuration)
        let sorted = durations.sorted()
        let hitchCount = frameTimings.filter(\.isHitch).count
        let droppedFrames = frameTimings.reduce(0) { $0 + $1.droppedFrames }
        let totalDuration = durations.reduce(0, +)
        let avgDuration = totalDuration / Double(durations.count)
        let maxDuration = sorted.last ?? 0
        let p95Index = Int(Double(sorted.count) * 0.95)
        let p95Duration = sorted[min(p95Index, sorted.count - 1)]
        let measureDuration = measurementStart.map { Date().timeIntervalSince($0) } ?? totalDuration

        return ScrollPerformanceReport(
            totalFrames: frameTimings.count,
            hitchCount: hitchCount,
            droppedFrameCount: droppedFrames,
            averageFrameDuration: avgDuration,
            maxFrameDuration: maxDuration,
            p95FrameDuration: p95Duration,
            hitchRatio: Double(hitchCount) / Double(frameTimings.count),
            effectiveFPS: 1.0 / avgDuration,
            measurementDuration: measureDuration
        )
    }

    /// Resets all collected data.
    public func reset() {
        frameTimings.removeAll()
        lastTimestamp = nil
        frameIndex = 0
        measurementStart = nil
    }

    /// Returns the raw frame timings for detailed analysis.
    public func timings() -> [FrameTiming] {
        frameTimings
    }
}
