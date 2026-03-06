import Foundation

// MARK: - Memory Profiler
// From Post 39: 705 tool calls, a 40% memory reduction.
// The systematic profiling toolkit that traces memory from symptom to cause.

/// Memory measurement snapshot taken at a point in time.
public struct MemorySnapshot: Sendable {
    public let timestamp: Date
    public let residentMemoryBytes: UInt64
    public let virtualMemoryBytes: UInt64
    public let peakResidentBytes: UInt64
    public let mallocAllocations: UInt64
    public let label: String

    public var residentMB: Double {
        Double(residentMemoryBytes) / 1_048_576.0
    }

    public var peakMB: Double {
        Double(peakResidentBytes) / 1_048_576.0
    }

    public init(
        timestamp: Date = Date(),
        residentMemoryBytes: UInt64,
        virtualMemoryBytes: UInt64 = 0,
        peakResidentBytes: UInt64 = 0,
        mallocAllocations: UInt64 = 0,
        label: String = ""
    ) {
        self.timestamp = timestamp
        self.residentMemoryBytes = residentMemoryBytes
        self.virtualMemoryBytes = virtualMemoryBytes
        self.peakResidentBytes = peakResidentBytes
        self.mallocAllocations = mallocAllocations
        self.label = label
    }
}

/// Categories of memory issues found during profiling.
public enum MemoryIssue: Sendable {
    case retainCycle(description: String, estimatedBytes: UInt64)
    case oversizedAllocation(description: String, bytes: UInt64, recommended: UInt64)
    case unboundedGrowth(description: String, growthRateBytesPerSecond: Double)
    case cachedDataExplosion(description: String, cacheBytes: UInt64, limit: UInt64)
    case imageSizeMismatch(description: String, loadedPixels: Int, displayedPixels: Int)

    public var severity: IssueSeverity {
        switch self {
        case .retainCycle: return .critical
        case .unboundedGrowth: return .critical
        case .oversizedAllocation: return .high
        case .cachedDataExplosion: return .high
        case .imageSizeMismatch: return .medium
        }
    }
}

public enum IssueSeverity: Int, Comparable, Sendable {
    case low = 0
    case medium = 1
    case high = 2
    case critical = 3

    public static func < (lhs: IssueSeverity, rhs: IssueSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Profiling result with before/after measurements and identified issues.
public struct ProfilingResult: Sendable {
    public let before: MemorySnapshot
    public let after: MemorySnapshot
    public let issues: [MemoryIssue]
    public let duration: TimeInterval

    public var memoryDeltaBytes: Int64 {
        Int64(after.residentMemoryBytes) - Int64(before.residentMemoryBytes)
    }

    public var memoryDeltaMB: Double {
        Double(memoryDeltaBytes) / 1_048_576.0
    }

    public var reductionPercent: Double {
        guard before.residentMemoryBytes > 0 else { return 0 }
        let delta = Double(memoryDeltaBytes)
        return -(delta / Double(before.residentMemoryBytes)) * 100.0
    }
}

/// Memory profiler that captures snapshots and identifies issues.
public final class MemoryProfiler {
    private var snapshots: [MemorySnapshot] = []
    private var issues: [MemoryIssue] = []

    public init() {}

    /// Captures a memory snapshot using mach task info.
    public func captureSnapshot(label: String = "") -> MemorySnapshot {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

        let result = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { ptr in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), ptr, &count)
            }
        }

        let snapshot: MemorySnapshot
        if result == KERN_SUCCESS {
            snapshot = MemorySnapshot(
                residentMemoryBytes: UInt64(info.resident_size),
                virtualMemoryBytes: UInt64(info.virtual_size),
                peakResidentBytes: UInt64(info.resident_size_max),
                label: label
            )
        } else {
            snapshot = MemorySnapshot(
                residentMemoryBytes: 0,
                label: label
            )
        }

        snapshots.append(snapshot)
        return snapshot
    }

    /// Profiles a code block, capturing before/after snapshots.
    public func profile(label: String = "", block: () throws -> Void) rethrows -> ProfilingResult {
        let before = captureSnapshot(label: "\(label)-before")
        let start = Date()

        try block()

        let after = captureSnapshot(label: "\(label)-after")
        let duration = Date().timeIntervalSince(start)

        let detected = analyzeSnapshots(before: before, after: after)
        issues.append(contentsOf: detected)

        return ProfilingResult(
            before: before,
            after: after,
            issues: detected,
            duration: duration
        )
    }

    /// Analyzes two snapshots to detect potential memory issues.
    private func analyzeSnapshots(before: MemorySnapshot, after: MemorySnapshot) -> [MemoryIssue] {
        var found: [MemoryIssue] = []

        let delta = Int64(after.residentMemoryBytes) - Int64(before.residentMemoryBytes)

        // Detect large unexpected growth (>50MB in a single operation)
        if delta > 50_000_000 {
            found.append(.oversizedAllocation(
                description: "Memory grew by \(delta / 1_048_576)MB during operation",
                bytes: UInt64(delta),
                recommended: UInt64(max(0, delta / 4))
            ))
        }

        // Detect unbounded growth pattern across snapshots
        if snapshots.count >= 4 {
            let recent = snapshots.suffix(4)
            let values = recent.map { Double($0.residentMemoryBytes) }
            let deltas = zip(values, values.dropFirst()).map { $1 - $0 }
            let allGrowing = deltas.allSatisfy { $0 > 0 }
            if allGrowing, let avgGrowth = deltas.isEmpty ? nil : deltas.reduce(0, +) / Double(deltas.count) {
                found.append(.unboundedGrowth(
                    description: "Memory growing consistently across \(recent.count) snapshots",
                    growthRateBytesPerSecond: avgGrowth
                ))
            }
        }

        return found
    }

    /// Returns all identified issues sorted by severity.
    public func allIssues() -> [MemoryIssue] {
        issues.sorted { $0.severity > $1.severity }
    }

    /// Returns all captured snapshots.
    public func allSnapshots() -> [MemorySnapshot] {
        snapshots
    }

    /// Resets all captured data.
    public func reset() {
        snapshots.removeAll()
        issues.removeAll()
    }
}
