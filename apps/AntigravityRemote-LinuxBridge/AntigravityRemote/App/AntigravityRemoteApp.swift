import SwiftUI

@main
struct AntigravityRemoteApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootTabView(store: store)
                .preferredColorScheme(.light)
                .task {
                    await store.start()
                }
                .onOpenURL { url in
                    Task {
                        await store.handleIncomingURL(url)
                    }
                }
        }
    }
}
