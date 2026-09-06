#!/usr/bin/env python3
"""Extract video frames into an image directory for COLMAP."""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path


def positive_float(value: str) -> float:
    number = float(value)
    if number <= 0:
        raise argparse.ArgumentTypeError("必须大于 0")
    return number


def positive_int(value: str) -> int:
    number = int(value)
    if number <= 0:
        raise argparse.ArgumentTypeError("必须是大于 0 的整数")
    return number


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="将视频抽帧为适合 COLMAP 使用的连续编号图像。",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("video", type=Path, help="输入视频路径")
    parser.add_argument("output_dir", type=Path, help="图像输出目录")

    sampling = parser.add_mutually_exclusive_group()
    sampling.add_argument(
        "--fps", type=positive_float, help="每秒提取的图像数，例如 2 表示每秒 2 张"
    )
    sampling.add_argument(
        "--every-n-frames",
        type=positive_int,
        metavar="N",
        help="每 N 个原始视频帧提取一张",
    )

    parser.add_argument("--start", type=float, default=0.0, help="起始时间（秒）")
    parser.add_argument("--end", type=float, help="结束时间（秒）")
    parser.add_argument(
        "--format", choices=("jpg", "png"), default="jpg", help="输出图像格式"
    )
    parser.add_argument(
        "--quality",
        type=int,
        default=2,
        metavar="Q",
        help="JPG 质量，范围 2（最好）到 31（最差）；PNG 时忽略",
    )
    parser.add_argument(
        "--overwrite", action="store_true", help="允许覆盖同名的已有图像"
    )
    return parser.parse_args()


def validate_args(args: argparse.Namespace) -> None:
    if not args.video.is_file():
        raise ValueError(f"输入视频不存在或不是文件: {args.video}")
    if args.start < 0:
        raise ValueError("--start 不能小于 0")
    if args.end is not None and args.end <= args.start:
        raise ValueError("--end 必须大于 --start")
    if not 2 <= args.quality <= 31:
        raise ValueError("--quality 必须在 2 到 31 之间")
    if shutil.which("ffmpeg") is None:
        raise ValueError("未找到 ffmpeg，请先安装并确保它在 PATH 中")


def build_command(args: argparse.Namespace) -> list[str]:
    command = ["ffmpeg", "-hide_banner", "-loglevel", "error"]
    command.append("-y" if args.overwrite else "-n")

    if args.start:
        command.extend(["-ss", str(args.start)])
    command.extend(["-i", str(args.video)])
    if args.end is not None:
        command.extend(["-t", str(args.end - args.start)])

    if args.fps is not None:
        command.extend(["-vf", f"fps={args.fps}"])
    elif args.every_n_frames is not None:
        # vfr prevents ffmpeg from duplicating frames after the select filter.
        command.extend(
            ["-vf", f"select=not(mod(n\\,{args.every_n_frames}))", "-fps_mode", "vfr"]
        )
    else:
        # Default: preserve every decoded frame without generating duplicates.
        command.extend(["-fps_mode", "vfr"])

    if args.format == "jpg":
        command.extend(["-q:v", str(args.quality)])

    output_pattern = args.output_dir / f"frame_%06d.{args.format}"
    command.append(str(output_pattern))
    return command


def main() -> int:
    args = parse_args()
    try:
        validate_args(args)
        args.output_dir.mkdir(parents=True, exist_ok=True)
        command = build_command(args)
        subprocess.run(command, check=True)
    except (ValueError, OSError) as exc:
        print(f"错误: {exc}", file=sys.stderr)
        return 2
    except subprocess.CalledProcessError as exc:
        print(f"ffmpeg 处理失败（退出码 {exc.returncode}）", file=sys.stderr)
        return exc.returncode or 1

    image_count = sum(1 for _ in args.output_dir.glob(f"frame_*.{args.format}"))
    print(f"完成：共生成 {image_count} 张图像，位置：{args.output_dir.resolve()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
