import SwiftUI

struct RootTabView: View {
    @Bindable var store: AppStore

    var body: some View {
        ZStack {
            AGTheme.canvasBackground
                .ignoresSafeArea()

            if let activeSessionId = store.selectedSessionId {
                SessionDetailView(store: store, sessionId: activeSessionId)
                    .transition(.move(edge: .trailing))
            } else {
                VStack(spacing: 0) {
                    TopHeaderBar(store: store)

                    Group {
                        switch store.selectedTab {
                        case .workbench:
                            WorkbenchView(store: store)
                        case .sessions:
                            SessionsListView(store: store)
                        case .settings:
                            SettingsView(store: store)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .overlay(alignment: .bottom) {
                    VStack(spacing: 10) {
                        if store.selectedTab != .settings {
                            FloatingComposerView(store: store)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }

                        FloatingTabBar(store: store)
                            .padding(.bottom, 6)
                    }
                    .animation(.spring(response: 0.34, dampingFraction: 0.82), value: store.selectedTab)
                }
            }
        }
        .overlay(alignment: .top) {
            if let toast = store.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AGTheme.onlineGreen)
                    Text(toast)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(AGTheme.primaryText)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .agLiquidGlass(cornerRadius: 22)
                .padding(.top, 54)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: store.toastMessage)
        .sheet(isPresented: $store.showQRScanner) {
            QRScannerView { payload in
                Task { await store.applyPairingPayload(payload) }
            }
        }
        .sheet(isPresented: $store.showAddServerSheet) {
            AddServerSheet(store: store)
        }
    }
}
