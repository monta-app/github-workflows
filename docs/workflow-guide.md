# GitHub Workflows Documentation Guide

This guide provides a comprehensive overview of all reusable GitHub workflows in this repository. Each workflow is designed to be called from your repository's workflows to standardize CI/CD processes across projects.

## Table of Contents

1. [Allow Deploys](#allow-deploys)
2. [Block Deploys](#block-deploys)
3. [Component Build](#component-build)
4. [Component Deploy](#component-deploy)
5. [Component Initialize](#component-initialize)
6. [Component Test (Kotlin)](#component-test-kotlin)
7. [Deploy Kotlin](#deploy-kotlin)
8. [Deploy Kotlin V2 (Service Repo)](#deploy-kotlin-v2-service-repo)
9. [Gradle Dependency Submission](#gradle-dependency-submission)
10. [pnpm Dependency Submission](#pnpm-dependency-submission)
11. [Publish Tech Docs](#publish-tech-docs)
12. [Pull Request Kotlin](#pull-request-kotlin)
13. [Pull Request React (Bun)](#pull-request-react-bun)
14. [Pull Request React (pnpm)](#pull-request-react-pnpm)
15. [Rollback](#rollback)
16. [SonarCloud Analysis](#sonarcloud-analysis)
17. [Track Pending Release](#track-pending-release)
18. [PR Digest](#pr-digest)
19. [Terraform](#terraform)
20. [zizmor](#zizmor)
21. [PR Title Check](#pr-title-check)
22. [Workflow Comment Check](#workflow-comment-check)

---

## Allow Deploys

**File:** `allow-deploys.yml`  
**Purpose:** Enables a specified workflow to allow deployments to proceed.

### What it does:
1. Enables the specified workflow using GitHub CLI
2. Useful for re-enabling deployment workflows after they've been blocked

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `workflow` | Yes | - | Workflow (filename or name) to allow, e.g. "deploy-production.yml" |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `ADMIN_PAT` | Yes | GitHub PAT with workflow permissions |

### Example Usage:
```yaml
jobs:
  allow-deploys:
    uses: monta-app/github-workflows/.github/workflows/allow-deploys.yml@main
    with:
      workflow: "deploy-production.yml"
    secrets:
      ADMIN_PAT: ${{ secrets.PAT }}
```

---

## Block Deploys

**File:** `block-deploys.yml`  
**Purpose:** Disables a specified workflow and cancels any in-progress jobs to prevent deployments.

### What it does:
1. Disables the specified workflow using GitHub CLI
2. Waits for any in-progress jobs to start
3. Cancels all in-progress jobs for the specified workflow
4. Useful for preventing deployments during incidents or maintenance

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `workflow` | Yes | - | Workflow (filename or name) to block, e.g. "deploy-production.yml" |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `ADMIN_PAT` | Yes | GitHub PAT with workflow permissions |

### Example Usage:
```yaml
jobs:
  block-deploys:
    uses: monta-app/github-workflows/.github/workflows/block-deploys.yml@main
    with:
      workflow: "deploy-production.yml"
    secrets:
      ADMIN_PAT: ${{ secrets.PAT }}
```

---

## Component Build

**File:** `component-build.yml`  
**Purpose:** Builds an ARM64 Docker image and pushes it to Amazon ECR.

### What it does:
1. Updates Slack with build progress
2. Builds a single-platform ARM64 Docker image
3. Pushes the image to ECR tagged with the commit SHA and `latest`
4. Notifies Slack of build completion

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `stage` | Yes | - | Deployment stage: "dev", "staging", or "production" |
| `service-name` | Yes | - | Display name (e.g., "OCPP Service") |
| `service-emoji` | Yes | - | Emoji for Slack notifications |
| `service-identifier` | Yes | - | Service identifier (e.g., "ocpp", "vehicle") |
| `runner-size` | No | "normal" | Runner size: "normal" or "large" |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos, never used in public repos. Builds with docker buildx and the ECR registry layer cache. Dockerfile `RUN --mount=type=cache` contents (e.g. `/root/.gradle`) are kept between builds: in S3 when the `GH_ACTION_*` secrets are passed, the GitHub cache otherwise. |
| `region` | No | "eu-west-1" | AWS region |
| `docker-file-name` | No | "Dockerfile" | Dockerfile name |
| `additional-build-args` | No | - | Additional Docker build arguments |
| `ecr-repository-name` | No | - | Custom ECR repository name |
| `slack-message-id` | No | - | Existing Slack message ID to update |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `AWS_ACCOUNT_ID` | Yes | AWS account ID |
| `SLACK_APP_TOKEN` | Yes | Slack app token |
| `GHL_USERNAME` | No | GitHub username (required for Kotlin) |
| `GHL_PASSWORD` | No | GitHub token (required for Kotlin) |
| `SENTRY_AUTH_TOKEN` | No | Sentry authentication token |
| `AWS_CDN_ACCESS_KEY_ID` | No | CDN access key ID |
| `AWS_CDN_SECRET_ACCESS_KEY` | No | CDN secret access key |

### Outputs:
- `image-tag`: The SHA tag of the built image

### Example Usage:
```yaml
jobs:
  build:
    uses: monta-app/github-workflows/.github/workflows/component-build.yml@main
    with:
      stage: "staging"
      service-name: "Vehicle Service"
      service-emoji: "🚗"
      service-identifier: "vehicle"
    secrets:
      AWS_ACCOUNT_ID: ${{ secrets.AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
```

---

## Component Deploy

**File:** `component-deploy.yml`  
**Purpose:** Deploys a service by updating Kubernetes manifests in the kube-manifests repository.

### What it does:
1. Updates Slack with deployment progress
2. Checks out the kube-manifests repository
3. Updates image tag and metadata in values.yaml
4. Updates deployment history in config.yaml
5. Commits and pushes changes to trigger ArgoCD deployment
6. Notifies Slack of deployment status

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `stage` | Yes | - | Deployment stage: "dev", "staging", or "production" |
| `service-name` | Yes | - | Display name (e.g., "OCPP Service") |
| `service-emoji` | Yes | - | Emoji for Slack notifications |
| `service-identifier` | Yes | - | Service identifier (e.g., "ocpp", "vehicle") |
| `image-tag` | Yes | - | Docker image tag to deploy |
| `slack-message-id` | No | - | Existing Slack message ID to update |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `MANIFEST_REPO_PAT` | Yes | GitHub PAT for kube-manifests repo |
| `SLACK_APP_TOKEN` | Yes | Slack app token |

### Outputs:
- `slack-message-id`: Slack message ID for updates

### Example Usage:
```yaml
jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/component-deploy.yml@main
    with:
      stage: "production"
      service-name: "Payment Service"
      service-emoji: "💳"
      service-identifier: "payment"
      image-tag: "abc123def456"
    secrets:
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
```

---

## Component Initialize

**File:** `component-initialize.yml`  
**Purpose:** Initializes the CI/CD pipeline by creating a Slack notification message.

### What it does:
1. Creates an initial Slack message for tracking pipeline progress
2. Returns the message ID for subsequent workflow updates

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `service-name` | Yes | - | Display name (e.g., "OCPP Service") |
| `service-emoji` | Yes | - | Emoji for Slack notifications |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `SLACK_APP_TOKEN` | Yes | Slack app token |

### Outputs:
- `slack-message-id`: Slack message ID for updates
- `slack-channel-id`: Slack channel ID

### Example Usage:
```yaml
jobs:
  init:
    uses: monta-app/github-workflows/.github/workflows/component-initialize.yml@main
    with:
      service-name: "User Service"
      service-emoji: "👤"
    secrets:
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
```

---

## Component Test (Kotlin)

**File:** `component-test-kotlin.yml`  
**Purpose:** Runs tests for Kotlin projects with Gradle.

### What it does:
1. Sets up Java environment
2. Runs Gradle tests
3. Uploads test results as artifacts
4. Updates Slack with test status

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | - | Runner size for the job |
| `use-arc-runners` | No | false | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`). Set `java-version` to the Gradle toolchain: the ARC image has no preinstalled JDK. |
| `service-name` | No | - | Display name for Slack |
| `service-emoji` | No | - | Emoji for Slack |
| `gradle-module` | No | - | Gradle module name |
| `java-version` | No | "21" | Java version |
| `slack-message-id` | No | - | Slack message ID to update |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `GHL_USERNAME` | Yes | GitHub username |
| `GHL_PASSWORD` | Yes | GitHub token |
| `SLACK_APP_TOKEN` | Yes | Slack app token |

### Example Usage:
```yaml
jobs:
  test:
    uses: monta-app/github-workflows/.github/workflows/component-test-kotlin.yml@main
    with:
      java-version: "21"
      service-name: "API Service"
      service-emoji: "🔌"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
```

---

## Component Test (Python)

**File:** `component-test-python.yml`  
**Purpose:** Runs tests for Python projects using pytest with uv.

### What it does:
1. Sets up Python environment
2. Optionally starts Docker Compose services if `docker-compose-path` is provided
3. Waits for Docker containers to be healthy
4. Creates .env file from `TEST_ENV_FILE` secret if provided
5. Installs uv for fast dependency management
6. Runs `uv sync` to install dependencies from `pyproject.toml`
7. Executes pytest with HTML and JUnit reports
8. Uploads test results as artifacts
9. Updates Slack with test status

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | - | Runner size for the job |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos and never used in public repos, which run on `ubuntu-24.04-arm`. Set to `false` to use the GitHub-hosted `linux-arm64` runners. |
| `service-name` | No | - | Display name for Slack |
| `service-emoji` | No | - | Emoji for Slack |
| `python-version` | No | "3.13" | Python version |
| `test-directory` | No | "tests" | Directory containing test files |
| `pytest-args` | No | "" | Additional pytest arguments |
| `docker-compose-path` | No | - | File path of the docker compose file |
| `slack-message-id` | No | - | Slack message ID to update |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `SLACK_APP_TOKEN` | Yes | Slack app token |
| `TEST_ENV_FILE` | No | Environment variables for tests in .env format |

### Requirements:
- Project must use `pyproject.toml` for dependency management
- Test dependencies should be included in dev dependencies

### Example Usage:
```yaml
jobs:
  test:
    uses: monta-app/github-workflows/.github/workflows/component-test-python.yml@main
    with:
      python-version: "3.13"
      test-directory: "tests"
      service-name: "ML Service"
      service-emoji: "🤖"
    secrets:
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      TEST_ENV_FILE: ${{ secrets.TEST_ENV_FILE }}
```

---

## Deploy Kotlin

**File:** `deploy-kotlin.yml`  
**Purpose:** Complete CI/CD pipeline for Kotlin services including testing, building Docker images, and deploying to Kubernetes.

### What it does:
1. **Create Release Tag** (optional): Creates a release tag when triggered via workflow_dispatch and `enable-release-tag` is true
2. **Initialize**: Sets up Slack notifications for the deployment process
3. **Test**: Runs unit tests and validates code quality
4. **Build**: Builds an ARM64 Docker image and pushes to ECR
5. **Deploy**: Updates Kubernetes manifests for deployment
6. **Create Changelog** (optional): Generates and publishes changelog to Slack and GitHub releases

### Job Execution Flow:
The workflow uses conditional execution to ensure proper handling of optional features:
- **Create Release Tag**: Only runs when `enable-release-tag: true` AND triggered via `workflow_dispatch`
- **Initialize**: Always runs if release tag job succeeded or was skipped
- **Test & Build**: Run in parallel after Initialize succeeds, using `if: always()` to handle skipped dependencies
- **Deploy**: Only runs when ALL required jobs (Initialize, Test, Build) succeed
- **Create Changelog**: Only runs when `enable-changelog: true` AND Deploy succeeds

This conditional logic ensures the workflow continues properly even when optional features are disabled.

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size: "normal" or "large" |
| `use-arc-runners` | No | true | Run the test, image build and service profile jobs on the self-hosted ARC arm64 runners (the service profile job always uses `arc-arm64-4cpu-12gb`); the default in private repos (never used in public repos); set to `false` to use the GitHub-hosted `linux-arm64` runners. Set `java-version` to the Gradle toolchain: the ARC image has no preinstalled JDK. |
| `stage` | Yes | - | Deployment stage: "dev", "staging", or "production" |
| `service-name` | Yes | - | Human-readable service name (e.g., "Charging Service") |
| `service-emoji` | Yes | - | Emoji to identify the service in Slack notifications |
| `service-identifier` | Yes | - | Service identifier for ECR and Kubernetes (e.g., "charging") |
| `gradle-module` | No | - | Gradle module name for multi-module projects |
| `java-version` | No | "21" | Java version to use |
| `gradle-args` | No | "--no-daemon --parallel" | Additional Gradle arguments |
| `region` | No | "eu-west-1" | AWS region for deployment |
| `docker-file-name` | No | "Dockerfile" | Name of the Dockerfile to build |
| `additional-build-args` | No | - | Additional Docker build arguments |
| `ecr-repository-name` | No | - | Override ECR repository name |
| `enable-release-tag` | No | false | Enable automatic release tag creation on workflow_dispatch |
| `release-tag-prefix` | No | '' | Optional prefix for release tag names. If provided, creates tags like 'prefix-YYYY-MM-DD-HH-MM' |
| `enable-changelog` | No | false | Enable changelog generation after deployment |
| `changelog-tag-pattern` | No | - | Regex pattern for matching tag patterns (group 1 should match version) - example: processor-(.*) |
| `changelog-path-exclude-pattern` | No | - | Regex pattern for excluding file paths from changelog - example: ^gateway/ |
| `changelog-monitoring-urls` | No | - | Comma-separated list of dashboard/monitoring URLs for the release notification - example: Grafana\|https://grafana.monta.app/d/my-service,Sentry\|https://sentry.io/my-service |
| `changelog-release-notify-channel` | No | - | Slack channel ID or name to post a release notification to, tagging PR authors/co-authors/approvers. Independent of `enable-changelog` - setting this is what enables the notification |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `GHL_USERNAME` | Yes | GitHub username for Gradle dependencies |
| `GHL_PASSWORD` | Yes | GitHub token for Gradle dependencies |
| `AWS_ACCOUNT_ID` | Yes | AWS Account ID for ECR and deployment |
| `SLACK_APP_TOKEN` | Yes | Slack token for notifications |
| `MANIFEST_REPO_PAT` | Yes | GitHub PAT for updating kube-manifests |
| `SENTRY_AUTH_TOKEN` | No | Sentry authentication token |
| `TAILSCALE_AUTHKEY` | No | Unused, and safe to drop from your `secrets:` block. The changelog job reaches the identity service over cluster DNS now (see below); the input is only still declared so callers that pass it explicitly don't fail at startup |
| `AWS_CDN_ACCESS_KEY_ID` | No | CDN access key for S3 access |
| `AWS_CDN_SECRET_ACCESS_KEY` | No | CDN secret key for S3 access |

**Tagging contributors in the release notification:** the notification tags PR authors, co-authors and approvers with real Slack mentions. Resolving a GitHub login to a Slack user goes through an internal identity service, so the URL is *not* in the workflow - set it as a repo/org **variable** `CHANGELOG_IDENTITY_RESOLVE_URL` (full endpoint URL) and set `changelog-release-notify-channel`; nothing else is needed. In a private repo the changelog job runs on an ARC runner inside the same cluster as the service, so it reaches it over cluster DNS. A public repo runs on a GitHub-hosted runner, where that name doesn't resolve - the job still succeeds and the CLI falls back to less reliable GitHub-profile-email lookups.

### Example Usage:

#### Basic Deployment:
```yaml
name: Deploy to Production
on:
  push:
    branches: [main]

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-kotlin.yml@main
    with:
      stage: "production"
      service-name: "Charging Service"
      service-emoji: "⚡"
      service-identifier: "charging"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      AWS_ACCOUNT_ID: ${{ secrets.PRODUCTION_AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
```

#### With Release Management:
```yaml
name: Deploy Production with Release
on:
  push:
    tags: ['*']
  workflow_dispatch:

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-kotlin.yml@main
    with:
      stage: "production"
      runner-size: "large"
      service-name: "Charging Service"
      service-emoji: "⚡"
      service-identifier: "charging"
      gradle-module: "charging-service"
      enable-release-tag: true    # Creates tag on manual trigger
      enable-changelog: true      # Generates changelog after deploy
      # Optional: Prefix for release tags
      release-tag-prefix: "charging"  # Creates tags like 'charging-2024-01-15-14-30'
      # Optional: Filter changelog by tag pattern (e.g., for monorepo)
      changelog-tag-pattern: "charging-(.*)"
      # Optional: Exclude paths from changelog (e.g., other services)
      changelog-path-exclude-pattern: "^(payment|vehicle)/"
      # Optional: Release notification with dashboard links, tagging contributors
      changelog-release-notify-channel: "#charging-releases"
      changelog-monitoring-urls: "Grafana|https://grafana.monta.app/d/charging,Sentry|https://sentry.io/charging"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      AWS_ACCOUNT_ID: ${{ secrets.PRODUCTION_AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
      SENTRY_AUTH_TOKEN: ${{ secrets.SENTRY_AUTH_TOKEN }}
```

---

## Deploy Python

**File:** `deploy-python.yml`  
**Purpose:** Complete CI/CD pipeline for Python services (test → build → deploy).

### What it does:
1. Initializes Slack notification
2. Runs Python tests using pytest and uv
3. Builds an ARM64 Docker image
4. Deploys to Kubernetes via manifest updates

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size ("normal" or "large") |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos and never used in public repos, which run on `ubuntu-24.04-arm`. Set to `false` to use the GitHub-hosted `linux-arm64` runners. |
| `stage` | **Yes** | - | Deployment stage (dev/staging/production) |
| `service-name` | **Yes** | - | Service display name |
| `service-emoji` | **Yes** | - | Service emoji |
| `service-identifier` | **Yes** | - | Service identifier for K8s |
| `region` | No | "eu-west-1" | AWS region |
| `docker-file-name` | No | "Dockerfile" | Dockerfile name |
| `additional-build-args` | No | - | Extra Docker build args |
| `ecr-repository-name` | No | - | ECR repository override |
| `docker-compose-path` | No | - | File path of the docker compose file |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `AWS_ACCOUNT_ID` | **Yes** | AWS account for ECR |
| `SLACK_APP_TOKEN` | **Yes** | Slack app token |
| `MANIFEST_REPO_PAT` | **Yes** | GitHub PAT for manifest repo |
| `SENTRY_AUTH_TOKEN` | No | Sentry auth token |
| `AWS_CDN_ACCESS_KEY_ID` | No | CDN access key |
| `AWS_CDN_SECRET_ACCESS_KEY` | No | CDN secret key |
| `TEST_ENV_FILE` | No | Environment variables for tests in .env format |

### Requirements:
- Python project with `pyproject.toml`
- Tests in `tests/` directory (configurable)
- Dockerfile for containerization

### Example Usage:
```yaml
name: Deploy to Production
on:
  push:
    branches: [main]

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-python.yml@main
    with:
      stage: "production"
      service-name: "ML Service"
      service-emoji: "🤖"
      service-identifier: "ml-service"
      region: "eu-west-1"
    secrets:
      AWS_ACCOUNT_ID: ${{ secrets.AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
      TEST_ENV_FILE: ${{ secrets.TEST_ENV_FILE }}
```

---

## Deploy Kotlin V2 (Service Repo)

**File:** `deploy-kotlin-v2.yml`
**Purpose:** Complete CI/CD pipeline for Kotlin services using service repository-based deployment pattern. This workflow follows the v2 pattern where helm values are stored in a separate service repository instead of the central kube-manifests repo.

### What it does:
1. **Initialize**: Sets up Slack notifications for the deployment process
2. **Test**: Runs unit tests and validates code quality (optional, controlled by `run-tests`)
3. **Build**: Builds an ARM64 Docker image and pushes to ECR
4. **Deploy**: Updates helm values in the service repository and syncs with ArgoCD
5. **Update Service Profile** (optional): Generates linkerd service profile from OpenAPI spec
6. **Create Release Tag** (optional): Creates a release tag when `enable-release-tag` is true
7. **Create Changelog** (optional): Generates and publishes changelog to Slack and GitHub releases

### Differences from v1 (`deploy-kotlin.yml`):
- Uses `component-deploy-v2.yml` which updates a separate service repository instead of kube-manifests
- Adds `helm-values-path` input for flexible helm values directory structure
- Adds `repository-name` input to specify the service repository name
- Adds `argocd-app-name` input for custom ArgoCD application naming

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size: "normal" or "large" |
| `use-arc-runners` | No | true | Run the test, image build and service profile jobs on the self-hosted ARC arm64 runners (the service profile job always uses `arc-arm64-4cpu-12gb`); the default in private repos (never used in public repos); set to `false` to use the GitHub-hosted `linux-arm64` runners. Set `java-version` to the Gradle toolchain: the ARC image has no preinstalled JDK. |
| `stage` | Yes | - | Deployment stage: "dev", "staging", or "production" |
| `service-name` | Yes | - | Human-readable service name (e.g., "Charging Service") |
| `service-emoji` | Yes | - | Emoji to identify the service in Slack notifications |
| `service-identifier` | Yes | - | Service identifier for ECR and Kubernetes (e.g., "charging") |
| `gradle-module` | No | - | Gradle module name for multi-module projects |
| `java-version` | No | "21" | Java version to use |
| `gradle-args` | No | "--no-daemon --parallel" | Additional Gradle arguments |
| `region` | No | "eu-west-1" | AWS region for deployment |
| `docker-file-name` | No | "Dockerfile" | Name of the Dockerfile to build |
| `additional-build-args` | No | - | Additional Docker build arguments |
| `ecr-repository-name` | No | `{service-identifier}-{stage}` | ECR repository the image is pushed to. The deploy bumps only the `values.yaml` image tags whose `repository` is this one or unset, so a third-party image (e.g. a tailscale proxy) keeps its own tag |
| `run-tests` | No | true | Run tests before deployment |
| `update-service-profile` | No | true | Generate linkerd service profile from OpenAPI spec |
| `helm-values-path` | No | `helm/{service-identifier}/{stage}/app` | Path to helm values directory in service repo |
| `repository-name` | No | `service-{service-identifier}` | Service repository name override |
| `argocd-server` | No | - | ArgoCD server URL (e.g., argocd.monta.app) |
| `argocd-app-name` | No | `{service-identifier}` | ArgoCD application name prefix (without stage) |
| `argocd-sync-wait-seconds` | No | 300 | Timeout for ArgoCD sync monitoring |
| `argocd-resource-name` | No | `''` | Deployment to judge the ArgoCD wait on instead of the whole app, so an unrelated Degraded resource (e.g. a failed CronJob run) doesn't fail the deploy |
| `git-sha` | No | - | Git SHA to checkout and build from |
| `enable-release-tag` | No | false | Enable automatic release tag creation |
| `release-tag-prefix` | No | '' | Optional prefix for release tag names |
| `enable-changelog` | No | false | Enable changelog generation |
| `changelog-tag-pattern` | No | - | Regex pattern for tag matching (monorepo filtering) |
| `changelog-path-exclude-pattern` | No | - | Regex pattern for excluding paths from changelog |
| `changelog-monitoring-urls` | No | - | Comma-separated list of dashboard/monitoring URLs for the release notification |
| `changelog-release-notify-channel` | No | - | Slack channel to post a release notification to, tagging PR authors/co-authors/approvers. Independent of `enable-changelog` |
| `comment-on-prs` | No | true | Comment on PRs with deployment info |
| `comment-on-jira` | No | true | Comment on JIRA tickets with deployment info |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `GHL_USERNAME` | Yes | GitHub username for Gradle dependencies |
| `GHL_PASSWORD` | Yes | GitHub token for Gradle dependencies |
| `AWS_ACCOUNT_ID` | Yes | AWS Account ID for ECR and deployment |
| `SLACK_APP_TOKEN` | Yes | Slack token for notifications |
| `MANIFEST_REPO_PAT` | Yes | GitHub PAT for updating service repository |
| `SENTRY_AUTH_TOKEN` | No | Sentry authentication token |
| `TAILSCALE_AUTHKEY` | No | Unused, and safe to drop from your `secrets:` block. The changelog job reaches the identity service over cluster DNS now (see below); the input is only still declared so callers that pass it explicitly don't fail at startup |
| `AWS_CDN_ACCESS_KEY_ID` | No | CDN access key for S3 access |
| `AWS_CDN_SECRET_ACCESS_KEY` | No | CDN secret key for S3 access |
| `LOKALISE_TOKEN` | No | Lokalise API token |
| `LOKALISE_PROJECT_ID` | No | Lokalise project ID |
| `JIRA_EMAIL` | No | Email for JIRA API authentication |
| `JIRA_TOKEN` | No | JIRA API token |
| `CHANGELOG_GITHUB_TOKEN` | No | Deprecated and ignored, safe to drop from your `secrets:` block. The changelog job uses the workflow's own `GITHUB_TOKEN` and asks for `contents: write` (the GitHub release) and `pull-requests: write` (the deployment comment on PRs). If your caller sets a `permissions:` block, it must grant both, or the run fails at startup |
| `ARGOCD_TOKEN` | No | ArgoCD authentication token |

**Tagging contributors in the release notification:** the notification tags PR authors, co-authors and approvers with real Slack mentions. Resolving a GitHub login to a Slack user goes through an internal identity service, so the URL is *not* in the workflow - set it as a repo/org **variable** `CHANGELOG_IDENTITY_RESOLVE_URL` (full endpoint URL) and set `changelog-release-notify-channel`; nothing else is needed. In a private repo the changelog job runs on an ARC runner inside the same cluster as the service, so it reaches it over cluster DNS. A public repo runs on a GitHub-hosted runner, where that name doesn't resolve - the job still succeeds and the CLI falls back to less reliable GitHub-profile-email lookups.

### Outputs:
- `slack-message-id`: Slack message ID for notifications
- `stage`: Stage that was deployed to
- `docker-image`: Docker image repository path
- `previous-image-tag`: Previous Docker image tag (for rollback)
- `image-tag`: Deployed Docker image tag
- `deployment-start-time`: ISO 8601 timestamp when deployment started
- `deployment-end-time`: ISO 8601 timestamp when deployment completed
- `deployment-url`: Direct URL to the application in ArgoCD UI

### Example Usage:

#### Basic Deployment with Service Repo:
```yaml
name: Deploy to Production
on:
  push:
    branches: [main]

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-kotlin-v2.yml@main
    with:
      stage: "production"
      service-name: "Payment Service"
      service-emoji: "💳"
      service-identifier: "payment"
      repository-name: "service-payment"  # Service repo with helm values
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      AWS_ACCOUNT_ID: ${{ secrets.PRODUCTION_AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
```

#### With Custom Helm Path and ArgoCD Monitoring:
```yaml
name: Deploy to Staging
on:
  workflow_dispatch:

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-kotlin-v2.yml@main
    with:
      stage: "staging"
      service-name: "Auth Service"
      service-emoji: "🔐"
      service-identifier: "auth"
      repository-name: "service-auth"
      helm-values-path: "infrastructure/helm/staging/app"
      argocd-server: "argocd.monta.app"
      argocd-app-name: "auth"
      java-version: "21"
      gradle-module: "auth-api"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      AWS_ACCOUNT_ID: ${{ secrets.AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
      ARGOCD_TOKEN: ${{ secrets.ARGOCD_TOKEN }}
```

#### Production with Release Management:
```yaml
name: Deploy Production with Release
on:
  push:
    tags: ['*']
  workflow_dispatch:

jobs:
  deploy:
    uses: monta-app/github-workflows/.github/workflows/deploy-kotlin-v2.yml@main
    with:
      stage: "production"
      runner-size: "large"
      service-name: "Gateway Service"
      service-emoji: "🚪"
      service-identifier: "gateway"
      repository-name: "service-gateway"
      enable-release-tag: true
      release-tag-prefix: "gateway"
      enable-changelog: true
      changelog-tag-pattern: "gateway-(.*)"
      # Optional: Release notification with dashboard links, tagging contributors
      changelog-release-notify-channel: "#gateway-releases"
      changelog-monitoring-urls: "Grafana|https://grafana.monta.app/d/gateway"
      argocd-server: "argocd.monta.app"
      comment-on-prs: true
      comment-on-jira: true
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      AWS_ACCOUNT_ID: ${{ secrets.PRODUCTION_AWS_ACCOUNT_ID }}
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
      MANIFEST_REPO_PAT: ${{ secrets.MANIFEST_REPO_PAT }}
      SENTRY_AUTH_TOKEN: ${{ secrets.SENTRY_AUTH_TOKEN }}
      JIRA_EMAIL: ${{ secrets.JIRA_EMAIL }}
      JIRA_TOKEN: ${{ secrets.JIRA_TOKEN }}
      ARGOCD_TOKEN: ${{ secrets.ARGOCD_TOKEN }}
```

### Service Repository Structure:
The service repository should have the following structure:
```
service-{identifier}/
├── helm/
│   ├── {service-identifier}/
│   │   ├── dev/
│   │   │   ├── app/
│   │   │   │   └── values.yaml
│   │   │   └── cluster/
│   │   │       └── config.yaml  # Optional: ArgoCD auto-sync config
│   │   ├── staging/
│   │   │   └── app/
│   │   │       └── values.yaml
│   │   └── production/
│   │       └── app/
│   │           └── values.yaml
└── ...
```

Or with custom path:
```
service-{identifier}/
├── infrastructure/
│   └── helm/
│       ├── dev/
│       │   └── app/
│       │       └── values.yaml
│       └── staging/
│           └── app/
│               └── values.yaml
└── ...
```

### When to Use V2 vs V1:
- **Use V2** (`deploy-kotlin-v2.yml`) when:
  - Helm values should live in the service repository
  - You want tighter coupling between code and infrastructure
  - Each service manages its own deployment configuration

- **Use V1** (`deploy-kotlin.yml`) when:
  - Helm values are centralized in the `kube-manifests` repository
  - You prefer separation of concerns between code and infrastructure
  - Infrastructure team manages all deployment configurations

---

## Gradle Dependency Submission

**File:** `gradle-dependency-submission.yml`  
**Purpose:** Submits a Gradle build's resolved dependencies to GitHub's dependency graph, so Dependabot and the repository's SBOM export cover Gradle. GitHub can't read Gradle builds on its own.

### What it does:
1. Runs only on the default branch, the only branch whose graph GitHub uses (on other refs the jobs are skipped)
2. Checks out the code, sets up Java and restores the Gradle cache (it doesn't save it)
3. Resolves every configuration with `gradle/actions/dependency-submission`, without compiling or running tests, and saves the graph as a workflow artifact named `dependency-graph_gradle-dependency-submission.json` in every repo (30 days)
4. Drops the `repository_url` purl qualifier from every package except GitHub Packages ones, so packages resolved through a proxy of Maven Central (CodeArtifact on ARC) are matched to Maven Central and get its license and advisory data
5. Submits the graph to `/repos/{repo}/dependency-graph/snapshots`

Dependencies resolved only by the configurations matching `dependency-development-configurations` are scoped `development`, the rest `runtime`. The submission itself runs in [`infra-github-workflows-public`](https://github.com/monta-app/infra-github-workflows-public)'s `gradle-dependency-submission.yml`, which this workflow calls with the runner and the S3 cache bucket it picks. That job asks for `contents: write`, so a caller that sets its own `permissions:` must grant it, or the run can't start. `sonar-cloud.yml` calls it when `submit-dependencies` is set.

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (never used in public repos); set to `false` to use the GitHub-hosted `linux-arm64` runners. The Gradle cache is restored from S3 (`monta-github-ci-cache`) when the `GH_ACTION_*` secrets are passed, the GitHub cache otherwise. |
| `java-version` | No | "21" | Java version |
| `dependency-development-configurations` | No | tests and build tooling | Regular expression for the Gradle configurations whose dependencies are scoped `development` (the default matches test, `classpath`, kapt/KSP, annotation-processor, detekt, ktlint and Kover configurations). A dependency also resolved by any other configuration is scoped `runtime`. |
| `best-effort` | No | false | When true, a failure to generate or submit the graph doesn't fail the job |
| `build-root-directory` | No | repository root | Folder of the Gradle build, relative to the repository root, for a repo whose build isn't at the root |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `GH_ACTION_ACCESS_KEY_ID` | No | AWS access key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GH_ACTION_SECRET_ACCESS_KEY` | No | AWS secret key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GHL_USERNAME` | No | GitHub username, for builds that resolve packages from GitHub Packages |
| `GHL_PASSWORD` | No | GitHub token, for builds that resolve packages from GitHub Packages |

### Example Usage:
```yaml
on:
  push:
    branches:
      - main

jobs:
  dependencies:
    uses: monta-app/github-workflows/.github/workflows/gradle-dependency-submission.yml@main
    with:
      java-version: "25"
    secrets:
      GH_ACTION_ACCESS_KEY_ID: ${{ secrets.GH_ACTION_ACCESS_KEY_ID }}
      GH_ACTION_SECRET_ACCESS_KEY: ${{ secrets.GH_ACTION_SECRET_ACCESS_KEY }}
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
```

---

## pnpm Dependency Submission

**File:** `pnpm-dependency-submission.yml`  
**Purpose:** Submits the packages a `pnpm-lock.yaml` resolves to GitHub's dependency graph, for repos whose lockfile GitHub can't read. pnpm 12 writes the lockfile as two YAML documents, a first one that only pins pnpm and then the workspace's lockfile, and GitHub's parser reads only the first. It then falls back to each workspace's `package.json`, so the SBOM lists only direct dependencies with their specifiers (`catalog:…`, `^1.2.3`) and no transitive ones.

### What it does:
1. Runs only on the default branch (on other refs the job is skipped)
2. Reads every document of the lockfile with `yq`; it doesn't install anything
3. Writes one manifest per workspace package, named after its `package.json`, with every package that workspace's dependencies resolve to. A manifest a submission names the same as one GitHub detects replaces it, so the specifiers disappear from the SBOM.
4. Scopes a package `runtime` if any workspace's `dependencies` or `optionalDependencies` reach it, `development` if only `devDependencies` do. Peer dependencies don't decide the scope, since the consumer supplies them.
5. Submits the snapshot to `/repos/{repo}/dependency-graph/snapshots` (job correlator `pnpm-dependency-submission`)

The converter is the [`pnpm-dependency-graph`](../.github/actions/pnpm-dependency-graph) action, which also works on its own in a job. Its tests run with `python3 .github/actions/pnpm-dependency-graph/test_pnpm_dependency_graph.py`. Submitting needs the default workflow token to have `contents: write`.

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `lockfile` | No | "pnpm-lock.yaml" | Path of the pnpm lockfile, relative to the repository root |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (never used in public repos) |

### Example Usage:
```yaml
on:
  workflow_dispatch:
  push:
    branches:
      - main

jobs:
  dependencies:
    permissions:
      contents: write
    uses: monta-app/github-workflows/.github/workflows/pnpm-dependency-submission.yml@main
```

---

## Publish Tech Docs

**File:** `publish-tech-docs.yml`  
**Purpose:** Publishes technical documentation to Backstage via AWS S3.

### What it does:
1. Calls [`infra-github-workflows-public`](https://github.com/monta-app/infra-github-workflows-public)'s `publish-tech-docs.yml` with the runner and the bucket
2. Uses the techdocs-cli and mkdocs (with the techdocs-core, literate-nav and mermaid2 plugins) baked into ARC runners; on other runners, sets up Node.js and Python and installs them
3. Generates documentation site
4. Publishes to S3 bucket for Backstage

### Inputs:
None - uses repository name as entity name

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `TECHDOCS_AWS_ACCESS_KEY_ID` | Yes | AWS access key for S3 |
| `TECHDOCS_AWS_SECRET_ACCESS_KEY` | Yes | AWS secret key for S3 |

### Example Usage:
```yaml
jobs:
  publish-docs:
    uses: monta-app/github-workflows/.github/workflows/publish-tech-docs.yml@main
    secrets:
      TECHDOCS_AWS_ACCESS_KEY_ID: ${{ secrets.TECHDOCS_AWS_ACCESS_KEY_ID }}
      TECHDOCS_AWS_SECRET_ACCESS_KEY: ${{ secrets.TECHDOCS_AWS_SECRET_ACCESS_KEY }}
```

---

## Pull Request Kotlin

**File:** `pull-request-kotlin.yml`  
**Purpose:** Validates Kotlin pull requests with linting, testing, and code coverage.

### What it does:
1. Validates PR title format
2. Runs Kotlin linter (ktlint)
3. Executes tests with Kover coverage
4. Uploads results to SonarCloud
5. Comments coverage report on PR
6. Publishes test results

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos (never used in public repos); set to `false` to use the GitHub-hosted `linux-arm64` runners. SonarQube is reached in-cluster without Tailscale, and the Gradle and Sonar caches go to S3 (`monta-github-ci-cache`) when the `GH_ACTION_*` secrets are passed, the GitHub cache otherwise. |
| `java-version` | No | "21" | Java version |
| `gradle-module` | No | - | Gradle module name |
| `kover-report-path` | No | "build/reports/kover/report.xml" | Kover report path |
| `test-timeout-minutes` | No | 30 | Test timeout |
| `skip-sonar` | No | false | Skip SonarCloud analysis |
| `sonar-non-blocking` | No | true | When true, a failure of the Tailscale bring-up or the SonarQube upload does not fail the job (tests still gate). Set to false to make SonarQube a hard gate. |
| `migration-naming-pattern` | No | `^[BV][0-9]{4}\.[0-9]{2}\.[0-9]{2}\.[0-9]{2}\.[0-9]{2}(\.[0-9]{2})?__.+\.sql$` | ERE every newly added Flyway migration filename must match (Check Migration Order job). Committed migrations are not checked against it. |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `TAILSCALE_AUTHKEY` | No | Tailscale auth key. When set, the runner joins the tailnet to reach the self-hosted SonarQube; leave unset to scan SonarCloud. |
| `GH_ACTION_ACCESS_KEY_ID` | No | AWS access key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GH_ACTION_SECRET_ACCESS_KEY` | No | AWS secret key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GHL_USERNAME` | Yes | GitHub username |
| `GHL_PASSWORD` | Yes | GitHub token |
| `SONAR_TOKEN` | Yes | SonarQube token |

### Example Usage:
```yaml
name: PR Validation
on:
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  validate:
    uses: monta-app/github-workflows/.github/workflows/pull-request-kotlin.yml@main
    with:
      java-version: "21"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      SONAR_TOKEN: ${{ secrets.SONAR_TOKEN }}
```

---

## Pull Request React (Bun)

**File:** `pull-request-react-bun.yml`  
**Purpose:** Validates React/TypeScript pull requests using Bun runtime with code coverage reporting.

### What it does:
1. Validates PR title format
2. Starts optional Docker Compose services if `docker-compose-path` is provided
3. Waits for Docker containers to be healthy
4. Installs dependencies with Bun
5. Runs linter
6. Runs tests (if configured)
7. Builds the project
8. Reports code coverage using LCOV format

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos and never used in public repos, which run on `ubuntu-24.04-arm`. Set to `false` to use the GitHub-hosted `linux-arm64` runners. |
| `bun-version` | No | "latest" | Bun version |
| `working-directory` | No | "." | Frontend code directory |
| `build-timeout-minutes` | No | 15 | Build timeout |
| `lint-command` | No | "bun run lint" | Lint command |
| `build-command` | No | "bun run build" | Build command |
| `test-command` | No | "bun run test" | Test command (optional) |
| `docker-compose-path` | No | - | Path to Docker Compose file for services |

### Example Usage:
```yaml
name: PR Validation
on:
  pull_request:

jobs:
  validate:
    uses: monta-app/github-workflows/.github/workflows/pull-request-bun.yml@main
    with:
      working-directory: "./frontend"
      lint-command: "bun run lint:all"
      docker-compose-path: "docker-compose.test.yml"
```

### Code Coverage:
The workflow automatically reports code coverage if your project generates LCOV coverage files in the `coverage/` directory. The coverage report is posted as a comment on the pull request.

---

## Pull Request React (pnpm)

**File:** `pull-request-react-pnpm.yml`  
**Purpose:** Validates React/TypeScript pull requests using pnpm package manager.

### What it does:
1. Validates PR title format
2. Sets up pnpm and Node.js
3. Installs dependencies
4. Runs linter
5. Runs tests (if configured)
6. Builds the project

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos and never used in public repos, which run on `ubuntu-24.04-arm`. Set to `false` to use the GitHub-hosted `linux-arm64` runners. |
| `node-version` | No | "lts/jod" | Node.js version |
| `pnpm-version` | No | "10" | pnpm version |
| `working-directory` | No | "." | Frontend code directory |
| `build-timeout-minutes` | No | 15 | Build timeout |
| `lint-command` | No | "pnpm run lint" | Lint command |
| `build-command` | No | "pnpm run build" | Build command |
| `test-command` | No | "pnpm run test" | Test command (optional) |

### Example Usage:
```yaml
name: PR Validation
on:
  pull_request:

jobs:
  validate:
    uses: monta-app/github-workflows/.github/workflows/pull-request-react.yml@main
    with:
      node-version: "20"
      pnpm-version: "9"
```

---

## Rollback

**File:** `rollback.yml`  
**Purpose:** Rolls back a service deployment to a previous commit by updating Kubernetes manifests.

### What it does:
1. Sends a Slack notification about the rollback (if not in dry-run mode)
2. Identifies the commit to roll back to (defaults to the previous commit)
3. Updates the Kubernetes manifests in the kube-manifests repository
4. Updates the image tag and revision in values.yaml
5. Updates deployment history in config.yaml
6. Optionally blocks further deployments by calling the block-deploys workflow

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `commit-sha` | No | HEAD^ | Commit to roll back to (defaults to previous commit) |
| `service-name` | Yes | - | Proper name for your service (e.g., "OCPP Service") |
| `service-identifier` | Yes | - | Identifier of the service (e.g., "ocpp", "vehicle") |
| `slack-channel` | Yes | - | Slack channel for rollback notifications |
| `environment` | Yes | - | Deployment environment: "dev", "staging", or "production" |
| `dry-run` | No | false | Set to true to show rollback without pushing (disables Slack) |
| `block-workflow` | No | - | Name of workflow to block after rollback (e.g., "deploy-production.yml") |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `SLACK_WEBHOOK` | Yes | Slack webhook URL for notifications |
| `ADMIN_PAT` | Yes | GitHub PAT for updating workflows and pushing to kube-manifests repo |

### Example Usage:
```yaml
jobs:
  rollback:
    uses: monta-app/github-workflows/.github/workflows/rollback.yml@main
    with:
      service-name: "Charging Service"
      service-identifier: "charging"
      slack-channel: "#deploys"
      environment: "production"
      block-workflow: "deploy-production.yml"
    secrets:
      SLACK_WEBHOOK: ${{ secrets.SLACK_WEBHOOK }}
      ADMIN_PAT: ${{ secrets.PAT }}
```

---

## SonarCloud Analysis

**File:** `sonar-cloud.yml`  
**Purpose:** Runs dedicated SonarCloud analysis for code quality metrics.

### What it does:
1. Checks out code with full history
2. Sets up Java environment
3. Caches SonarQube packages
4. Joins the Tailscale VPN (when `TAILSCALE_AUTHKEY` is set) to reach the self-hosted SonarQube
5. Runs tests with Kover coverage (gating)
6. Uploads analysis to SonarQube (best-effort by default)

With `submit-dependencies`, a separate job runs [Gradle Dependency Submission](#gradle-dependency-submission) alongside the tests (default branch only, best-effort), so slow or failing tests don't keep the graph from being submitted.

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `runner-size` | No | "normal" | Runner size |
| `use-arc-runners` | No | true | Run on the self-hosted ARC arm64 runners (`normal` → `arc-arm64-4cpu-12gb`, `large` → `arc-arm64-8cpu-24gb`); the default in private repos (never used in public repos); set to `false` to use the GitHub-hosted `linux-arm64` runners. SonarQube is reached in-cluster without Tailscale, and the Gradle and Sonar caches go to S3 (`monta-github-ci-cache`) when the `GH_ACTION_*` secrets are passed, the GitHub cache otherwise. |
| `java-version` | No | "21" | Java version |
| `gradle-module` | No | - | Gradle module name |
| `sonar-non-blocking` | No | true | When true, a failure of the Tailscale bring-up or the SonarQube analysis step does not fail the job (tests still gate). Set to false to make SonarQube a hard gate. |
| `submit-dependencies` | No | false | On the default branch, run [Gradle Dependency Submission](#gradle-dependency-submission) as a separate job, so Dependabot and the repository's SBOM export cover Gradle. Best-effort: a failure never fails the workflow. Needs the default workflow token to have `contents: write`. |
| `dependency-development-configurations` | No | tests and build tooling | Passed to Gradle Dependency Submission when `submit-dependencies` is set. |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `TAILSCALE_AUTHKEY` | No | Tailscale auth key. When set, the runner joins the tailnet to reach the self-hosted SonarQube; leave unset to scan SonarCloud. |
| `GH_ACTION_ACCESS_KEY_ID` | No | AWS access key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GH_ACTION_SECRET_ACCESS_KEY` | No | AWS secret key for the S3 cache bucket on ARC; without it the GitHub cache is used |
| `GHL_USERNAME` | Yes | GitHub username |
| `GHL_PASSWORD` | Yes | GitHub token |
| `SONAR_TOKEN` | Yes | SonarQube token |

### Example Usage:
```yaml
jobs:
  sonarcloud:
    uses: monta-app/github-workflows/.github/workflows/sonar-cloud.yml@main
    with:
      java-version: "21"
    secrets:
      GHL_USERNAME: ${{ secrets.GHL_USERNAME }}
      GHL_PASSWORD: ${{ secrets.GHL_PASSWORD }}
      SONAR_TOKEN: ${{ secrets.SONAR_TOKEN }}
```

---

## Track Pending Release

**File:** `track-pending-release.yml`
**Purpose:** For repositories where production releases are triggered manually (via workflow dispatch or tags), this workflow maintains a persistent GitHub issue that shows at a glance what commits are pending deployment. The issue title uses color-coded emoji indicators to quickly show deployment status in your issue list.

### How it works:
- Compares latest production release tag with main branch
- Creates/updates a persistent GitHub issue with status emoji in title
- Shows commit list with links and deployment instructions
- Updates automatically on every push to main and after production deployments

### Status Indicators:
- **🟢 Green**: Production is up-to-date (0 commits)
- **🟡 Yellow**: 1 commit pending
- **🔴 Red**: Multiple commits pending

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `main-branch` | No | "main" | Main branch name to track |
| `production-workflow` | No | "deploy-production.yml" | Production deployment workflow filename |

### Secrets:
None required - uses `GITHUB_TOKEN` which is automatically provided by GitHub Actions.

### Requirements:
- Service must use `enable-release-tag: true` in production deployment workflow
- Production deployment must create git tags (used to identify deployed version)

### Example Usage:

#### Basic Setup (Caller Workflow):
```yaml
name: Track Pending Release

on:
  push:
    branches:
      - main
    tags:
      - '*'
  workflow_dispatch:
  workflow_run:
    workflows: ["Deploy Production"]  # Must match your production workflow name
    types:
      - completed

jobs:
  track-release:
    uses: monta-app/github-workflows/.github/workflows/track-pending-release.yml@main
    with:
      main-branch: 'main'
      production-workflow: 'deploy-production.yml'
```

**Important:** The `workflow_run` trigger is required because `enable-release-tag` creates tags using `GITHUB_TOKEN`, which doesn't trigger other workflows. This ensures the tracker updates immediately after production deploys.

#### Custom Branch:
```yaml
jobs:
  track-release:
    uses: monta-app/github-workflows/.github/workflows/track-pending-release.yml@main
    with:
      main-branch: 'master'
      production-workflow: 'deploy-prod.yml'
```

### What the issue looks like:
- **Title:** `🟢 Production Release Tracker` (changes to 🟡 or 🔴 based on pending commits)
- **Body:** Shows latest deploy tag, current main commit, and list of pending commits with links
- **When up-to-date:** Displays "Recently Released" confirmation message
- **When pending:** Shows commit list with direct link to trigger deployment via workflow dispatch

### Requirements:
- Service must use `enable-release-tag: true` in production deployment workflow (creates the tags this workflow tracks)

### Best Practices:
1. Pin the issue for easy team access
2. Include tag trigger (`tags: ['*']`) to update immediately after production deploys
3. Pairs well with `enable-changelog: true` for automated release notes

---

## Implementation Guide

### Setting Up Secrets

Most workflows require organization or repository secrets. Add these in your repository settings:

1. **GitHub Tokens:**
   - `GHL_USERNAME`: Your GitHub username
   - `GHL_PASSWORD`: A GitHub personal access token with `read:packages` scope
   - `MANIFEST_REPO_PAT`: PAT with write access to kube-manifests repo

2. **AWS Credentials:**
   - `AWS_ACCOUNT_ID`: Your AWS account ID
   - `TECHDOCS_AWS_ACCESS_KEY_ID`: AWS access key for TechDocs S3
   - `TECHDOCS_AWS_SECRET_ACCESS_KEY`: AWS secret key for TechDocs S3

3. **Third-party Services:**
   - `SLACK_APP_TOKEN`: Slack app-level token
   - `SONAR_TOKEN`: SonarCloud authentication token
   - `TAILSCALE_AUTHKEY`: Tailscale VPN authentication key
   - `SENTRY_AUTH_TOKEN`: Sentry authentication token (optional)

### Repository Structure Requirements

- **Kotlin Projects:**
  - Must have Gradle build configuration
  - Should include Kover plugin for coverage
  - SonarCloud configuration in `build.gradle.kts`

- **React Projects:**
  - Package.json with lint, build, and test scripts
  - TypeScript configuration
  - Either Bun or pnpm as package manager

- **Kubernetes Deployments:**
  - Manifests must be in `kube-manifests` repository
  - Structure: `apps/<service-identifier>/<stage>/app/values.yaml`
  - Config file: `apps/<service-identifier>/<stage>/cluster/config.yaml`

### Best Practices

1. **Version Pinning:** Always use a specific version tag (e.g., `@main`) when calling workflows
2. **Runner Sizing:** Use "large" runners for resource-intensive builds
3. **Timeouts:** Adjust timeouts based on your project's build/test duration
4. **Slack Integration:** Use consistent service names and emojis across workflows
5. **Multi-Module Projects:** Specify `gradle-module` for targeted builds
6. **Environment Stages:** Use consistent stage names: "dev", "staging", "production"

### Troubleshooting

**Common Issues:**

1. **Gradle Build Failures:**
   - Ensure `GHL_USERNAME` and `GHL_PASSWORD` secrets are set
   - Check that GitHub packages are properly configured

2. **Docker Build Failures:**
   - Verify Dockerfile exists at specified path
   - Check build arguments syntax
   - Ensure secrets are passed correctly

3. **Deployment Failures:**
   - Verify manifest repository structure
   - Check PAT permissions for kube-manifests
   - Ensure service identifier matches manifest paths

4. **Coverage Report Issues:**
   - Verify Kover plugin is configured
   - Check report path matches actual output
   - Ensure tests generate coverage data

For additional support, check the workflow logs in GitHub Actions or contact the platform team.

---

## PR Digest

**File:** `pr-digest.yml`
**Purpose:** Posts a daily Slack digest of open pull requests in the calling repository. Designed for high-volume repos (100+ open PRs): the message is AI-curated by default so the channel sees a focused triage view ("today's focus", critical PRs, area summary) instead of a flat list of every open PR. Falls back to deterministic oldest-first surfacing when AI is disabled or unavailable.

### What it does:
1. Fetches all open PRs in the calling repo via the GitHub CLI (no checkout needed).
2. Filters out excluded authors (default: Dependabot, Renovate) and drafts (configurable).
3. Buckets PRs as `fresh`, `stale` (≥ `stale-threshold-days`), or `critical` (≥ `critical-threshold-days`).
4. **Optional:** sends a compact JSON of the data to the Anthropic API (Claude) and asks it to produce a 1–2 sentence headline plus up to N focus PRs with one-line "why this matters" notes.
5. Builds a Slack Block Kit message with: header + counts, AI headline (if any), today's focus PRs, area summary, deep-link footer.
6. **Optional:** posts a threaded follow-up with the full per-area PR breakdown.
7. Posts via `chat.postMessage` using the existing `SLACK_APP_TOKEN`.

### Inputs:
| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `slack-channel-id` | **Yes** | - | Slack channel ID (e.g. `C0ALEGFRPU1`). The bot behind `SLACK_APP_TOKEN` must be a member. |
| `stale-threshold-days` | No | `2` | Days of inactivity before a PR counts as "stale" in the headline stats. |
| `critical-threshold-days` | No | `7` | Days of inactivity for a PR to be surfaced individually as "critical" (about to be auto-closed). |
| `max-prs-to-surface` | No | `5` | Max PRs to render by name in the "Today's focus" section. |
| `include-drafts` | No | `false` | Include draft PRs in the digest. |
| `exclude-authors` | No | `"dependabot[bot],renovate[bot]"` | Comma-separated GitHub logins to exclude. |
| `use-ai-curation` | No | `true` | Use Claude to pick focus PRs and write the headline. Falls back gracefully if the call fails. |
| `model` | No | `"claude-sonnet-4-6"` | Anthropic model identifier ([model list](https://docs.anthropic.com/en/docs/about-claude/models/overview)). Use `claude-haiku-4-5` for ~10× cheaper, slightly less nuanced output. |
| `post-thread-breakdown` | No | `true` | Reply in-thread with the full per-area PR breakdown. |
| `title` | No | repo name | Header text for the Slack message. |
| `empty-state` | No | `"silent"` | When no PRs are stale: `"silent"` (post nothing) or `"celebrate"` (post a 🎉 message). |

### Secrets:
| Secret | Required | Description |
|--------|----------|-------------|
| `SLACK_APP_TOKEN` | **Yes** | Slack bot token with `chat:write` scope. Bot must be in the target channel. |
| `ANTHROPIC_API_KEY` | If `use-ai-curation: true` | Anthropic API key. If missing while AI curation is enabled, the AI step is skipped and the deterministic message ships. |

### Permissions:
The workflow declares its own `pull-requests: read` and `contents: read`. The caller does not need to pass any extra permissions.

### Behaviour notes:
- **Volume-aware**: deterministic mode hard-caps focus to `max-prs-to-surface`; the rest is summarised by area. The threaded breakdown carries the long tail so the main channel stays scannable even at 100+ open PRs.
- **Non-blocking AI**: the Anthropic call has a 2-minute step timeout and `continue-on-error: true`. If it fails, the digest ships without the AI headline / focus, falling back to oldest-first.
- **Area detection**: PRs are auto-grouped by the first label matching the canonical area set (`hub`, `api-gateway`, `control-v2`, `portals`, `installers`, `control`, `ocpp-toolkit`, `storybook`, `dependencies`, `security`). Anything else falls into `other`.
- **Cost (Sonnet, ~100 PRs)**: roughly ~$0.04 per run, ~$1/month for weekday-only scheduling.
- **Scheduling**: GitHub Actions cron runs in UTC. For 9 AM Europe/Copenhagen year-round, use dual cron entries plus a small timezone guard in the caller (see the monorepo-typescript `automation-pr-digest.yml` for the canonical pattern).

### Example Usage:

#### Basic — daily digest for a single channel:
```yaml
name: PR digest

on:
  schedule:
    - cron: "7 7 * * 1-5"  # 09:07 CEST (summer)
    - cron: "7 8 * * 1-5"  # 09:07 CET  (winter)
  workflow_dispatch:

jobs:
  schedule-guard:
    runs-on: arc-arm64-2cpu-4gb
    outputs:
      proceed: ${{ steps.check.outputs.proceed }}
    steps:
      - id: check
        run: |
          if [[ "${{ github.event_name }}" == "workflow_dispatch" ]]; then
            echo "proceed=true" >> "$GITHUB_OUTPUT"; exit 0
          fi
          LOCAL_HOUR=$(TZ=Europe/Copenhagen date +%H)
          if [[ "$LOCAL_HOUR" == "09" ]]; then
            echo "proceed=true" >> "$GITHUB_OUTPUT"
          else
            echo "proceed=false (local hour=$LOCAL_HOUR)"
            echo "proceed=false" >> "$GITHUB_OUTPUT"
          fi

  digest:
    needs: schedule-guard
    if: needs.schedule-guard.outputs.proceed == 'true'
    uses: monta-app/github-workflows/.github/workflows/pr-digest.yml@main
    with:
      slack-channel-id: C0ALEGFRPU1
      stale-threshold-days: 2
      critical-threshold-days: 7
      title: "my-repo — open PRs"
    secrets: inherit
```

#### Low-volume repo — flat list, no AI:
```yaml
jobs:
  digest:
    uses: monta-app/github-workflows/.github/workflows/pr-digest.yml@main
    with:
      slack-channel-id: C0XXXXXXXXX
      use-ai-curation: false
      post-thread-breakdown: false
      empty-state: celebrate
    secrets:
      SLACK_APP_TOKEN: ${{ secrets.SLACK_APP_TOKEN }}
```

### Manual testing:
This reusable workflow only declares `workflow_call` — it cannot be dispatched directly. Manual testing is done via the **caller workflow** in the consuming repository, which must declare `workflow_dispatch` itself (both example callers above do).

Once the caller is in place, trigger from the GitHub UI ("Actions" tab → caller workflow → "Run workflow") or via the CLI:

```bash
gh workflow run <caller-workflow-filename>.yml --repo monta-app/<your-repo>
```

The first manual run is the recommended way to verify channel membership, secrets, and AI model availability before relying on the schedule.

---

## zizmor

**File:** `zizmor.yml`
**Purpose:** Audits a repository's GitHub Actions workflows and actions with [zizmor](https://docs.zizmor.sh/). It uses the same policy and threshold Octo-Guardrail enforces, so both are kept in one place.

### What it does:
1. Calls [`infra-github-workflows-public`](https://github.com/monta-app/infra-github-workflows-public)'s `zizmor.yml`, which checks out the calling repository without keeping the token.
2. That workflow checks out only its own `.github/zizmor.yml`, at the commit it runs from (`job.workflow_sha`). That copy must stay identical to this repository's `.github/zizmor.yml`, which Octo-Guardrail scans with.
3. Runs zizmor 1.33.1 offline with that policy, and fails on High-severity findings with Medium or High confidence. Findings show as annotations on the pull request.

A caller's own `.github/zizmor.yml` is never used, and the workflow takes no inputs: the policy and threshold can't be changed per repository. To accept one finding, put an inline `# zizmor: ignore[<rule>]` comment with the reason on its line. Octo-Guardrail honours these comments too.

### Permissions:
The job asks for `contents: read` only. The calling job must grant it, as in the example below, because a caller's `permissions: {}` would otherwise leave it nothing.

### Example Usage:
```yaml
name: zizmor

on:
  pull_request:

permissions: {}

jobs:
  zizmor:
    uses: monta-app/github-workflows/.github/workflows/zizmor.yml@main
    permissions:
      contents: read
```

To check a repository locally before adding the check, run this from its root: `uvx zizmor@1.33.1 --offline --config <path to github-workflows>/.github/zizmor.yml --min-severity high --min-confidence medium .`

---

## PR Title Check

**File:** `pr-title-check.yml`
**Purpose:** Checks that a pull request's title is a Conventional Commit ending with its Jira key, such as `[WEB-123]`, or `[NOJIRA]`, for repositories that don't run `pull-request-kotlin.yml`, `pull-request-react.yml` or `pull-request-bun.yml` (those run the same `pr-title-check` action in their first job).

### What it does:
1. Runs the `pr-title-check` action. The rule, its exceptions (Renovate, Dependabot and the app's translations bot need no key; GitHub's `Revert "…"` titles count the original's key) and examples are in [the action's README](../.github/actions/pr-title-check/README.md).
2. On an event with no pull request, such as a push to a `zipper/train/**` branch, it passes without checking, so a required check still reports.

The workflow takes no inputs and needs no permissions.

### Example Usage:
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

The check's name in a ruleset is then `pr-title-check / PR Title Check`.

---

## Workflow Comment Check

**File:** `workflow-comment-check.yml`
**Purpose:** Fails a pull request that adds a full-line comment to a GitHub workflow or action. The reason for a change belongs in its commit message or pull request description, not in the file.

### What it does:
1. Checks out the repository with its full history and diffs the pull request against the merge base with its base branch.
2. Fails on every added line, in YAML or inside a `run:` script, whose first non-blank character is `#`, with an error annotation on that line. Comments already on the base branch don't fail it. Lines inside other YAML text blocks (such as a comment `body: |`) and inside heredocs in `run:` scripts are text, not comments, and pass.
3. Lets through trailing comments (such as `# v6` on a pinned action), shebangs and tool directives (`# zizmor: ignore[...]`, `# shellcheck ...`, `# yamllint ...`, `# yaml-language-server: ...`, `# renovate: ...`, `# nosemgrep`, `# prettier-ignore`). [The action's README](../.github/actions/workflow-comment-check/README.md) has the details.
4. On an event with no pull request, such as a `merge_group` or a `zipper/train/**` push, it passes without checking, so a required check still reports.

### Example Usage:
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

The check's name in a ruleset is then `workflow-comment-check / Workflow Comment Check / Workflow Comment Check`, since the job calls [`infra-github-workflows-public`](https://github.com/monta-app/infra-github-workflows-public)'s copy of the workflow.

---

## Terraform

Two reusable workflows replace the per-repo Terraform pipelines:

- **`terraform-discover.yml`** — emits the JSON matrix of stacks affected by the event.
- **`terraform-stack.yml`** — plans or applies exactly one stack.

### The stack convention

A **stack** is any directory containing `backend.tf`. That directory is simultaneously the unit of state, the CI job, the state lock and the blast radius. Discovery walks the diff and maps each changed file to the nearest ancestor directory holding a `backend.tf`, so adding a stack requires no workflow edits.

A change inside a local module selects every stack that calls that module, directly or through other modules — discovery reads the `source = "../../modules/x"` paths out of the configuration, so nothing has to be declared or maintained. A `.tf` file symlinked into stacks (e.g. one shared `users.tf` linked into every stack beside it) works the same way: changing the target selects every stack holding a link to it. A module no stack calls selects nothing. Only a path that is neither a stack nor Terraform code — a repository root file, `.github/**` — fans out to **every** stack, because it could affect any of them. Changes to `*.md` are ignored, and so are paths matching the caller's `ignore` regex (e.g. `^scripts/` for helper scripts that never touch state).

Optional per-stack inputs on `terraform-stack.yml`: `tailscale: true` (with the `tailscale-authkey` secret) joins the tailnet before init, for providers that talk to private endpoints such as a database; `parallelism` sets Terraform's `-parallelism` for plan and apply; `aws-session-duration` lengthens the OIDC session for applies that run past an hour (the role's `MaxSessionDuration` must allow it). Discovery passes any extra key on an `accounts[]` entry through to the matrix, so these can be set per path prefix.

`dismiss-stale-approvals: true` makes an approval cover a plan, not a commit. Each plan records a fingerprint of its planned changes (address, actions and non-sensitive values, ignoring no-ops and drift) in the plan comment. When a new plan's fingerprint differs from the one on the approved commit, for example after a rebase that pulled in another stack change, the approval is dismissed and someone has to review the new plan. A rebase that leaves the plan unchanged keeps the approval.

Each stack needs `.terraform-version` (its own, or one at the repository root) and a committed `.terraform.lock.hcl`. Init runs with `-lockfile=readonly`, so a provider or version that isn't in the lock file fails the run instead of being downloaded and run in the plan. Generate the lock file for every runner platform, since readonly can't add a missing hash on the runner:

```bash
terraform providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_arm64
```

### Apply runs the reviewed plan

Plan stores `tfplan` in the stack's own state bucket, at `s3://<bucket>/tfplans/<state key>/<sha>.tfplan`, where `<sha>` is the **pull request head** commit — not `github.sha`, which on a `pull_request` event is the ephemeral merge commit and never matches anything that lands on `main`. Apply resolves the head SHA back from the commit it is running on, downloads that plan, runs `terraform apply tfplan` and deletes it — it never re-plans, so what merges is what was reviewed. Apply fails loudly when no plan matches, which is the intended behaviour for a direct push to `main`.

The plan is not an Actions artifact because a saved plan is a zip of the full prior state plus every variable value, `sensitive` or not (`terraform show -json tfplan` prints them), and anyone with read access to the repository can download artifacts. Beside the state it is readable by exactly the principals that can already read the state. This needs the `s3` backend, and the stack's credentials must be allowed `s3:GetObject`, `s3:PutObject` and `s3:DeleteObject` on `tfplans/<state key>/*` — a role scoped to its own key prefix needs that path added. Plans of pull requests that never merge, and the old versions an apply's delete leaves in a versioned bucket, stay until a lifecycle rule on `tfplans/` expires them; add one to every state bucket.

Combine with a **merge queue** and `merge_group` in the caller: the queue tests each PR against the queue head, so the plan attached to the landing commit already accounts for everything merging ahead of it.

### When an apply fails

The stack is left partially applied. The workflow re-plans in place, then opens one issue per stack labelled `terraform-failed`, assigns it to whoever merged, and comments the link on the originating PR. Subsequent plans of that stack carry a warning banner until it is resolved. The next successful apply of the stack closes the issue automatically.

Recovery is always a forward apply — never a hand-rolled rollback. Create the `terraform-failed` label in the repository before first use.

Re-running the failed job does not recover: a partial apply moved the state on, so the saved plan is stale and Terraform rejects it again.

With the `recovery-token` secret set, the failed apply also opens a draft **recovery pull request** from `terraform-recover/<stack>`, which only writes the failed run's URL into `<stack>/recover.tf`. That change selects the stack, so the pull request gets the normal plan comment: exactly what is left over. Fix the cause (in that pull request, or outside Terraform, e.g. a provider permission), re-run its plan, review and merge; the apply then runs the reviewed plan like any other merge. A later failure of the same stack adds a commit to the open recovery pull request instead of opening another, and any successful apply of the stack closes it. The token must be able to push and open pull requests (a PAT or GitHub App token); `GITHUB_TOKEN` does not work because pull requests it opens never trigger the plan.

Without the secret, recover by dispatching the caller with `stack` set; that runs `command: recover`, which plans and applies that one stack in the same job under its environment. The plan is not reviewed — read the leftover diff in the issue first. A merged PR whose apply found no saved plan (plan still running, failed, or deleted) is recovered the same way, with or without the secret: nothing was applied, so no recovery pull request is opened.

### Caller

Pin to a release tag (e.g. `@v1`), never `@main` — this workflow is under active migration across three repos, and an in-place change on `main` would land on every caller at once.

```yaml
name: Terraform

on:
  pull_request:
    branches: [main]
  merge_group:
  push:
    branches: [main]
  schedule:
    - cron: "0 6 * * 1-5"
  workflow_dispatch:
    inputs:
      stack:
        description: Stack to recover (plan + apply). Empty plans every stack.
        type: string
        default: ""

jobs:
  discover:
    permissions:
      contents: read
    uses: monta-app/github-workflows/.github/workflows/terraform-discover.yml@v1
    with:
      all: ${{ github.event_name == 'schedule' }}
      only: ${{ inputs.stack }}
      accounts: |
        [
          {"match":"accounts/production/","role":"arn:aws:iam::111111111111:role/gha-terraform","environment":"production"},
          {"match":"accounts/staging/","role":"arn:aws:iam::222222222222:role/gha-terraform","environment":"staging"}
        ]

  terraform:
    needs: discover
    if: needs.discover.outputs.stacks != '[]'
    strategy:
      fail-fast: false
      matrix:
        stack: ${{ fromJSON(needs.discover.outputs.stacks) }}
    permissions:
      contents: read
      pull-requests: write
      issues: write
      id-token: write
    uses: monta-app/github-workflows/.github/workflows/terraform-stack.yml@v1
    with:
      stack: ${{ matrix.stack.dir }}
      command: ${{ github.event_name == 'push' && 'apply' || inputs.stack != '' && 'recover' || 'plan' }}
      environment: ${{ (github.event_name == 'push' || inputs.stack != '') && matrix.stack.environment || '' }}
      aws-role: ${{ matrix.stack.role }}
      aws-region: ${{ matrix.stack.region }}
    secrets:
      recovery-token: ${{ secrets.MONTA_BOT_TOKEN }}

  terraform-ok:
    needs: [discover, terraform]
    if: always()
    runs-on: arc-arm64-2cpu-4gb
    steps:
      - run: |
          [[ "${{ needs.discover.result }}" == "success" ]] || exit 1
          [[ "${{ needs.terraform.result }}" != "failure" ]] || exit 1
          [[ "${{ needs.terraform.result }}" != "cancelled" ]]
```

### Notes

- **`terraform-ok` is the only required status check.** The matrix is empty when no stack is affected, and a skipped job never reports a check — a required check on `terraform` itself would leave unrelated PRs blocked forever. It must gate on `discover` as well: discovery hard-fails on an unmapped stack, which leaves `terraform` *skipped* rather than failed.
- **`fail-fast: false` is required**, otherwise one stack failing cancels sibling applies mid-apply.
- Locking is per stack, set inside `terraform-stack.yml`: plans queue per ref, applies and recovers share one group, and nothing is cancelled once it runs. A newer push waits for the running plan, and a plan still waiting is replaced by the newest. Every plan, apply and recover takes the state lock. A plan that finds it held by another run fails at once (Terraform's default lock timeout), so re-run it once that run is done; apply waits up to 5 minutes for it (`-lock-timeout=5m`). Cancelling a plan while it held the lock could leave the lock behind, failing every later plan and apply of the stack until someone ran `terraform force-unlock`.
- `accounts[]` is matched by path prefix, first match wins — list more specific prefixes first. A stack matching no entry fails discovery rather than running without credentials.
- Any key on the matched `accounts[]` entry other than `match` is passed through to the matrix entry. A repo with one static key pair per account can carry the secret name that way and select it in the caller: `${{ secrets[format('TERRAFORM_CORE_{0}_AWS_ACCESS_KEY_ID', matrix.stack.secret_key)] }}`.
- Leave `aws-role` empty to fall back to the `aws-access-key-id` / `aws-secret-access-key` secrets during an OIDC migration.
- `tf-vars-json` writes a `ci.auto.tfvars.json` into the stack. It is a migration bridge: prefer reading secrets inside Terraform via `data "aws_secretsmanager_secret_version"` so CI holds nothing but the AWS role.
