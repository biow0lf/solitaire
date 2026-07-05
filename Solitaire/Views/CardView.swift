import SwiftUI

/// Shared card geometry so piles, offsets and drop targets stay in sync.
enum CardMetrics {
    static let width: CGFloat = 90
    static let height: CGFloat = 126
    static let cornerRadius: CGFloat = 8
    /// Vertical offset between stacked face-up cards in a tableau column.
    static let faceUpFan: CGFloat = 30
    /// Vertical offset between stacked face-down cards.
    static let faceDownFan: CGFloat = 12
}

/// Renders a single card, either face up (rank + suit) or face down (patterned back).
struct CardView: View {
    let card: Card

    var body: some View {
        ZStack {
            if card.isFaceUp {
                face
            } else {
                back
            }
        }
        .frame(width: CardMetrics.width, height: CardMetrics.height)
    }

    private var face: some View {
        RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
            .fill(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
                    .stroke(Color.black.opacity(0.15), lineWidth: 1)
            )
            .overlay(alignment: .topLeading) { corner }
            .overlay(alignment: .bottomTrailing) { corner.rotationEffect(.degrees(180)) }
            .overlay {
                Text(card.suit.symbol)
                    .font(.system(size: 44))
                    .foregroundStyle(card.suit.color)
            }
            .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
    }

    private var corner: some View {
        VStack(spacing: 0) {
            Text(card.rank.label)
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Text(card.suit.symbol)
                .font(.system(size: 16))
        }
        .foregroundStyle(card.suit.color)
        .padding(6)
    }

    private var back: some View {
        RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
            .fill(
                LinearGradient(colors: [Color(red: 0.15, green: 0.3, blue: 0.6),
                                        Color(red: 0.1, green: 0.2, blue: 0.45)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CardMetrics.cornerRadius - 3)
                    .strokeBorder(Color.white.opacity(0.5), lineWidth: 2)
                    .padding(5)
            )
            .overlay(
                Image(systemName: "suit.spade.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.25))
            )
            .overlay(
                RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
                    .stroke(Color.black.opacity(0.2), lineWidth: 1)
            )
    }
}

/// The empty-pile placeholder shown beneath every pile.
struct PilePlaceholder: View {
    var systemImage: String? = nil

    var body: some View {
        RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
            .fill(Color.white.opacity(0.08))
            .overlay(
                RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)
            )
            .overlay {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .frame(width: CardMetrics.width, height: CardMetrics.height)
    }
}
