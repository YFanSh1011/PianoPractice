//
//  ContentView.swift
//  Piano-Practice-Accompany
//
//  Created by Yuefan Shang on 31/1/2026.
//

import SwiftUI

enum AppScreen {
    case launch
    case library
    case pieceSetup
    case pieceProgress
    case planner
    case recommendations
    case savedSelections
    case manageSelections
    case barSelection
    case practice
    case multiSegmentPractice
    case practiceSummary
    case pdfAssignment
}

struct ContentView: View {
    @StateObject private var dataManager = DataManager.shared
    @State private var currentScreen: AppScreen = .launch
    @State private var currentSession: PracticeSession = .mock
    @State private var tempBarSelection: BarSelection?
    @State private var selectedDuration: Int = 30
    @State private var practiceOutcome: String = "Clean"
    @State private var repetitionsCompleted: Int = 6
    @State private var finalTempo: Int = 72

    var body: some View {
        Group {
            switch currentScreen {
            case .launch:
                PracticeLaunchView(
                    session: currentSession,
                    onStartPractice: {
                        currentScreen = .planner
                    },
                    onChangePiece: {
                        currentScreen = .library
                    }
                )

            case .library:
                LibraryView(
                    dataManager: dataManager,
                    onClose: {
                        currentScreen = .launch
                    },
                    onImport: {
                        print("Import piece")
                    },
                    onOpen: { piece in
                        // Create a practice session for the selected piece
                        currentSession = PracticeSession(
                            piece: piece,
                            barsRange: "Bars 1–8",
                            tempo: 72,
                            reason: "Practice session",
                            estimatedDuration: "~20 minutes",
                            segmentCount: 3,
                            barSelection: nil,
                            segments: []
                        )
                        tempBarSelection = nil
                        currentScreen = .planner
                    },
                    onSetFocus: { piece in
                        dataManager.setFocusPiece(piece)
                    },
                    onViewProgress: { piece in
                        currentSession = PracticeSession(
                            piece: piece,
                            barsRange: "",
                            tempo: 0,
                            reason: "",
                            estimatedDuration: "",
                            segmentCount: 0,
                            segments: []
                        )
                        currentScreen = .pieceProgress
                    },
                    onEditSetup: { piece in
                        currentSession = PracticeSession(
                            piece: piece,
                            barsRange: "",
                            tempo: 0,
                            reason: "",
                            estimatedDuration: "",
                            segmentCount: 0,
                            segments: []
                        )
                        currentScreen = .pdfAssignment
                    }
                )

            case .pieceSetup:
                PieceSetupView(
                    piece: currentSession.piece,
                    onSave: { totalBars, targetBPM in
                        dataManager.updatePieceSetup(
                            pieceId: currentSession.piece.id,
                            totalBars: totalBars,
                            targetBPM: targetBPM
                        )
                        currentScreen = .library
                    },
                    onCancel: {
                        currentScreen = .library
                    }
                )

            case .pieceProgress:
                PieceProgressView(
                    piece: currentSession.piece,
                    progress: dataManager.getProgress(for: currentSession.piece.id) ?? PieceProgress(pieceId: currentSession.piece.id, totalBars: currentSession.piece.totalBars ?? 0),
                    logEntries: dataManager.getLogsForPiece(currentSession.piece.id),
                    onBack: {
                        currentScreen = .library
                    }
                )

            case .planner:
                PlannerView(
                    session: currentSession,
                    onStartSession: { duration in
                        selectedDuration = duration
                        currentScreen = .recommendations
                    },
                    onBack: {
                        currentScreen = .launch
                    }
                )

            case .recommendations:
                RecommendationsView(
                    dataManager: dataManager,
                    piece: currentSession.piece,
                    duration: selectedDuration,
                    onStartWithRecommendations: { segments in
                        // Start multi-segment practice with recommended sections
                        currentSession = PracticeSession(
                            piece: currentSession.piece,
                            barsRange: segments.first?.barsRange ?? "",
                            tempo: segments.first?.tempo ?? 60,
                            reason: "Recommended practice",
                            estimatedDuration: "~\(selectedDuration) minutes",
                            segmentCount: segments.count,
                            barSelection: nil,
                            segments: segments
                        )
                        currentScreen = .multiSegmentPractice
                    },
                    onChooseOwn: {
                        currentScreen = .savedSelections
                    },
                    onBack: {
                        currentScreen = .planner
                    }
                )

            case .savedSelections:
                SavedSelectionsView(
                    dataManager: dataManager,
                    piece: currentSession.piece,
                    onLoad: { selection in
                        // Load the saved selection and go directly to practice
                        tempBarSelection = selection.barSelection
                        currentSession = PracticeSession(
                            piece: currentSession.piece,
                            barsRange: selection.barsRangeText,
                            tempo: currentSession.tempo,
                            reason: currentSession.reason,
                            estimatedDuration: "~\(selectedDuration) minutes",
                            segmentCount: currentSession.segmentCount,
                            barSelection: selection.barSelection,
                            segments: currentSession.segments
                        )
                        currentScreen = .practice
                    },
                    onNewSelection: {
                        // Go to bar selection screen to create new selection
                        tempBarSelection = nil
                        currentScreen = .barSelection
                    },
                    onManage: {
                        currentScreen = .manageSelections
                    },
                    onBack: {
                        currentScreen = .planner
                    }
                )

            case .barSelection:
                if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
                    BarSelectionView(
                        pdfURL: pdfURL,
                        pieceTitle: currentSession.piece.fullTitle,
                        selection: $tempBarSelection,
                        onConfirm: { shouldSave, name in
                            // Save the new selection if user chose to
                            if shouldSave, let barSelection = tempBarSelection {
                                let defaultName = "Selection \(dataManager.getSavedSelections(for: currentSession.piece.id).count + 1)"
                                let selectionName = name ?? defaultName
                                let newSelection = SavedSelection(
                                    pieceId: currentSession.piece.id,
                                    name: selectionName,
                                    barSelection: barSelection
                                )
                                dataManager.addSavedSelection(newSelection)
                            }

                            // Update session and go to practice
                            if let barSelection = tempBarSelection {
                                currentSession = PracticeSession(
                                    piece: currentSession.piece,
                                    barsRange: currentSession.barsRange,
                                    tempo: currentSession.tempo,
                                    reason: currentSession.reason,
                                    estimatedDuration: "~\(selectedDuration) minutes",
                                    segmentCount: currentSession.segmentCount,
                                    barSelection: barSelection,
                                    segments: currentSession.segments
                                )
                            }
                            currentScreen = .practice
                        },
                        onCancel: {
                            currentScreen = .savedSelections
                        }
                    )
                }

            case .practice:
                if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
                    PracticeView(
                        dataManager: dataManager,
                        session: currentSession,
                        pdfURL: pdfURL,
                        onExit: {
                            currentScreen = .launch
                        },
                        onComplete: {
                            currentScreen = .practiceSummary
                        }
                    )
                } else {
                    VStack {
                        Text("PDF not found")
                            .foregroundColor(.red)
                        Text("Expected: To Where She Flies - Columbina Trailer - HoyoMix.pdf")
                            .font(.caption)
                        Button("Back") {
                            currentScreen = .launch
                        }
                    }
                }

            case .manageSelections:
                ManageSelectionsView(
                    dataManager: dataManager,
                    piece: currentSession.piece,
                    onDone: {
                        currentScreen = .savedSelections
                    },
                    onBack: {
                        currentScreen = .savedSelections
                    }
                )

            case .practiceSummary:
                PracticeSummaryView(
                    session: currentSession,
                    outcome: practiceOutcome,
                    repetitionsCompleted: repetitionsCompleted,
                    tempo: finalTempo,
                    onViewProgress: {
                        currentScreen = .pieceProgress
                    },
                    onDone: {
                        currentScreen = .launch
                    }
                )

            case .multiSegmentPractice:
                if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
                    MultiSegmentPracticeView(
                        dataManager: dataManager,
                        session: currentSession,
                        pdfURL: pdfURL,
                        onExit: {
                            currentScreen = .launch
                        },
                        onComplete: {
                            currentScreen = .practiceSummary
                        }
                    )
                }

            case .pdfAssignment:
                PDFAssignmentView(
                    dataManager: dataManager,
                    piece: currentSession.piece,
                    onSave: { fileName in
                        // Update piece with new PDF
                        var updatedPiece = currentSession.piece
                        updatedPiece.pdfFileName = fileName
                        dataManager.updatePiece(updatedPiece)
                        currentScreen = .library
                    },
                    onCancel: {
                        currentScreen = .library
                    }
                )
            }
        }
    }
}

#Preview {
    ContentView()
}
