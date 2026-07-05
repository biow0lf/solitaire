# Solitaire — Application Specification

A native macOS **Klondike Solitaire** card game, built with SwiftUI. This document
describes what the application is, how it is structured, the rules it enforces, and
how it was generated.

---

## 1. Overview

| Property | Value |
|---|---|
| Game | Klondike Solitaire (single-card draw, unlimited redeals) |
| Platform | macOS 14.0+ |
| UI framework | SwiftUI |
| Language | Swift 5 (toolchain: Swift 6.2) |
| Architecture | Universal binary (arm64 + x86_64) |
| Bundle ID | `com.biowolf.Solitaire` |
| Sandbox | Enabled (app sandbox + hardened runtime) |

The app opens a single resizable window showing the classic Klondike layout: a stock
and waste pile, four foundations, and seven tableau columns. The player moves cards by
dragging or double-clicking, with the goal of building all four foundations up by suit
from Ace to King.

---

## 2. Requirements

### Functional
- Deal a standard 52-card deck into the Klondike starting layout: tableau column *i*
  receives *i+1* cards, only the top card of each column face up; the remaining 24 cards
  form a face-down stock.
- **Stock → waste:** clicking the stock flips one card to the waste. When the stock is
  empty, clicking recycles the waste back into the stock (unlimited redeals).
- **Drag and drop:** move a single card or a valid descending, alternating-color run of
  face-up cards between piles.
- **Double-click:** auto-move a card to a legal foundation.
- **Move legality** enforced for all destinations (see §4).
- **Undo:** revert the last move; supports repeated undo back to the deal.
- **New Game:** reshuffle and re-deal at any time.
- **Move counter:** display the number of moves made.
- **Win detection:** when all four foundations are complete (13 cards each), show a
  celebratory overlay.

### Non-functional
- Native, sandboxed macOS app suitable for distribution.
- Smooth animated card movement.
- Keyboard shortcuts for common actions.
- No third-party dependencies.

---

## 3. Architecture

The code follows a lightweight MVVM split: an observable rules engine (`GameState`) as
the single source of truth, and stateless SwiftUI views that render it and dispatch
user intents back to it.

```
Solitaire/
├── SolitaireApp.swift        @main App scene, window config, menu commands
├── Models/
│   ├── Card.swift            Suit, Rank, Card value types
│   └── GameState.swift       ObservableObject rules engine + undo history
└── Views/
    ├── CardView.swift        Card face/back rendering, pile placeholder, metrics
    ├── DragController.swift   Drag payload, global-space frame tracking, hit-testing
    └── BoardView.swift        Board layout, gestures, toolbar, win overlay
```

### 3.1 Data model (`Card.swift`)
- `Suit`: `spades | hearts | diamonds | clubs`, each exposing a display `symbol`,
  an `isRed` flag, and a SwiftUI `color`.
- `Rank`: `ace…king` backed by `Int` (1–13), `Comparable`, with a display `label`.
- `Card`: `Identifiable` value type with a stable `UUID`, `suit`, `rank`, and
  `isFaceUp`. The stable id lets SwiftUI animate a card across piles rather than
  fading it in and out.

### 3.2 State & rules engine (`GameState.swift`)
- `@MainActor final class GameState: ObservableObject`.
- Published state: `stock`, `waste`, `foundations` (4 arrays), `tableau` (7 arrays),
  `moves`, `hasWon`.
- **Piles** are addressed by a `PileID` enum: `.stock`, `.waste`, `.foundation(Int)`,
  `.tableau(Int)`. This single coordinate type is used for move sources, destinations,
  and drop-target hit-testing.
- **Undo** is implemented by pushing a full-board `Snapshot` onto a history stack before
  every mutating action; `undo()` pops and restores it. Simple and correct, at the cost
  of storing whole-board copies (a 52-card game makes this negligible).
- Rules are pure functions over the current state:
  - `draggableCards(from:cardID:)` — the run that may be lifted from a pile.
  - `canMove(_:to:)` — destination legality.
  - `move(cardID:from:to:)` — validated mutation returning success.
  - `autoMoveToFoundation(cardID:from:)` — double-click convenience.

### 3.3 Views
- **`BoardView`** owns the transient drag state and lays out the top row
  (stock, waste, spacer, four foundations) above the seven tableau columns. Tableau
  cards are fanned vertically, with a larger offset for face-up cards than face-down.
- **`CardView`** renders a card face (corner index + large center pip) or a gradient
  patterned back, plus `PilePlaceholder` for empty slots. `CardMetrics` centralizes all
  geometry (card size, corner radius, fan offsets) so layout and drop-testing agree.
