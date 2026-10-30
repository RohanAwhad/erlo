import Foundation
import os

enum EchoLogger {
    private static let destination = OSAllocatedUnfairLock<URL?>(initialState: nil)

    static func setDestination(_ url: URL) {
        destination.withLock { $0 = url }
    }

    static var logFileURL: URL {
        destination.withLock { configured in
            if let configured { return configured }
            let logsDirectory = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("logs", isDirectory: true)
            _ = try? FileManager.default.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
            return logsDirectory.appendingPathComponent("echo_diagnostics.log")
        }
    }

    static func log(_ message: String) {
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else {
            return
        }

        if !FileManager.default.fileExists(atPath: logFileURL.path) {
            _ = FileManager.default.createFile(atPath: logFileURL.path, contents: data)
            return
        }

        let handle = try? FileHandle(forWritingTo: logFileURL)
        guard let handle else {
            return
        }

        _ = try? handle.seekToEnd()
        _ = try? handle.write(contentsOf: data)
        _ = try? handle.close()
    }
}
