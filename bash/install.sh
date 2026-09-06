#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

############ 安装 nvidia-container-toolkit ############

# 1. 安装依赖
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  ca-certificates curl gnupg2

# 2. 添加 NVIDIA 软件源及签名密钥
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
  | sudo gpg --dearmor --yes \
      -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg

curl -sL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
  | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
  | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list

# 3. 安装 Toolkit
sudo apt-get update

export NVIDIA_CONTAINER_TOOLKIT_VERSION=1.20.0-1
sudo apt-get install -y \
  nvidia-container-toolkit=${NVIDIA_CONTAINER_TOOLKIT_VERSION} \
  nvidia-container-toolkit-base=${NVIDIA_CONTAINER_TOOLKIT_VERSION} \
  libnvidia-container-tools=${NVIDIA_CONTAINER_TOOLKIT_VERSION} \
  libnvidia-container1=${NVIDIA_CONTAINER_TOOLKIT_VERSION}

# 4. 配置 Docker 使用 NVIDIA Runtime
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker


####### 安装 3DGS 处理库 #######

# 第三方仓库放在隐藏目录中，再通过软连接暴露到项目根目录。
# 这样主项目不需要使用 git submodule，同时已有脚本中的路径保持不变。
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

# COLMAP 当前不依赖子模块，使用普通 clone。
clone_repository \
  "colmap" \
  "https://github.com/colmap/colmap.git" \
  "false"

# gaussian-splatting 依赖多个子模块，必须递归克隆。
clone_repository \
  "gaussian-splatting" \
  "https://github.com/graphdeco-inria/gaussian-splatting.git" \
  "true"

echo "3DGS 第三方仓库准备完成。"
