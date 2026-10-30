import Darwin
import Foundation

func resolved(_ path: String) -> String {
    URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL.resolvingSymlinksInPath().path
}
func require(_ condition: Bool, _ message: String) {
    guard condition else {
        FileHandle.standardError.write(Data(("FAIL " + message + "\n").utf8))
        exit(2)
    }
}
let arguments = CommandLine.arguments
require(arguments.count == 5, "Expected profile, requested temp, owned bundle and observed native temp")
let home = resolved(arguments[1])
let requestedTemporary = resolved(arguments[2])
let nativeTemporary = resolved(NSTemporaryDirectory())
require(resolved(FileManager.default.homeDirectoryForCurrentUser.path) == home, "Foundation home escaped")
require(resolved(NSHomeDirectory()) == home, "NSHomeDirectory escaped")
require(nativeTemporary == resolved(arguments[4]), "Native temp changed since diagnostic")
require(resolved(FileManager.default.temporaryDirectory.path) == nativeTemporary, "Native temp APIs disagree")
require(nativeTemporary.hasPrefix("/var/folders/") || nativeTemporary.hasPrefix("/private/var/folders/"), "Unexpected native temp root")
let attributes = try FileManager.default.attributesOfItem(atPath: nativeTemporary)
let owner = (attributes[.ownerAccountID] as? NSNumber)?.uint32Value
let mode = (attributes[.posixPermissions] as? NSNumber)?.uint32Value
require(owner == getuid(), "Native temp is not owned by current user")
require(mode != nil && mode! & 0o077 == 0, "Native temp is not user-private")
let relativePaths = ["Library/Application Support/Echo/config.json", ".zshenv", ".zprofile", ".zshrc", ".config/gcloud/application_default_credentials.json", "logs/echo_diagnostics.log", "Library/LaunchAgents/com.echo.app.plist"]
let paths = relativePaths.map { URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent($0).standardizedFileURL.resolvingSymlinksInPath().path }
require(paths.allSatisfy { $0.hasPrefix(home + "/") }, "Derived config/auth/profile/log path escaped")
let appURL = URL(fileURLWithPath: arguments[3], isDirectory: true).standardizedFileURL.resolvingSymlinksInPath()
guard let bundle = Bundle(url: appURL), let identifier = bundle.bundleIdentifier else {
    require(false, "Owned bundle unavailable")
    exit(2)
}
require(identifier.hasPrefix("com.echo.int009.live.") && identifier != "com.echo.app", "Production bundle identifier forbidden")
require(bundle.object(forInfoDictionaryKey: "NSServices") == nil, "Duplicate Service advertisement forbidden")
require(bundle.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") is String, "Missing microphone description")
let payload: [String: Any] = [
    "result": "PASS", "foundation_home": home, "derived_paths": paths,
    "requested_temporary": requestedTemporary, "native_temporary": nativeTemporary,
    "native_temporary_owner": Int(owner!), "native_temporary_mode": String(mode!, radix: 8),
    "temporary_policy": "Darwin ignores TMPDIR here; only production-owned UUID audio may use verified user-private native temp. No directory-wide cleanup permitted.",
    "bundle_id": identifier, "app_path": appURL.path, "echo_launched": false,
    "personal_configuration_or_credentials_read": false
]
let encoded = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(encoded)
FileHandle.standardOutput.write(Data("\n".utf8))
