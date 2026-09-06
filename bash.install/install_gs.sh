#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

conda create -n gaussian_splatting python=3.10 -y
conda activate gaussian_splatting

python -m pip install --upgrade pip setuptools wheel ninja

pip install torch torchvision torchaudio \
  --index-url https://download.pytorch.org/whl/cu128

conda install -c nvidia cuda-toolkit=12.8 -y

# 配置 conda 环境
conda env config vars set CUDA_HOME="$CONDA_PREFIX"
conda deactivate
conda activate gaussian_splatting

# 安装 python 依赖
cd "${ROOT}/gaussian-splatting-3d"
pip install plyfile tqdm opencv-python joblib

export CUDA_HOME="$CONDA_PREFIX"
export PATH="$CUDA_HOME/bin:$PATH"
export TORCH_CUDA_ARCH_LIST="12.0"

export CC=/usr/bin/gcc
export CXX=/usr/bin/g++
export CUDAHOSTCXX=/usr/bin/g++
export MAX_JOBS=4

pip install ./submodules/diff-gaussian-rasterization \
  --no-build-isolation --no-cache-dir

pip install ./submodules/simple-knn \
  --no-build-isolation --no-cache-dir

pip install ./submodules/fused-ssim \
  --no-build-isolation --no-cache-dir



# 安装 2D Gaussian Splatting 额外依赖。
pip install \
  open3d \
  mediapy \
  lpips \
  scikit-image \
  trimesh

export CC=/usr/bin/gcc
export CXX=/usr/bin/g++
export CUDAHOSTCXX=/usr/bin/g++
export CUDA_HOME="$CONDA_PREFIX"
export TORCH_CUDA_ARCH_LIST="12.0"
export MAX_JOBS=4

pip install ./gaussian-splatting-2d/submodules/diff-surfel-rasterization \
  --no-build-isolation --no-cache-dir
