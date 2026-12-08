import SwiftUI

struct FloatingComposerView: View {
    @Bindable var store: AppStore
    @FocusState private var isFocused: Bool

    private var canSend: Bool {
        !store.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isSendingTask
    }

    var body: some View {
        VStack(spacing: 12) {
            // Row 1: Prompt input + Send button
            HStack(alignment: .center, spacing: 10) {
                TextField(
                    "输入任务，直接开启新对话...",
                    text: $store.composerText,
                    axis: .vertical
                )
                .font(.system(size: 15.5, weight: .regular))
                .foregroundStyle(AGTheme.primaryText)
                .lineLimit(1...4)
                .focused($isFocused)
                .submitLabel(.send)
                .onSubmit {
                    if canSend {
                        Task { await store.submitNewTaskFromComposer() }
                    }
                }

                Button {
                    isFocused = false
                    Task { await store.submitNewTaskFromComposer() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(canSend ? AGTheme.primaryBlue : AGTheme.sendDisabledBlue)
                            .frame(width: 34, height: 34)
                        if store.isSendingTask {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .disabled(!canSend)
                .buttonStyle(.plain)
                .accessibilityLabel("发送新任务")
            }

            // Row 2: Action chips (指令 | Model · Effort | 缓存 93%)
            HStack(spacing: 8) {
                // Command chip
                Button {
                    store.showCommandPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.selectedCommand.slash.isEmpty ? "safari" : store.selectedCommand.icon)
                            .font(.system(size: 13, weight: .medium))
                        Text(store.selectedCommand.slash.isEmpty ? "指令" : store.selectedCommand.slash)
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(
                        store.selectedCommand.slash.isEmpty ? AGTheme.secondaryText : AGTheme.activeBlueText
                    )
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(
                                store.selectedCommand.slash.isEmpty
                                    ? Color.black.opacity(0.045)
                                    : AGTheme.softBlueFill
                            )
                    )
                }
                .buttonStyle(.plain)

                // Model + Effort picker chip
                Button {
                    store.showModelPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.25, green: 0.52, blue: 0.96),
                                        Color(red: 0.62, green: 0.36, blue: 0.94),
                                        Color(red: 0.94, green: 0.42, blue: 0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Text(store.selectedModelId)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AGTheme.primaryText)
                            .lineLimit(1)
                        Text("·")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(AGTheme.tertiaryText)
                        Text(store.selectedEffort.shortLabelCN)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AGTheme.activeBlueText)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(AGTheme.secondaryText)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.045))
                    )
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                // Cache hit rate pill
                HStack(spacing: 4) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AGTheme.mintPillText)
                    Text("缓存 \(store.dashboard.metrics.cacheHitRatePercent)%")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AGTheme.secondaryText)
                        .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.045))
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .agLiquidGlass(cornerRadius: 26)
        .padding(.horizontal, 14)
        .sheet(isPresented: $store.showCommandPicker) {
            CommandPickerSheet(store: store)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showModelPicker) {
            ModelEffortPickerSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

struct CommandPickerSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(CommandPreset.presets) { preset in
                Button {
                    store.selectedCommand = preset
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: preset.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AGTheme.primaryBlue)
                            .frame(width: 32, height: 32)
                            .background(AGTheme.softBlueFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AGTheme.primaryText)
                            Text(preset.subtitle)
                                .font(.system(size: 12.5))
                                .foregroundStyle(AGTheme.secondaryText)
                        }
                        Spacer()
                        if store.selectedCommand.id == preset.id {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(AGTheme.primaryBlue)
                        }
                    }
                }
            }
            .navigationTitle("选择 agy 指令")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

struct ModelEffortPickerSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("推理强度 (/effort)") {
                    Picker("推理强度", selection: $store.selectedEffort) {
                        ForEach(EffortLevel.allCases) { level in
                            Text(level.shortLabelCN).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(store.selectedEffort.descriptionCN)
                        .font(.system(size: 12.5))
                        .foregroundStyle(AGTheme.secondaryText)
                }

                Section("可用模型 (agy models)") {
                    ForEach(store.dashboard.models) { model in
                        Button {
                            store.selectedModelId = model.id
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(model.displayName)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(AGTheme.primaryText)
                                    Text(model.provider == "gemini" ? "Gemini 配额池" : "Claude / GPT 配额池")
                                        .font(.system(size: 12))
                                        .foregroundStyle(AGTheme.secondaryText)
                                }
                                Spacer()
                                if store.selectedModelId == model.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundStyle(AGTheme.primaryBlue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("模型与推理强度")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
