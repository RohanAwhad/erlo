import Foundation
import os

enum ErloLogger {
    private static let destination = OSAllocatedUnfairLock<URL?>(initialState: nil)
    private static let writer = OSAllocatedUnfairLock()
    static let isDebugEnabled = ProcessInfo.processInfo.environment["LOGGING_LEVEL"]?.lowercased() == "debug"

    static func debug(_ message: @autoclosure () -> String) {
        guard isDebugEnabled else { return }
        let milliseconds = DispatchTime.now().uptimeNanoseconds / 1_000_000
        log("debug uptime_ms=\(milliseconds) \(message())")
    }

    static func setDestination(_ url: URL) {
        destination.withLock { $0 = url }
    }

    static var defaultLogFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("logs", isDirectory: true)
            .appendingPathComponent(LegacyIdentity.logFileName)
    }

    static var logFileURL: URL {
        destination.withLock { configured in
            if let configured { return configured }
            let logsDirectory = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("logs", isDirectory: true)
            _ = try? FileManager.default.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
            return defaultLogFileURL
        }
    }

    static func log(_ message: String) {
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else {
            return
        }

        // The monitor and the recording actor can otherwise seek to the same offset.
        let url = logFileURL
        writer.lock()
        defer { writer.unlock() }
        if !FileManager.default.fileExists(atPath: url.path) {
            _ = FileManager.default.createFile(atPath: url.path, contents: data)
            return
        }

        let handle = try? FileHandle(forWritingTo: url)
        guard let handle else {
            return
        }

        _ = try? handle.seekToEnd()
        _ = try? handle.write(contentsOf: data)
        _ = try? handle.close()
    }
}
