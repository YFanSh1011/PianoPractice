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
        .fullScreenCover(item: $state.activeCover) { cover in
            switch cover {
            case .drill:
                DrillFlowView(state: state)
            case .runThrough:
                RunThroughView(state: state)
            case .summary(let sessionId):
                SessionSummaryView(state: state, sessionId: sessionId)
            }
        }
    }
}
