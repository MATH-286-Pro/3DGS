#!/usr/bin/env bash
set -euo pipefail

# Usage: ./bash/data_colmap2gs3d.sh <data_directory> <dense_index> [iterations] [train.py options...]
# Example: ./bash/data_colmap2gs3d.sh ./data/south-building 1 30000 --resolution 2
# Run bash.install/install_gs.sh once before using this script.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $# -lt 2 ]]; then
    echo "Usage: $0 <data_directory> <dense_index> [iterations] [train.py options...]" >&2
    exit 1
fi

SOURCE="$(realpath "$1")"
SCENE="$(basename "$SOURCE")"
DENSE_INDEX="$2"
ITERATIONS="${3:-30000}"
INPUT="${SOURCE}/gs_input"
MODEL="${SOURCE}/3dgs"
shift 2
[[ $# -eq 0 ]] || shift

[[ "$DENSE_INDEX" =~ ^[0-9]+$ ]] || {
    echo "Error: dense index must be a non-negative integer: $DENSE_INDEX" >&2
    exit 1
}

[[ -d "$SOURCE" ]] || {
    echo "Error: data directory not found: $SOURCE" >&2
    exit 1
}

[[ -f "${ROOT}/gaussian-splatting-3d/train.py" ]] || {
    echo "Error: gaussian-splatting-3d/train.py not found" >&2
    exit 1
}

[[ -x "${ROOT}/.venv/bin/python" ]] || {
    echo "Error: uv environment not found; run ${ROOT}/bash.install/install_gs.sh first" >&2
    exit 1
}

COLMAP="${SOURCE}/dense/${DENSE_INDEX}"
[[ -d "${COLMAP}/images" && -d "${COLMAP}/sparse" ]] || {
    echo "Error: no COLMAP model found at ${COLMAP}" >&2
    exit 1
}

IMAGE_COUNT="$(find "${COLMAP}/images" -maxdepth 1 -type f | wc -l)"

[[ -d "${COLMAP}/images" ]] || {
    echo "Error: missing ${COLMAP}/images" >&2
    exit 1
}

# sparse/0 must be writable: 3DGS creates points3D.ply here on first load.
mkdir -p "${INPUT}/sparse"
[[ ! -L "${INPUT}/sparse/0" ]] || rm "${INPUT}/sparse/0"
mkdir -p "${INPUT}/sparse/0"
ln -sfn "${COLMAP}/images" "${INPUT}/images"

# This file is generated from points3D.bin. Remove a cache left by another
# dense model before relinking the selected model below.
rm -f "${INPUT}/sparse/0/points3D.ply"

for file in cameras.bin images.bin points3D.bin; do
    [[ -f "${COLMAP}/sparse/${file}" ]] || {
        echo "Error: missing ${COLMAP}/sparse/${file}" >&2
        exit 1
    }
    ln -sfn "${COLMAP}/sparse/${file}" "${INPUT}/sparse/0/${file}"
done

echo "Scene: ${SCENE}"
echo "COLMAP model: ${COLMAP} (${IMAGE_COUNT} images)"
echo "Input: ${INPUT}"
echo "Output: ${MODEL}"

cd "${ROOT}/gaussian-splatting-3d"
uv run --project "${ROOT}" --no-sync python train.py -s "${INPUT}" -m "${MODEL}" \
    --iterations "${ITERATIONS}" "$@"
