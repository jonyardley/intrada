---
name: MoveOnCard
status: proposed
ios_symbol: MoveOnCard
ios_file: ios/Intrada/Sketches/MoveOnCardSketch.swift
ios_snapshots: MoveOnCardSketchSnapshotTests/testStartOfKey.1.png, MoveOnCardSketchSnapshotTests/testTimeUpButter.1.png, MoveOnCardSketchSnapshotTests/testTimeUpSky.1.png, MoveOnCardSketchSnapshotTests/testLastKey.1.png
decisions: T3, T39
---

# MoveOnCard

A card under the player's pause button that moves on, to the next key or the next item, naming where it goes.

## When to use

- Moving on inside an item on the player, to the next of today's keys: "Next key" above "G major".
- Moving on from the last key to the next item: "Next item" above "Hanon No. 1".
- Finishing the session from the last item: "Finish session".

## When not to use

- The one call to action on a screen: use `MarkerButton`.
- Pausing or resuming: that is `TransportButton`, which stays the main control above it.

## Variants

- **Ready** (white): use from the start of a key until its share of time is up.
- **Time up** (filled): use once the key's share is up, so moving on reads as ready when you are.

## Behaviour

- A tap moves on with the shared press rebound. Nothing moves on by itself, and there is no haptic of its own.
- When the key's time is up the card fills with the musician's chosen highlighter, loses its edge and its label changes to "Time for the next key", so the change is more than colour (T3).
- It is a boxed single button on purpose, against T39, so it reads as something to tap rather than a caption; the build records that exception.
- Whether the last key's card fills when its time is up is open on #3010.

## Content

- Ready: the Card look, `cardFill` with a `hairline` edge, the `IntradaRadius.card` corner and the card lift. The label in `IntradaFont.small` and `inkSecondary`, the name in `IntradaFont.cardTitle` and `ink`, a chevron right at the trailing edge in `inkSecondary`.
- Time up: filled with the highlighter read from `@Environment(\.marker)`, never the `marker` token directly, no edge; label, name and chevron in `onMarker` ink.
- Full width inside the player's side padding, `IntradaSpacing.card` under pause, content `IntradaSpacing.card` in from the sides and `cardCompact` from top and bottom.
- A label and where it goes: "Next key", "Next item", "Time for the next key". Never a right pointing triangle, which means play.

## Accessibility

- VoiceOver reads it as one button with the label and the name: "Next key, G major". The chevron is hidden.
- At least 44 points tall; the text scales with Dynamic Type and wraps rather than truncating.

## Usage

```swift
MoveOnCard(caption: "Next key", name: next.label, timeUp: due) { moveOn() }
```

## Related

`TransportButton`, the pause button above it. `MoveOnLine`, the quiet line it replaces. `Card`, whose look the ready state copies.
