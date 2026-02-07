import SwiftUI

/// Recommended practice section with tag and tempo
struct RecommendedSection: Identifiable {
    let id = UUID()
    let barsRange: String
    let tag: String // "Due in X days", "Weak spot", "New material"
    let tagColor: Color
    let tempo: Int
    let barSelection: BarSelection?

    init(barsRange: String, tag: String, tagColor: Color, tempo: Int, barSelection: BarSelection? = nil) {
        self.barsRange = barsRange
        self.tag = tag
        self.tagColor = tagColor
        self.tempo = tempo
        self.barSelection = barSelection
    }
}

/// Screen showing AI-recommended practice sections
struct RecommendationsView: View {
    @ObservedObject var dataManager: DataManager
    let piece: MusicPiece
    let duration: Int

    @State private var recommendations: [RecommendedSection] = []

    var onStartWithRecommendations: ([PracticeSegment]) -> Void
    var onChooseOwn: () -> Void
    var onBack: () -> Void

    var body: some View {
        HStack(spacing: 48) {
            // Left Panel - Recommendations
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(piece.fullTitle)
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 24))
                        .fontWeight(.medium)
                        .kerning(0.5)
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    HStack(spacing: 8) {
                        Image(systemName: "clock")
                            .font(.system(size: 16))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("\(duration) minutes selected")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                }

                // Divider
                Rectangle()
                    .fill(DesignTokens.Colors.borderSubtle)
                    .frame(height: 1)

                // Section title
                Text("Recommended for you")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .kerning(0.2)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                // Recommendations list
                VStack(spacing: 12) {
                    ForEach(recommendations) { recommendation in
                        RecommendationCard(recommendation: recommendation)
                    }
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)

            // Right Panel - Actions
            VStack(spacing: 24) {
                // Start with recommendations button
                Button(action: {
                    let segments = recommendations.map { rec in
                        PracticeSegment(
                            barsRange: rec.barsRange,
                            tempo: rec.tempo,
                            tag: rec.tag,
                            barSelection: rec.barSelection
                        )
                    }
                    onStartWithRecommendations(segments)
                }) {
                    Text("Start Practice")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .fontWeight(.medium)
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(width: 200, height: 56)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

                // Choose your own button
                Button(action: onChooseOwn) {
                    Text("Choose Your Own")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .frame(width: 200, height: 44)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Spacer()

                // Back button
                Button(action: onBack) {
                    Text("Back")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .frame(width: 200, height: 40)
                }
                .buttonStyle(.plain)
            }
            .frame(maxHeight: .infinity)
            .frame(width: 280)
        }
        .padding(DesignTokens.Spacing.xxxl)
        .background(DesignTokens.Colors.bgPrimary)
        .onAppear {
            generateRecommendations()
        }
    }

    private func generateRecommendations() {
        let barProgress = dataManager.getBarProgress(for: piece.id)
        let logs = dataManager.getLogsForPiece(piece.id)

        var recommended: [RecommendedSection] = []

        // 1. Find "Due" sections (spaced repetition - practiced 2+ days ago)
        let dueBars = barProgress.values.filter { bar in
            guard let lastPracticed = bar.lastPracticed else { return false }
            let daysSince = Calendar.current.dateComponents([.day], from: lastPracticed, to: Date()).day ?? 0
            return daysSince >= 2 && bar.state == .learning
        }.sorted { ($0.lastPracticed ?? Date.distantPast) < ($1.lastPracticed ?? Date.distantPast) }

        if let firstDue = dueBars.first {
            let daysSince = Calendar.current.dateComponents([.day], from: firstDue.lastPracticed ?? Date(), to: Date()).day ?? 0
            recommended.append(RecommendedSection(
                barsRange: "Bars \(firstDue.barNumber)–\(min(firstDue.barNumber + 2, piece.totalBars ?? 100))",
                tag: "Due in \(daysSince) days",
                tagColor: Color(hex: "#DC2626"),
                tempo: max(40, (piece.targetBPM ?? 60) - 20)
            ))
        }

        // 2. Find "Weak spots" (low success rate)
        let weakBars = barProgress.values.filter { bar in
            bar.totalReps > 0 && Double(bar.successfulReps) / Double(bar.totalReps) < 0.6
        }.sorted { $0.successfulReps < $1.successfulReps }

        if let firstWeak = weakBars.first {
            recommended.append(RecommendedSection(
                barsRange: "Bars \(firstWeak.barNumber)–\(min(firstWeak.barNumber + 4, piece.totalBars ?? 100))",
                tag: "Weak spot",
                tagColor: Color(hex: "#F59E0B"),
                tempo: max(40, (piece.targetBPM ?? 60) - 30)
            ))
        }

        // 3. Find "New material" (never practiced)
        let practicedBars = Set(barProgress.keys)
        let totalBars = piece.totalBars ?? 64
        let newBarNumber = (1...totalBars).first { !practicedBars.contains($0) }

        if let firstNew = newBarNumber {
            recommended.append(RecommendedSection(
                barsRange: "Bars \(firstNew)–\(min(firstNew + 3, totalBars))",
                tag: "New material",
                tagColor: Color(hex: "#3B82F6"),
                tempo: max(40, (piece.targetBPM ?? 60) - 40)
            ))
        }

        // If we don't have 3 recommendations, add some defaults
        if recommended.isEmpty {
            recommended = [
                RecommendedSection(
                    barsRange: "Bars 1–4",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: max(40, (piece.targetBPM ?? 60) - 40)
                ),
                RecommendedSection(
                    barsRange: "Bars 5–8",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: max(40, (piece.targetBPM ?? 60) - 40)
                ),
                RecommendedSection(
                    barsRange: "Bars 9–12",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: max(40, (piece.targetBPM ?? 60) - 40)
                )
            ]
        }

        self.recommendations = Array(recommended.prefix(3))
    }
}

/// Individual recommendation card
struct RecommendationCard: View {
    let recommendation: RecommendedSection

    var body: some View {
        HStack(spacing: 16) {
            // Left side - bars and tag
            VStack(alignment: .leading, spacing: 4) {
                Text(recommendation.barsRange)
                    .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                Text(recommendation.tag)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    .foregroundColor(recommendation.tagColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right side - tempo
            Text("\(recommendation.tempo) BPM")
                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                .foregroundColor(DesignTokens.Colors.textMuted)
        }
        .padding(20)
        .frame(height: 80)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.Colors.bgElevated)
        .cornerRadius(DesignTokens.Radius.sm)
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                .strokeBorder(DesignTokens.Colors.borderSubtle, lineWidth: 1)
        )
    }
}

#Preview {
    RecommendationsView(
        dataManager: DataManager.shared,
        piece: .chopinNocturne,
        duration: 30,
        onStartWithRecommendations: { segments in
            print("Start with: \(segments.count) segments")
        },
        onChooseOwn: {
            print("Choose own")
        },
        onBack: {
            print("Back")
        }
    )
    .frame(width: 1024, height: 768)
}
