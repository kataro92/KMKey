import Foundation

/// Lightweight async file logger for diagnosing lag / toggle delays.
/// Log file: ~/Library/Logs/KMKey/kmkey.log
enum KMKeyLog {
    private static let queue = DispatchQueue(label: "com.kataro92.KMKey.log", qos: .utility)
    private static nonisolated(unsafe) let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let fileURL: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/KMKey", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("kmkey.log")
    }()

    static var path: String { fileURL.path }

    static func startSession() {
        let header = """
        ========== KMKey session \(iso.string(from: Date())) ==========
        log=\(fileURL.path)
        macOS=\(ProcessInfo.processInfo.operatingSystemVersionString)
        pid=\(ProcessInfo.processInfo.processIdentifier)

        """
        queue.async {
            rotateIfNeeded()
            append(header)
        }
        info("session started")
    }

    static func info(_ message: String) {
        write(level: "INFO", message)
    }

    static func warn(_ message: String) {
        write(level: "WARN", message)
    }

    static func error(_ message: String) {
        write(level: "ERROR", message)
    }

    /// Log a timed operation. Marks SLOW if durationMs >= threshold.
    static func timed(_ label: String, durationMs: Double, thresholdMs: Double = 5, detail: String = "") {
        let slow = durationMs >= thresholdMs ? " SLOW" : ""
        let extra = detail.isEmpty ? "" : " \(detail)"
        write(level: "PERF", "\(label) \(String(format: "%.2f", durationMs))ms\(slow)\(extra)")
    }

    static func flush(sync: Bool = false) {
        if sync {
            queue.sync {}
        }
    }

    private static func write(level: String, _ message: String) {
        let line = "\(iso.string(from: Date())) [\(level)] \(message)\n"
        queue.async {
            append(line)
        }
    }

    private static func append(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: fileURL.path) {
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private static func rotateIfNeeded() {
        let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        let size = attrs?[.size] as? NSNumber
        // Rotate above ~2 MB
        if let size, size.intValue > 2_000_000 {
            let backup = fileURL.deletingLastPathComponent().appendingPathComponent("kmkey.prev.log")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: fileURL, to: backup)
        }
    }
}

/// Simple stopwatch for PERF lines.
struct KMKeyStopwatch {
    private let start = CFAbsoluteTimeGetCurrent()

    var elapsedMs: Double {
        (CFAbsoluteTimeGetCurrent() - start) * 1000
    }
}
