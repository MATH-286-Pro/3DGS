#!/usr/bin/env bash
set -euo pipefail

# Open an interactive COLMAP container for a scene directory.
# Usage: ./bash/image2colmap_container.sh <data_directory>
# Inside the container, the data directory is available at /working.

if [[ $# -ne 1 ]]; then
    echo "用法: $0 <数据目录>" >&2
    echo "数据目录中应包含 images/ 子目录" >&2
    exit 1
fi

DATA_DIR="$(realpath "$1")"

[[ -d "$DATA_DIR" ]] || {
    echo "错误：数据目录不存在：$DATA_DIR" >&2
    exit 1
}

[[ -d "$DATA_DIR/images" ]] || {
    echo "错误：找不到图片目录：$DATA_DIR/images" >&2
    exit 1
}

if docker image inspect colmap:latest >/dev/null 2>&1; then
    COLMAP_IMAGE="colmap:latest"
else
    COLMAP_IMAGE="colmap/colmap:latest"
fi

echo "使用镜像：$COLMAP_IMAGE"
echo "宿主机目录：$DATA_DIR"
echo "容器内目录：/working"
echo "退出容器：exit 或 Ctrl-D"
echo
echo "进入后可运行，例如："
echo "  colmap automatic_reconstructor --image_path /working/images --workspace_path /working --use_gpu 0 --dense 0"
echo "  colmap image_undistorter --image_path /working/images --input_path /working/sparse/0 --output_path /working/undistorted --output_type COLMAP"
echo

exec docker run --rm --gpus all -it \
    -v "$DATA_DIR:/working" \
    -w /working \
    --entrypoint /bin/bash \
    "$COLMAP_IMAGE"
