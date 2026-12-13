"""GIF antes × depois do Porto em jogo (qa/integracao_3d2d/antigo e novo, capturas de
tests/arte_3d2d_porto_preview.gd): lado a lado em 1× (a captura é 2×).
D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/gif_integracao.py -- [--passo 2]
"""
import sys
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
import montar_gif as G  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default):
    return argv[argv.index(name) + 1] if name in argv else default


# --pasta ritmo_combate --a antes --b depois --fps 30 --corte y0,y1,x0,x1  (padrão: o Porto antigo × novo)
QA = ROOT / "qa" / opt("--pasta", "integracao_3d2d")
A, B = opt("--a", "antigo"), opt("--b", "novo")
FPS = float(opt("--fps", "15"))
Y0, Y1, X0, X1 = (int(v) for v in opt("--corte", "60,330,100,540").split(","))
OUT = QA / opt("--saida", "porto_antes_x_depois.gif")


def load(path):
    img = bpy.data.images.load(str(path))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)
    k = 1 if "--inteiro" in argv else 2   # --inteiro: mantém a captura em 2× (detalhe do Senu)
    return px[::k, ::k, :3]


step = int(argv[argv.index("--passo") + 1]) if "--passo" in argv else 2
old = sorted((QA / A).glob("f_*.png"))
new = sorted((QA / B).glob("f_*.png"))
frames = []
for a, b in list(zip(old, new))[::step]:
    pa, pb = load(a)[Y0:Y1, X0:X1], load(b)[Y0:Y1, X0:X1]
    gap = np.full((pa.shape[0], 4, 3), 0.05, np.float32)
    img = np.concatenate([pa, gap, pb], axis=1)
    q = np.clip(np.round(img * 255), 0, 255).astype(np.uint8)
    frames.append([[tuple(int(v) for v in p) for p in row] for row in q])
G.write_gif(frames, OUT, [round(100 * step / FPS)] * len(frames))
print("GIF_INTEGRACAO_OK", len(frames))
