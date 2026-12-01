# PR Title Check Action

A composite action that checks a pull request's title is a Conventional Commit that ends with its Jira key, or `[NOJIRA]`, in square brackets. The GitHub for Jira app links a pull request to its issue from the key in its title.

## Usage

As a step, in a job of your own:

```yaml
- name: Check PR Title
  uses: monta-app/github-workflows/.github/actions/pr-title-check@main
```

Or as a job of its own, with the reusable workflow:

```yaml
name: PR Title

on:
  pull_request:
    types: [opened, edited, synchronize, reopened]

permissions: {}

jobs:
  pr-title-check:
    uses: monta-app/github-workflows/.github/workflows/pr-title-check.yml@main
```

`pull-request-kotlin.yml`, `pull-request-react.yml` and `pull-request-bun.yml` already run it.

A repo whose merge train pushes to `zipper/train/**` and requires the check adds that push trigger: on an event with no pull request, the check passes without a title to check, so the required status still reports.

## Title format

```
[optional-env] type(optional-scope)!: description [JIRA-123]
```

- **Env prefix** (optional): `[develop] `, `[development] ` or `[staging] `.
- **Type** (required, lowercase): `build`, `bugfix`, `chore`, `ci`, `deps`, `docs`, `feat`, `feature`, `fix`, `hotfix`, `ignore`, `perf`, `refactor`, `release`, `revert`, `style`, `task` or `test`: every type a Monta repo's own title check allowed.
- **Scope** (optional): anything but parentheses, e.g. `(hub)`, `(Portal2-Api)`, `(deps-dev)`.
- **Breaking change** (optional): `!` before the colon.
- **Description** (required), after `: `.
- **Jira reference** (required on every type): the issue's key, such as `[WEB-123]`, or `[NOJIRA]` (or `[NO-JIRA]`) when there is no ticket, at the end of the title. Trailing spaces are allowed; a key in parentheses, in the description or in the branch name doesn't count.

### Exceptions

- Pull requests opened by `renovate[bot]`, `monta-renovate[bot]`, `dependabot[bot]` and `monta-app-bot[bot]` need no Jira reference, but their titles must still be Conventional Commits.
- `Lokalise: Translations update`, the title the app repo's translations bot gives its pull requests, counts as a valid format; since that bot needs no key, its pull requests pass as they are.
- GitHub's Revert button titles a revert `Revert "<original title>"`: it passes when the original title ends with a Jira reference.

## Valid examples

- `feat(hub): add the site map [WEB-123]`
- `fix: crash on login [NOJIRA]`
- `refactor!: change the API response format [SF-78]`
- `[staging] fix: update the database timeout [OPS-9]`
- `Revert "feat(hub): add the site map [WEB-123]"`

## Invalid examples

- `feat(hub): add the site map` (no Jira reference)
- `feat(app-ui): add a dashboard (WEB-123)` (key in parentheses)
- `feat: [WEB-123] add a dashboard` (key not at the end)
- `fix: crash on login [nojira]` (`NOJIRA` must be uppercase)
- `Add new feature [WEB-1]` (no type)
- `FEAT: add a feature [WEB-1]` (type must be lowercase)
- `feat():add a feature [WEB-1]` (empty scope, no space after the colon)

## Tests

```bash
bash .github/actions/pr-title-check/test/test-check-pr-title.sh
```
