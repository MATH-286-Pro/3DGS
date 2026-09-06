#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/2] 安装并配置 NVIDIA Container Toolkit"
"${SCRIPT_DIR}/install_nvidia.sh"

echo "[2/2] 下载第三方仓库"
"${SCRIPT_DIR}/install_repo.sh"

echo "项目基础安装完成。"
