"""GIFs e folhas de QA do Porteiro 3D+2D (Blender, só leitura de PNG + numpy).

D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/gif_porteiro.py
  qa/personagens_3d2d/porteiro/duelo_2x.gif        captura do laboratório (9 golpes, troca de fase, derrota)
  qa/personagens_3d2d/porteiro/golpes_contato.png  quadro de contato dos 9 golpes (frente-direita e costas)
  qa/personagens_3d2d/porteiro/turnaround_final_3x.png  8 direções, antigo × novo
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
sys.path.insert(0, str(HERE))
import montar_gif as G  # noqa: E402
from sprite_antigo import Antigo  # noqa: E402

QA = ROOT / "qa/personagens_3d2d/porteiro"
STONE = np.array([0.47, 0.45, 0.39])


def load(path):
    img = bpy.data.images.load(str(path))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)
    return px


def save(px, path):
    h, w = px.shape[:2]
    img = bpy.data.images.new(path.stem, w, h, alpha=True)
    img.pixels[:] = px[::-1].ravel()
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def comp(px):
    a = px[..., 3:4]
    out = px.copy()
    out[..., :3] = px[..., :3] * a + STONE * (1 - a)
    out[..., 3] = 1
    return out


def gif_rgb(rgb):
    q = np.clip(np.round(rgb[..., :3] * 255), 0, 255).astype(np.uint8)
    return [[tuple(int(v) for v in p) for p in row] for row in q]


class Novo:
    def __init__(self):
        self.m = json.loads((ROOT / "assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.json").read_text(encoding="utf-8"))
        self.px = load(ROOT / "assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.png")

    def frame(self, clip, d, i, tile=(200, 170), pivot=(100, 140)):
        x, y, w, h, ox, oy = self.m["clipes"][clip]["direcoes"][str(d)][i]
        cel = np.zeros((tile[1], tile[0], 4), np.float32)
        cx, cy = pivot[0] + ox, pivot[1] + oy
        x0, y0, x1, y1 = max(cx, 0), max(cy, 0), min(cx + w, tile[0]), min(cy + h, tile[1])
        cel[y0:y1, x0:x1] = self.px[y + y0 - cy:y + y1 - cy, x + x0 - cx:x + x1 - cx]
        return cel

    def contact_index(self, clip):
        info = self.m["clipes"][clip]
        at, t = info["eventos"]["contato"], 0
        for i, tk in enumerate(info["ticks"]):
            if abs(t / 24 - at) < 1e-3:
                return i
            t += tk
        return 0


def main():
    novo = Novo()
    order = json.loads((ROOT / "resources/bosses/gatekeeper_attacks.json").read_text(encoding="utf-8"))["order"]
    rows = []
    for d in (1, 7):
        rows.append(np.concatenate([novo.frame(c, d, novo.contact_index(c)) for c in order], 1))
    sheet = comp(np.concatenate(rows, 0))
    save(sheet.repeat(2, 0).repeat(2, 1), QA / "golpes_contato.png")
    old = Antigo("assets/sprites/porteiro_live_v9_manifest.json", "assets/sprites/porteiro_live_v9.png")
    names = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
    ro = [old.frame("idle", names[d], 0, (200, 170), (100, 140)) for d in range(8)]
    rn = [novo.frame("idle", d, 0) for d in range(8)]
    sheet = comp(np.concatenate([np.concatenate(ro, 1), np.concatenate(rn, 1)], 0))
    save(sheet.repeat(3, 0).repeat(3, 1), QA / "turnaround_final_3x.png")
    print("FOLHAS_OK")
    files = sorted((QA / "quadros").glob("f_*.png"))
    if files:
        frames = []
        for f in files[::2]:   # captura a 15 qps -> GIF a 7,5 qps (tamanho razoável)
            px = load(f)[96:296, 150:510]
            frames.append(gif_rgb(px.repeat(2, 0).repeat(2, 1)))
        G.write_gif(frames, QA / "duelo_2x.gif", [13] * len(frames))
        print("GIF_DUELO_OK", len(frames))


main()
