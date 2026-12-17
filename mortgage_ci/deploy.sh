#!/usr/bin/env bash
# Деплой на продуктовый сервер.
# 1) Если есть рабочий Docker — собираем образ и запускаем контейнер.
# 2) Иначе — выкладка в /opt/pr3-mortgage + systemd (gunicorn из /opt/venv-prod).
set -euo pipefail

SHORT_SHA="${GITHUB_SHA:0:7}"
APP_ROOT=/opt/pr3-mortgage
RELEASE_DIR="${APP_ROOT}/releases/${GITHUB_RUN_ID:-manual}"
IMAGE_NAME="mortgage-ci"
CONTAINER_NAME="mortgage-ci"

docker_works() {
  command -v docker >/dev/null 2>&1 || return 1
  # Stub от Docker Desktop без интеграции с WSL даёт ошибку — ловим её
  docker info >/dev/null 2>&1
}

deploy_with_docker() {
  echo "=== Docker deploy for ${SHORT_SHA} ==="
  docker build -t "${IMAGE_NAME}:${SHORT_SHA}" -t "${IMAGE_NAME}:latest" .
  docker rm -f "${CONTAINER_NAME}" 2>/dev/null || true
  if systemctl is-active --quiet pr3-mortgage 2>/dev/null; then
    sudo systemctl stop pr3-mortgage || true
  fi
  docker run -d \
    --name "${CONTAINER_NAME}" \
    --restart unless-stopped \
    -p 8080:8080 \
    -e "APP_VERSION=${SHORT_SHA}" \
    "${IMAGE_NAME}:${SHORT_SHA}"
}

deploy_with_systemd() {
  echo "=== Systemd/venv deploy for ${SHORT_SHA} ==="
  mkdir -p "${RELEASE_DIR}"
  rsync -a --delete \
    --exclude '.venv' \
    --exclude '.venv-ci' \
    --exclude '.git' \
    --exclude '__pycache__' \
    --exclude '.pytest_cache' \
    ./ "${RELEASE_DIR}/"

  ln -sfn "${RELEASE_DIR}" "${APP_ROOT}/current"
  echo "${SHORT_SHA}" > "${APP_ROOT}/current/VERSION"

  # Постоянный venv на продукте (создаём один раз)
  if [ ! -x /opt/venv-prod/bin/gunicorn ]; then
    echo "Creating /opt/venv-prod ..."
    sudo python3 -m venv /opt/venv-prod
    sudo /opt/venv-prod/bin/pip install -r "${RELEASE_DIR}/requirements.txt"
    sudo chown -R "$(whoami):$(whoami)" /opt/venv-prod
  fi

  # unit-файл: gunicorn из /opt/venv-prod
  sudo tee /etc/systemd/system/pr3-mortgage.service >/dev/null <<EOF
[Unit]
Description=PR3 Mortgage Calculator
After=network.target

[Service]
User=$(whoami)
Group=$(id -gn)
WorkingDirectory=${APP_ROOT}/current
Environment=APP_VERSION_FILE=${APP_ROOT}/current/VERSION
ExecStart=/opt/venv-prod/bin/gunicorn -b 0.0.0.0:8080 app:app
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

  sudo systemctl daemon-reload
  sudo systemctl enable pr3-mortgage
  sudo systemctl restart pr3-mortgage
}

health_ok() {
  local i HEALTH
  for i in 1 2 3 4 5 6 7 8; do
    HEALTH=$(curl -fsS http://127.0.0.1:8080/health || true)
    if echo "${HEALTH}" | grep -q "${SHORT_SHA}"; then
      echo "Deployed ${SHORT_SHA}"
      echo "${HEALTH}"
      return 0
    fi
    sleep 2
  done
  echo "Health check failed: ${HEALTH}"
  return 1
}

# Нужны права на /opt для systemd-пути
sudo mkdir -p "${APP_ROOT}/releases"
sudo chown -R "$(whoami):$(whoami)" "${APP_ROOT}"

if docker_works; then
  deploy_with_docker
else
  echo "Docker недоступен в этой среде — используем systemd/venv"
  deploy_with_systemd
fi

health_ok
