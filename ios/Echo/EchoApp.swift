import SwiftUI

@main
struct EchoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    RecordingService.shared.handle(url)
                }
        }
    }
}
