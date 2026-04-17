import SwiftUI

struct ContentView: View {
    @Bindable var state: AppState

    var body: some View {
        NavigationStack {
            if let selectedId = state.selectedPieceId, state.piece(for: selectedId) != nil {
                PieceDetailView(state: state, pieceId: selectedId)
            } else {
                LibraryView(state: state)
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { state.currentSession != nil && state.currentDrill != nil },
            set: { newValue in
                if !newValue {
                    state.currentSession = nil
                    state.currentDrill = nil
                }
            }
        )) {
            DrillFlowView(state: state)
        }
    }
}
