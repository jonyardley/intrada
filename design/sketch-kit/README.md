# Sketch kit

Owner: Jon. Last checked against the code on 16 Dec 2026.

The tokens and icons an optional Design canvas draws on, made from the code.
SwiftUI is the one design surface; the canvas is a sketchpad for a wild idea
and is never signed off (T38 in [the design principles](../../docs/design-principles.md),
[the workflow](../../docs/design-workflow.md)). Attach `tokens.css` and the
icons to a canvas, and attach the font files from
`ios/Intrada/Resources/Fonts/` at `fonts/` beside `tokens.css`, which is where
its font faces look; without them the canvas falls back to system fonts; the written look is in
[`docs/design-language.md`](../../docs/design-language.md).

## What is here

| Path | What it is | Made by |
|---|---|---|
| `tokens.json` | Every colour, type style, spacing, radius, shadow, opacity, icon size and instrument glyph size | `just sketch-kit`, from `Theme.swift` |
| `tokens.css` | `tokens.json` as CSS: a variable per token, the font faces and a class per type style | `just sketch-kit` |
| `token-notes.json` | The usage note shown beside each token | By hand; the recipe fails when a token has no note or a note has no token |
| `icons/*.svg` | The app's icons, in ink | `just sketch-kit`, from the `ic_*.xml` vector drawables in `drawables/` |
| `icons.json` | Each SF Symbol the iPhone app draws, and the icon that stands in for it | By hand; the recipe fails when a mapped icon is missing |

Every file here is generated or a note read by the recipe, so there is no
hand-written CSS to lint for typed colours or font sizes.

Never edit a generated file. Change the code or the hand-written source, then
run `just sketch-kit`. `just check` fails when a generated file is stale.

## Icons

The icons come from the vector drawables in `drawables/ic_*.xml`, moved there
from the old Android app; each draws the same job as an SF Symbol. A symbol
mapped to `null` in `icons.json` has no drawable: a canvas names it in words.
SF Symbols themselves cannot be shipped as files.
