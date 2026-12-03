---
name: MoveOnCard
status: stable
ios_symbol: MoveOnCard
ios_file: ios/Intrada/Views/Components/MoveOnCard.swift
ios_snapshots: ComponentSnapshotTests/testMoveOnCard.1.png, FocusPlayerSnapshotTests/testFocusPlayerKeyShares.1.png, FocusPlayerSnapshotTests/testFocusPlayerKeyShareUsed.1.png, FocusPlayerSnapshotTests/testFocusPlayerLastKeyShareUsed.1.png
decisions: T3, T24, T39
---

# MoveOnCard

A card under the player's pause button that moves on, to the next key or the next item, naming where it goes.

## When to use

- Moving on inside an item on the player, to the next of today's keys: "Next key" above "G major".
- Moving on from the last key, or from an item with no keys, to the next item: "Next item" above "Hanon No. 1".
- Finishing the session from the last item: "Finish session", with no name under it.

## When not to use

- The one call to action on a screen: use `MarkerButton`.
- Pausing or resuming: that is `TransportButton`, which stays the main control above it.

## Variants

- **Ready** (white): use from the start of a key until its share of time is up, and always on an item with no key shares.
- **Time up** (filled): use once the current key's share is up, so moving on reads as ready when you are.

## Behaviour

- A tap moves on with the shared press rebound. Nothing moves on by itself, and there is no haptic of its own.
- When the key's time is up the card fills with the musician's chosen highlighter, loses its edge and its caption changes, to "Time for the next key" or "Time for the next item", so the change is more than colour (T3). On the last item the caption stays "Finish session" and the card fills on the same rule.
- It is a boxed single button on purpose, against T39, so it reads as something to tap rather than a caption; the exception sits beside T39 in the design principles.

## Content

- Ready: the Card look, `cardSurface()` with `cardShadow()`: `cardFill` with a `hairline` edge, the `IntradaRadius.card` corner and the card lift. The caption in `IntradaFont.label` and `inkSecondary`, the name in `IntradaFont.cardTitle` and `ink`, a chevron right at the trailing edge in `ink`.
- Time up: `cardSurface(fill:)` with the highlighter read from `@Environment(\.marker)`, never the `marker` token directly, so no edge, and the card lift kept. Caption, name and chevron in `ink`. No dot.
- Finish session has no name: the caption alone, in `ink`.
- Full width inside the player's side padding, `IntradaSpacing.section` under pause so its glow has room, content `IntradaSpacing.card` in from the sides and `cardCompact` from top and bottom.
- A long name wraps to a second line. Never a right pointing triangle, which means play.

## Accessibility

- VoiceOver reads it as one button with the caption and the name: "Next key, G major". The chevron is hidden.
- At least 44 points tall; the text scales with Dynamic Type and wraps rather than truncating.

## Usage

```swift
MoveOnCard(caption: used ? "Time for the next key" : "Next key", name: next.label, timeUp: used) {
  moveOn()
}
MoveOnCard(caption: "Finish session", timeUp: used) { finish() }
```

## Related

`TransportButton`, the pause button above it. `Card`, whose look the ready state copies and whose fill the time up state uses.
