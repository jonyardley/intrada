# Lessons

> Plain notes on what sessions learned, so the next one does not relearn it.
> One line each: the date, the issue, then what to do differently and why.
> Nothing prints, counts or checks them; older notes are in
> [`lessons-archive.md`](lessons-archive.md).

## Lessons

- fix: .claude/skills/intrada-shipping/SKILL.md, 2026-11-25, #2789: a session started outside the repo has no project agent types, so spawning `reviewer` fails with "agent type not found"; spawn a general-purpose agent told to follow `.claude/agents/reviewer.md`.
- 2026-11-25, #3004: the lead readied #3019 and #3026 with a bare `gh pr ready`, so the retro never ran until the owner asked; ready only through `just pr-ready`, since prose cannot stop the bare command (issue #3033).
- 2026-11-13, #2791: one session removing a field from the core and both apps reached about 500k context before the shells were done; hand one shell's test repair to an agent as soon as the core is reviewed. 2026-12-01, #1000: the lead built the screens for pause itself though the plan gave them to an agent, and reached 242k context (issue #3068) (seen again 1).
