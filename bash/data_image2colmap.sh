#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "用法: $0 <数据目录>"
    echo "数据目录中应包含 images/ 子目录"
    exit 1
fi

DATA_DIR="$(realpath "$1")"

if [[ ! -d "$DATA_DIR" ]]; then
    echo "错误：数据目录不存在：$DATA_DIR" >&2
    exit 1
fi

if [[ ! -d "$DATA_DIR/images" ]]; then
    echo "错误：找不到图片目录：$DATA_DIR/images" >&2
    exit 1
fi

if docker image inspect colmap:latest >/dev/null 2>&1; then
    COLMAP_IMAGE="colmap:latest"
else
    COLMAP_IMAGE="colmap/colmap:latest"
fi

echo "使用镜像：$COLMAP_IMAGE"
echo "处理目录：$DATA_DIR"

# 直接在容器中执行 COLMAP。这里不启动交互式 bash，也不使用 -it，
# 因此宿主脚本会等待重建命令完成，然后正常继续执行。
docker run --rm \
    -v "$DATA_DIR:/working" \
    -w /working \
    "$COLMAP_IMAGE" \
    colmap automatic_reconstructor \
        --image_path /working/images \
        --workspace_path /working \
        --use_gpu 0

echo "COLMAP 处理完成：$DATA_DIR"
