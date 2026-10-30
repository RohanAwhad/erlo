import Foundation
import os

@main
struct AuthTypeProbe {
    static func main() async {
        let root = URL(fileURLWithPath: "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m1-review-r1")
        let fixture = root.appendingPathComponent("unsupported-adc-\(UUID().uuidString).json")
        let json = #"{"type":"service_account","project_id":"synthetic-project","private_key_id":"synthetic-id","private_key":"synthetic-key-not-a-real-key","client_email":"fixture@synthetic.invalid","client_id":"123","token_uri":"https://oauth2.googleapis.com/token"}"#
        try! Data(json.utf8).write(to: fixture, options: .atomic)
        let calls = OSAllocatedUnfairLock(initialState: 0)
        let auth = VertexTokenProvider(adcURL: fixture, http: { _ in calls.withLock { $0 += 1 }; return .failure(.transport) })
        let result = await auth.connectionToken()
        print("KNOWN-UNSUPPORTED-ADC service_account actual=\(result), expected=failure(adcUnsupported), http_calls=\(calls.withLock { $0 })")
        precondition(fixture.deletingLastPathComponent() == root && fixture.lastPathComponent.hasPrefix("unsupported-adc-"))
        try! FileManager.default.removeItem(at: fixture)
        print("CLEANUP fixture_removed=\(!FileManager.default.fileExists(atPath: fixture.path)); real credentials/network/OS effects=0")
        exit(result == .failure(.adcUnsupported) && calls.withLock({ $0 }) == 0 ? 0 : 1)
    }
}
