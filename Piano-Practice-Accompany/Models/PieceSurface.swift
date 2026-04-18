import Foundation

/// Three mutually exclusive surfaces on a piece's detail view. Derived from
/// AppState — never stored directly. See §2 of the piece-default-view
/// revision addendum.
enum PieceSurface: Equatable {
    /// Default landing surface. Read-only browsing of segments with inline
    /// stats; PDF drawing disabled.
    case dashboard

    /// A session is active on this piece. Behaves like dashboard visually
    /// but with a session indicator and ad-hoc drill affordance. The
    /// full-screen drill / run-through covers live above this.
    case session

    /// Explicit piece-browsing surface — swipeable gallery of segments
    /// with full editable config, and a sub-mode for drawing new segments.
    case piece
}

extension AppState {
    /// Compute the current surface for a piece. Piece takes precedence over
    /// session (if the user is somehow in both, which shouldn't happen).
    func surface(for pieceId: UUID) -> PieceSurface {
        if browsingPieceId == pieceId { return .piece }
        if let session = currentSession, session.pieceId == pieceId { return .session }
        return .dashboard
    }
}
