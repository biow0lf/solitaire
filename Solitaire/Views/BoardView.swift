import SwiftUI

/// The main playing surface: stock, waste, foundations and the seven tableau columns.
struct BoardView: View {
    @EnvironmentObject private var game: GameState
    @StateObject private var pileFrames = PileFrames()
    @State private var drag: DragPayload?

    private let columnSpacing: CGFloat = 16

    var body: some View {
        ZStack {
            Color(red: 0.11, green: 0.42, blue: 0.24).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 28) {
                topRow
                tableauRow
                Spacer(minLength: 0)
            }
            .padding(24)

            // The dragged cards float above everything else.
            if let drag {
                draggedStack(drag)
                    .allowsHitTesting(false)
            }
        }
        .coordinateSpace(name: "board")
        .onPreferenceChange(PileFramePreference.self) { frames in
            for (id, rect) in frames { pileFrames.update(id, rect) }
        }
        .overlay { if game.hasWon { WinOverlay() } }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    withAnimation { game.newGame() }
                } label: {
                    Label("New Game", systemImage: "plus.rectangle.on.rectangle")
                }
                Button {
                    withAnimation { game.undo() }
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!game.canUndo)
                Text("Moves: \(game.moves)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Top row

    private var topRow: some View {
        HStack(spacing: columnSpacing) {
            stockView
            wasteView
            Spacer(minLength: columnSpacing)
            ForEach(0..<4, id: \.self) { i in
                foundationView(i)
            }
        }
    }

    private var stockView: some View {
        ZStack {
            PilePlaceholder(systemImage: "arrow.clockwise")
            ForEach(game.stock.suffix(3)) { card in
                CardView(card: card)
            }
        }
        .trackPileFrame(.stock)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { game.drawFromStock() } }
    }

    private var wasteView: some View {
        ZStack {
            PilePlaceholder()
            ForEach(game.waste.suffix(1)) { card in
                cardStackItem(card, in: .waste, index: 0)
            }
        }
        .trackPileFrame(.waste)
    }

    private func foundationView(_ i: Int) -> some View {
        ZStack {
            PilePlaceholder(systemImage: "suit.spade")
            if let top = game.foundations[i].last {
                cardStackItem(top, in: .foundation(i), index: 0)
            }
        }
        .trackPileFrame(.foundation(i))
    }

    // MARK: - Tableau

    private var tableauRow: some View {
        HStack(alignment: .top, spacing: columnSpacing) {
            ForEach(0..<7, id: \.self) { col in
                tableauColumn(col)
            }
        }
    }

    private func tableauColumn(_ col: Int) -> some View {
        let cards = game.tableau[col]
        return ZStack(alignment: .top) {
            PilePlaceholder()
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                cardStackItem(card, in: .tableau(col), index: index)
                    .offset(y: yOffset(for: cards, upTo: index))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .trackPileFrame(.tableau(col))
    }

    /// Cumulative vertical offset for the card at `index`, fanning face-down and
    /// face-up cards by different amounts.
    private func yOffset(for cards: [Card], upTo index: Int) -> CGFloat {
        var y: CGFloat = 0
        for i in 0..<index {
            y += cards[i].isFaceUp ? CardMetrics.faceUpFan : CardMetrics.faceDownFan
        }
        return y
    }

    // MARK: - Interactive card

    /// A card that participates in dragging. Cards below a dragged card are hidden
    /// (they're rendered in the floating stack instead).
    @ViewBuilder
    private func cardStackItem(_ card: Card, in pile: PileID, index: Int) -> some View {
        let isBeingDragged = drag?.cards.contains(where: { $0.id == card.id }) ?? false
        CardView(card: card)
            .opacity(isBeingDragged ? 0 : 1)
            .gesture(dragGesture(for: card, in: pile))
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    _ = game.autoMoveToFoundation(cardID: card.id, from: pile)
                }
            }
    }

    private func dragGesture(for card: Card, in pile: PileID) -> some Gesture {
        DragGesture(coordinateSpace: .named("board"))
            .onChanged { value in
                if drag == nil {
                    let cards = game.draggableCards(from: pile, cardID: card.id)
                    guard !cards.isEmpty else { return }
                    drag = DragPayload(cards: cards, source: pile,
                                       startOrigin: originForDrag(value: value))
                }
                drag?.translation = value.translation
            }
            .onEnded { value in
                guard let current = drag else { return }
                let dropPoint = value.location
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    if let target = pileFrames.pile(at: dropPoint, excluding: current.source),
                       let first = current.cards.first {
                        _ = game.move(cardID: first.id, from: current.source, to: target)
                    }
                }
                drag = nil
            }
    }

    /// The global origin of the top-left of the first dragged card, derived from the
    /// gesture start location so the floating stack tracks the cursor precisely.
    private func originForDrag(value: DragGesture.Value) -> CGPoint {
        CGPoint(x: value.startLocation.x - CardMetrics.width / 2,
                y: value.startLocation.y - CardMetrics.height / 2)
    }

    private func draggedStack(_ drag: DragPayload) -> some View {
        VStack(spacing: -CardMetrics.height + CardMetrics.faceUpFan) {
            ForEach(drag.cards) { card in
                CardView(card: card)
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
            }
        }
        .position(x: drag.startOrigin.x + CardMetrics.width / 2 + drag.translation.width,
                  y: drag.startOrigin.y + CardMetrics.height / 2 + drag.translation.height)
    }
}

/// Shown when all four foundations are complete.
private struct WinOverlay: View {
    @EnvironmentObject private var game: GameState

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 20) {
                Text("🎉")
                    .font(.system(size: 72))
                Text("You Win!")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                Text("Completed in \(game.moves) moves")
                    .foregroundStyle(.white.opacity(0.8))
                Button("New Game") { game.newGame() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            .padding(40)
        }
        .transition(.opacity)
    }
}
