# Workflow Comment Check Action

A composite action that fails a pull request when it adds a full-line comment to a GitHub workflow (`.github/workflows/**/*.yml` or `.yaml`) or an action (`action.yml` or `action.yaml` anywhere). Comments make these files harder to read, and the reason for a change belongs in its commit message or pull request description.

It checks only the lines the pull request adds, against the merge base with its base branch, so comments already on the base branch don't fail it. Each new comment shows as an error annotation on its line.

## What counts

A line whose first non-blank character is `#` fails, in YAML and inside `run:` scripts alike. These pass:

- Trailing comments, such as the version on a pinned action: `uses: actions/checkout@<sha> # v6`.
- Directives other tools read: `# zizmor: ignore[...]`, `# shellcheck ...`, `# yamllint ...`, `# yaml-language-server: ...`, `# renovate: ...`, `# nosemgrep`, `# prettier-ignore`.
- Shebangs: `#!/usr/bin/env bash`.
- Text that isn't a comment: lines inside a YAML text block other than `run:` (such as a comment `body: |`, where `## Summary` is a Markdown heading), and lines inside a heredoc (`<<EOF` … `EOF`) in a `run:` script. GitHub's multiline output syntax, `echo 'body<<EOF' >> "$GITHUB_OUTPUT"`, isn't a heredoc, so comments after it still fail.

## Usage

The checkout needs the full history (`fetch-depth: 0`) to find the merge base. The reusable workflow does that for you:

```yaml
name: Workflow Comment Check

on:
  pull_request:

permissions: {}

jobs:
  workflow-comment-check:
    uses: monta-app/github-workflows/.github/workflows/workflow-comment-check.yml@main
    permissions:
      contents: read
```

On an event with no pull request, such as a `merge_group` or a `zipper/train/**` push, it passes without checking, so a required check still reports.

## Tests

```bash
bash .github/actions/workflow-comment-check/test/test-check-workflow-comments.sh
```
