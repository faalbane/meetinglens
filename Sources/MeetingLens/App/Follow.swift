import Observation

/// Does something now, and again after every change of what it has read from a model, for as long as
/// `owner` is there. For the parts of the app that SwiftUI does not draw.
@MainActor
func follow<Owner: AnyObject & Sendable>(_ owner: Owner, _ action: @escaping @MainActor (Owner) -> Void) {
    withObservationTracking { action(owner) } onChange: { [weak owner] in
        Task { @MainActor in
            if let owner { follow(owner, action) }
        }
    }
}
