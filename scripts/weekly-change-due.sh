#!/usr/bin/env bash
# Print one line at session start when the weekly change is due: 30 or more
# pull requests merged since the last "Weekly change:" row in
# docs/harness-log.md, with the count of queued retro picks. Silent (no
# output, exit 0) on fewer, and on any failure, as session-claims.sh is.

set -euo pipefail

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
log="$repo_root/docs/harness-log.md"
[ -f "$log" ] || exit 0
command -v gh >/dev/null 2>&1 || exit 0

repo="jonyardley/intrada"
threshold=30
retros_dir="${INTRADA_RETROS_DIR:-$HOME/Dev/wikis/retros}"

last_date="$(grep -E '^\| [0-9]{4}-[0-9]{2}-[0-9]{2} \|.*\| Weekly change:' "$log" | tail -n 1 | cut -c3-12 || true)"
[ -n "$last_date" ] || exit 0

merged="$(gh pr list --repo "$repo" --state merged --limit 500 \
  --search "merged:>=$last_date" --json number --jq length 2>/dev/null)" || exit 0
case "$merged" in
  '' | *[!0-9]*) exit 0 ;;
esac
[ "$merged" -ge "$threshold" ] || exit 0

months=(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)
month_index=$((10#${last_date:5:2} - 1))
since="$((10#${last_date:8:2})) ${months[$month_index]}"

line="Weekly change due: $merged changes merged since $since"
if [ -d "$retros_dir" ]; then
  queued="$(cat "$retros_dir"/*.md 2>/dev/null | grep -c '^Answer: picked, queued' || true)"
  line="$line, $queued retro picks queued"
fi
printf '%s. Type /retro week when ready.\n' "$line"
