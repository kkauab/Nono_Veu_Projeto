"""Divide um atlas 3D+2D alto em partes de até 4096 px (limite seguro de textura) sem cortar quadros.
Gera <nome>_parte<N>.png e <nome>_partes.json (cada quadro: [x, y, w, h, ox, oy, parte], y relativo à parte).
O atlas e o manifesto originais ficam intactos.
D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/dividir_atlas.py -- assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
base = ROOT / sys.argv[sys.argv.index("--") + 1]
LIMIT = 4096
data = json.loads(base.with_suffix(".json").read_text(encoding="utf-8"))
rects = [r for clip in data["clipes"].values() for rows in clip["direcoes"].values() for r in rows]
img = bpy.data.images.load(str(base.with_suffix(".png")))
W, H = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1]   # linha 0 = topo
cuts = [0]
while H - cuts[-1] > LIMIT:
    top = cuts[-1]
    target = top + (H - top) // 2 if H - top <= 2 * LIMIT else top + LIMIT
    free = [y for y in range(top + 1, min(top + LIMIT, H)) if all(not (r[1] < y < r[1] + r[3]) for r in rects)]
    cuts.append(min(free, key=lambda y: abs(y - target)))
cuts.append(H)
parts = []
for i in range(len(cuts) - 1):
    y0, y1 = cuts[i], cuts[i + 1]
    out = base.parent / f"{base.name}_parte{i}.png"
    part = bpy.data.images.new(f"p{i}", W, y1 - y0, alpha=True)
    part.pixels[:] = px[y0:y1][::-1].ravel()
    part.filepath_raw = str(out)
    part.file_format = "PNG"
    part.save()
    parts.append({"arquivo": out.name, "y0": y0, "altura": y1 - y0})


def part_of(y):
    return max(i for i, p in enumerate(parts) if p["y0"] <= y)


for clip in data["clipes"].values():
    for d, rows in clip["direcoes"].items():
        clip["direcoes"][d] = [[r[0], r[1] - parts[part_of(r[1])]["y0"], r[2], r[3], r[4], r[5], part_of(r[1])] for r in rows]
data["partes"] = parts
base.with_name(base.name + "_partes.json").write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
print("DIVIDIR_OK", [(p["arquivo"], p["altura"]) for p in parts])
