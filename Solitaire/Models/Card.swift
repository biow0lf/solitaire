import SwiftUI

/// The four card suits, each with an associated display symbol and color.
enum Suit: String, CaseIterable, Codable {
    case spades, hearts, diamonds, clubs

    var symbol: String {
        switch self {
        case .spades: return "♠"
        case .hearts: return "♥"
        case .diamonds: return "♦"
        case .clubs: return "♣"
        }
    }

    /// Red for hearts/diamonds, black for spades/clubs — used for alternating-color rules.
    var isRed: Bool {
        self == .hearts || self == .diamonds
    }

    var color: Color {
        isRed ? .red : .black
    }
}

/// Card ranks from Ace (1) to King (13).
enum Rank: Int, CaseIterable, Codable, Comparable {
    case ace = 1, two, three, four, five, six, seven, eight, nine, ten, jack, queen, king

    var label: String {
        switch self {
        case .ace: return "A"
        case .jack: return "J"
        case .queen: return "Q"
        case .king: return "K"
        default: return String(rawValue)
        }
    }

    static func < (lhs: Rank, rhs: Rank) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A single playing card. `id` is stable across shuffles so SwiftUI can animate moves.
struct Card: Identifiable, Equatable, Codable {
    let id: UUID
    let suit: Suit
    let rank: Rank
    var isFaceUp: Bool

    init(suit: Suit, rank: Rank, isFaceUp: Bool = false) {
        self.id = UUID()
        self.suit = suit
        self.rank = rank
        self.isFaceUp = isFaceUp
    }
}
