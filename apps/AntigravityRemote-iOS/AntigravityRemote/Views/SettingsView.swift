import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: AntigravityStore
    @State private var testStatusMessage: String?
    @State private var isTesting = false

    var body: some View {
        NavigationStack {
            Form {
                Section("连接模式") {
                    Toggle("本地演示模式（离线预览界面）", isOn: $store.config.useDemoMode)
                }

                Section {
                    TextField("例如 https://mac.yourdomain.com 或 http://100.x.y.z:8765", text: $store.config.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    SecureField("API 访问令牌 (Bearer Token)", text: $store.config.apiToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        Task {
                            isTesting = true
                            let result = await store.testConnection()
                            isTesting = false
                            switch result {
                            case .success(let msg):
                                testStatusMessage = msg
                            case .failure(let err):
                                testStatusMessage = "连接失败：\(err.localizedDescription)"
                            }
                        }
                    } label: {
                        HStack {
                            Text("测试桌面端连通性")
                            Spacer()
                            if isTesting {
                                ProgressView()
                            }
                        }
                    }

                    if let msg = testStatusMessage {
                        Text(msg)
                            .font(.footnote)
                            .foregroundColor(msg.contains("失败") ? AppTheme.dangerRed : AppTheme.statusGreenText)
                    }
                } header: {
                    Text("远程桥接服务器 (MacBook)")
                } footer: {
                    Text("在 Mac 上运行附带的 MacBridge/antigravity_bridge.py，配合 Tailscale 或 Cloudflare Tunnel 即可在蜂窝网络下安全远程连接。")
                }

                Section("默认对话配置") {
                    Picker("默认模型", selection: $store.selectedModel) {
                        ForEach(store.availableModels, id: \.self) { model in
                            Text(model).tag(model)
                        }
                    }
                    Picker("推理深度", selection: $store.selectedEffort) {
                        ForEach(ReasoningEffort.allCases) { effort in
                            Text(effort.rawValue).tag(effort)
                        }
                    }
                }
            }
            .navigationTitle("设置")
        }
    }
}
