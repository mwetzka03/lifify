import Darwin
import Foundation
import os

/// Measures the cold start: milestones since the process started, and how long the main thread
/// was blocked during the first seconds. Each launch appends one block to
/// `Library/Caches/launch-trace.log`, so the start can be compared before and after a change on
/// the simulator and on the phone. Nothing leaves the device.
@MainActor
enum LaunchTrace {
    private static var marks: [(String, Double)] = []
    private static var finished = false
    private static let logger = Logger(subsystem: "com.mwetzka03.lifify", category: "launch")

    /// Milliseconds since the kernel started this process.
    static func sinceProcessStart() -> Double {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return 0 }
        let start = info.kp_proc.p_un.__p_starttime
        let started = Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
        return (Date().timeIntervalSince1970 - started) * 1000
    }

    /// Records a named point of the start.
    static func mark(_ name: String) {
        guard !finished else { return }
        let ms = sinceProcessStart()
        marks.append((name, ms))
        logger.log("\(name, privacy: .public) \(Int(ms))ms")
    }

    /// Measures the code in `work` as one step of the start.
    static func measure<T>(_ name: String, _ work: () throws -> T) rethrows -> T {
        let start = sinceProcessStart()
        defer { mark("\(name) (\(Int(sinceProcessStart() - start))ms)") }
        return try work()
    }

    /// Watches the main thread for twenty seconds from the first screen and then writes the trace.
    ///
    /// A background timer asks the main thread to answer every 20 ms; the time it takes to answer
    /// beyond that is a stall the person feels as a frozen app.
    static func watchMainThread() {
        guard !finished else { return }
        let begin = Date()
        let interval = 0.02
        Task.detached(priority: .userInitiated) {
            var stalls: [Double] = []
            while Date().timeIntervalSince(begin) < 20 {
                let sent = Date()
                await MainActor.run { }
                stalls.append(Date().timeIntervalSince(sent) * 1000)
                try? await Task.sleep(for: .milliseconds(Int(interval * 1000)))
            }
            let blocked = stalls.filter { $0 > 50 }.reduce(0, +)
            let worst = stalls.max() ?? 0
            await MainActor.run { write(blockedMs: blocked, worstMs: worst) }
        }
    }

    /// Appends this launch's milestones and stalls to the trace file.
    private static func write(blockedMs: Double, worstMs: Double) {
        finished = true
        var text = "== \(ISO8601DateFormatter().string(from: .now))\n"
        for (name, ms) in marks { text += String(format: "%7.0f ms  %@\n", ms, name) }
        text += String(format: "main thread blocked %.0f ms in 20 s, worst stall %.0f ms\n", blockedMs, worstMs)
        logger.log("\(text, privacy: .public)")
        guard let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        let file = folder.appendingPathComponent("launch-trace.log")
        // The file starts over from 100 KB, so it keeps the last few hundred launches at most.
        let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
        if size > 100_000 { try? FileManager.default.removeItem(at: file) }
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(text.utf8))
            try? handle.close()
        } else {
            try? Data(text.utf8).write(to: file)
        }
    }
}
