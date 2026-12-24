"""Junta as duas camadas de cada quadro de crocodilos.py (acima e abaixo da linha d'água) e monta a folha
assets/world/sea_beasts_3d_v1.png + sea_beasts_3d_v1_manifest.json, no formato de sea_art.gd (o mesmo da
sea_beasts_v1 do Gustavo, que fica como está e segue com as escadas).

- Acima d'água: o render cortado em z = 0. O contorno de fora vira azul bem escuro (é a linha d'água, não um
  traço preto); 1 px de espuma clara quebrada em volta; nadando, uma esteira curta atrás do rabo.
- Abaixo d'água: o que só aparece no render inteiro (patas, lateral, rabo fundo), escurecido, tingido de azul e
  meio transparente, sem contorno.
- Espreitando: anel de ondinhas quebrado em volta do que está de fora.

Uso: python tools/blender/objetos_3d/crocodilos_folha.py [pasta_saida]
     (padrão: qa/objetos_3d/crocodilos_v2; os quadros juntados ficam lá também, como <nome>.png)
"""
import json
import math
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
from montar_gif import read_png  # noqa: E402

SRC = ROOT / "qa/objetos_3d/crocodilos_v2"
CELL, PIVOT = (96, 64), (48, 40)
KINDS = ["croc", "sobek"]
POSES = {"swim": (6, 6.0), "lurk": (2, 2.0), "bite": (2, 6.0)}  # quadros, fps (sea_beasts.gd)
OUTLINE = (16, 13, 11)
WATERLINE = (14, 36, 48, 255)
FOAM = (196, 226, 220, 230)
FOAM_SOFT = (160, 204, 204, 150)


def _png(rows, path):
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(v for p in r for v in p) for r in rows)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def _layer(name):
    rows = read_png(SRC / f"{name}.png")
    return [[(tuple(q[:3]) if tuple(q[:3]) != (0, 0, 0) and (len(q) < 4 or q[3] > 0) else None) for q in r] for r in rows]


def _near(mask, x, y, rad=1):
    W, H = CELL
    for dy in range(-rad, rad + 1):
        for dx in range(-rad, rad + 1):
            if (dx or dy) and 0 <= x + dx < W and 0 <= y + dy < H and mask[y + dy][x + dx]:
                return True
    return False


