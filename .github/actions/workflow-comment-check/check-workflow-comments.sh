#!/usr/bin/env bash
set -euo pipefail

if [[ "${EVENT_NAME:-}" != pull_request* ]]; then
  echo "No pull request on a ${EVENT_NAME:-unknown} event: nothing to check."
  exit 0
fi

base=$(git merge-base "origin/${BASE_REF:?BASE_REF is not set}" HEAD)

allowed='^#!|^#[[:space:]]*(zizmor:|shellcheck[[:space:]]|yamllint[[:space:]]|yaml-language-server:|renovate:|nosemgrep|prettier-ignore)'

added=$(
  git diff --unified=0 --no-color --no-ext-diff --diff-filter=AMR "$base" HEAD -- \
    ':(glob).github/workflows/**/*.yml' ':(glob).github/workflows/**/*.yaml' \
    ':(glob)**/action.yml' ':(glob)**/action.yaml' |
    awk '
      /^\+\+\+ / { file = substr($0, 7); next }
      /^@@ / { split($3, range, ","); line = substr(range[1], 2) + 0; next }
      /^\+/ { print file "\t" line; line++ }
    '
)

found=""
if [ -n "$added" ]; then
  found=$(
    cut -f1 <<< "$added" | sort -u | while IFS= read -r file; do
      lines=$(awk -F'\t' -v f="$file" '$1 == f { print $2 }' <<< "$added" | tr '\n' ' ')
      awk -v file="$file" -v lines="$lines" -v allowed="$allowed" -v q="'" '
        BEGIN {
          n = split(lines, l, " ")
          for (i = 1; i <= n; i++) want[l[i]] = 1
          block = "^[[:space:]]*(-[[:space:]]+)?[A-Za-z0-9_.-]+:[[:space:]]*[|>][-+0-9]*[[:space:]]*$"
          opener = "(^|[[:space:]])<<-?[[:space:]]*[\"" q "]?[A-Za-z_][A-Za-z0-9_]*"
          strip = "^[[:space:]]*<<-?[[:space:]]*[\"" q "]?"
          bindent = -1
        }
        function flag(text) {
          if ((NR in want) && text !~ allowed) print file ":" NR
        }
        {
          text = $0
          sub(/^[[:space:]]+/, "", text)
          indent = length($0) - length(text)
          if (bindent >= 0 && text != "" && indent <= bindent) {
            bindent = -1
            delim = ""
          }
          if (bindent >= 0) {
            if (!shell) next
            if (delim != "") {
              sub(/[[:space:]]+$/, "", text)
              if (text == delim) delim = ""
              next
            }
            if (text ~ /^#/) { flag(text); next }
            if (match($0, opener)) {
              delim = substr($0, RSTART, RLENGTH)
              sub(strip, "", delim)
            }
            next
          }
          if (text ~ /^#/) { flag(text); next }
          if ($0 ~ block) {
            key = text
            sub(/^-[[:space:]]+/, "", key)
            sub(/:.*/, "", key)
            bindent = indent
            shell = (key == "run")
            delim = ""
          }
        }
      ' "$file"
    done
  )
fi

if [ -z "$found" ]; then
  echo "No new full-line comments in workflows or actions."
  exit 0
fi

while IFS=: read -r file line; do
  echo "::error file=${file},line=${line},title=Comment in a workflow::Full-line comments aren't allowed in workflows and actions. Put the reason in the commit message or the pull request description."
done <<< "$found"

echo "$(wc -l <<< "$found") new full-line comment(s) in workflows or actions."
exit 1
