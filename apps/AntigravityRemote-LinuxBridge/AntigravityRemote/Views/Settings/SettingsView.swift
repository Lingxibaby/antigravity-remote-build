import SwiftUI
import UIKit

struct SettingsView: View {
    @Bindable var store: AppStore

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                // 1. Hero Quick Connect Actions (扫码配对 + 手动连接服务器)
                VStack(spacing: 10) {
                    Button {
                        store.showQRScanner = true
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(0.22))
                                    .frame(width: 42, height: 42)
                                Image(systemName: "qrcode.viewfinder")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(.white)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text("扫码一键配对 Linux 主机")
                                    .font(.system(size: 15.5, weight: .bold))
                                    .foregroundStyle(.white)
                                Text("扫描 Linux 终端输出的二维码，自动写入地址与令牌")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.86))
                            }

                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [AGTheme.primaryBlue, Color(red: 0.24, green: 0.41, blue: 0.92)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .shadow(color: AGTheme.primaryBlue.opacity(0.28), radius: 12, x: 0, y: 6)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.showAddServerSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AGTheme.softBlueFill)
                                    .frame(width: 42, height: 42)
                                Image(systemName: "server.rack")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AGTheme.primaryBlue)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("手动连接服务器")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(AGTheme.primaryText)
                                Text("输入公网域名、Tailscale 或局域网 IP + Bearer Token")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AGTheme.secondaryText)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(AGTheme.primaryBlue)
                        }
                        .agCard(cornerRadius: 20, padding: 14)
                    }
                    .buttonStyle(.plain)
                }

                // 2. Saved Hosts List
                VStack(alignment: .leading, spacing: 12) {
                    Label("已连接的主机列表", systemImage: "laptopcomputer.and.iphone")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)

                    ForEach(store.hosts) { host in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(host.id == store.activeHostId && store.isConnected ? AGTheme.onlineGreen : AGTheme.tertiaryText)
                                .frame(width: 9, height: 9)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(host.name)
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(AGTheme.primaryText)
                                    if host.isDemo {
                                        Text("内置演示")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(AGTheme.activeBlueText)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(AGTheme.softBlueFill, in: Capsule())
                                    }
                                }
                                Text(host.isDemo ? "离线仿真数据，用于体验界面与流式对话" : host.normalizedBaseURL)
                                    .font(.system(size: 12))
                                    .foregroundStyle(AGTheme.secondaryText)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if host.id == store.activeHostId {
                                Text("当前")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(AGTheme.mintPillText)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(AGTheme.mintPillFill, in: Capsule())
                            } else {
                                Button("切换") {
                                    Task { await store.selectHost(host) }
                                }
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(AGTheme.activeBlueText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(AGTheme.softBlueFill, in: Capsule())
                                .buttonStyle(.plain)
                            }

                            if !host.isDemo {
                                Button {
                                    Task { await store.deleteHost(host) }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 13))
                                        .foregroundStyle(AGTheme.dangerRed)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AGTheme.nestedCardBackground)
                        )
                    }
                }
                .agCard(cornerRadius: 22, padding: 16)

                // 3. Linux agy CLI Preferences
                VStack(alignment: .leading, spacing: 12) {
                    Label("Linux agy CLI 执行参数", systemImage: "terminal.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("默认执行模式")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(AGTheme.secondaryText)
                        Picker("执行模式", selection: $store.executionMode) {
                            ForEach(ExecutionMode.allCases) { mode in
                                Text(mode == .auto ? "自动执行 (auto)" : "标准模式 (default)").tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("默认推理强度 (/effort)")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(AGTheme.secondaryText)
                        Picker("推理强度", selection: $store.selectedEffort) {
                            ForEach(EffortLevel.allCases) { level in
                                Text(level.shortLabelCN).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .agCard(cornerRadius: 22, padding: 16)

                // 4. Linux Bridge Quick Start Commands
                VStack(alignment: .leading, spacing: 10) {
                    Label("Linux 电脑端启动命令", systemImage: "book.closed.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)

                    commandCopyRow(
                        title: "局域网 / Tailscale 启动",
                        command: "cd AntigravityRemote/bridge && npm start"
                    )
                    commandCopyRow(
                        title: "外网蜂窝直连 (自动 Cloudflare Tunnel + 终端二维码)",
                        command: "cd AntigravityRemote/bridge && npm run tunnel"
                    )
                }
                .agCard(cornerRadius: 22, padding: 16)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 118)
        }
    }

    private func commandCopyRow(title: String, command: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(AGTheme.secondaryText)
            HStack {
                Text(command)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(AGTheme.primaryText)
                    .lineLimit(2)
                Spacer()
                Button {
                    UIPasteboard.general.string = command
                    store.showToast("已复制 Linux 启动命令")
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AGTheme.activeBlueText)
                        .padding(7)
                        .background(AGTheme.softBlueFill, in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AGTheme.nestedCardBackground)
            )
        }
    }
}
