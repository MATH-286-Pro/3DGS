
## Colmap
```bash
# 教程 
https://colmap.github.io/
```

## image 2 colmap
```bash
# 安装 docker CUDA 版本
docker pull colmap/colmap:latest

# 创建 data
把你录的视频变成 images 放在 /xxxxxx/images 文件夹

# 样本数据
https://demuc.de/colmap/datasets/

# 运行 docker CUDA https://github.com/colmap/colmap/tree/main/docker
./bash/data_image2colmap

# 进入 container 后运行
colmap automatic_reconstructor \
  --image_path ./images \
  --workspace_path . \
  --use_gpu 0
```

## colmap 2 point cloud
```bash
./bash/data_colmap2gs.sh
```




# diff-gaussian-rasterization 编译兼容性修改

修改文件：

```text
gaussian-splatting/submodules/diff-gaussian-rasterization/cuda_rasterizer/rasterizer_impl.h
```

该头文件直接使用了 `std::uintptr_t`、`uint32_t` 和 `uint64_t`，但上游版本没有直接包含定义这些定宽整数类型的标准头文件。为避免依赖其他头文件的间接包含、并提高不同 CUDA/GCC 版本下的编译兼容性，在头文件开头加入：

```diff
 #include <iostream>
 #include <vector>
+#include <cstdint>
 #include "rasterizer.h"
 #include <cuda_runtime_api.h>
```

当前文件相对上游还补充了文件末尾换行；这一项仅修正文件格式，不影响程序行为。

在全新克隆或重新初始化 submodule 后，需要再次应用上述修改，然后重新安装扩展：

```bash
cd /home/rog-b860i-ubuntu/Documents/Project_robotics/3DGS

pip install ./gaussian-splatting/submodules/diff-gaussian-rasterization \
  --no-build-isolation --no-cache-dir
```
