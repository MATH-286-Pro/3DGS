#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

UV_BIN="${UV_BIN:-uv}"
UV_CACHE_DIR="${UV_CACHE_DIR:-${ROOT}/.uv-cache}"
export UV_CACHE_DIR

command -v "${UV_BIN}" >/dev/null 2>&1 || {
  echo "错误：未找到 uv。请先安装：https://docs.astral.sh/uv/" >&2
  exit 1
}

for repository in gaussian-splatting-3d gaussian-splatting-2d; do
  [[ -d "${ROOT}/${repository}/submodules" ]] || {
    echo "错误：缺少 ${repository}，请先运行 ${ROOT}/bash.install/install_repo.sh" >&2
    exit 1
  }
done

cuda_release() {
  local cuda_root="$1"
  "${cuda_root}/bin/nvcc" --version 2>/dev/null \
    | sed -n 's/.*release \([0-9][0-9.]*\).*/\1/p' \
    | head -n 1
}

find_cuda_home() {
  local candidate=""
  local nvcc_path=""
  local -a candidates=()

  [[ -z "${CUDA_HOME:-}" ]] || candidates+=("${CUDA_HOME}")
  candidates+=("/usr/local/cuda-12.8" "/usr/local/cuda" "/opt/cuda-12.8" "/opt/cuda")

  if command -v nvcc >/dev/null 2>&1; then
    nvcc_path="$(readlink -f "$(command -v nvcc)")"
    candidates+=("$(dirname "$(dirname "${nvcc_path}")")")
  fi

  # Migration fallback: reuse only the CUDA compiler from the previous Conda
  # environment. Python and project packages still live exclusively in .venv.
  if command -v conda >/dev/null 2>&1; then
    nvcc_path="$(conda run -n gaussian_splatting which nvcc 2>/dev/null || true)"
    [[ -z "${nvcc_path}" ]] || candidates+=("$(dirname "$(dirname "${nvcc_path}")")")
  fi

  for candidate in "${candidates[@]}"; do
    if [[ -x "${candidate}/bin/nvcc" && "$(cuda_release "${candidate}")" == "12.8" ]]; then
      printf '%s\n' "${candidate}"
      return 0
    fi
  done
  return 1
}

CUDA_HOME="$(find_cuda_home)" || {
  echo "错误：PyTorch cu128 扩展需要 CUDA Toolkit 12.8（包括 nvcc）。" >&2
  echo "请安装 CUDA Toolkit 12.8，或通过 CUDA_HOME=/path/to/cuda-12.8 指定路径。" >&2
  exit 1
}
export CUDA_HOME
export PATH="${CUDA_HOME}/bin:${PATH}"
export CC="${CC:-/usr/bin/gcc}"
export CXX="${CXX:-/usr/bin/g++}"
export CUDAHOSTCXX="${CUDAHOSTCXX:-${CXX}}"
export TORCH_CUDA_ARCH_LIST="${TORCH_CUDA_ARCH_LIST:-12.0}"
export MAX_JOBS="${MAX_JOBS:-4}"

echo "uv: $("${UV_BIN}" --version)"
echo "CUDA_HOME: ${CUDA_HOME} (CUDA $(cuda_release "${CUDA_HOME}"))"
echo "TORCH_CUDA_ARCH_LIST: ${TORCH_CUDA_ARCH_LIST}"

cd "${ROOT}"
"${UV_BIN}" sync

"${UV_BIN}" run --no-sync python - <<'PY'
import torch
import diff_gaussian_rasterization
import diff_surfel_rasterization
import fused_ssim
import simple_knn._C

print(f"Python/PyTorch environment ready: torch={torch.__version__}, CUDA runtime={torch.version.cuda}")
print("3DGS and 2DGS CUDA extensions imported successfully")
PY
