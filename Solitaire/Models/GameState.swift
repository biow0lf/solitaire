import SwiftUI

/// Identifies a specific pile on the board. Used as the source/destination of moves
/// and as a drop target coordinate.
enum PileID: Hashable {
    case stock
    case waste
    case foundation(Int)   // 0...3
    case tableau(Int)      // 0...6
}

/// The full Klondike game state and rules engine.
///
/// Layout:
/// - `stock`: face-down draw pile
/// - `waste`: cards flipped from the stock
/// - `foundations`: four piles built up by suit from Ace to King (the goal)
/// - `tableau`: seven columns built down in alternating colors
@MainActor
final class GameState: ObservableObject {
    @Published private(set) var stock: [Card] = []
    @Published private(set) var waste: [Card] = []
    @Published private(set) var foundations: [[Card]] = Array(repeating: [], count: 4)
    @Published private(set) var tableau: [[Card]] = Array(repeating: [], count: 7)
    @Published private(set) var moves: Int = 0
    @Published private(set) var hasWon: Bool = false

    /// A snapshot of the whole board, captured before each move so it can be undone.
    private struct Snapshot {
        var stock: [Card]
        var waste: [Card]
        var foundations: [[Card]]
        var tableau: [[Card]]
        var moves: Int
    }
    private var history: [Snapshot] = []

    var canUndo: Bool { !history.isEmpty }

    init() {
        newGame()
    }

    // MARK: - Setup

    func newGame() {
        history.removeAll()
        moves = 0
        hasWon = false
        foundations = Array(repeating: [], count: 4)
        waste = []

        var deck = Self.freshDeck()
        deck.shuffle()

        // Deal the tableau: column i gets i+1 cards, only the last one face up.
        tableau = Array(repeating: [], count: 7)
        for col in 0..<7 {
            for row in 0...col {
                var card = deck.removeLast()
                card.isFaceUp = (row == col)
                tableau[col].append(card)
            }
        }
        // Remaining cards form the stock, all face down.
        stock = deck.map { var c = $0; c.isFaceUp = false; return c }
    }

    private static func freshDeck() -> [Card] {
        var cards: [Card] = []
        for suit in Suit.allCases {
            for rank in Rank.allCases {
                cards.append(Card(suit: suit, rank: rank))
            }
        }
        return cards
    }

    // MARK: - Stock / Waste

    /// Draw a card from the stock to the waste, or recycle the waste when the stock is empty.
    func drawFromStock() {
        recordSnapshot()
        if stock.isEmpty {
            guard !waste.isEmpty else { history.removeLast(); return }
            stock = waste.reversed().map { var c = $0; c.isFaceUp = false; return c }
            waste.removeAll()
        } else {
            var card = stock.removeLast()
            card.isFaceUp = true
            waste.append(card)
        }
        moves += 1
    }

    // MARK: - Move validation

    /// Cards that can be legally picked up from a pile starting at the given card.
    /// For the tableau this is a run of face-up cards; elsewhere it's the single top card.
    func draggableCards(from pile: PileID, cardID: Card.ID) -> [Card] {
        switch pile {
        case .waste:
            if let last = waste.last, last.id == cardID { return [last] }
            return []
        case .foundation(let i):
            if let last = foundations[i].last, last.id == cardID { return [last] }
            return []
        case .tableau(let i):
            guard let idx = tableau[i].firstIndex(where: { $0.id == cardID }) else { return [] }
            let run = Array(tableau[i][idx...])
            return run.allSatisfy(\.isFaceUp) ? run : []
        case .stock:
            return []
        }
    }

    /// Whether `cards` (a valid run) may be dropped onto `destination`.
    func canMove(_ cards: [Card], to destination: PileID) -> Bool {
        guard let moving = cards.first else { return false }
        switch destination {
        case .foundation(let i):
            guard cards.count == 1 else { return false }
            if let top = foundations[i].last {
                return moving.suit == top.suit && moving.rank.rawValue == top.rank.rawValue + 1
            } else {
                return moving.rank == .ace
            }
        case .tableau(let i):
            if let top = tableau[i].last {
                return top.isFaceUp
                    && moving.suit.isRed != top.suit.isRed
                    && moving.rank.rawValue == top.rank.rawValue - 1
            } else {
                return moving.rank == .king
            }
        case .stock, .waste:
            return false
        }
    }

    // MARK: - Performing moves

    /// Attempt to move the run beginning at `cardID` from `source` to `destination`.
    /// Returns true if the move was legal and applied.
    @discardableResult
    func move(cardID: Card.ID, from source: PileID, to destination: PileID) -> Bool {
        let cards = draggableCards(from: source, cardID: cardID)
        guard !cards.isEmpty, canMove(cards, to: destination) else { return false }
        guard source != destination else { return false }

        recordSnapshot()
        removeCards(count: cards.count, from: source)
        append(cards, to: destination)
        flipExposedCard(in: source)
        moves += 1
        checkWin()
        return true
    }

    /// Double-click / auto-move: send a single top card to its foundation if possible.
    @discardableResult
    func autoMoveToFoundation(cardID: Card.ID, from source: PileID) -> Bool {
        let cards = draggableCards(from: source, cardID: cardID)
        guard cards.count == 1 else { return false }
        for i in 0..<foundations.count where canMove(cards, to: .foundation(i)) {
            return move(cardID: cardID, from: source, to: .foundation(i))
        }
        return false
    }

    private func removeCards(count: Int, from pile: PileID) {
        switch pile {
        case .waste: waste.removeLast(count)
        case .foundation(let i): foundations[i].removeLast(count)
        case .tableau(let i): tableau[i].removeLast(count)
        case .stock: break
        }
    }

    private func append(_ cards: [Card], to pile: PileID) {
        switch pile {
        case .foundation(let i): foundations[i].append(contentsOf: cards)
        case .tableau(let i): tableau[i].append(contentsOf: cards)
        case .waste: waste.append(contentsOf: cards)
        case .stock: break
        }
    }

    /// After removing cards from a tableau column, flip the newly exposed card face up.
    private func flipExposedCard(in pile: PileID) {
        if case .tableau(let i) = pile,
           let last = tableau[i].indices.last,
           !tableau[i][last].isFaceUp {
            tableau[i][last].isFaceUp = true
        }
    }

    private func checkWin() {
        hasWon = foundations.allSatisfy { $0.count == 13 }
    }

    // MARK: - Undo

    private func recordSnapshot() {
        history.append(Snapshot(stock: stock, waste: waste,
                                foundations: foundations, tableau: tableau, moves: moves))
    }

    func undo() {
        guard let snap = history.popLast() else { return }
        stock = snap.stock
        waste = snap.waste
        foundations = snap.foundations
        tableau = snap.tableau
        moves = snap.moves
        hasWon = false
    }
}
