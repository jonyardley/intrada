---
name: MoveOnLine
status: stable
ios_symbol: MoveOnLine
ios_file: ios/Intrada/Views/Components/MoveOnLine.swift
ios_snapshots: ComponentSnapshotTests/testMoveOnLine.1.png, FocusPlayerSnapshotTests/testFocusPlayerKeyShareUsed.1.png
decisions: T3, T39
---

# MoveOnLine

A quiet line under the player's big button that moves on to the next part of an item, naming where it goes.

## When to use

- Moving on inside an item on the player, such as to the next of today's keys: "Move to G major".
- Moving on to the next item, or finishing the session, from the player: "Next - Clair de Lune".

## When not to use

- The one call to action on a screen: use `MarkerButton`.
- An offer that changes the content just above it: use `OutlineButton`.

## Behaviour

- A tap runs the action with the shared press rebound. Nothing moves on by itself, and there is no haptic of its own.
- When the time for the current part is up, the line gains a small ink dot and a semibold weight, and turns from secondary ink to ink. It changes by more than colour (T3).

## Content

- The title in `IntradaFont.secondary` and `inkSecondary`, unboxed (T39); when due, `IntradaFont.label` semibold in `ink`, after a dot `small` (8 points) wide.
- A verb and where it goes: "Move to G major". Never a right pointing triangle, which means play.

## Accessibility

- VoiceOver reads the title as a button. The caller gives it an identifier.
- The tap area is at least 44 points tall.
- The title scales with Dynamic Type and wraps rather than truncating.

## Usage

```swift
MoveOnLine(title: "Move to \(next.label)", due: KeyShareClock.currentUsed(active, at: date)) {
  _ = switchPlay(active, key: next.key, variationIds: active.currentVariationIds)
}
.accessibilityIdentifier("player.moveOn")
```

## Related

`SegmentedProgress`, whose current segment splits into the same parts. `TransportButton` is the big button above it.
