import SwiftUI

struct FloatingComposerBar: View {
    @EnvironmentObject var store: AntigravityStore
    @State private var showCommandSheet = false
    @FocusState private var isInputFocused: Bool

    private let quickCommands: [(title: String, prompt: String)] = [
        ("代码审查", "审查当前分支未提交的改动，指出潜在 Bug 和性能问题"),
        ("运行测试", "运行项目单元测试并修复所有失败用例"),
        ("构建检查", "检查项目编译状态并总结最近的构建日志"),
        ("生成提交", "根据当前 Git diff 生成规范的中文 Commit Message")
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                TextField("输入任务，直接开启新对话...", text: $store.composerText, axis: .vertical)
                    .lineLimit(1...3)
                    .font(.system(size: 15))
                    .foregroundColor(AppTheme.textPrimary)
                    .focused($isInputFocused)

                Button {
                    let text = store.composerText
                    isInputFocused = false
                    Task {
                        await store.submitNewTask(prompt: text)
                    }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(
                            Circle()
                                .fill(
                                    store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        ? AppTheme.primaryBlue.opacity(0.32)
                                        : AppTheme.primaryBlue
                                )
                        )
                }
                .disabled(store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack(spacing: 8) {
                // Quick Command Pill
                Button {
                    showCommandSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "safari")
                            .font(.system(size: 12))
                        Text("指令")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(AppTheme.textSecondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.045))
                    .clipShape(Capsule())
                }

                // Model & Effort Picker Pill
                Menu {
                    Section("选择模型") {
                        ForEach(store.availableModels, id: \.self) { model in
                            Button {
                                store.selectedModel = model
                            } label: {
                                if model == store.selectedModel {
                                    Label(model, systemImage: "checkmark")
                                } else {
                                    Text(model)
                                }
                            }
                        }
                    }
                    Section("推理深度") {
                        ForEach(ReasoningEffort.allCases) { effort in
                            Button {
                                store.selectedEffort = effort
                            } label: {
                                if effort == store.selectedEffort {
                                    Label(effort.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(effort.rawValue)
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(hex: "4285F4"), Color(hex: "9B72CB")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Text(store.selectedModel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppTheme.textPrimary)
                            .lineLimit(1)
                        Text("·")
                            .foregroundColor(AppTheme.textTertiary)
                        Text(store.selectedEffort.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppTheme.primaryBlue)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(AppTheme.textTertiary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.045))
                    .clipShape(Capsule())
                }

                Spacer(minLength: 2)

                // Cache Hit Pill
                HStack(spacing: 4) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(AppTheme.statusGreenText)
                    Text("缓存 \(store.snapshot.cacheHitRate)%")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(AppTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.04))
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: 1)
                )
                .shadow(color: Color(hex: "18223C").opacity(0.08), radius: 20, x: 0, y: 8)
        )
        .sheet(isPresented: $showCommandSheet) {
            NavigationStack {
                List(quickCommands, id: \.title) { item in
                    Button {
                        store.composerText = item.prompt
                        showCommandSheet = false
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppTheme.textPrimary)
                            Text(item.prompt)
                                .font(.system(size: 13))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .navigationTitle("快捷指令")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { showCommandSheet = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}
