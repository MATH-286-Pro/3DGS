#!/usr/bin/env python3
"""Estimate a Gaussian-cloud transform and apply it to a binary PLY mesh.

The original and transformed Gaussian files need not have the same vertex order.
Vertices are paired using unchanged Gaussian appearance fields, then a robust
affine transform is fitted to their positions.  The mesh header, faces, colors,
and all non-position vertex properties are preserved byte-for-byte.
"""

from __future__ import annotations

import argparse
import math
import os
import struct
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import BinaryIO, Iterable


_TYPES = {
    "char": ("b", 1), "int8": ("b", 1), "uchar": ("B", 1),
    "uint8": ("B", 1), "short": ("h", 2), "int16": ("h", 2),
    "ushort": ("H", 2), "uint16": ("H", 2), "int": ("i", 4),
    "int32": ("i", 4), "uint": ("I", 4), "uint32": ("I", 4),
    "float": ("f", 4), "float32": ("f", 4), "double": ("d", 8),
    "float64": ("d", 8),
}


@dataclass(frozen=True)
class PlyInfo:
    header: bytes
    vertex_count: int
    properties: tuple[tuple[str, str], ...]
    endian: str

    @property
    def vertex_size(self) -> int:
        return sum(_TYPES[kind][1] for kind, _ in self.properties)

    def offset(self, name: str) -> tuple[int, str]:
        pos = 0
        for kind, prop_name in self.properties:
            if prop_name == name:
                return pos, self.endian + _TYPES[kind][0]
            pos += _TYPES[kind][1]
        raise ValueError(f"PLY vertex property {name!r} is missing")


def _read_header(stream: BinaryIO) -> PlyInfo:
    lines: list[bytes] = []
    vertex_count: int | None = None
    properties: list[tuple[str, str]] = []
    in_vertices = False
    fmt: str | None = None
    while True:
        line = stream.readline()
        if not line:
            raise ValueError("Invalid PLY: end_header is missing")
        lines.append(line)
        words = line.decode("ascii").strip().split()
        if words[:1] == ["format"]:
            fmt = words[1]
        elif words[:2] == ["element", "vertex"]:
            vertex_count = int(words[2]); in_vertices = True
        elif words[:1] == ["element"]:
            in_vertices = False
        elif words[:1] == ["property"] and in_vertices:
            if words[1] == "list":
                raise ValueError("List properties are unsupported in the vertex element")
            if words[1] not in _TYPES:
                raise ValueError(f"Unsupported PLY scalar type: {words[1]}")
            properties.append((words[1], words[2]))
        elif words == ["end_header"]:
            break
    if fmt not in ("binary_little_endian", "binary_big_endian"):
        raise ValueError("Only binary PLY files are supported")
    if vertex_count is None:
        raise ValueError("PLY has no vertex element")
    return PlyInfo(b"".join(lines), vertex_count, tuple(properties),
                   "<" if fmt == "binary_little_endian" else ">")


def _fingerprint_layout(info: PlyInfo) -> list[tuple[int, int]]:
    preferred = ("f_dc_0", "f_dc_1", "f_dc_2", "opacity")
    available = {name for _, name in info.properties}
    if not set(preferred).issubset(available):
        raise ValueError("Gaussian PLY needs f_dc_0, f_dc_1, f_dc_2, and opacity")
    result = []
    for name in preferred:
        offset, code = info.offset(name)
        result.append((offset, struct.calcsize(code)))
    return result


def _xyz(record: bytes, info: PlyInfo) -> tuple[float, float, float]:
    return tuple(struct.unpack_from(info.offset(axis)[1], record,
                                    info.offset(axis)[0])[0] for axis in "xyz")  # type: ignore[return-value]


def _key(record: bytes, layout: Iterable[tuple[int, int]]) -> bytes:
    return b"".join(record[offset:offset + size] for offset, size in layout)


def _solve(matrix: list[list[float]], rhs: list[list[float]]) -> list[list[float]]:
    augmented = [matrix[i][:] + rhs[i][:] for i in range(4)]
    for col in range(4):
        pivot = max(range(col, 4), key=lambda row: abs(augmented[row][col]))
        if abs(augmented[pivot][col]) < 1e-14:
            raise ValueError("Matched points do not span 3D space")
        augmented[col], augmented[pivot] = augmented[pivot], augmented[col]
        divisor = augmented[col][col]
        augmented[col] = [value / divisor for value in augmented[col]]
        for row in range(4):
            if row == col:
                continue
            factor = augmented[row][col]
            augmented[row] = [augmented[row][j] - factor * augmented[col][j]
                              for j in range(7)]
    return [row[4:] for row in augmented]


