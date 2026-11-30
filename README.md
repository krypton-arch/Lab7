# Lab 7: CI/CD Pipelines with Jenkins, GitHub Actions, and GitLab CI

This project implements a containerized Node.js microservice (`lab7-cicd-demo`) with automated linting, unit testing (JUnit reporting), artifact & Docker image builds, and staged deployments (`staging` and `production`) with health-check verification and rollback support.

## Project Structure

- `src/app.js`, `src/server.js` — HTTP microservice exposing `/`, `/health`, and `/api/info`
- `test/app.test.js` — Automated integration/unit test suite using `node:test`
- `scripts/lint.js` — Syntax and static checks across source, test, and script files
- `scripts/build.js` — Packages production bundle and `build-manifest.json` into `dist/`
- `Dockerfile`, `docker-compose.yml` — Multi-stage container image and local Jenkins/app stack
- `deploy/deploy.sh`, `deploy/deploy.ps1` — Automated staging/production deployment with `/health` verification
- `Jenkinsfile` — Jenkins Declarative CI/CD pipeline
- `.github/workflows/ci-cd.yml` — GitHub Actions CI/CD workflow
- `.gitlab-ci.yml` — GitLab CI/CD pipeline

## Pipeline Stages Overview

| Stage | Jenkins (`Jenkinsfile`) | GitHub Actions (`.github/workflows/ci-cd.yml`) | GitLab CI (`.gitlab-ci.yml`) |
| --- | --- | --- | --- |
| Lint | `Lint` (`npm run lint`) | `lint-and-test` | `lint` |
| Test & Report | `Test` (`npm run test:junit` + JUnit archive) | `lint-and-test` + upload `junit-report` | `test` + `artifacts.reports.junit` |
| Build Artifact | `Build Artifact` (`npm run build`) | `build` + upload `dist-artifact` | `build_artifact` |
| Container Build | `Build Docker Image` | `build` (`docker/build-push-action` -> GHCR) | `package_docker` (DinD -> GitLab Registry) |
| Staging Deploy | `Deploy to Staging` (port `3001`) | `deploy-staging` (`environment: staging`) | `deploy_staging` (`environment: staging`) |
| Production Deploy | `Deploy to Production` (port `3000`, optional approval) | `deploy-production` (`environment: production`) | `deploy_production` (`environment: production`) |

## Local Verification

```bash
npm run lint
npm test
npm run test:junit
npm run build
```

### Local Automated Deployment Test

On Linux/macOS/Git Bash:
```bash
bash deploy/deploy.sh staging 1.0.0
```

On Windows PowerShell:
```powershell
.\deploy\deploy.ps1 -Environment staging -AppVersion 1.0.0
```

## Running Jenkins Locally

1. Start the Jenkins controller with Docker Compose:
   ```bash
   docker compose --profile ci up -d jenkins
   ```
2. Open `http://localhost:8080`, retrieve the initial admin password (`docker exec lab7-jenkins cat /var/jenkins_home/secrets/initialAdminPassword`), and install suggested plugins (plus NodeJS / Pipeline if needed).
3. Create a **Pipeline** (or **Multibranch Pipeline**) job pointing to this repository's `Jenkinsfile`.

## GitHub Actions & GitLab CI Setup

- **GitHub Actions**: Push this repository to GitHub (`main` and `develop` branches). Configure optional environment protection rules for `staging` and `production` under **Settings -> Environments**. `GITHUB_TOKEN` is used automatically to publish container images to `ghcr.io`.
- **GitLab CI**: Push to a GitLab project with Container Registry and Docker Runner enabled. `CI_REGISTRY_USER`, `CI_REGISTRY_PASSWORD`, and `CI_REGISTRY_IMAGE` are automatically injected by GitLab CI.
