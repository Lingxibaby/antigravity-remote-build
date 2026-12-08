import SwiftUI

@main
struct AntigravityRemoteApp: App {
    @StateObject private var store = AntigravityStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}