def _fit(pairs: Iterable[tuple[tuple[float, float, float],
                               tuple[float, float, float]]],
         current: list[list[float]] | None = None,
         threshold: float | None = None) -> tuple[list[list[float]], int, float]:
    gram = [[0.0] * 4 for _ in range(4)]
    cross = [[0.0] * 3 for _ in range(4)]
    count = 0; squared_error = 0.0
    for source, target in pairs:
        q = (*source, 1.0)
        if current is not None and threshold is not None:
            predicted = [sum(q[j] * current[j][k] for j in range(4)) for k in range(3)]
            error2 = sum((predicted[k] - target[k]) ** 2 for k in range(3))
            if error2 > threshold * threshold:
                continue
            squared_error += error2
        count += 1
        for row in range(4):
            for col in range(4): gram[row][col] += q[row] * q[col]
            for col in range(3): cross[row][col] += q[row] * target[col]
    if count < 4:
        raise ValueError("Fewer than four valid Gaussian correspondences")
    return _solve(gram, cross), count, math.sqrt(squared_error / count) if current else math.nan


def estimate_transform(original: Path, transformed: Path,
                       outlier_threshold: float = 0.01) -> tuple[list[list[float]], int, float]:
    """Return row-vector affine matrix B where [x,y,z,1] @ B is transformed."""
    with original.open("rb") as stream:
        source_info = _read_header(stream); source_layout = _fingerprint_layout(source_info)
        lookup: dict[bytes, tuple[float, float, float] | None] = {}
        for _ in range(source_info.vertex_count):
            record = stream.read(source_info.vertex_size)
            key = _key(record, source_layout)
            lookup[key] = None if key in lookup else _xyz(record, source_info)

    def pairs():
        with transformed.open("rb") as stream:
            target_info = _read_header(stream); target_layout = _fingerprint_layout(target_info)
            for _ in range(target_info.vertex_count):
                record = stream.read(target_info.vertex_size)
                source = lookup.get(_key(record, target_layout))
                if source is not None:
                    yield source, _xyz(record, target_info)

    initial, _, _ = _fit(pairs())
    robust, _, _ = _fit(pairs(), initial, outlier_threshold)
    # Report the residual of the final matrix over its inliers.
    _, count, rmse = _fit(pairs(), robust, outlier_threshold)
    return robust, count, rmse


def transform_mesh(source: Path, destination: Path, matrix: list[list[float]]) -> int:
    destination.parent.mkdir(parents=True, exist_ok=True)
    with source.open("rb") as src:
        info = _read_header(src)
        xyz_layout = [info.offset(axis) for axis in "xyz"]
        fd, temp_name = tempfile.mkstemp(prefix=destination.name + ".", suffix=".tmp",
                                         dir=destination.parent)
        try:
            with os.fdopen(fd, "wb") as dst:
                dst.write(info.header)
                for _ in range(info.vertex_count):
                    record = bytearray(src.read(info.vertex_size))
                    point = [struct.unpack_from(code, record, offset)[0]
                             for offset, code in xyz_layout] + [1.0]
                    output = [sum(point[j] * matrix[j][k] for j in range(4))
                              for k in range(3)]
                    for value, (offset, code) in zip(output, xyz_layout):
                        struct.pack_into(code, record, offset, value)
                    dst.write(record)
                while chunk := src.read(1024 * 1024):
                    dst.write(chunk)
            os.replace(temp_name, destination)
        except BaseException:
            try: os.unlink(temp_name)
            except FileNotFoundError: pass
            raise
    return info.vertex_count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original_gaussian", type=Path)
    parser.add_argument("transformed_gaussian", type=Path)
    parser.add_argument("mesh", type=Path)
    parser.add_argument("-o", "--output", type=Path, help="default: <mesh stem>_transformed.ply")
    parser.add_argument("--outlier-threshold", type=float, default=0.01)
    args = parser.parse_args()

    output = args.output or args.mesh.with_name(args.mesh.stem + "_transformed.ply")
    matrix, matches, rmse = estimate_transform(args.original_gaussian,
                                                args.transformed_gaussian,
                                                args.outlier_threshold)
    vertices = transform_mesh(args.mesh, output, matrix)
    print("Affine matrix ([x y z 1] @ matrix):")
    for row in matrix: print("  " + " ".join(f"{value:.10g}" for value in row))
    print(f"Inlier matches: {matches}; fit RMSE: {rmse:.3g}")
    print(f"Wrote {vertices} mesh vertices to {output}")


if __name__ == "__main__":
    main()
