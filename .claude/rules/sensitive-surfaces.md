---
paths:
  - "crates/intrada-ffi/**"
  - "ios/generated/**"
  - "crates/intrada-core/src/**"
  - "crates/intrada-store/**"
  - "ios/Intrada/Core/SharedItemStore.swift"
---

# You are on a silent-failure surface

A wrong change here does not crash. It decodes into a plausible wrong value,
drops a write, or destroys the only copy of a user's data. Never spell out an
exploitable gap in a public PR body: say a gap exists and route the detail to
Jon. A diff is on this surface when it changes a type that crosses the bridge
(an item deriving Facet: view types, `Event` and its sub-events, effect
operations), a `BLOB_VERSION` line, the store or the FFI source, wherever the
file sits, and `just review-route` names them (#2922).

**Not sensitive work on its own.** Sensitive work, which keeps the second
reviewer, is sign-in, secrets, and the guards and hooks (`~/.claude/CLAUDE.md`).
Changes here take the one review like any other, with the rules below.

**Additive or not.** An additive bridge change adds a field, an event variant
or a view type and renames, removes, reorders or retypes nothing. Every
bridge change ships with its LiveBridge round-trip test. Read the hazard
below before editing the `ActiveSession`
crash-recovery blob, any type under a wire-pinned settings key (library sort,
profile, practice defaults, first run: bincode on the device, like the blob), store
migrations, or any bridge change that is not additive.

**One PR across the stack**: core commits first, then the screens commits: a
merged core with no caller is shell-dead (#1374).

The hazards, by file:

- **Bridge types (`intrada-ffi`, anything crossing the bridge).** The wire is
  positional bincode with no "absent". `deserialize_with`, `serialize_with`
  and `skip_serializing_if` on a non-trailing field are a silent no-op, not a
  crash (#846). Branch on `Deserializer::is_human_readable()` for JSON-only
  behaviour. Before a screen reads the type, cover it with the Rust
  `assert_round_trips` helper and `LiveBridge` (`LibraryBridgeTests` or
  `SessionBridgeTests`).
- **`ios/generated/`.** Never hand-edit; fix the Rust type and regenerate.
  UniFFI output fails under Swift 6.2 `MainActor`-default isolation
  (uniffi-rs#2818); the build recipe keeps the package non-MainActor-defaulted.
- **`domain/session/`.** A new field anywhere in the `ActiveSession` graph
  invalidates every crash-recovery blob on every device (#1345).
  `active_session_blob_wire_is_pinned` fails on purpose: bump
  `ActiveSession::BLOB_VERSION` first, then re-pin; the shell's key follows it
  (#1116). Never only re-pin.
- **`crates/intrada-store`.** Testers' notebooks open in it; its migrations
  are recorded in GRDB's `grdb_migrations` table: append-only, per
  `.claude/rules/offline-first.md`.
