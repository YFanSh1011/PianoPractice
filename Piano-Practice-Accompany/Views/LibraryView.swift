import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var state: AppState
    @State private var showDocumentPicker = false
    @State private var importStagedURL: URL?
    @State private var showProgress = false
    @State private var showSettings = false

    private let columns = [GridItem(.adaptive(minimum: 210, maximum: 260), spacing: PPSpace.xl)]

    var body: some View {
        ZStack {
            Color.ppBg.ignoresSafeArea()
            VStack(spacing: 0) {
                libraryNavBar
                content
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showProgress) {
            NavigationStack {
                GlobalProgressView(state: state)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Done") { showProgress = false }
                        }
                    }
            }
        }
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

    private var libraryNavBar: some View {
        HStack(spacing: 14) {
            Text("Piano Practice")
                .font(PPFont.display(20, weight: .medium))
                .foregroundStyle(Color.ppInk)
            Spacer()
            PPButton(.default, size: .md) {
                showProgress = true
            } label: {
                Label {
                    Text("Progress")
                } icon: {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                }
            }
            PPButton(.default, size: .md) {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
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

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if state.pieces.isEmpty {
            emptyState
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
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
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 40)
            }
        }
    }

    private var emptyState: some View {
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
