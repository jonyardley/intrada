#!/usr/bin/env bash
# Print in-flight issues and their claimed branch when a session starts
# (#1703): a hand-written brief describes the picture as it was when
# drafted, and by the time the opener is pasted it has usually moved.
# Cached for a few minutes so a burst of session starts doesn't hit the API
# each time; silent (no output, exit 0) whenever gh, jq or the network
# aren't available, since a SessionStart hook failing loud is worse than one
# saying nothing.

set -euo pipefail

lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/claim-branch.sh
source "$lib_dir/lib/claim-branch.sh"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
common_dir="$(git rev-parse --git-common-dir 2>/dev/null)" || exit 0
cd "$repo_root" || exit 0

repo="jonyardley/intrada"
cache_file="$common_dir/intrada-session-claims-cache.txt"
cache_ttl_seconds="${INTRADA_CLAIMS_CACHE_TTL:-180}"
case "$cache_ttl_seconds" in
  '' | *[!0-9]*) cache_ttl_seconds=180 ;;
esac

command -v gh >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

now="$(date +%s)"
if [ -f "$cache_file" ]; then
  mtime="$(stat -c %Y "$cache_file" 2>/dev/null || stat -f %m "$cache_file" 2>/dev/null || echo 0)"
  if [ $((now - mtime)) -lt "$cache_ttl_seconds" ]; then
    cat "$cache_file"
    exit 0
  fi
fi

claimed="$(gh issue list --repo "$repo" --label in-flight --state open --limit 50 \
  --json number,title 2>/dev/null)" || exit 0
open_prs="$(gh pr list --repo "$repo" --state open --limit 50 \
  --json number,headRefName,closingIssuesReferences 2>/dev/null)" || exit 0

iso_epoch() {
  jq -nr --arg d "$1" '$d | fromdateiso8601' 2>/dev/null
}

lines=""
while IFS= read -r row; do
  [ -z "$row" ] && continue
  number="$(jq -r '.number' <<<"$row")"
  title="$(jq -r '.title' <<<"$row")"
  claim_ok=1
  comments="$(gh issue view "$number" --repo "$repo" --json comments 2>/dev/null)" || {
    comments=""
    claim_ok=0
  }
  claim="$(jq -c '[.comments[]? | select(.body | test("^Claimed"; "i"))] | last // empty' <<<"$comments" 2>/dev/null)" || claim=""
  claim_body="$(jq -r '.body // empty' <<<"$claim" 2>/dev/null)" || claim_body=""
  claim_at="$(jq -r '.createdAt // empty' <<<"$claim" 2>/dev/null)" || claim_at=""
  branch="$(claim_branch_from_body "$claim_body")"
  [ -z "$branch" ] && branch="unknown"
  # An open PR counts when it closes the issue or when its head is the
  # claimed branch, so a draft saying only "Refs #N" is still a PR.
  pr="$(jq -r --argjson n "$number" --arg b "$branch" \
    '[.[] | select(.headRefName == $b or (.closingIssuesReferences[]?.number == $n))][0].number // empty' <<<"$open_prs")"
  parked=""
  if [ -z "$pr" ] && [ "$claim_ok" -eq 1 ]; then
    # The stale-claim rule in docs/working-with-agents.md (#3102), with a day
    # of silence in place of its half hour: no open PR and nothing new since
    # the later of the claim comment and the branch head's commit. A failed
    # lookup leaves the claim in flight rather than parked.
    last_epoch=""
    last_at=""
    if [ -n "$claim_at" ]; then
      last_epoch="$(iso_epoch "$claim_at")" || last_epoch=""
      last_at="$claim_at"
    fi
    lookup_ok=1
    if [ "$branch" != "unknown" ]; then
      if commit_at="$(gh api "repos/$repo/commits/$branch" \
        --jq '.commit.committer.date // empty' 2>/dev/null)"; then
        if [ -n "$commit_at" ]; then
          commit_epoch="$(iso_epoch "$commit_at")" || commit_epoch=""
          if [ -n "$commit_epoch" ] && { [ -z "$last_epoch" ] || [ "$commit_epoch" -gt "$last_epoch" ]; }; then
            last_epoch="$commit_epoch"
            last_at="$commit_at"
          fi
        fi
      else
        lookup_ok=0
      fi
    fi
    if [ "$lookup_ok" -eq 1 ] && [ -n "$last_epoch" ] && [ $((now - last_epoch)) -gt 86400 ]; then
      parked="${last_at%%T*}"
    fi
  fi
  if [ -n "$parked" ]; then
    line="- #$number: $title
    branch $branch, parked since $parked, take over or close"
  else
    line="- #$number: $title
    branch $branch"
    [ -n "$pr" ] && line="$line, PR #$pr"
  fi
  lines="$lines$line
"
done < <(jq -c '.[]' <<<"$claimed")

if [ -z "$lines" ]; then
  output="No issues claimed in-flight right now."
else
  output="In flight right now (from GitHub); stop if yours is claimed under another branch:
$lines"
fi

mkdir -p "$(dirname "$cache_file")"
tmp_cache="$(mktemp "${cache_file}.XXXXXX")"
printf '%s\n' "$output" >"$tmp_cache"
mv "$tmp_cache" "$cache_file"
printf '%s\n' "$output"
