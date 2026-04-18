import SwiftUI

/// Hi-fi piece card (§2.19). 4:5 thumbnail with due-dot, name + composer
/// + meta row below.
struct PieceCardView: View {
    let piece: Piece
    let state: AppState
    @State private var thumbnail: UIImage?

    private var segments: [Segment] { state.segments(for: piece.id) }
    private var segmentCount: Int {
        let children = Set(segments.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        return segments.filter { !children.contains($0.id) }.count
    }

    private var lastPracticedString: String? {
        guard let last = piece.lastPracticedAt else { return nil }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: last, relativeTo: Date())
    }

    private var hasDueSegment: Bool {
        segments.contains { $0.status == .active && $0.lastPracticedAt == nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            thumbnailArea
            VStack(alignment: .leading, spacing: 2) {
                Text(piece.name)
                    .font(PPFont.ui(15, weight: .semibold))
                    .kerning(-0.07)
                    .foregroundStyle(Color.ppInk)
                    .lineLimit(1)
                if let composer = piece.composer, !composer.isEmpty {
                    Text(composer)
                        .font(PPFont.ui(12.5))
                        .foregroundStyle(Color.ppMuted)
                        .lineLimit(1)
                } else {
                    Text(" ")
                        .font(PPFont.ui(12.5))
                }
                metaRow
                    .padding(.top, 4)
            }
            .padding(.horizontal, 4)
            .padding(.top, 12)
        }
        .padding(10)
        .background(Color.ppPaper)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.xl, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.xl, style: .continuous))
        .ppShadowSm()
        .task(id: piece.pdfFilename) {
            let fname = piece.pdfFilename
            let img = await Task.detached(priority: .userInitiated) {
                PDFFileManager.shared.thumbnail(for: fname, size: CGSize(width: 220, height: 285))
            }.value
            await MainActor.run {
                self.thumbnail = img
            }
        }
    }

    private var thumbnailArea: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.ppPaper2
                }
            }
            .aspectRatio(4.0/5.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                    .strokeBorder(Color.ppLine, lineWidth: 1)
            )

            if hasDueSegment {
                Circle()
                    .fill(Color.ppAccent)
                    .frame(width: 8, height: 8)
                    .padding(10)
            }
        }
    }

    private var metaRow: some View {
        HStack(spacing: 6) {
            if segmentCount > 0 {
                Text("\(segmentCount) sections")
            } else {
                Text("New")
            }
            Text("·").foregroundStyle(Color.ppLineStrong)
            if let last = lastPracticedString {
                Text(last)
            } else {
                Text("not yet practiced")
            }
        }
        .font(PPFont.ui(11.5))
        .foregroundStyle(Color.ppTert)
        .lineLimit(1)
    }
}
