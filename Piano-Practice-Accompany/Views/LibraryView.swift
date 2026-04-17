import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var state: AppState
    @State private var showDocumentPicker = false
    @State private var importStagedURL: URL?
    @State private var showProgress = false
    @State private var showSettings = false

    private let columns = [GridItem(.adaptive(minimum: 210, maximum: 260), spacing: 24)]

    var body: some View {
        ScrollView {
            if state.pieces.isEmpty {
                emptyState
                    .frame(maxWidth: .infinity, minHeight: 500)
            } else {
                LazyVGrid(columns: columns, spacing: 24) {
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
                .padding(24)
            }
        }
        .navigationTitle("Piano Practice")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showProgress = true } label: {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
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

    private struct ImportURLBox: Identifiable {
        let url: URL
        var id: String { url.absoluteString }
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            Image(systemName: "music.note.list")
                .font(.system(size: 60, weight: .light))
                .foregroundStyle(.secondary)
            Text("No pieces yet")
                .font(.title2)
                .foregroundStyle(.primary)
            Text("Add your first piece to get started")
                .foregroundStyle(.secondary)
            Button {
                showDocumentPicker = true
            } label: {
                Label("Add piece", systemImage: "plus")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var addPieceCard: some View {
        Button {
            showDocumentPicker = true
        } label: {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "plus")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Add piece")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .frame(height: 260)
            .frame(maxWidth: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(style: StrokeStyle(lineWidth: 2, dash: [8]))
                    .foregroundStyle(.secondary.opacity(0.5))
            )
        }
        .buttonStyle(.plain)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let url = urls.first {
                importStagedURL = url
            }
        case .failure:
            break
        }
    }
}
