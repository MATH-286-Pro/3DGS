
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
cd ~/Documents/Project_robotics/3DGS/gaussian-splatting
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