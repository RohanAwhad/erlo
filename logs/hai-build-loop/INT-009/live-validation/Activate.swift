import AppKit
import Foundation

let pid = pid_t(CommandLine.arguments[1])!
guard let app = NSRunningApplication(processIdentifier: pid) else {
    FileHandle.standardError.write(Data("no running application\n".utf8)); exit(2)
}
let ok = app.activate(options: [])
print("activated=\(ok) active=\(app.isActive) bundle=\(app.bundleIdentifier ?? "nil")")
