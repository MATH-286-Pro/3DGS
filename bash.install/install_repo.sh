#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

# 第三方仓库放在隐藏目录中，再通过软连接暴露到项目根目录。
# 这样主项目不需要使用 git submodule，同时训练脚本中的路径保持稳定。
REPOSITORIES_DIR="${ROOT}/.repositories"
mkdir -p "${REPOSITORIES_DIR}"

clone_repository() {
  local name="$1"
  local url="$2"
  local recursive="$3"
  local repository_path="${REPOSITORIES_DIR}/${name}"
  local link_path="${ROOT}/${name}"

  if [[ -e "${repository_path}" ]]; then
    if [[ ! -d "${repository_path}/.git" ]]; then
      echo "错误：${repository_path} 已存在，但不是 Git 仓库" >&2
      return 1
    fi
    echo "仓库已存在，跳过 clone：${repository_path}"
    if [[ "${recursive}" == "true" ]]; then
      git -C "${repository_path}" submodule update --init --recursive
    fi
  else
    echo "正在克隆 ${name}..."
    if [[ "${recursive}" == "true" ]]; then
      git clone --recursive "${url}" "${repository_path}"
    else
      git clone "${url}" "${repository_path}"
    fi
  fi

  if [[ -L "${link_path}" ]]; then
    if [[ "$(readlink -f "${link_path}")" != "$(readlink -f "${repository_path}")" ]]; then
      echo "错误：${link_path} 已链接到其他位置" >&2
      return 1
    fi
    echo "软连接已存在：${link_path}"
  elif [[ -e "${link_path}" ]]; then
    echo "错误：${link_path} 已存在且不是软连接，未执行覆盖" >&2
    echo "请先备份或移动该目录，再重新运行安装脚本" >&2
    return 1
  else
    ln -s ".repositories/${name}" "${link_path}"
    echo "已创建软连接：${link_path} -> .repositories/${name}"
  fi
}

ensure_cstdint_include() {
  local header="$1"

  [[ -f "${header}" ]] || {
    echo "错误：未找到需要修补的头文件：${header}" >&2
    return 1
  }

  if grep -qx '#include <cstdint>' "${header}"; then
    echo "兼容性补丁已存在：${header}"
  else
    sed -i '/^#include <vector>$/a #include <cstdint>' "${header}"
    echo "已添加 <cstdint> 兼容性补丁：${header}"
  fi
}

# COLMAP 当前不依赖子模块，使用普通 clone。
clone_repository \
  "colmap" \
  "https://github.com/colmap/colmap.git" \
  "false"

# 3D Gaussian Splatting 依赖多个子模块，必须递归克隆。
clone_repository \
  "gaussian-splatting-3d" \
  "https://github.com/graphdeco-inria/gaussian-splatting.git" \
  "true"

# 2D Gaussian Splatting 同样依赖 CUDA 子模块，必须递归克隆。
clone_repository \
  "gaussian-splatting-2d" \
  "https://github.com/hbb1/2d-gaussian-splatting.git" \
  "true"

# 新版 GCC/CUDA 不应依赖其他头文件间接提供定宽整数类型。
ensure_cstdint_include \
  "${REPOSITORIES_DIR}/gaussian-splatting-3d/submodules/diff-gaussian-rasterization/cuda_rasterizer/rasterizer_impl.h"
ensure_cstdint_include \
  "${REPOSITORIES_DIR}/gaussian-splatting-2d/submodules/diff-surfel-rasterization/cuda_rasterizer/rasterizer_impl.h"

echo "Gaussian Splatting 第三方仓库准备完成。"
