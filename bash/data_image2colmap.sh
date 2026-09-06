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

# Gaussian Splatting only needs a sparse model and undistorted images. Do not
# run PatchMatch, stereo fusion, or Poisson meshing from COLMAP's dense stage.
# Those stages add substantial work and Poisson meshing can crash on tiny
# disconnected models even when the main sparse model is valid.
if [[ -f "$DATA_DIR/sparse/0/cameras.bin" &&
      -f "$DATA_DIR/sparse/0/images.bin" &&
      -f "$DATA_DIR/sparse/0/points3D.bin" ]]; then
    echo "复用已有稀疏模型：$DATA_DIR/sparse/0"
else
    docker run --rm --gpus all \
        -v "$DATA_DIR:/working" \
        -w /working \
        "$COLMAP_IMAGE" \
        colmap automatic_reconstructor \
            --image_path /working/images \
            --workspace_path /working \
            --use_gpu 0 \
            --dense 0
fi

echo "生成 Gaussian Splatting 所需的去畸变图像"
docker run --rm \
    -v "$DATA_DIR:/working" \
    -w /working \
    "$COLMAP_IMAGE" \
    colmap image_undistorter \
        --image_path /working/images \
        --input_path /working/sparse/0 \
        --output_path /working/undistorted \
        --output_type COLMAP

echo "COLMAP 处理完成：$DATA_DIR"
