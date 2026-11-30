#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-staging}"
APP_VERSION="${2:-1.0.0}"
DEPLOY_MODE="${DEPLOY_MODE:-auto}" # auto | docker | artifact
IMAGE_NAME="${IMAGE_NAME:-lab7-cicd-demo}"

case "$ENVIRONMENT" in
  staging)
    HOST_PORT="${PORT:-3001}"
    ;;
  production)
    HOST_PORT="${PORT:-3000}"
    ;;
  *)
    echo "Unsupported environment: $ENVIRONMENT (expected staging or production)" >&2
    exit 1
    ;;
esac

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTAINER_NAME="lab7-cicd-${ENVIRONMENT}"
DEPLOY_DIR="${ROOT_DIR}/.deployments/${ENVIRONMENT}"

if [[ "$DEPLOY_MODE" == "auto" ]]; then
  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    DEPLOY_MODE="docker"
  else
    DEPLOY_MODE="artifact"
  fi
fi

echo "Deploying version=${APP_VERSION} to environment=${ENVIRONMENT} (mode=${DEPLOY_MODE}, port=${HOST_PORT})"

verify_health() {
  local url="http://127.0.0.1:${HOST_PORT}/health"
  for attempt in $(seq 1 15); do
    if node -e "fetch('${url}').then(r => { if (!r.ok) process.exit(1); return r.json(); }).then(d => { console.log(JSON.stringify(d)); process.exit(d.status === 'healthy' ? 0 : 1); }).catch(() => process.exit(1))" 2>/dev/null; then
      echo "Health check passed on attempt ${attempt}: ${url}"
      return 0
    fi
    sleep 1
  done
  echo "Health check failed for ${url}" >&2
  return 1
}

if [[ "$DEPLOY_MODE" == "docker" ]]; then
  IMAGE_TAG="${IMAGE_NAME}:${APP_VERSION}"
  if ! docker image inspect "${IMAGE_TAG}" >/dev/null 2>&1; then
    docker build -t "${IMAGE_TAG}" "${ROOT_DIR}"
  fi

  PREVIOUS_IMAGE="$(docker inspect --format='{{.Config.Image}}' "${CONTAINER_NAME}" 2>/dev/null || true)"
  docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true

  docker run -d \
    --name "${CONTAINER_NAME}" \
    -p "${HOST_PORT}:3000" \
    -e "APP_ENV=${ENVIRONMENT}" \
    -e "APP_VERSION=${APP_VERSION}" \
    -e "PORT=3000" \
    --restart unless-stopped \
    "${IMAGE_TAG}" >/dev/null

  if ! verify_health; then
    echo "Deployment failed health check; rolling back..." >&2
    docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
    if [[ -n "${PREVIOUS_IMAGE}" ]]; then
      docker run -d \
        --name "${CONTAINER_NAME}" \
        -p "${HOST_PORT}:3000" \
        -e "APP_ENV=${ENVIRONMENT}" \
        -e "PORT=3000" \
        --restart unless-stopped \
        "${PREVIOUS_IMAGE}" >/dev/null || true
    fi
    exit 1
  fi
else
  if [[ ! -d "${ROOT_DIR}/dist" ]]; then
    APP_VERSION="${APP_VERSION}" node "${ROOT_DIR}/scripts/build.js"
  fi

  mkdir -p "${DEPLOY_DIR}"
  if [[ -f "${DEPLOY_DIR}/app.pid" ]]; then
    OLD_PID="$(cat "${DEPLOY_DIR}/app.pid")"
    if kill -0 "${OLD_PID}" >/dev/null 2>&1; then
      kill "${OLD_PID}" >/dev/null 2>&1 || true
      sleep 1
    fi
  fi

  rm -rf "${DEPLOY_DIR}/current"
  cp -R "${ROOT_DIR}/dist" "${DEPLOY_DIR}/current"

  APP_ENV="${ENVIRONMENT}" APP_VERSION="${APP_VERSION}" PORT="${HOST_PORT}" \
    nohup node "${DEPLOY_DIR}/current/src/server.js" > "${DEPLOY_DIR}/app.log" 2>&1 &
  NEW_PID=$!
  echo "${NEW_PID}" > "${DEPLOY_DIR}/app.pid"

  if ! verify_health; then
    kill "${NEW_PID}" >/dev/null 2>&1 || true
    cat "${DEPLOY_DIR}/app.log" >&2 || true
    exit 1
  fi
fi

echo "Deployment to ${ENVIRONMENT} succeeded."