def compor(kind, pose, d, f):
    W, H = CELL
    base = f"{kind}_{pose}_{d}_{f}"
    up, full = _layer(base + "_fora"), _layer(base + "_agua")
    out = [[(0, 0, 0, 0)] * W for _ in range(H)]
    inside = [[up[y][x] is not None for x in range(W)] for y in range(H)]
    # Abaixo d'água: tingido, sem o contorno do render inteiro.
    for y in range(H):
        for x in range(W):
            c = full[y][x]
            if c is None or inside[y][x] or c == OUTLINE:
                continue
            r, g, b = c
            out[y][x] = (int(10 + r * 0.30), int(34 + g * 0.30), int(46 + b * 0.32), 175)
    # Espuma de 1 px, quebrada, em volta do que está de fora (antes do bicho, para ficar só por fora).
    for y in range(H):
        for x in range(W):
            if inside[y][x]:
                continue
            # Só embaixo e dos lados (onde a água bate no corpo, vista de cima); metade dos pixels, quebrada.
            below = y > 0 and inside[y - 1][x]
            beside = any(0 <= x + dx < W and inside[y][x + dx] for dx in (1, -1))
            if (below and (x * 7 + y * 13 + f * 5) % 3 != 0) or (beside and not below and (x * 7 + y * 13 + f * 5) % 4 == 0):
                out[y][x] = FOAM if below else FOAM_SOFT
    # Acima d'água; o contorno de fora vira linha d'água azul.
    for y in range(H):
        for x in range(W):
            c = up[y][x]
            if c is None:
                continue
            edge = c == OUTLINE and any(not (0 <= x + dx < W and 0 <= y + dy < H) or not inside[y + dy][x + dx]
                                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            out[y][x] = WATERLINE if edge else c + (255,)
    pts = [(x, y) for y in range(H) for x in range(W) if inside[y][x]]
    if pts and pose == "swim":
        # Esteira curta: atrás do ponto mais traseiro, em V que abre e pisca com o quadro.
        a = math.radians(d * 45)
        hx, hy = math.cos(a), math.sin(a) * 0.5
        n = math.hypot(hx, hy)
        hx, hy = hx / n, hy / n
        tx, ty = min(pts, key=lambda p: p[0] * hx + p[1] * hy)
        for k in range(2, 9):
            if (k + f) % 3 == 0:
                continue
            for side in (-1, 1):
                px = round(tx - hx * k - hy * side * k * 0.45)
                py = round(ty - hy * k + hx * side * k * 0.45 * 0.5)
                if 0 <= px < W and 0 <= py < H and out[py][px][3] == 0:
                    out[py][px] = FOAM_SOFT if k < 6 else (160, 200, 200, 120)
    if pts and pose == "lurk":
        # Só em volta da cabeça (a frente, pelo rumo): as placas ficam soltas na água.
        a = math.radians(d * 45)
        hx, hy = math.cos(a), math.sin(a) * 0.5
        proj = [p[0] * hx + p[1] * hy for p in pts]
        lo, hi = min(proj), max(proj)
        pts = [p for p, v in zip(pts, proj) if v >= hi - max(4.0, (hi - lo) * 0.3)]
        # Anel de ondinha (losango achatado do iso) em volta do que está de fora.
        for y in range(H):
            for x in range(W):
                if out[y][x][3] or inside[y][x]:
                    continue
                dist = min(math.hypot((x - px) / 2.0, (y - py)) for px, py in pts)
                if 2.6 <= dist < 3.4 and (x + y + f * 2) % 4 != 0:
                    out[y][x] = (170, 212, 210, 150)
    return out


def main():
    dest = Path(sys.argv[1]) if len(sys.argv) > 1 else SRC
    dest = dest if dest.is_absolute() else ROOT / dest
    W, H = CELL
    cells, sprites = [], {}
    for kind in KINDS:
        for pose, (n, fps) in POSES.items():
            for d in range(8):
                ids = []
                for f in range(n):
                    cell = compor(kind, pose, d, f)
                    _png(cell, SRC / f"{kind}_{pose}_{d}_{f}.png")
                    ids.append(len(cells))
                    cells.append(cell)
                sprites[f"{kind}_{pose}_{d}"] = {"fps": fps, "frames": ids}
    cols = 8
    rows_n = (len(cells) + cols - 1) // cols
    sheet = [[(0, 0, 0, 0)] * (cols * W) for _ in range(rows_n * H)]
    for i, cell in enumerate(cells):
        ox, oy = (i % cols) * W, (i // cols) * H
        for y in range(H):
            sheet[oy + y][ox:ox + W] = cell[y]
    dest.mkdir(parents=True, exist_ok=True)
    _png(sheet, dest / "sea_beasts_3d_v1.png")
    manifest = {"version": 1, "canvas": [W, H], "columns": cols, "frames": len(cells), "pivot": list(PIVOT),
                "pixel_art": True, "game_scale": 1.0, "texture": "res://assets/world/sea_beasts_3d_v1.png",
                "source": "tools/blender/objetos_3d/crocodilos.py + crocodilos_folha.py", "sprites": sprites}
    (dest / "sea_beasts_3d_v1_manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
    print("FOLHA", dest / "sea_beasts_3d_v1.png", len(cells), "quadros")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--um":
        for nm in sys.argv[2:]:
            k, p, d, f = nm.split("_")
            _png(compor(k, p, int(d), int(f)), SRC / f"{nm}.png")
    else:
        main()
