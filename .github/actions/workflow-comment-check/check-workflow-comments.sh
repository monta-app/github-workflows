#!/usr/bin/env bash
set -euo pipefail

if [[ "${EVENT_NAME:-}" != pull_request* ]]; then
  echo "No pull request on a ${EVENT_NAME:-unknown} event: nothing to check."
  exit 0
fi

base=$(git merge-base "origin/${BASE_REF:?BASE_REF is not set}" HEAD)

allowed='^#!|^#[[:space:]]*(zizmor:|shellcheck[[:space:]]|yamllint[[:space:]]|yaml-language-server:|nosemgrep|prettier-ignore)'

found=$(
  git diff --unified=0 --no-color --no-ext-diff --diff-filter=AMR "$base" HEAD -- \
    ':(glob).github/workflows/**/*.yml' ':(glob).github/workflows/**/*.yaml' \
    ':(glob)**/action.yml' ':(glob)**/action.yaml' |
    awk -v allowed="$allowed" '
      /^\+\+\+ / { file = substr($0, 7); next }
      /^@@ / { split($3, range, ","); line = substr(range[1], 2) + 0; next }
      /^\+/ {
        text = substr($0, 2)
        sub(/^[[:space:]]+/, "", text)
        if (text ~ /^#/ && text !~ allowed) print file ":" line
        line++
      }
    '
)

if [ -z "$found" ]; then
  echo "No new full-line comments in workflows or actions."
  exit 0
fi

while IFS=: read -r file line; do
  echo "::error file=${file},line=${line},title=Comment in a workflow::Full-line comments aren't allowed in workflows and actions. Put the reason in the commit message or the pull request description."
done <<< "$found"

echo "$(wc -l <<< "$found") new full-line comment(s) in workflows or actions."
exit 1
