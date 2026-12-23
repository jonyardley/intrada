# December 2026 look walkthrough

The drawing and pictures behind the twelve look changes accepted on 8 December 2026 for One look on iPhone ([#3194](https://github.com/jonyardley/intrada/issues/3194)). Today's Paper and Score look stays; these changes refine it. Nothing here is built yet: each change lands in a story of the epic, and each story still runs the design route. Where this drawing and `docs/design-language.md` disagree (the stepper and number-only values in DM Mono, for one), the drawing is the accepted look and the story's pull request rewrites the written rule.

## What is here

- `final/`: the chosen drawing. Practice, Player and Library as HTML and PNG, a sage version of Practice, `base.css`, the fonts it loads and `overview.png`. `base.css` was built up by overriding earlier options, so where two rules disagree the later one is the accepted look. The Hanken Grotesk files are copies of the app's own, under the licence in `ios/Intrada/Resources/Fonts/OFL.txt`.
- `walkthrough/`: a picture for each change that changes how a screen looks (changes 5, 8 and 12 have none: a typeface, motion and a kept tab bar), and `decisions.md`, the record of what was accepted.

## The twelve changes

1. Highlighter once per screen: the Practice profile button in ink (changed on 23 December 2026, the owner keeps it in the highlighter), the key on the Player in the highlighter.
2. A word tag (Piece, Exercise) instead of the side stripe, changed on 23 December 2026: a swipe of the highlighter on the item's own page, and plain words on a row. "2 linked exercises" is on the item's page only.
3. Fewer boxes: the stepper on one line, the Library's second rule and shaded strip gone, the rule under each page title kept, and the Library add button 44 points like the Practice profile button.
4. One spacing rhythm: 8 points from label to card, 32 between sections.
5. Drop DM Mono; every figure in Hanken Grotesk.
6. The Player leads with the clock: 64 point digits, position and session time on one line, today's thick timer ring kept.
7. A quieter Library: empty mastery rings hidden until scored, toolbar icons in ink.
8. One moment of motion per screen.
9. A paper fade on every screen, #FAF8F4 to #F2EDE4.
10. Flat white cards, no outline or shadow; the outline returns under Increase Contrast.
11. A frosted Start bar with a hairline on top and a gently lifted Start button.
12. iOS's own glass tab bar stays.

The Practice drawing keeps today's yellow swipe on the page title as well as the Start button; whether that counts against change 1 is for the Practice story's design round to settle.

Where each lands is set out in the epic: #3212 (change 3 and the rings), #3213 (the Player), #3214 (motion), #3201, #3198, #2706, #3125 and #2638.
