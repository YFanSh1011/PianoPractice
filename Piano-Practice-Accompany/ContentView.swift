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
    case barSelection
    case practice
}

struct ContentView: View {
    @State private var currentScreen: AppScreen = .launch
    @State private var currentSession: PracticeSession = .mock
    @State private var tempBarSelection: BarSelection?

    var body: some View {
        Group {
            switch currentScreen {
            case .launch:
                PracticeLaunchView(
                    session: currentSession,
                    onStartPractice: {
                        // Initialize temp selection with current session's selection
                        tempBarSelection = currentSession.barSelection
                        currentScreen = .barSelection
                    },
                    onChangePiece: {
                        currentScreen = .library
                    }
                )

            case .library:
                LibraryView(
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
                            barSelection: nil
                        )
                        tempBarSelection = nil
                        currentScreen = .barSelection
                    },
                    onSetFocus: { piece in
                        print("Set focus: \(piece.fullTitle)")
                    }
                )

            case .barSelection:
                if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
                    BarSelectionView(
                        pdfURL: pdfURL,
                        pieceTitle: currentSession.piece.fullTitle,
                        selection: $tempBarSelection,
                        onConfirm: {
                            // Save the selection to the session
                            currentSession = PracticeSession(
                                piece: currentSession.piece,
                                barsRange: currentSession.barsRange,
                                tempo: currentSession.tempo,
                                reason: currentSession.reason,
                                estimatedDuration: currentSession.estimatedDuration,
                                segmentCount: currentSession.segmentCount,
                                barSelection: tempBarSelection
                            )
                            currentScreen = .practice
                        },
                        onCancel: {
                            currentScreen = .launch
                        }
                    )
                }

            case .practice:
                if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
                    PracticeView(
                        session: currentSession,
                        pdfURL: pdfURL,
                        onExit: {
                            currentScreen = .launch
                        },
                        onComplete: {
                            currentScreen = .launch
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
            }
        }
    }
}

#Preview {
    ContentView()
}
