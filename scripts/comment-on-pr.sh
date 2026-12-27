#!/usr/bin/env bash
# Posts a Markdown file on a pull request, replacing the previous one.
#
#   comment-on-pr.sh OWNER/REPO NUMBER FILE
set -euo pipefail

repo=$1 number=$2 file=$3
marker='<!-- terraform-plan-summary -->'
body=$(printf '%s\n%s' "$marker" "$(cat "$file")")

existing=$(gh api --paginate "repos/$repo/issues/$number/comments" \
  --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$marker\"))) | .id" | head -n 1)

if [ -n "$existing" ]; then
  gh api --method PATCH "repos/$repo/issues/comments/$existing" --raw-field body="$body" --silent
else
  gh api --method POST "repos/$repo/issues/$number/comments" --raw-field body="$body" --silent
fi
