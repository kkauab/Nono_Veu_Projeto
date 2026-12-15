"""GIF de QA do duelo Senu × inimigos do porto (captura do laboratório) e folha de quadros-chave.

D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/gif_inimigos.py
  qa/personagens_3d2d/inimigos/duelo.gif           captura (1×, 10 qps, < 5 MB)
  qa/personagens_3d2d/inimigos/golpes_contato.png   quadro de contato dos 4 nas 8 direções (2×)
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
import montar_gif as G  # noqa: E402

QA = ROOT / "qa/personagens_3d2d/inimigos"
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


def frame(px, m, clip, d, i, tile=(90, 90), pivot=(45, 70)):
    x, y, w, h, ox, oy = m["clipes"][clip]["direcoes"][str(d)][i]
    cel = np.zeros((tile[1], tile[0], 4), np.float32)
    cx, cy = pivot[0] + ox, pivot[1] + oy
    x0, y0, x1, y1 = max(cx, 0), max(cy, 0), min(cx + w, tile[0]), min(cy + h, tile[1])
    cel[y0:y1, x0:x1] = px[y + y0 - cy:y + y1 - cy, x + x0 - cx:x + x1 - cx]
    return cel


def main():
    global QA
    if "--moradores" in sys.argv:          # praça dos moradores: só o GIF da captura
        QA = ROOT / "qa/personagens_3d2d/moradores"
    QA.mkdir(parents=True, exist_ok=True)
    rows = []
    kinds = () if "--moradores" in sys.argv else ("guard", "runner", "lancer", "keeper")
    for kind in kinds:
        base = ROOT / "assets/sprites/porto_3d2d_v1" / kind
        m = json.loads(base.with_suffix(".json").read_text(encoding="utf-8"))
        px = load(base.with_suffix(".png"))
        info = m["clipes"]["attack"]
        at, t, idx = info["eventos"]["contato"], 0, 0
        for i, tk in enumerate(info["ticks"]):
            if abs(t / 24 - at) < 1e-3:
                idx = i
            t += tk
        rows.append(np.concatenate([frame(px, m, "attack", d, idx) for d in range(8)], 1))
    if rows:
        sheet = np.concatenate(rows, 0)
        a = sheet[..., 3:4]
        sheet[..., :3] = sheet[..., :3] * a + STONE * (1 - a)
        sheet[..., 3] = 1
        save(sheet.repeat(2, 0).repeat(2, 1), QA / "golpes_contato.png")
        print("FOLHA_OK")
    files = sorted((QA / "quadros").glob("f_*.png"))
    if files:
        frames = []
        step = int(sys.argv[sys.argv.index("--passo") + 1]) if "--passo" in sys.argv else 2
        for f in files[::step]:       # captura a 15 qps; passo 2 -> 7,5 qps
            px = load(f)[70:360, 0:640] if "--moradores" in sys.argv else load(f)[90:330, 80:560]
            q = np.clip(np.round(px[..., :3] * 255), 0, 255).astype(np.uint8)
            frames.append([[tuple(int(v) for v in p) for p in row] for row in q])
        G.write_gif(frames, QA / ("praca.gif" if "--moradores" in sys.argv else "duelo.gif"), [round(100 * step / 15)] * len(frames))
        print("GIF_DUELO_OK", len(frames))


main()
