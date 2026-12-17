#!/usr/bin/env bash
# Деплой на продуктовый сервер через Docker.
# Запускается GitHub Actions job «deploy» на self-hosted runner.
set -euo pipefail

# GitHub Actions передаёт эти переменные автоматически:
#   GITHUB_SHA     — полный хеш коммита
#   GITHUB_RUN_ID  — номер запуска workflow
SHORT_SHA="${GITHUB_SHA:0:7}"
IMAGE_NAME="mortgage-ci"
CONTAINER_NAME="mortgage-ci"

echo "=== Build Docker image for commit ${SHORT_SHA} ==="
docker build -t "${IMAGE_NAME}:${SHORT_SHA}" -t "${IMAGE_NAME}:latest" .

echo "=== Stop old container (if any) ==="
docker rm -f "${CONTAINER_NAME}" 2>/dev/null || true

# Если раньше крутился systemd-сервис на :8080 — остановим, чтобы порт был свободен
if systemctl is-active --quiet pr3-mortgage 2>/dev/null; then
  sudo systemctl stop pr3-mortgage || true
fi

echo "=== Start new container ==="
docker run -d \
  --name "${CONTAINER_NAME}" \
  --restart unless-stopped \
  -p 8080:8080 \
  -e "APP_VERSION=${SHORT_SHA}" \
  "${IMAGE_NAME}:${SHORT_SHA}"

echo "=== Health check ==="
for _ in 1 2 3 4 5 6 7 8; do
  HEALTH=$(curl -fsS http://127.0.0.1:8080/health || true)
  if echo "${HEALTH}" | grep -q "${SHORT_SHA}"; then
    echo "Deployed ${SHORT_SHA}"
    echo "${HEALTH}"
    exit 0
  fi
  sleep 2
done

echo "Health check failed: ${HEALTH}"
exit 1
