import SwiftUI

struct SessionsListView: View {
    @Bindable var store: AppStore
    @State private var searchText: String = ""
    @State private var filterMode: SessionFilterMode = .all

    enum SessionFilterMode: String, CaseIterable, Identifiable {
        case all = "全部"
        case running = "进行中"
        case archived = "已归档"
        var id: String { rawValue }
    }

    private var filteredSessions: [SessionSummary] {
        store.sessions.filter { session in
            switch filterMode {
            case .all:
                if !store.includeArchived && session.isArchived { return false }
            case .running:
                if session.status != "running" { return false }
            case .archived:
                if !session.isArchived { return false }
            }
            if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                let q = searchText.lowercased()
                return session.title.lowercased().contains(q)
                    || session.projectName.lowercased().contains(q)
                    || session.lastPreview.lowercased().contains(q)
            }
            return true
        }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                // Search & quick filter pills
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AGTheme.tertiaryText)
                    TextField("搜索会话标题、项目或内容...", text: $searchText)
                        .font(.system(size: 14.5))
                        .foregroundStyle(AGTheme.primaryText)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AGTheme.tertiaryText)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.025), radius: 6, x: 0, y: 2)
                )

                HStack(spacing: 8) {
                    ForEach(SessionFilterMode.allCases) { mode in
                        let selected = filterMode == mode
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                filterMode = mode
                            }
                        } label: {
                            Text(mode == .running ? "进行中 (\(store.activeTaskCount))" : mode.rawValue)
                                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : AGTheme.secondaryText)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule()
                                        .fill(selected ? AGTheme.primaryBlue : Color.white)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }

                if filteredSessions.isEmpty {
                    emptyStateCard
                } else {
                    ForEach(filteredSessions) { session in
                        sessionCard(session)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 196)
        }
        .refreshable {
            await store.refreshAll()
        }
    }

    private func sessionCard(_ session: SessionSummary) -> some View {
        Button {
            store.selectedSessionId = session.id
            Task { await store.loadSessionDetail(sessionId: session.id) }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 8) {
                    statusPill(session.status)
                    Text(session.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    Text(AGFormatters.formatRelativeTimeCN(session.updatedAt))
                        .font(.system(size: 11.5))
                        .foregroundStyle(AGTheme.tertiaryText)
                }

                Text(session.lastPreview)
                    .font(.system(size: 13))
                    .foregroundStyle(AGTheme.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 8) {
                    Label(session.projectName, systemImage: "folder")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AGTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AGTheme.nestedCardBackground, in: Capsule())

                    Text(session.model)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AGTheme.activeBlueText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AGTheme.softBlueFill, in: Capsule())

                    Spacer()

                    if session.totalTokens > 0 {
                        Text(AGFormatters.formatTokenCountCN(session.totalTokens))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AGTheme.tertiaryText)
                            .monospacedDigit()
                    }
                }
            }
            .agCard(cornerRadius: 20, padding: 14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if session.status == "running" {
                Button(role: .destructive) {
                    Task { await store.cancelTask(sessionId: session.id) }
                } label: {
                    Label("中止任务", systemImage: "stop.circle")
                }
            }
            Button {
                Task { await store.toggleArchive(session: session) }
            } label: {
                Label(session.isArchived ? "取消归档" : "归档会话", systemImage: "archivebox")
            }
        }
    }

    private func statusPill(_ status: String) -> some View {
        let (dotColor, bg, fg, label): (Color, Color, Color, String) = {
            switch status {
            case "running":
                return (AGTheme.onlineGreen, AGTheme.mintPillFill, AGTheme.mintPillText, "进行中")
            case "failed":
                return (AGTheme.dangerRed, AGTheme.dangerFill, AGTheme.dangerRed, "异常")
            case "idle":
                return (AGTheme.warningAmber, AGTheme.warningFill, AGTheme.warningAmber, "已暂停")
            default:
                return (AGTheme.primaryBlue, AGTheme.softBlueFill, AGTheme.activeBlueText, "已完成")
            }
        }()

        return HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(fg)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(bg))
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "bubble.left.and.text.bubble.right")
                .font(.system(size: 30))
                .foregroundStyle(AGTheme.tertiaryText)
            Text("暂无匹配的远程会话")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AGTheme.primaryText)
            Text("可以直接在下方悬浮输入框下发任务，远程拉起 Linux agy CLI。")
                .font(.system(size: 13))
                .foregroundStyle(AGTheme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .agCard(cornerRadius: 22, padding: 28)
    }
}
