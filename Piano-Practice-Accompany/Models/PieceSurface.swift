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

}

extension AppState {
    /// Compute the current surface for a piece. Dashboard is the unified
    /// view; drawing is just a transient local mode on the view itself.
    func surface(for pieceId: UUID) -> PieceSurface {
        if let session = currentSession, session.pieceId == pieceId { return .session }
        return .dashboard
    }
}
