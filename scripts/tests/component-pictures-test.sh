#!/usr/bin/env bash
# Self-test for scripts/component-pictures.py (#3097): a page gets one picture per
# snapshot, the index gets a thumbnail of the first and the token sheet, a rerun
# changes nothing, and --check fails on a stale page or index and on a page it
# cannot draw.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/scripts/component-pictures.py"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0
expect() {
  local name="$1" want="$2" got="$3"
  if [ "$want" = "$got" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf '✗ %s\n  want: %s\n  got:  %s\n' "$name" "$want" "$got"
    [ ! -s "$tmp/err" ] || sed 's/^/  stderr: /' "$tmp/err"
  fi
}

fx="$tmp/fx"
catalogue="$fx/design/components"
mkdir -p "$catalogue/Card" "$catalogue/Duo" "$fx/design/sketch-kit" "$fx/ios/IntradaTests/__Snapshots__/TokenSwatchSnapshotTests"
cat >"$fx/design/sketch-kit/tokens.json" <<'TOKENS'
{"color": {"tokens": [{"name": "ink"}, {"name": "accent"}, {"name": "marker-butter"}]}}
TOKENS
cat >"$fx/ios/IntradaTests/TokenSwatchSnapshotTests.swift" <<'SWIFT'
  private static let colours = [("ink", IntradaColor.ink), ("accent", IntradaColor.accent)]
  private static let highlighters = [("butter", .butter)]
SWIFT
touch "$fx/ios/IntradaTests/__Snapshots__/TokenSwatchSnapshotTests/testTokens.1.png"
cat >"$catalogue/Card/README.md" <<'PAGE'
---
name: Card
ios_snapshots: ComponentSnapshotTests/testCard.1.png
---

# Card

A surface.

## When to use

Always.
PAGE
cat >"$catalogue/Duo/README.md" <<'PAGE'
---
name: Duo
ios_snapshots: ComponentSnapshotTests/testDuo.1.png, FocusPlayerSnapshotTests/testDuoShown.1.png
---

# Duo

Two pictures.
PAGE
cat >"$catalogue/README.md" <<'INDEX'
# Component catalogue

Intro.

| Component | What it is for |
|---|---|
| [Card](Card/README.md) | The surface |
| [Duo](Duo/README.md) | Two things \| escaped | and a raw pipe |
| [Renamed name](Card/README.md) | Same page, other link text |
| Later | Not written yet |
INDEX

run() {
  local status=0
  python3 "$script" --root "$fx" "$@" >"$tmp/out" 2>"$tmp/err" || status=$?
  echo "$status"
}
count() { grep -c -- "$1" "$2" || true; }
swap() { sed -i.bak "$1" "$2" && mv "$2.bak" "$tmp/bak"; }

expect "check fails before generating" 1 "$(run --check)"
expect "names the stale files" 1 "$(count 'stale, run `just component-pictures`: design/components/Card/README.md, design/components/Duo/README.md, design/components/README.md$' "$tmp/err")"
expect "generates" 0 "$(run)"
expect "page has a Pictures heading" 1 "$(count '^## Pictures$' "$catalogue/Card/README.md")"
expect "pictures sit before the first section" 1 "$(awk '/^## Pictures/ {p=NR} /^## When to use/ {w=NR} END {print (p && p < w) ? 1 : 0}' "$catalogue/Card/README.md")"
expect "page image points at the snapshot" 1 "$(count '^!\[Card: ComponentSnapshotTests testCard\](../../../ios/IntradaTests/__Snapshots__/ComponentSnapshotTests/testCard.1.png)$' "$catalogue/Card/README.md")"
expect "one image per snapshot" 2 "$(count '^!\[Duo: ' "$catalogue/Duo/README.md")"
expect "page without a section heading still gets pictures" 1 "$(count '^## Pictures$' "$catalogue/Duo/README.md")"
expect "index has the picture column" 1 "$(count '^| Component | What it is for | Picture |$' "$catalogue/README.md")"
expect "index separator has three columns" 1 "$(count '^|---|---|---|$' "$catalogue/README.md")"
expect "thumbnail is the first snapshot, small" 1 "$(count '<img src="../../ios/IntradaTests/__Snapshots__/ComponentSnapshotTests/testDuo.1.png" width="120" alt="Duo"> |$' "$catalogue/README.md")"
expect "second snapshot is not a thumbnail" 0 "$(count 'testDuoShown' "$catalogue/README.md")"
expect "link text may differ from the folder, the target decides" 1 "$(count '^| \[Renamed name\](Card/README.md) | Same page, other link text | <img src="../../ios/IntradaTests/__Snapshots__/ComponentSnapshotTests/testCard.1.png" width="120" alt="Card"> |$' "$catalogue/README.md")"
expect "a pipe in a description keeps the whole row" 1 "$(count '^| \[Duo\](Duo/README.md) | Two things \\| escaped | and a raw pipe | <img ' "$catalogue/README.md")"
expect "unlinked row keeps an empty picture cell" 1 "$(count '^| Later | Not written yet |  |$' "$catalogue/README.md")"
expect "tokens picture sits above the table" 1 "$(awk '/tokens:start/ {t=NR} /^\| Component/ {c=NR} END {print (t && t < c) ? 1 : 0}' "$catalogue/README.md")"
expect "first column still reads as the component name" "Card Duo Renamed name Later" "$(awk -F'|' '/^\|/ && !/^\|[ :|-]*$/ {c=$2; gsub(/^ +| +$/, "", c); sub(/^\[/, "", c); sub(/\].*$/, "", c); if (c != "Component") printf "%s ", c}' "$catalogue/README.md" | sed 's/ $//')"
expect "fresh pictures pass --check" 0 "$(run --check)"

cp -R "$fx" "$tmp/fx.good"
expect "a rerun changes nothing" 0 "$(run)"
expect "rerun leaves the files as they were" 0 "$(diff -r "$fx" "$tmp/fx.good" >/dev/null && echo 0 || echo 1)"

swap 's/testCard.1.png/testCardWide.1.png/' "$catalogue/Card/README.md"
expect "changed snapshot list fails --check" 1 "$(run --check)"
expect "names the page and the index" 1 "$(count 'stale, run `just component-pictures`: design/components/Card/README.md, design/components/README.md$' "$tmp/err")"
expect "regenerates after a change" 0 "$(run)"
expect "page follows the new list" 1 "$(count 'testCardWide.1.png)$' "$catalogue/Card/README.md")"
expect "back to green" 0 "$(run --check)"

swap 's/width="120" alt="Duo"/width="400" alt="Duo"/' "$catalogue/README.md"
expect "hand-edited thumbnail fails --check" 1 "$(run --check)"
expect "names the index alone" 1 "$(count 'stale, run `just component-pictures`: design/components/README.md$' "$tmp/err")"
run >/dev/null

swap '/^ios_snapshots:/d' "$catalogue/Duo/README.md"
expect "page with no snapshots fails" 1 "$(run --check)"
expect "names the page" 1 "$(count 'Duo/README.md: no ios_snapshots to draw' "$tmp/err")"

cp -R "$tmp/fx.good" "$tmp/fx.work"
rm -rf "$fx"
mv "$tmp/fx.work" "$fx"
run >/dev/null

printf '| [Gone](Gone/README.md) | No such page |\n' >>"$catalogue/README.md"
expect "a link to no page fails" 1 "$(run --check)"
expect "names the row" 1 "$(count 'Gone/README.md, which is not a catalogue page' "$tmp/err")"
swap '/Gone/d' "$catalogue/README.md"

swap 's/<!-- pictures:end -->/<!-- pictures:end -->Z/' "$catalogue/Card/README.md"
run >/dev/null
expect "a character after the end marker survives" 1 "$(count '^Z' "$catalogue/Card/README.md")"
swap 's/^Z//' "$catalogue/Card/README.md"

swap '/<!-- pictures:end -->/d' "$catalogue/Card/README.md"
expect "a lone start marker fails" 1 "$(run --check)"
expect "names the lone marker" 1 "$(count 'Card/README.md: has one pictures marker without the other' "$tmp/err")"
run >/dev/null || true
cp "$tmp/fx.good/design/components/Card/README.md" "$catalogue/Card/README.md"
swap '/<!-- pictures:start/d' "$catalogue/Card/README.md"
expect "a lone end marker fails" 1 "$(run --check)"
cp "$tmp/fx.good/design/components/Card/README.md" "$catalogue/Card/README.md"
swap '/<!-- tokens:end -->/d' "$catalogue/README.md"
expect "a lone tokens marker fails" 1 "$(run --check)"
cp "$tmp/fx.good/design/components/README.md" "$catalogue/README.md"

swap 's/("accent", IntradaColor.accent)//' "$fx/ios/IntradaTests/TokenSwatchSnapshotTests.swift"
expect "a colour without a swatch fails" 1 "$(run --check)"
expect "names the colour" 1 "$(count 'no swatch for: accent' "$tmp/err")"
cp "$tmp/fx.good/ios/IntradaTests/TokenSwatchSnapshotTests.swift" "$fx/ios/IntradaTests/"
swap 's/("butter", .butter)//' "$fx/ios/IntradaTests/TokenSwatchSnapshotTests.swift"
expect "a highlighter without a swatch fails" 1 "$(run --check)"
cp "$tmp/fx.good/ios/IntradaTests/TokenSwatchSnapshotTests.swift" "$fx/ios/IntradaTests/"

echo "component-pictures-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
