"""Reduz os triângulos dos GLBs sem tocar em UVs, esqueleto, animações ou texturas.

Requer `pip install numpy meshoptimizer`. Rode sobre os modelos originais (veja o
histórico do Git): repetir sobre um arquivo já reduzido o simplifica de novo.

    python3 procedural/optimize_models.py                  todos os modelos da lista
    python3 procedural/optimize_models.py Bunny SkyTree    só os escolhidos
"""
import ctypes
import json
import struct
import sys
from pathlib import Path

import meshoptimizer
import numpy as np
from meshoptimizer import simplifier

# The wrapper leaves the C signature undeclared, so floats and sizes need it here.
size, pointer = ctypes.c_size_t, ctypes.POINTER
simplifier.lib.meshopt_simplifyWithAttributes.restype = size
simplifier.lib.meshopt_simplifyWithAttributes.argtypes = [
    pointer(ctypes.c_uint), pointer(ctypes.c_uint), size, pointer(ctypes.c_float), size, size,
    pointer(ctypes.c_float), size, pointer(ctypes.c_float), size, pointer(ctypes.c_ubyte), size,
    ctypes.c_float, ctypes.c_uint, pointer(ctypes.c_float)]

ROOT = Path(__file__).resolve().parents[1]
# Triângulos finais de cada modelo, escolhidos pelo tamanho máximo dele na tela.
TARGETS = {
    "environment/SkyTree.glb": 26000,
    "assets/models/Bunny.glb": 36000,
    "enemies/boss/GuardianSlime.glb": 24000,
    "enemies/mushroom/GrumpyGloop.glb": 12000,
    "enemies/variants/SpikedSlime.glb": 14000,
    "enemies/variants/FlyingSlime.glb": 12000,
}
TYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + size])
    return document, data[28 + size:]


def read(document, blob, index):
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    dtype, width = np.dtype(TYPES[accessor["componentType"]]), WIDTHS[accessor["type"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", dtype.itemsize * width)
    raw = np.frombuffer(blob, np.uint8, stride * (accessor["count"] - 1) + dtype.itemsize * width, start)
    rows = np.lib.stride_tricks.as_strided(raw, (accessor["count"], dtype.itemsize * width), (stride, 1))
    return np.ascontiguousarray(rows).reshape(-1).view(dtype).reshape(accessor["count"], width)


def simplify(indices, columns, target):
    positions = np.ascontiguousarray(columns["POSITION"], np.float32)
    guides, weights = [], []
    for name, weight in (("NORMAL", .5), ("TEXCOORD_0", 1.0)):
        if name in columns:
            guides.append(columns[name].astype(np.float32))
            weights += [weight] * columns[name].shape[1]
    out = np.zeros_like(indices)
    count = meshoptimizer.simplify_with_attributes(
        out, indices, positions, np.ascontiguousarray(np.hstack(guides)), np.array(weights, np.float32),
        target_index_count=target * 3, target_error=.05)
    return out[:count]


def optimize(path, target):
    document, blob = load(path)
    accessors, views = document["accessors"], document["bufferViews"]
    replaced, before, after = {}, 0, 0
    primitives = [p for mesh in document["meshes"] for p in mesh["primitives"]]
    total = sum(accessors[p["indices"]]["count"] // 3 for p in primitives)
    for primitive in primitives:
        indices = read(document, blob, primitive["indices"]).astype(np.uint32).reshape(-1)
        columns = {name: read(document, blob, index) for name, index in primitive["attributes"].items()}
        before += indices.size // 3
        kept = simplify(indices, columns, round(target * indices.size / 3 / total))
        after += kept.size // 3
        used, compact = np.unique(kept, return_inverse=True)
        replaced[primitive["indices"]] = compact.reshape(-1, 1).astype("<u4" if used.size > 65535 else "<u2")
        for name, index in primitive["attributes"].items():
            replaced[index] = columns[name][used]

    # Rewrite every buffer view: accessors get their own, images keep their bytes.
    fresh, chunks, offset = [], [], 0

    def add(payload, **extra):
        nonlocal offset
        padding = -offset % 4
        chunks.append(b"\0" * padding + payload)
        fresh.append({"buffer": 0, "byteOffset": offset + padding, "byteLength": len(payload), **extra})
        offset += padding + len(payload)
        return len(fresh) - 1

    for index, accessor in enumerate(accessors):
        values = replaced.get(index)
        if values is None:
            values = read(document, blob, index)
        else:
            accessor["count"] = len(values)
            if accessor["type"] == "SCALAR":
                accessor["componentType"] = 5125 if values.dtype.itemsize == 4 else 5123
            if "min" in accessor:
                accessor["min"], accessor["max"] = values.min(0).tolist(), values.max(0).tolist()
        accessor.pop("byteOffset", None)
        accessor["bufferView"] = add(values.tobytes())
    for image in document.get("images", []):
        view = views[image["bufferView"]]
        start = view.get("byteOffset", 0)
        image["bufferView"] = add(blob[start:start + view["byteLength"]])
    document["bufferViews"] = fresh
    binary = b"".join(chunks)
    binary += b"\0" * (-len(binary) % 4)
    document["buffers"] = [{"byteLength": len(binary)}]
    header = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode()
    header += b" " * (-len(header) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(binary))
                     + struct.pack("<I4s", len(header), b"JSON") + header
                     + struct.pack("<I4s", len(binary), b"BIN\0") + binary)
    print(f"{path.relative_to(ROOT)}: {before} -> {after} triângulos, {path.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    chosen = sys.argv[1:]
    for name, triangles in TARGETS.items():
        if not chosen or Path(name).stem in chosen:
            optimize(ROOT / name, triangles)
