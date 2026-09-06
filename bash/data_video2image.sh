#!/usr/bin/env bash
set -euo pipefail

# Usage: ./bash/data_video2image.sh <data_directory> [video_to_images.py options...]
# Example: ./bash/data_video2image.sh ./data/umi_space --fps 2 --overwrite

if [[ $# -lt 1 ]]; then
    echo "用法: $0 <数据目录> [抽帧选项...]" >&2
    echo "数据目录的 video/ 中应当只有一个视频文件" >&2
    exit 1
fi

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="$(realpath "$1")"
shift

[[ -d "$DATA_DIR" ]] || {
    echo "错误：数据目录不存在：$DATA_DIR" >&2
    exit 1
}
[[ -d "$DATA_DIR/video" ]] || {
    echo "错误：找不到视频目录：$DATA_DIR/video" >&2
    exit 1
}
[[ -f "$ROOT/video2image/video_to_images.py" ]] || {
    echo "错误：找不到 $ROOT/video2image/video_to_images.py" >&2
    exit 1
}

shopt -s nullglob nocaseglob
VIDEOS=(
    "$DATA_DIR"/video/*.mov
    "$DATA_DIR"/video/*.mp4
    "$DATA_DIR"/video/*.mkv
    "$DATA_DIR"/video/*.avi
    "$DATA_DIR"/video/*.m4v
)
shopt -u nullglob nocaseglob

if [[ ${#VIDEOS[@]} -ne 1 ]]; then
    echo "错误：$DATA_DIR/video 中应当有且只有一个视频，当前找到 ${#VIDEOS[@]} 个" >&2
    exit 1
fi

echo "输入视频：${VIDEOS[0]}"
echo "图片目录：$DATA_DIR/images"

# 未提供抽帧选项时，保持原脚本的默认行为：每秒提取 2 帧。
if [[ $# -eq 0 ]]; then
    set -- --fps 2
fi

python3 "$ROOT/video2image/video_to_images.py" \
    "${VIDEOS[0]}" \
    "$DATA_DIR/images" \
    "$@"
