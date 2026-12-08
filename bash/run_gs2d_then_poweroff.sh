#!/usr/bin/env bash
set -uo pipefail

project_dir="/home/rog-b860i-ubuntu/Documents/Project_robotics/3DGS"
log_file="$project_dir/gs2d_umi_space_new.log"

cd "$project_dir" || exit 1

{
  echo "[$(date --iso-8601=seconds)] Starting data_colmap2gs2d.sh"
  ./bash/data_colmap2gs2d.sh ./data/umi_space_new 1
  job_status=$?
  echo "[$(date --iso-8601=seconds)] Generation finished with status $job_status"
  echo "[$(date --iso-8601=seconds)] Powering off in 30 seconds"
  sleep 30
  sync
  sudo -n /sbin/shutdown -P now || systemctl poweroff
} >>"$log_file" 2>&1
