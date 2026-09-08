#!/bin/bash

FOLDER=$"{my_house/3dgs/point_cloud/iteration_7000/}"

python3 -m transform.mesh_transform \
  data/umi_space_precise/2dgs/point_cloud/iteration_30000/point_cloud.ply \
  data/umi_space_precise/2dgs/point_cloud/iteration_30000/point_cloud_transform.ply \
  data/umi_space_precise/dense/0/meshed-poisson.ply \
  --output data/umi_space_precise/2dgs/point_cloud/iteration_30000/mesh_transform.ply