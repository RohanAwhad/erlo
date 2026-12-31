import SwiftUI

@main
struct ErloApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    RecordingService.shared.handle(url)
                }
        }
    }
}
