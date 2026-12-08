import SwiftUI

struct AddServerSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var hostName: String = ""
    @State private var serverURL: String = ""
    @State private var token: String = ""
    @State private var connectionMode: String = "remote"
    @State private var isTesting: Bool = false
    @State private var testStatusMessage: String? = nil
    @State private var testSucceeded: Bool = false

    private var canSave: Bool {
        !serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Linux 桥接服务器信息") {
                    TextField("服务器地址 (例如 https://xxx.trycloudflare.com 或 192.168.1.10:8787)", text: $serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("访问令牌 (Bearer Token)", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    TextField("显示名称 (可选，例如 我的 Ubuntu 服务器)", text: $hostName)
                }

                Section("连接类型") {
                    Picker("网络路径", selection: $connectionMode) {
                        Text("外网远程 / Tunnel / Tailscale").tag("remote")
                        Text("局域网直连 (LAN)").tag("lan")
                    }
                    .pickerStyle(.inline)
                }

                Section {
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "bolt.horizontal.circle")
                            }
                            Text(isTesting ? "正在测试连通性..." : "测试连接 (/api/health)")
                        }
                    }
                    .disabled(serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTesting)

                    if let status = testStatusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: testSucceeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(testSucceeded ? AGTheme.onlineGreen : AGTheme.dangerRed)
                            Text(status)
                                .font(.system(size: 13))
                                .foregroundStyle(testSucceeded ? AGTheme.mintPillText : AGTheme.dangerRed)
                        }
                    }
                }
            }
            .navigationTitle("手动连接服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存并连接") {
                        saveHost()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
    }

    private func testConnection() async {
        isTesting = true
        testStatusMessage = nil
        defer { isTesting = false }

        do {
            let health = try await store.api.checkHealth(baseURL: serverURL)
            testSucceeded = health.ok
            if hostName.trimmingCharacters(in: .whitespaces).isEmpty, let discoveredName = health.hostName {
                hostName = discoveredName
            }
            testStatusMessage = "连接成功！已识别主机：\(health.hostName ?? "Linux Bridge")"
        } catch {
            testSucceeded = false
            testStatusMessage = error.localizedDescription
        }
    }

    private func saveHost() {
        let finalName = hostName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Linux agy 主机"
            : hostName.trimmingCharacters(in: .whitespacesAndNewlines)

        let profile = HostProfile(
            name: finalName,
            baseURL: serverURL.trimmingCharacters(in: .whitespacesAndNewlines),
            token: token.trimmingCharacters(in: .whitespacesAndNewlines),
            mode: connectionMode,
            isDemo: false,
            lastConnectedAt: Date()
        )
        Task {
            await store.addOrUpdateHost(profile, switchImmediately: true)
            dismiss()
        }
    }
}
