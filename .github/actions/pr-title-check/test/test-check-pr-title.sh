#!/usr/bin/env bash
# Tests check-pr-title.sh against the titles Monta's pull requests use.
#   bash .github/actions/pr-title-check/test/test-check-pr-title.sh
set -uo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/check-pr-title.sh"

pass=0; failed=0
# expect <pass|fail> <title> [author] [event]
expect() {
  local want="$1" title="$2" author="${3:-someone}" event="${4:-pull_request}" got
  if EVENT_NAME="$event" PR_TITLE="$title" PR_AUTHOR="$author" bash "$SCRIPT" > /dev/null 2>&1; then got=pass; else got=fail; fi
  if [ "$got" = "$want" ]; then pass=$((pass + 1)); else failed=$((failed + 1)); echo "FAIL: '$title' by $author on $event: want $want, got $got"; fi
}

# Conventional Commits with a key or NOJIRA at the end.
expect pass 'feat(hub): add the site map [WEB-123]'
expect pass 'fix: crash on login [DX-567]'
expect pass 'fix(charges): load every charge an eager load names, not the first 10 [NOJIRA]'
expect pass 'chore: rename CLAUDE.md to AGENTS.md [NOJIRA]'
expect pass 'feat(Portal2-Api): add a vehicle integration [SERVER-123]'
expect pass 'refactor!: change the API response format [SF-78]'
expect pass 'feat(api)!: drop v1 [IMP-2194]'
expect pass 'feat(app-ui): add a dashboard (WEB-1) [WEB-123]'
expect pass 'fix: trailing space [WEB-123]  '
expect pass '[staging] fix: update the database timeout [OPS-9]'
expect pass 'chore(deps-dev): bump cross-spawn [NOJIRA]'
expect pass 'feat(ocpp16): brand flag [BIZOPS-3433]'
expect pass 'perf(ocpp_1.6): faster lookups [A2-1]'
expect pass 'fix(flag): clear a blank link [NO-JIRA]'

# Every type any repo allowed before.
for t in build bugfix chore ci deps docs feat feature fix hotfix ignore perf refactor release revert style task test; do
  expect pass "$t: something [NOJIRA]"
done

# GitHub's Revert button keeps the original title's key.
expect pass 'Revert "feat(hub): add the site map [WEB-123]"'
expect pass 'Revert "Revert "fix: x [WEB-1]""'
expect fail 'Revert "feat(hub): add the site map"'

# No Jira key at the end.
expect fail 'feat(hub): add the site map'
expect fail 'feat(app-ui): add a dashboard (WEB-123)'
expect fail 'feat: [WEB-123] key not at the end'
expect fail 'chore: clean up unused files'
expect fail 'fix: lowercase key [web-123]'
expect fail 'fix: lowercase escape [nojira]'
expect fail 'fix: lowercase escape [no-jira]'
expect fail 'fix: no brackets WEB-123'
expect fail 'fix: nojira in words only'

# Not a Conventional Commit.
expect fail 'Add new feature [WEB-1]'
expect fail 'feat Add authentication [WEB-1]'
expect fail 'FEAT: add a feature [WEB-1]'
expect fail 'feat():add a feature [WEB-1]'
expect fail 'feat:add a feature [WEB-1]'
expect fail 'nonsense: whatever [WEB-1]'
expect fail ''

# Bots need no key, but still a valid title.
expect pass 'chore(deps): update actions/checkout action to v7' 'monta-renovate[bot]'
expect pass 'fix(deps): update dependency alice to v2' 'renovate[bot]'
expect pass 'chore(deps-dev): bump cross-spawn from 7.0.6 to 7.1.2' 'dependabot[bot]'
expect pass 'Lokalise: Translations update' 'monta-app-bot[bot]'
expect fail 'update everything' 'renovate[bot]'
expect fail 'feat(hub): something' 'monta-factory[bot]'

# Merge-train pushes have no title to check.
expect pass '' '' push

echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
