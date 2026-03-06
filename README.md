# iOS Performance Optimizer

iOS performance profiling and optimization toolkit, built from 705 tool calls that achieved a 40% memory reduction.

## Quick Start

```swift
// Add to Package.swift dependencies:
.package(url: "https://github.com/krzemienski/ios-perf-optimizer", from: "0.1.0")
```

## Architecture

Three profiling tools that mirror the diagnostic methodology from Post 39:

1. **MemoryProfiler** — Captures mach task memory snapshots, profiles code blocks with before/after measurements, auto-detects unbounded growth and oversized allocations.

2. **ImageOptimizer** — The #1 memory fix: never decode full-resolution images for thumbnails. Calculates optimal thumbnail dimensions, estimates memory savings, and provides a memory-bounded LRU cache.

3. **ScrollPerformanceMonitor** — Tracks frame timing from CADisplayLink, detects hitches (>2x target frame duration), generates P95/P99 reports.

## Usage

```swift
let profiler = MemoryProfiler()
let result = profiler.profile(label: "image-load") {
    loadImages()
}
print("Delta: \(result.memoryDeltaMB) MB")
print("Issues: \(result.issues)")

let monitor = ScrollPerformanceMonitor(targetFPS: 60)
// ... record frames ...
let report = monitor.generateReport()
print("Hitches: \(report.hitchCount), FPS: \(report.effectiveFPS)")
```

## Files

| File | Description |
|------|-------------|
| `MemoryProfiler.swift` | Memory snapshots, issue detection, profiling blocks |
| `ImageOptimizer.swift` | Thumbnail sizing, memory-bounded LRU cache |
| `ScrollPerformanceMonitor.swift` | Frame timing, hitch detection, performance reports |

Part of the [Agentic Development](https://github.com/krzemienski/agentic-development-guide) blog series — Post 39.