- **`DragController`** provides the drag plumbing (see §5).

### 3.4 App entry (`SolitaireApp.swift`)
- A single `WindowGroup` hosting `BoardView`, with a shared `GameState` injected via
  `environmentObject` and a minimum window size.
- `commands` add menu items with shortcuts: **New Game (⌘N)**, **Undo (⌘Z)**,
  **Draw From Stock (⌘D)**.

---

## 4. Game rules enforced

| Destination | Legal when… |
|---|---|
| Empty foundation | the moved card is an Ace (single card only) |
| Non-empty foundation | same suit and exactly one rank higher (single card only) |
| Empty tableau column | the moved run starts with a King |
| Non-empty tableau column | the run's first card is one rank lower and opposite color to the column's top card |
| Stock / waste | never a drop target |

- A tableau run is draggable only if every card in it (from the grabbed card to the
  bottom of the column) is face up.
- After cards leave a tableau column, a newly exposed face-down card is flipped up.
- Recycling the waste reverses its order and turns all cards face down, matching
  physical play.
- The game is won when every foundation holds 13 cards.

---

## 5. Drag-and-drop design

SwiftUI has no built-in "which pile am I over" query, so the app tracks pile geometry
explicitly:

1. Every pile publishes its frame in a named `"board"` coordinate space via a
   `PileFramePreference` preference key (`trackPileFrame(_:)`).
2. `BoardView` collects these frames into a `PileFrames` store on preference change.
3. A `DragGesture` in the `"board"` coordinate space builds a `DragPayload`
   (the lifted run, its source pile, the drag translation) and renders a floating card
   stack that follows the cursor. The underlying cards are hidden while dragged.
4. On drop, `PileFrames.pile(at:excluding:)` hit-tests the drop point, preferring the
   pile whose center is nearest when frames overlap (as adjacent tableau columns do),
   and the move is validated and applied by `GameState`.

Moves and auto-moves are wrapped in `withAnimation(.spring(...))` so cards slide to
their destination.

---

## 6. Build & project configuration

- **Xcode project** (`Solitaire.xcodeproj`) was hand-authored (`project.pbxproj` +
  a shared `Solitaire.xcscheme`), since no project generator (XcodeGen/Tuist) was
  available in the environment.
- Deployment target macOS 14.0; `SWIFT_VERSION = 5.0`.
- App sandbox + hardened runtime enabled; `Solitaire.entitlements` grants the sandbox
  and read-only access to user-selected files.
- `Info.plist` is generated (`GENERATE_INFOPLIST_FILE = YES`); app category set to
  card games.
- Asset catalog with `AppIcon` (placeholder slots) and `AccentColor`.

### Building
```sh
# Open in Xcode and Run, or from the command line:
xcodebuild -project Solitaire.xcodeproj -scheme Solitaire \
  -configuration Debug -destination 'generic/platform=macOS' build
```

---

## 7. How this application was generated

The app was produced end-to-end by Claude Code (Opus 4.8) in a single session, from an
empty git repository, via the following process:

1. **Environment inspection.** Confirmed the working directory was empty apart from
   `.git`, and checked the available toolchain (`Xcode 26.3`, `Swift 6.2.4`) and the
   absence of project generators.
2. **Scope decision.** Interpreted the repository name "solitaire" as a request for a
   Klondike Solitaire game and chose a native SwiftUI macOS app with drag-and-drop.
3. **Implementation.** Created the directory structure and wrote the model layer
   (`Card`, `GameState`), then the view layer (`CardView`, `DragController`,
   `BoardView`) and the app entry point, followed by a visible toolbar.
4. **Project scaffolding.** Hand-authored the Xcode project file, shared scheme,
   asset catalog, entitlements, and `.gitignore`.
5. **Build & fix loop.** Ran `xcodebuild`. This first surfaced a *pre-existing* broken
   Xcode plugin (`IDESimulatorFoundation` had a symbol mismatch with `DVTDownloads`
   from an interrupted Xcode update) that aborted all builds; it was repaired with
   `xcodebuild -runFirstLaunch`. Compilation then revealed two real errors — closures
   passed to `withAnimation` inferring a `Bool` result from the returned move-success
   flag — fixed by discarding the results with `_ =`. The build then succeeded.
6. **Verification.** Confirmed the app bundle was produced, code-signed, and a universal
   binary, then launched it to confirm it runs without crashing.

### Notes for future work
- The `AppIcon` asset has empty image slots; add real icon PNGs before distribution.
- Potential enhancements discussed but not implemented: scoring, a game timer, a
  hint / auto-complete button, and a designed app icon.
