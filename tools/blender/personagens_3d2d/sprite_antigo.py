"""Lê quadros de atlas antigos (manifesto com frame_regions/frame_offsets) para comparação antigo × novo.

Executado no Blender (usa bpy para ler PNG e numpy). Não altera nada.
"""
import json
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
_CACHE = {}


def _atlas(png):
    if png not in _CACHE:
        img = bpy.data.images.load(str(png))
        w, h = img.size
        px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
        bpy.data.images.remove(img)
        _CACHE[png] = px
    return _CACHE[png]


class Antigo:
    def __init__(self, manifest, png):
        self.m = json.loads((ROOT / manifest).read_text(encoding="utf-8"))
        self.px = _atlas(ROOT / png)

    def frame(self, clip, direction, index=0, tile=(136, 136), pivot=(68, 96)):
        """Quadro antigo recolocado numa célula com o pivô dos pés em `pivot` (mesma grade do Senu novo)."""
        ids = self.m["clips"][clip][direction]
        fid = ids[min(index, len(ids) - 1)]
        x, y, w, h = self.m["frame_regions"][fid]
        ox, oy = self.m["frame_offsets"][fid]
        cel = np.zeros((tile[1], tile[0], 4), np.float32)
        src = self.px[y:y + h, x:x + w]
        cx, cy = pivot[0] + ox, pivot[1] + oy
        x0, y0 = max(cx, 0), max(cy, 0)
        x1, y1 = min(cx + w, tile[0]), min(cy + h, tile[1])
        cel[y0:y1, x0:x1] = src[y0 - cy:y1 - cy, x0 - cx:x1 - cx]
        return cel

    def count(self, clip, direction):
        return len(self.m["clips"][clip][direction])
