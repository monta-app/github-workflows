#!/usr/bin/env bash
# Tests bump_image_tags from component-deploy-v2.yml with the yq on PATH.
#   bash test/test-bump-image-tags.sh
# yq before 4.54 reports line numbers short by every line above a file's first
# key (comments, blank lines, ---), which made the bump skip the wrong line and
# rewrite a tailscale proxy's tag (infra-portal, 2026-12-11). CI runs this with
# the runner's yq and with 4.52.1.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

awk '/^ *bump_image_tags\(\) \{$/ { p = 1 } p { print } p && /^ *\}$/ { exit }' \
  "$ROOT/.github/workflows/component-deploy-v2.yml" > "$WORK/bump.sh"
grep -q 'bump_image_tags' "$WORK/bump.sh" || { echo "bump_image_tags not found in component-deploy-v2.yml"; exit 1; }
# shellcheck source=/dev/null
source "$WORK/bump.sh"
echo "yq: $(yq --version)"

export APP_REPOSITORY=svc-internal IMAGE_TAG=newsha
pass=0; failed=0

tags() { grep -E '^[[:space:]]*tag:' "$1" | sed -E 's/^[[:space:]]*tag: //' | tr '\n' ' ' | sed 's/ $//'; }

# expect <name> <want tags after the bump, in file order> <file content>
expect() {
  local name=$1 want=$2 got
  printf '%b' "$3" > "$WORK/values.yaml"
  if ! bump_image_tags "$WORK/values.yaml" > "$WORK/out" 2>&1; then
    got="error: $(cat "$WORK/out")"
  else
    got=$(tags "$WORK/values.yaml")
  fi
  if [ "$got" = "$want" ]; then pass=$((pass + 1)); else failed=$((failed + 1)); echo "FAIL: $name: want '$want', got '$got'"; fi
}

proxy='tailscaleProxy:\n  image:\n    repository: 1.dkr.ecr.eu-west-1.amazonaws.com/docker/tailscale/tailscale\n    tag: latest\n'
app='kotlin:\n  image:\n    repository: 1.dkr.ecr.eu-west-1.amazonaws.com/svc-internal\n    tag: oldsha\n'

expect 'proxy first' 'latest newsha' "$proxy$app"
expect 'app first' 'newsha latest' "$app$proxy"
expect 'comment above the first key' 'latest newsha' "# one\n# two\n# three\n# four\n# five\n$proxy$app"
expect 'comment and blank line above the first key' 'latest newsha' "# one\n\n$proxy$app"
expect 'blank lines above the first key' 'latest newsha' "\n\n\n$proxy$app"
expect 'document start and comment above the first key' 'latest newsha' "---\n# one\n$proxy$app"
expect 'comments inside the file' 'latest newsha' "a: 1\n# one\n# two\n$proxy# three\n$app"
expect 'comment inside the proxy block' 'latest newsha' "# head\ntailscaleProxy:\n  image:\n    repository: x/docker/tailscale/tailscale\n    # why latest\n    tag: latest\n$app"
expect 'no block names the service repository' 'newsha newsha' "# head\n$proxy${app//svc-internal/other}"
expect 'a tag without a repository still moves' 'newsha latest newsha' "# head\nglobal:\n  tag: oldsha\n$proxy$app"

real_yq=$(command -v yq)
yq() { if [[ "$1" == *'.tag | line'* ]]; then "$real_yq" "$@" | awk '{ print $1 + 1 }'; else "$real_yq" "$@"; fi; }
expect 'a skip line that is not a tag line stops the bump' "error: ::error::$WORK/values.yaml line 5 should be the tag of an image block for a repository other than svc-internal, but it isn't a tag: line. Stopping rather than give that image the service's tag." "$proxy\n$app"
unset -f yq

echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
