import SwiftUI

struct PieceCardView: View {
    let piece: Piece
    let state: AppState
    @State private var thumbnail: UIImage?

    private var segments: [Segment] { state.segments(for: piece.id) }
    private var segmentCount: Int {
        let children = Set(segments.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        return segments.filter { !children.contains($0.id) }.count
    }

    private var statusText: String {
        if segments.isEmpty {
            return "New — not yet practiced"
        }
        if let last = piece.lastPracticedAt {
            let fmt = RelativeDateTimeFormatter()
            fmt.unitsStyle = .full
            return "\(segmentCount) segments · \(fmt.localizedString(for: last, relativeTo: Date()))"
        }
        return "\(segmentCount) segments · not yet practiced"
    }

    private var hasDueSegment: Bool {
        !segments.contains { $0.status == .active && $0.lastPracticedAt == nil } == false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFit()
                    } else {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(.secondarySystemBackground))
                            .overlay(
                                Image(systemName: "doc.fill")
                                    .foregroundStyle(.tertiary)
                                    .font(.system(size: 30))
                            )
                    }
                }
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(.separator), lineWidth: 0.5)
                )

                if hasDueSegment {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 10, height: 10)
                        .padding(8)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(piece.name)
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                if let composer = piece.composer, !composer.isEmpty {
                    Text(composer)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(.separator), lineWidth: 0.5)
        )
        .task(id: piece.pdfFilename) {
            let fname = piece.pdfFilename
            let img = await Task.detached(priority: .userInitiated) {
                PDFFileManager.shared.thumbnail(for: fname, size: CGSize(width: 400, height: 520))
            }.value
            await MainActor.run {
                self.thumbnail = img
            }
        }
    }
}
