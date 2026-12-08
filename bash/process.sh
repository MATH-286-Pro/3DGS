#!/usr/bin/env bash
set -euo pipefail

# Run the complete video -> COLMAP -> 3DGS pipeline.
# Usage: ./bash/process.sh <data_directory> <dense_index> [iterations] [train.py options...]
# Example: ./bash/process.sh ./data/umi_space 1 30000 --resolution 2

if [[ $# -lt 2 ]]; then
    echo "用法: $0 <数据目录> <dense 编号> [训练迭代次数] [train.py 选项...]" >&2
    exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DATA_DIR="$(realpath "$1")"
shift

[[ -d "$DATA_DIR" ]] || {
    echo "错误：数据目录不存在：$DATA_DIR" >&2
    exit 1
}

echo "============================================================"
echo "[1/3] 从视频提取图片"
echo "============================================================"
"$SCRIPT_DIR/data_video2image.sh" "$DATA_DIR"

echo "============================================================"
echo "[2/3] 使用 COLMAP 重建"
echo "============================================================"
"$SCRIPT_DIR/data_image2colmap.sh" "$DATA_DIR"

echo "============================================================"
echo "[3/3] 训练 Gaussian Splatting"
echo "============================================================"
"$SCRIPT_DIR/data_colmap2gs3d.sh" "$DATA_DIR" "$@"

echo "============================================================"
echo "全部处理完成：$DATA_DIR"
echo "============================================================"
