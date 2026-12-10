#!/usr/bin/env bash
set -uo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/check-workflow-comments.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

git init -q -b main "$work/upstream"
mkdir -p "$work/upstream/.github/workflows"
cat > "$work/upstream/.github/workflows/ci.yml" <<'EOF'
name: CI
# An old comment already on main.
on: push
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - run: echo hi
EOF
git -C "$work/upstream" add -A
git -C "$work/upstream" commit -qm base

pass=0; failed=0
expect() {
  local want="$1" description="$2" path="$3" content="$4" event="${5:-pull_request}" got repo
  repo="$work/case-$((pass + failed))"
  git clone -q "$work/upstream" "$repo"
  mkdir -p "$repo/$(dirname "$path")"
  printf '%s\n' "$content" > "$repo/$path"
  git -C "$repo" add -A
  git -C "$repo" commit -qm change
  if (cd "$repo" && EVENT_NAME="$event" BASE_REF=main bash "$SCRIPT" > "$repo.out" 2>&1); then got=pass; else got=fail; fi
  if [ "$got" = "$want" ]; then pass=$((pass + 1)); else failed=$((failed + 1)); echo "FAIL: $description: want $want, got $got"; cat "$repo.out"; fi
}

ci_with() {
  printf 'name: CI\n# An old comment already on main.\non: push\njobs:\n  build:\n    runs-on: ubuntu-latest\n    steps:\n%s\n' "$1"
}

expect pass 'an old comment left as it is' .github/workflows/ci.yml "$(ci_with '      - run: echo changed')"
expect pass 'a pinned action with its version' .github/workflows/ci.yml "$(ci_with '      - uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803 # v6')"
expect pass 'a trailing comment' .github/workflows/ci.yml "$(ci_with '      - run: echo hi # why')"
expect pass 'a zizmor ignore' .github/workflows/ci.yml "$(ci_with '      # zizmor: ignore[template-injection]
      - run: echo hi')"
expect pass 'a shellcheck directive in a run block' .github/workflows/ci.yml "$(ci_with '      - run: |
          # shellcheck disable=SC2086
          echo hi')"
expect pass 'a shebang in a run block' .github/workflows/ci.yml "$(ci_with '      - run: |
          #!/usr/bin/env bash
          echo hi')"
expect pass 'a renovate version hint' .github/actions/thing/action.yml "name: Thing
runs:
  using: composite
  steps:
    - run: |
        # renovate: datasource=github-releases depName=detekt/detekt
        DETEKT_VERSION=1.23.8
      shell: bash"
expect pass 'a yaml-language-server schema' .github/workflows/new.yml "# yaml-language-server: \$schema=https://json.schemastore.org/github-workflow.json
name: New"
expect pass 'a comment outside workflows and actions' .github/dependabot.yml '# A comment in dependabot config.
version: 2'
expect pass 'a push event, with nothing to check' .github/workflows/ci.yml "$(ci_with '      # Why this step exists.')" push
expect pass 'a merge group, with nothing to check' .github/workflows/ci.yml "$(ci_with '      # Why this step exists.')" merge_group

expect pass 'a heading inside a heredoc' .github/workflows/ci.yml "$(ci_with '      - run: |
          cat <<EOF > body.md
          ## Summary
          # Title
          EOF')"
expect pass 'a heading inside a quoted, dashed heredoc' .github/workflows/ci.yml "$(ci_with "      - run: |
          cat <<-'BODY'
          ## Summary
          BODY")"
expect pass 'a heading inside a double-quoted heredoc' .github/workflows/ci.yml "$(ci_with '      - run: |
          cat << "END_OF_BODY"
          ### Findings
          END_OF_BODY')"

expect fail 'a comment after a heredoc ends' .github/workflows/ci.yml "$(ci_with '      - run: |
          cat <<EOF
          ## Summary
          EOF
          # Explain the next command.
          echo hi')"
expect fail 'a comment after a here-string' .github/workflows/ci.yml "$(ci_with "      - run: |
          grep x <<< \"\$Y\"
          # Explain the grep.
          echo hi")"
expect fail 'a comment after a bit shift' .github/workflows/ci.yml "$(ci_with "      - run: |
          echo \$((1<<2))
          # Explain the shift.
          echo hi")"
expect pass 'a heading in a text block' .github/workflows/ci.yml "$(ci_with '      - uses: peter-evans/create-or-update-comment@e8674b075228eee787fea43ef493e45ece1004c9 # v5
        with:
          body: |
            ## Previews

            # Title
      - run: echo hi')"
expect fail 'a comment after a text block ends' .github/workflows/ci.yml "$(ci_with '      - uses: peter-evans/create-or-update-comment@e8674b075228eee787fea43ef493e45ece1004c9 # v5
        with:
          body: |
            ## Previews
      # Why the next step exists.
      - run: echo hi')"
expect fail 'a comment after a multiline output marker' .github/workflows/ci.yml "$(ci_with "      - run: |
          echo 'body<<EOF' >> \"\$GITHUB_OUTPUT\"
          # Explain the output.
          echo EOF >> \"\$GITHUB_OUTPUT\"")"
expect fail 'a new comment in a workflow' .github/workflows/ci.yml "$(ci_with '      # Why this step exists.
      - run: echo hi')"
expect fail 'a new comment block' .github/workflows/ci.yml "$(ci_with '      # Why this step exists,
      # and more reasons.
      - run: echo hi')"
expect fail 'a comment in a run block' .github/workflows/ci.yml "$(ci_with '      - run: |
          # Explain the command.
          echo hi')"
expect fail 'a comment in a new workflow' .github/workflows/new.yaml '# A new workflow.
name: New'
expect fail 'a comment in a nested workflow folder' .github/workflows/sub/new.yml '# Nested.
name: New'
expect fail 'a comment in a composite action' .github/actions/thing/action.yml "name: Thing
runs:
  using: composite
  steps:
    # Why.
    - run: echo hi
      shell: bash"
expect fail 'a comment in a root action' action.yaml '# Why.
name: Root'
expect fail 'an empty comment' .github/workflows/ci.yml "$(ci_with '      #
      - run: echo hi')"

repo="$work/annotation"
git clone -q "$work/upstream" "$repo"
ci_with '      # Why this step exists.
      - run: echo hi' > "$repo/.github/workflows/ci.yml"
git -C "$repo" commit -qam change
out=$(cd "$repo" && EVENT_NAME=pull_request BASE_REF=main bash "$SCRIPT" 2>&1)
if grep -q '^::error file=.github/workflows/ci.yml,line=8,' <<< "$out"; then pass=$((pass + 1)); else failed=$((failed + 1)); echo "FAIL: annotation names the file and line"; echo "$out"; fi

echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
