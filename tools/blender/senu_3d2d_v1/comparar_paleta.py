"""Senu atual × paleta v2 ao lado de moradores e de um inimigo 3D+2D, sobre o chão de pedra do Porto (3×).
D:\\blender.exe --background --factory-startup --python tools/blender/senu_3d2d_v1/comparar_paleta.py
Usa as células de render_senu_3d2d.py --debug ... --cel-png qa/senu_campanha/paleta_v2/{atual,novo}.
"""
import json
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
QA = ROOT / "qa/senu_campanha/paleta_v2"
SENU_PIVOT = (52, 80)            # pivô (68,96) da célula de 136 menos o recorte de 16 px do --debug
CELLS = ["repouso_0_1", "repouso_0_2", "repouso_0_5", "corrida_0.3_1"]
OTHERS = [("moradores_3d2d_v1/carregador", "idle"), ("moradores_3d2d_v1/peixeira", "idle"),
          ("moradores_3d2d_v1/estivador", "idle"), ("moradores_3d2d_v1/merit", "idle"), ("porto_3d2d_v1/guard", "idle")]


def load(path):
    img = bpy.data.images.load(str(path))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()
    bpy.data.images.remove(img)
    return px


def paste(canvas, sprite, x, y):
    h, w = sprite.shape[:2]
    a = sprite[..., 3:4]
    region = canvas[y:y + h, x:x + w]
    region[..., :3] = region[..., :3] * (1 - a) + sprite[..., :3] * a


floor = load(ROOT / "assets/world/ground_v8/stone.png")
W, H, STEP, BASE = 1300, 150, 70, 118
canvas = np.ones((H, W, 4), np.float32)
for y in range(0, H, floor.shape[0]):
    for x in range(0, W, floor.shape[1]):
        part = floor[:H - y, :W - x]
        canvas[y:y + part.shape[0], x:x + part.shape[1]] = part
x = 64
for group in ("atual", "novo"):
    for name in CELLS:
        cel = load(QA / group / (name + ".png"))
        paste(canvas, cel, x - SENU_PIVOT[0], BASE - SENU_PIVOT[1])
        x += STEP
    x += 20
for sheet, clip in OTHERS:
    data = json.loads((ROOT / "assets/sprites" / (sheet + ".json")).read_text(encoding="utf-8"))
    atlas = load(ROOT / "assets/sprites" / (sheet + ".png"))
    r = data["clipes"][clip]["direcoes"]["1"][0]
    paste(canvas, atlas[r[1]:r[1] + r[3], r[0]:r[0] + r[2]], x + r[4], BASE + r[5])
    x += STEP - 12
canvas = canvas[:, :x + 10].repeat(3, axis=0).repeat(3, axis=1)
h, w = canvas.shape[:2]
out = bpy.data.images.new("paleta", w, h, alpha=True)
out.pixels[:] = canvas[::-1].ravel()
out.filepath_raw = str(QA / "comparacao_paleta_v2.png")
out.file_format = "PNG"
out.save()
print("PALETA_OK", w, h)
