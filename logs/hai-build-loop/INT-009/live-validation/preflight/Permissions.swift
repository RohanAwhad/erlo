import AppKit
import ApplicationServices
import AVFoundation
import Foundation

let existingEcho = NSWorkspace.shared.runningApplications.filter {
    $0.bundleIdentifier == "com.echo.app" || $0.executableURL?.lastPathComponent == "Echo"
}.map { Int($0.processIdentifier) }
let status = AVCaptureDevice.authorizationStatus(for: .audio)
let microphone: String
switch status {
case .authorized: microphone = "authorized"
case .denied: microphone = "denied"
case .restricted: microphone = "restricted"
case .notDetermined: microphone = "not-determined"
@unknown default: microphone = "unknown"
}
let payload: [String: Any] = [
    "scope": "automation helper only; not proof of Echo grants",
    "accessibility": AXIsProcessTrusted(),
    "post_events": CGPreflightPostEventAccess(),
    "listen_events": CGPreflightListenEventAccess(),
    "screen_capture": CGPreflightScreenCaptureAccess(),
    "microphone": microphone,
    "existing_echo_pids": existingEcho,
    "permission_prompts_requested": false,
    "app_launched": false
]
let encoded = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(encoded)
FileHandle.standardOutput.write(Data("\n".utf8))
