#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/3] 安装并配置 NVIDIA Container Toolkit"
"${SCRIPT_DIR}/install_nvidia.sh"

echo "[2/3] 下载第三方仓库"
"${SCRIPT_DIR}/install_repo.sh"

echo "[3/3] 使用 uv 创建 Python 环境并编译 Gaussian Splatting 扩展"
"${SCRIPT_DIR}/install_gs.sh"

echo "项目安装完成。"
