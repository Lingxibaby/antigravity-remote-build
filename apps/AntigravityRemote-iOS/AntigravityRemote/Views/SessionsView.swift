import SwiftUI

struct SessionsView: View {
    @EnvironmentObject var store: AntigravityStore
    @State private var searchText: String = ""

    private var filteredSessions: [AgentSession] {
        store.sessions.filter { session in
            let matchesArchive = store.includeArchived || !session.isArchived
            let matchesSearch = searchText.isEmpty ||
                session.title.localizedCaseInsensitiveContains(searchText) ||
                session.project.localizedCaseInsensitiveContains(searchText)
            return matchesArchive && matchesSearch
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(filteredSessions) { session in
                        NavigationLink {
                            SessionDetailView(sessionId: session.id)
                        } label: {
                            sessionRow(session)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .background(AppTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("远程会话")
            .searchable(text: $searchText, prompt: "搜索会话或项目")
            .navigationDestination(item: $store.activeSessionForNavigation) { session in
                SessionDetailView(sessionId: session.id)
            }
        }
    }

    private func sessionRow(_ session: AgentSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(session.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                statusBadge(session.status)
            }

            HStack(spacing: 10) {
                Label(session.project, systemImage: "folder")
                Label(session.model, systemImage: "sparkle")
                Spacer()
                Text(session.updatedAt, style: .relative)
            }
            .font(.system(size: 12))
            .foregroundColor(AppTheme.textSecondary)
        }
        .padding(16)
        .softCard(cornerRadius: 20)
    }

    private func statusBadge(_ status: String) -> some View {
        let (text, fg, bg): (String, Color, Color) = {
            switch status {
            case "running":
                return ("进行中", AppTheme.statusGreenText, AppTheme.statusGreenBg)
            case "waiting_approval":
                return ("待确认", AppTheme.warningOrange, AppTheme.warningOrangeBg)
            case "archived":
                return ("已归档", AppTheme.textSecondary, AppTheme.subCardBackground)
            default:
                return ("空闲", AppTheme.primaryBlue, AppTheme.pillSelectedFill)
            }
        }()

        return Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(fg)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(bg)
            .clipShape(Capsule())
    }
}

struct SessionDetailView: View {
    @EnvironmentObject var store: AntigravityStore
    let sessionId: String
    @State private var replyText: String = ""

    private var session: AgentSession? {
        store.sessions.first(where: { $0.id == sessionId })
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if let session {
                        ForEach(session.messages) { msg in
                            HStack {
                                if msg.role == "user" { Spacer(minLength: 40) }
                                VStack(alignment: .leading, spacing: 6) {
                                    if let model = msg.modelUsed {
                                        Text(model)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(AppTheme.primaryBlue)
                                    }
                                    Text(msg.content)
                                        .font(.system(size: 14.5))
                                        .foregroundColor(msg.role == "user" ? .white : AppTheme.textPrimary)
                                }
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(msg.role == "user" ? AppTheme.primaryBlue : Color.white)
                                )
                                if msg.role != "user" { Spacer(minLength: 40) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(AppTheme.pageBackground)

            HStack(spacing: 10) {
                TextField("继续追问或发送指令...", text: $replyText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white)
                    .clipShape(Capsule())

                Button {
                    let prompt = replyText
                    replyText = ""
                    Task {
                        await store.submitNewTask(prompt: prompt, targetSessionId: sessionId)
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .foregroundColor(AppTheme.primaryBlue)
                }
                .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
        .navigationTitle(session?.title ?? "会话详情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
