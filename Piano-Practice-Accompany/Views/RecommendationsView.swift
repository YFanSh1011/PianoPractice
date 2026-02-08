import SwiftUI

/// Recommended practice section with tag and tempo
struct RecommendedSection: Identifiable {
    let id = UUID()
    let barsRange: String
    let tag: String // "Due", "Overdue", "Weak spot", "New material", "Review"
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
        let totalBars = piece.totalBars ?? 64
        let targetBPM = piece.targetBPM ?? 60

        var dueSections: [RecommendedSection] = []
        var weakSections: [RecommendedSection] = []
        var newSections: [RecommendedSection] = []
        var reviewSections: [RecommendedSection] = []

        // 1. Find bars due for review using spaced repetition (nextReviewDate <= today)
        let overdueBars = barProgress.values
            .filter { $0.isDueForReview }
            .sorted { $0.daysOverdue > $1.daysOverdue } // Most overdue first

        if let mostOverdue = overdueBars.first {
            let daysOver = mostOverdue.daysOverdue
            let tagText = daysOver > 0 ? "Overdue by \(daysOver)d" : "Due today"
            dueSections.append(RecommendedSection(
                barsRange: "Bars \(mostOverdue.barNumber)–\(min(mostOverdue.barNumber + 2, totalBars))",
                tag: tagText,
                tagColor: Color(hex: "#DC2626"),
                tempo: ProgressTracker.suggestedTempo(for: mostOverdue, targetBPM: targetBPM)
            ))
        }

        // Fallback: if no bars have nextReviewDate set yet, use legacy 2-day check
        // for bars that were tracked before the spaced repetition update
        if dueSections.isEmpty {
            let legacyDueBars = barProgress.values.filter { bar in
                guard let lastPracticed = bar.lastPracticed else { return false }
                let daysSince = Calendar.current.dateComponents([.day], from: lastPracticed, to: Date()).day ?? 0
                return daysSince >= 2 && (bar.state == .learning || bar.state == .stable)
            }.sorted { ($0.lastPracticed ?? Date.distantPast) < ($1.lastPracticed ?? Date.distantPast) }

            if let firstDue = legacyDueBars.first {
                let daysSince = Calendar.current.dateComponents([.day], from: firstDue.lastPracticed ?? Date(), to: Date()).day ?? 0
                dueSections.append(RecommendedSection(
                    barsRange: "Bars \(firstDue.barNumber)–\(min(firstDue.barNumber + 2, totalBars))",
                    tag: "Due (\(daysSince)d ago)",
                    tagColor: Color(hex: "#DC2626"),
                    tempo: ProgressTracker.suggestedTempo(for: firstDue, targetBPM: targetBPM)
                ))
            }
        }

        // 2. Find stable/mastered bars due for maintenance review
        let maintenanceBars = barProgress.values.filter { bar in
            guard bar.state == .stable || bar.state == .mastered else { return false }
            guard let lastPracticed = bar.lastPracticed else { return false }
            let daysSince = Calendar.current.dateComponents([.day], from: lastPracticed, to: Date()).day ?? 0
            // Stable: review after 7+ days, Mastered: after 21+ days
            let threshold = bar.state == .stable ? 7 : 21
            return daysSince >= threshold
        }.sorted { ($0.lastPracticed ?? Date.distantPast) < ($1.lastPracticed ?? Date.distantPast) }

        if let firstReview = maintenanceBars.first {
            reviewSections.append(RecommendedSection(
                barsRange: "Bars \(firstReview.barNumber)–\(min(firstReview.barNumber + 3, totalBars))",
                tag: "Review (\(firstReview.state.rawValue))",
                tagColor: Color(hex: "#8B5CF6"),
                tempo: ProgressTracker.suggestedTempo(for: firstReview, targetBPM: targetBPM)
            ))
        }

        // 3. Find weak spots (low success rate)
        let weakBars = barProgress.values.filter { bar in
            bar.totalReps > 0 && bar.successRate < 0.6
        }.sorted { $0.successRate < $1.successRate }

        if let firstWeak = weakBars.first {
            weakSections.append(RecommendedSection(
                barsRange: "Bars \(firstWeak.barNumber)–\(min(firstWeak.barNumber + 4, totalBars))",
                tag: "Weak spot (\(Int(firstWeak.successRate * 100))%)",
                tagColor: Color(hex: "#F59E0B"),
                tempo: ProgressTracker.suggestedTempo(for: firstWeak, targetBPM: targetBPM)
            ))
        }

        // 4. Find new material (never practiced)
        let practicedBars = Set(barProgress.keys)
        let newBarNumber = (1...totalBars).first { !practicedBars.contains($0) || barProgress[$0]?.state == .new }

        if let firstNew = newBarNumber {
            // New material: start at 50% of target (same as suggestedTempo for nil maxCleanTempo)
            newSections.append(RecommendedSection(
                barsRange: "Bars \(firstNew)–\(min(firstNew + 3, totalBars))",
                tag: "New material",
                tagColor: Color(hex: "#3B82F6"),
                tempo: max(40, targetBPM / 2)
            ))
        }

        // 5. Interleaved ordering: Due → New → Weak → Review
        // This follows the research principle of alternating material types
        var interleaved: [RecommendedSection] = []
        if let due = dueSections.first { interleaved.append(due) }
        if let new = newSections.first { interleaved.append(new) }
        if let weak = weakSections.first { interleaved.append(weak) }
        if let review = reviewSections.first, interleaved.count < 3 {
            interleaved.append(review)
        }

        // If we still don't have 3 recommendations, fill with defaults
        if interleaved.isEmpty {
            let startTempo = max(40, targetBPM / 2)
            interleaved = [
                RecommendedSection(
                    barsRange: "Bars 1–4",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: startTempo
                ),
                RecommendedSection(
                    barsRange: "Bars 5–8",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: startTempo
                ),
                RecommendedSection(
                    barsRange: "Bars 9–12",
                    tag: "New material",
                    tagColor: Color(hex: "#3B82F6"),
                    tempo: startTempo
                )
            ]
        }

        self.recommendations = Array(interleaved.prefix(3))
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
