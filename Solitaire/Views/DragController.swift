import SwiftUI

/// Describes an in-progress drag of one or more cards.
struct DragPayload {
    let cards: [Card]
    let source: PileID
    var translation: CGSize = .zero
    /// The card's top-left origin in global coordinates when the drag began.
    var startOrigin: CGPoint = .zero
}

/// Tracks the on-screen frame of every pile so we can hit-test drops in global space.
final class PileFrames: ObservableObject {
    private var frames: [PileID: CGRect] = [:]

    func update(_ id: PileID, _ rect: CGRect) {
        frames[id] = rect
    }

    /// The pile whose frame contains `point`, if any. Prefers the pile whose center
    /// is closest so overlapping tableau columns resolve sensibly.
    func pile(at point: CGPoint, excluding: PileID) -> PileID? {
        frames
            .filter { $0.key != excluding && $0.value.contains(point) }
            .min { a, b in
                distance(point, a.value.center) < distance(point, b.value.center)
            }?.key
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

/// A preference key that reports each pile's global frame up to the board.
struct PileFramePreference: PreferenceKey {
    static var defaultValue: [PileID: CGRect] = [:]
    static func reduce(value: inout [PileID: CGRect], nextValue: () -> [PileID: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Publishes this view's frame in the named global coordinate space under `id`.
    func trackPileFrame(_ id: PileID) -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: PileFramePreference.self,
                    value: [id: geo.frame(in: .named("board"))]
                )
            }
        )
    }
}
