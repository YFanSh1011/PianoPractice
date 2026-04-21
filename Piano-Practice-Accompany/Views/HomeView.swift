import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @Bindable var state: AppState
    @State private var showDocumentPicker = false
    @State private var importStagedURL: URL?
    @State private var showSettings = false

    private let columns = [GridItem(.adaptive(minimum: 210, maximum: 260), spacing: PPSpace.xl)]

    var body: some View {
        ZStack {
            Color.ppBg.ignoresSafeArea()
            VStack(spacing: 0) {
                homeNavBar
                scrollContent
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView(state: state)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Done") { showSettings = false }
                        }
                    }
            }
        }
        .fileImporter(
            isPresented: $showDocumentPicker,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .sheet(item: Binding(get: {
            importStagedURL.map { ImportURLBox(url: $0) }
        }, set: { box in
            importStagedURL = box?.url
        })) { box in
            PieceImportSheet(state: state, sourceURL: box.url) {
                importStagedURL = nil
            }
        }
    }

    // MARK: - Nav bar

    private var homeNavBar: some View {
        HStack(spacing: 14) {
            Text("Piano Practice")
                .font(PPFont.display(20, weight: .medium))
                .foregroundStyle(Color.ppInk)
            Spacer()
            PPButton(.default, size: .md) {
                showSettings = true
            } label: {
                Label {
                    Text("Settings")
                } icon: {
                    Image(systemName: "gearshape")
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(
            Color.ppPaper
                .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.ppLine),
                         alignment: .bottom)
        )
    }

    // MARK: - Scroll content

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PPSpace.xxl) {
                // Practice-first: the things that launch you into a session
                // sit above the fold.
                WeeklyHeadlineStrip(sessions: state.sessions)

                if let piece = resumePiece {
                    ResumeRow(piece: piece) {
                        state.selectedPieceId = piece.id
                    }
                }

                librarySection

                // Reflection sits below the library — reachable by scrolling,
                // not modal, but not in the way of starting a session.
                calendarSection

                if !state.pieces.isEmpty {
                    readinessSection
                }

                if !recentSessions.isEmpty {
                    recentSessionsSection
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Sections

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: PPSpace.m) {
            Text("Last 30 days").ppSectionLabel()
            PracticeCalendarGrid(sessions: state.sessions)
                .frame(height: 84)
        }
    }

    private var readinessSection: some View {
        VStack(alignment: .leading, spacing: PPSpace.m) {
            Text("Readiness").ppSectionLabel()
            VStack(spacing: PPSpace.s) {
                ForEach(readinessPieces) { piece in
                    Button {
                        state.selectedPieceId = piece.id
                    } label: {
                        PieceProgressRow(state: state, piece: piece)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: PPSpace.m) {
            Text("Recent sessions").ppSectionLabel()
            VStack(spacing: PPSpace.s) {
                ForEach(recentSessions) { session in
                    SessionRow(state: state, session: session)
                }
            }
        }
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: PPSpace.l) {
            Text("Library").ppSectionLabel()
            libraryContent
        }
    }

    @ViewBuilder
    private var libraryContent: some View {
        if state.pieces.isEmpty {
            emptyLibrary
        } else {
            LazyVGrid(columns: columns, spacing: PPSpace.xl) {
                ForEach(state.pieces) { piece in
                    Button {
                        state.selectedPieceId = piece.id
                    } label: {
                        PieceCardView(piece: piece, state: state)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            state.deletePiece(id: piece.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                addPieceCard
            }
        }
    }

    private var emptyLibrary: some View {
        VStack(spacing: 18) {
            Circle()
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(width: 80, height: 80)
                .foregroundStyle(Color.ppTert.opacity(0.7))
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color.ppMuted)
                )
            VStack(spacing: 4) {
                Text("No pieces yet")
                    .font(PPFont.display(22, weight: .medium))
                    .foregroundStyle(Color.ppInk)
                Text("Import a PDF score to get started.")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
            PPButton("+ Add your first piece", style: .accent, size: .lg) {
                showDocumentPicker = true
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var addPieceCard: some View {
        Button {
            showDocumentPicker = true
        } label: {
            VStack(spacing: 10) {
                Circle()
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .frame(width: 52, height: 52)
                    .foregroundStyle(Color.ppTert.opacity(0.6))
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Color.ppMuted)
                    )
                VStack(spacing: 2) {
                    Text("Add piece")
                        .font(PPFont.bodyStrong)
                        .foregroundStyle(Color.ppInk2)
                    Text("Import a PDF score")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.xl, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .foregroundStyle(Color.ppLineStrong)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Derived data

    private var recentSessions: [Session] {
        state.sessions
            .sorted { $0.startedAt > $1.startedAt }
            .prefix(5)
            .map { $0 }
    }

    private var readinessPieces: [Piece] {
        state.pieces.sorted {
            ($0.lastPracticedAt ?? .distantPast) > ($1.lastPracticedAt ?? .distantPast)
        }
    }

    private var resumePiece: Piece? {
        state.pieces
            .filter { $0.lastPracticedAt != nil }
            .max { ($0.lastPracticedAt ?? .distantPast) < ($1.lastPracticedAt ?? .distantPast) }
    }

    // MARK: - Import plumbing

    private struct ImportURLBox: Identifiable {
        let url: URL
        var id: String { url.absoluteString }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let url = urls.first { importStagedURL = url }
        case .failure:
            break
        }
    }
}

// MARK: - Headline strip

struct WeeklyHeadlineStrip: View {
    let sessions: [Session]

    var body: some View {
        if sessions.isEmpty {
            Text("Start your first session to begin tracking progress.")
                .font(PPFont.body)
                .foregroundStyle(Color.ppMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: PPSpace.m) {
                KPI("This week", value: weekValue, unit: weekUnit)
                KPI("Streak", value: streakValue, unit: streakUnit)
            }
        }
    }

    private var weekMinutes: Int {
        let cal = Calendar.current
        guard let start = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: Date())) else {
            return 0
        }
        let total = sessions
            .filter { $0.startedAt >= start }
            .reduce(0) { $0 + ($1.durationSeconds ?? 0) }
        return total / 60
    }

    private var weekValue: String {
        let m = weekMinutes
        if m < 60 { return "\(m)" }
        let h = m / 60
        let rem = m % 60
        return rem == 0 ? "\(h)" : "\(h):\(String(format: "%02d", rem))"
    }

    private var weekUnit: String {
        weekMinutes < 60 ? "min" : "hr"
    }

    private var streakCount: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days = Set(sessions.map { cal.startOfDay(for: $0.startedAt) })

        var cursor = today
        if !days.contains(cursor) {
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = prev
            if !days.contains(cursor) { return 0 }
        }
        var count = 0
        while days.contains(cursor) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    private var streakValue: String { "\(streakCount)" }
    private var streakUnit: String { streakCount == 1 ? "day" : "days" }
}

// MARK: - Resume row

struct ResumeRow: View {
    let piece: Piece
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PPSpace.m) {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Color.ppAccent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Resume").ppSectionLabel()
                    HStack(spacing: 6) {
                        Text(piece.name)
                            .font(PPFont.bodyStrong)
                            .foregroundStyle(Color.ppInk)
                        if let text = lastPracticedText {
                            Text("·").foregroundStyle(Color.ppTert)
                            Text(text)
                                .font(PPFont.small)
                                .foregroundStyle(Color.ppMuted)
                        }
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.ppTert)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.ppAccentWash)
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous)
                    .strokeBorder(Color.ppAccentLine, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var lastPracticedText: String? {
        guard let d = piece.lastPracticedAt else { return nil }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f.localizedString(for: d, relativeTo: Date())
    }
}
