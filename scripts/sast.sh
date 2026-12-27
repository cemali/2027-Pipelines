#!/usr/bin/env bash
# Semgrep reads the code and fails on any security finding.
# The rules come from a fixed commit, so a scan can't change overnight, and nothing
# is sent to Semgrep. Move RULES_COMMIT forward now and then to get new rules.
set -euo pipefail

RULES_COMMIT=bcee624f7732fd29d7fea9a3256a4aa9d3a9bbe3
root=$(cd "$(dirname "$0")/.." && pwd)
rules="$root/.tools/semgrep-rules"

if [ "$(git -C "$rules" rev-parse HEAD 2>/dev/null)" != "$RULES_COMMIT" ]; then
  git init --quiet "$rules"
  git -C "$rules" fetch --quiet --depth 1 https://github.com/semgrep/semgrep-rules "$RULES_COMMIT"
  git -C "$rules" checkout --quiet --force FETCH_HEAD
fi

# Security rules only, for the languages in this repository.
configs=()
while IFS= read -r directory; do
  configs+=(--config "$directory")
done < <(cd "$rules" && find "$PWD"/{javascript,typescript,python,bash,dockerfile,yaml/github-actions} -type d -name security | sort)

cd "$root"
semgrep scan --error --metrics off --disable-version-check "${configs[@]}" .
