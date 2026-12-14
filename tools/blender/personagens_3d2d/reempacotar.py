"""Reempacota um atlas 3D+2D (manifesto "clipes"/"direcoes") numa largura maior, sem renderizar de novo.
Uso: blender --background --factory-startup --python reempacotar.py -- <png> <json> <largura>
Mantém ox/oy (pivô) e a ordem dos quadros; só muda x/y no atlas. Altura final <= 8192 (limite seguro do GL)."""
import json
import sys
from pathlib import Path

import bpy
import numpy as np

png, js, width = sys.argv[sys.argv.index("--") + 1:][:3]
width = int(width)
img = bpy.data.images.load(png)
w, h = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
bpy.data.images.remove(img)
m = json.loads(Path(js).read_text(encoding="utf-8"))
rows = [row for info in m["clipes"].values() for d in sorted(info["direcoes"]) for row in info["direcoes"][d]]
cursor, shelf, places = [1, 1], 0, []
for x, y, cw, ch, ox, oy in rows:
    if cursor[0] + cw + 1 > width:
        cursor, shelf = [1, cursor[1] + shelf + 1], 0
    places.append(tuple(cursor))
    cursor[0] += cw + 1
    shelf = max(shelf, ch)
height = cursor[1] + shelf + 1
assert height <= 8192, height
out = np.zeros((height, width, 4), np.float32)
it = iter(places)
for info in m["clipes"].values():
    for d in sorted(info["direcoes"]):
        new = []
        for x, y, cw, ch, ox, oy in info["direcoes"][d]:
            nx, ny = next(it)
            out[ny:ny + ch, nx:nx + cw] = px[y:y + ch, x:x + cw]
            new.append([nx, ny, cw, ch, ox, oy])
        info["direcoes"][d] = new
im = bpy.data.images.new("atlas", width, height, alpha=True)
im.pixels[:] = out[::-1].ravel()
im.filepath_raw = png
im.file_format = "PNG"
im.save()
Path(js).write_text(json.dumps(m, ensure_ascii=False, indent=1), encoding="utf-8")
print("REEMPACOTADO", width, height)
