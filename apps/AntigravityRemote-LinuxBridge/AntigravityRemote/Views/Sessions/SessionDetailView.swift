import SwiftUI

struct SessionDetailView: View {
    @Bindable var store: AppStore
    let sessionId: String
    @State private var followUpText: String = ""
    @State private var expandedThinkingIds: Set<String> = []
    @State private var selectedArtifact: ArtifactItem? = nil

    private var session: SessionSummary? {
        store.sessions.first(where: { $0.id == sessionId })
    }

    private var messages: [ChatMessage] {
        store.messagesBySession[sessionId] ?? []
    }

    private var artifacts: [ArtifactItem] {
        store.artifactsBySession[sessionId] ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.selectedSessionId = nil
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Text(session?.title ?? "远程会话")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(session?.projectName ?? "工作区")
                        Text("·")
                        Text(session?.model ?? store.selectedModelId)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(AGTheme.secondaryText)
                }

                Spacer()

                if session?.status == "running" {
                    Button {
                        Task { await store.cancelTask(sessionId: sessionId) }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 10))
                            Text("中止")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(AGTheme.dangerRed)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(AGTheme.dangerFill))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(AGTheme.canvasBackground)

            // Artifacts strip if available
            if !artifacts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(artifacts) { item in
                            Button {
                                selectedArtifact = item
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "doc.text.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(AGTheme.primaryBlue)
                                    Text(item.name)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(AGTheme.primaryText)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(Color.white))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }

            // Message timeline
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }

                        if session?.status == "running" {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .scaleEffect(0.85)
                                Text("Linux agy CLI 正在实时执行中...")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AGTheme.secondaryText)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
                            .id("running-footer")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
                .onChange(of: messages.count) { _, _ in
                    if let lastId = messages.last?.id {
                        withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                    }
                }
            }

            // Follow-up input bar
            HStack(spacing: 10) {
                TextField("继续向当前 agy 会话追问...", text: $followUpText, axis: .vertical)
                    .font(.system(size: 15))
                    .lineLimit(1...4)

                Button {
                    let prompt = followUpText
                    followUpText = ""
                    Task { await store.sendFollowUp(sessionId: sessionId, prompt: prompt) }
                } label: {
                    let enabled = !followUpText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ZStack {
                        Circle()
                            .fill(enabled ? AGTheme.primaryBlue : AGTheme.sendDisabledBlue)
                            .frame(width: 34, height: 34)
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .disabled(followUpText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .agLiquidGlass(cornerRadius: 24)
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .background(AGTheme.canvasBackground.ignoresSafeArea())
        .task {
            await store.loadSessionDetail(sessionId: sessionId)
        }
        .sheet(item: $selectedArtifact) { item in
            NavigationStack {
                ScrollView {
                    Text(item.preview)
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(AGTheme.primaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("关闭") { selectedArtifact = nil }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func messageBubble(_ message: ChatMessage) -> some View {
        if message.role == "user" {
            HStack {
                Spacer(minLength: 42)
                Text(message.content)
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AGTheme.primaryBlue)
                    )
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    AntigravityLogoView(size: 20)
                    Text(message.model ?? "Antigravity")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AGTheme.secondaryText)
                    Spacer()
                    if let tokens = message.tokens, tokens > 0 {
                        Text("\(AGFormatters.formatTokenCountCN(tokens)) tok")
                            .font(.system(size: 11))
                            .foregroundStyle(AGTheme.tertiaryText)
                            .monospacedDigit()
                    }
                }

                // Collapsible thinking block
                if let thinking = message.thinking, !thinking.isEmpty {
                    let isExpanded = expandedThinkingIds.contains(message.id)
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                if isExpanded { expandedThinkingIds.remove(message.id) }
                                else { expandedThinkingIds.insert(message.id) }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "brain.head.profile")
                                    .font(.system(size: 11.5))
                                Text("思考过程")
                                    .font(.system(size: 12, weight: .semibold))
                                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(AGTheme.secondaryText)
                        }
                        .buttonStyle(.plain)

                        if isExpanded {
                            Text(thinking)
                                .font(.system(size: 12.5))
                                .foregroundStyle(AGTheme.secondaryText)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AGTheme.nestedCardBackground)
                    )
                }

                // Tool calls
                if let tools = message.tools, !tools.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(tools) { tool in
                            HStack(spacing: 7) {
                                if tool.status == "running" {
                                    ProgressView()
                                        .scaleEffect(0.65)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(AGTheme.onlineGreen)
                                }
                                Text(tool.name)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(AGTheme.primaryText)
                                Text(tool.summary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(AGTheme.secondaryText)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(AGTheme.softBlueFill.opacity(0.65))
                            )
                        }
                    }
                }

                // Markdown content
                if !message.content.isEmpty {
                    markdownText(message.content)
                        .font(.system(size: 15))
                        .foregroundStyle(AGTheme.primaryText)
                        .textSelection(.enabled)
                }
            }
            .agCard(cornerRadius: 20, padding: 14)
        }
    }

    private func markdownText(_ text: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
        }
        return Text(text)
    }
}
