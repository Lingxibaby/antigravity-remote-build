import SwiftUI

struct TopHeaderBar: View {
    @Bindable var store: AppStore

    var body: some View {
        HStack(spacing: 10) {
            // Left: Logo + Antigravity Title
            HStack(spacing: 9) {
                AntigravityLogoView(size: 34)
                Text("Antigravity")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(AGTheme.primaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Right: Host switcher pill + refresh icon
            HStack(spacing: 0) {
                Button {
                    store.showHostSwitcher = true
                } label: {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(store.isConnected ? AGTheme.onlineGreen : AGTheme.dangerRed)
                            .frame(width: 8, height: 8)

                        Text(store.activeHost.name)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(AGTheme.primaryText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: 146, alignment: .leading)
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 8)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)

                Button {
                    Task { await store.refreshAll() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AGTheme.primaryText)
                        .rotationEffect(.degrees(store.isRefreshing ? 360 : 0))
                        .animation(
                            store.isRefreshing
                                ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                                : .default,
                            value: store.isRefreshing
                        )
                        .padding(.trailing, 11)
                        .padding(.leading, 4)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新远程状态")
            }
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.92))
                    .shadow(color: Color.black.opacity(0.045), radius: 8, x: 0, y: 2)
            )
            .overlay(
                Capsule()
                    .stroke(Color.black.opacity(0.06), lineWidth: 0.8)
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .sheet(isPresented: $store.showHostSwitcher) {
            HostSwitcherSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

struct HostSwitcherSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("已保存的主机") {
                    ForEach(store.hosts) { host in
                        Button {
                            Task {
                                await store.selectHost(host)
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(host.isDemo ? AGTheme.softBlueFill : AGTheme.mintPillFill)
                                        .frame(width: 38, height: 38)
                                    Image(systemName: host.isDemo ? "sparkles.tv" : "server.rack")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(host.isDemo ? AGTheme.primaryBlue : AGTheme.mintPillText)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(host.name)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(AGTheme.primaryText)
                                        if host.isDemo {
                                            Text("演示")
                                                .font(.system(size: 11, weight: .medium))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(AGTheme.softBlueFill, in: Capsule())
                                                .foregroundStyle(AGTheme.activeBlueText)
                                        }
                                    }
                                    Text(host.isDemo ? "内置离线演示环境" : host.normalizedBaseURL)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AGTheme.secondaryText)
                                        .lineLimit(1)
                                }

                                Spacer()

                                if host.id == store.activeHostId {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 19))
                                        .foregroundStyle(AGTheme.primaryBlue)
                                }
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            if !host.isDemo {
                                Button(role: .destructive) {
                                    Task { await store.deleteHost(host) }
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                Section("接入 Linux agy CLI 主机") {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            store.showQRScanner = true
                        }
                    } label: {
                        Label("扫码一键配对", systemImage: "qrcode.viewfinder")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AGTheme.activeBlueText)
                    }

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            store.showAddServerSheet = true
                        }
                    } label: {
                        Label("手动连接服务器", systemImage: "network")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AGTheme.primaryText)
                    }
                }
            }
            .navigationTitle("切换远程主机")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
