#!/usr/bin/env bash
set -euo pipefail

# Usage: ./bash/data_colmap2gs.sh <data_directory> [iterations] [train.py options...]
# Example: ./bash/data_colmap2gs.sh ./data/south-building 30000 --resolution 2
# Activate the gaussian_splatting Conda environment before running this script.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <data_directory> [iterations] [train.py options...]" >&2
    exit 1
fi

SOURCE="$(realpath "$1")"
SCENE="$(basename "$SOURCE")"
ITERATIONS="${2:-30000}"
COLMAP="${SOURCE}/dense/0"
INPUT="${SOURCE}/gs_input"
MODEL="${ROOT}/output/${SCENE}"
shift
[[ $# -eq 0 ]] || shift

[[ -d "$SOURCE" ]] || {
    echo "Error: data directory not found: $SOURCE" >&2
    exit 1
}

[[ -f "${ROOT}/gaussian-splatting/train.py" ]] || {
    echo "Error: gaussian-splatting/train.py not found" >&2
    exit 1
}
[[ -d "${COLMAP}/images" ]] || {
    echo "Error: missing ${COLMAP}/images" >&2
    exit 1
}

# sparse/0 must be writable: 3DGS creates points3D.ply here on first load.
mkdir -p "${INPUT}/sparse"
[[ ! -L "${INPUT}/sparse/0" ]] || rm "${INPUT}/sparse/0"
mkdir -p "${INPUT}/sparse/0"
ln -sfn "${COLMAP}/images" "${INPUT}/images"

for file in cameras.bin images.bin points3D.bin; do
    [[ -f "${COLMAP}/sparse/${file}" ]] || {
        echo "Error: missing ${COLMAP}/sparse/${file}" >&2
        exit 1
    }
    ln -sfn "${COLMAP}/sparse/${file}" "${INPUT}/sparse/0/${file}"
done

echo "Scene: ${SCENE}"
echo "Input: ${INPUT}"
echo "Output: ${MODEL}"

cd "${ROOT}/gaussian-splatting"
python train.py -s "${INPUT}" -m "${MODEL}" \
    --iterations "${ITERATIONS}" "$@"
