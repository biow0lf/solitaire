import SwiftUI

@main
struct SolitaireApp: App {
    @StateObject private var game = GameState()

    var body: some Scene {
        WindowGroup {
            BoardView()
                .environmentObject(game)
                .frame(minWidth: 820, minHeight: 620)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Game") { game.newGame() }
                    .keyboardShortcut("n", modifiers: .command)
            }
            CommandGroup(after: .undoRedo) {
                Button("Undo") { game.undo() }
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(!game.canUndo)
            }
            CommandGroup(after: .toolbar) {
                Button("Draw From Stock") { game.drawFromStock() }
                    .keyboardShortcut("d", modifiers: .command)
            }
        }
    }
}
