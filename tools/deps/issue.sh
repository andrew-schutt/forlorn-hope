#!/usr/bin/env bash
# Runs outdated.mjs and keeps one GitHub issue in step with its answer, for
# .github/workflows/outdated.yml. Fails, changing nothing, if it can't check.
set -euo pipefail
cd "$(dirname "$0")/../.."

title="Outdated Elm packages or Rastro"
code=0
report=$(node tools/deps/outdated.mjs) || code=$?
echo "$report"

# Only an issue this workflow opened: anyone can open one with this title.
issue=$(gh issue list --app github-actions --state open --json number,title --jq "map(select(.title == \"$title\"))[0].number // empty")

if [ "$code" = 0 ]; then
  if [ -n "$issue" ]; then gh issue close "$issue" --comment "$report"; fi
elif [ "$code" = 1 ]; then
  if [ -n "$issue" ]; then
    gh issue edit "$issue" --body "$report"
  else
    gh issue create --title "$title" --body "$report"
  fi
else
  exit "$code"
fi
