#!/usr/bin/env bash
# Установка GitHub Actions self-hosted runner на продуктовую Linux-ВМ (Ubuntu/WSL).
# 1) На GitHub: Settings → Actions → Runners → New self-hosted runner
# 2) Скопируйте token и выполните:
#    export RUNNER_TOKEN=...
#    bash setup-github-runner.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/sklizeG/tech}"
RUNNER_DIR="${RUNNER_DIR:-/opt/actions-runner}"
LABELS="${LABELS:-pr3-product}"

if [ -z "${RUNNER_TOKEN:-}" ]; then
  echo "Задайте RUNNER_TOKEN (из GitHub → Settings → Actions → Runners)"
  exit 1
fi

sudo mkdir -p "${RUNNER_DIR}"
sudo chown "$(whoami):$(whoami)" "${RUNNER_DIR}"
cd "${RUNNER_DIR}"

if [ ! -f ./config.sh ]; then
  curl -fsSL -o actions-runner.tar.gz \
    https://github.com/actions/runner/releases/download/v2.321.0/actions-runner-linux-x64-2.321.0.tar.gz
  tar xzf actions-runner.tar.gz
  rm -f actions-runner.tar.gz
fi

./config.sh --url "${REPO_URL}" --token "${RUNNER_TOKEN}" \
  --name "pr3-product" --labels "${LABELS}" --work "_work" --unattended

sudo ./svc.sh install
sudo ./svc.sh start
sudo ./svc.sh status

echo "OK: runner зарегистрирован с метками: self-hosted, ${LABELS}"
echo "Проверьте: GitHub → Settings → Actions → Runners (Idle/Online)"
