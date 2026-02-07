//
//  ContentView.swift
//  Piano-Practice-Accompany
//
//  Created by Yuefan Shang on 31/1/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var currentSession: PracticeSession = .mock

    var body: some View {
        PracticeLaunchView(
            session: currentSession,
            onStartPractice: {
                print("Starting practice for: \(currentSession.piece.fullTitle)")
                // TODO: Navigate to practice screen
            },
            onChangePiece: {
                print("Change piece requested")
                // TODO: Show piece selection screen
            }
        )
    }
}

#Preview {
    ContentView()
}
