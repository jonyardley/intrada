---
name: MoveOnCard
status: proposed
ios_symbol: MoveOnCard
ios_file: ios/Intrada/Sketches/MoveOnCardSketch.swift
ios_snapshots: MoveOnCardSketchSnapshotTests/testStartOfKey.1.png, MoveOnCardSketchSnapshotTests/testTimeForTheNextKey.1.png, MoveOnCardSketchSnapshotTests/testTimeUp.1.png, MoveOnCardSketchSnapshotTests/testTimeUpSky.1.png, MoveOnCardSketchSnapshotTests/testLastKey.1.png, MoveOnCardSketchSnapshotTests/testLastKeyTimeUp.1.png, MoveOnCardSketchSnapshotTests/testFinishSession.1.png, MoveOnCardSketchSnapshotTests/testLongNameWraps.1.png, MoveOnCardSketchSnapshotTests/testLargestText.1.png
decisions: T3, T39
---

# MoveOnCard

A card under the player's pause button that moves on, to the next key or the next item, naming where it goes.

## When to use

- Moving on inside an item on the player, to the next of today's keys: "Next key" above "G major".
- Moving on from the last key to the next item: "Next item" above "Hanon No. 1".
- Finishing the session from the last item: "Finish session", with no name under it.

## When not to use

- The one call to action on a screen: use `MarkerButton`.
- Pausing or resuming: that is `TransportButton`, which stays the main control above it.

## Variants

- **Ready** (white): use from the start of a key until its share of time is up.
- **Time up** (filled): use once the key's share is up, so moving on reads as ready when you are.

## Behaviour

- A tap moves on with the shared press rebound. Nothing moves on by itself, and there is no haptic of its own.
- When the key's time is up the card fills with the musician's chosen highlighter, loses its edge, gains an ink dot before the label and the label changes, so the change is more than colour (T3). The time up label is still to pick: "Time for the next key" or "Time up".
- It is a boxed single button on purpose, against T39, so it reads as something to tap rather than a caption; the build records that exception.
- Whether the last key's card fills when its time is up ("Time up" above the next item) is still to pick on #3010.

## Content

- Ready: the Card look, `cardFill` with a `hairline` edge, the `IntradaRadius.card` corner and the card lift. The label in `IntradaFont.label` and `inkSecondary`, the name in `IntradaFont.cardTitle` and `ink`, a chevron right at the trailing edge in `ink`.
- Time up: filled with the highlighter read from `@Environment(\.marker)`, never the `marker` token directly, no edge, the card lift kept. A filled ink dot `small` (6 points) wide before the label, as the move on line draws a used share; label, name and chevron in `onMarker` ink. The build gives `cardSurface()` a fill rather than drawing this by hand.
- Finish session has no name: the label alone, in `ink`.
- Full width inside the player's side padding, `IntradaSpacing.section` under pause so its glow has room, content `IntradaSpacing.card` in from the sides and `cardCompact` from top and bottom.
- A label and where it goes: "Next key", "Next item", "Finish session". A long name wraps to a second line. Never a right pointing triangle, which means play.

## Accessibility

- VoiceOver reads it as one button with the label and the name: "Next key, G major". The chevron is hidden.
- At least 44 points tall; the text scales with Dynamic Type and wraps rather than truncating.

## Usage

```swift
MoveOnCard(caption: "Next key", name: next.label, timeUp: due) { moveOn() }
MoveOnCard(caption: "Finish session") { finish() }
```

## Related

`TransportButton`, the pause button above it. `MoveOnLine`, the quiet line it replaces. `Card`, whose look the ready state copies.
