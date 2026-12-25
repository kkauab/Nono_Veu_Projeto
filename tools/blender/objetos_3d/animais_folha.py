"""Monta a folha da arte 3D dos animais (assets/world/animals_3d_v1.png + .json) a partir dos quadros de
tools/blender/objetos_3d/animais.py (qa/objetos_3d/animais_v1/). Uma linha por raça; colunas pelo nome do quadro.

Retoques à mão ficam em RETOQUES (raça_quadro: [(x, y, "rrggbb" ou None para apagar)], coordenadas da célula), e
são reaplicados toda vez que a folha é montada, para não se perderem num novo render.

Uso: python tools/blender/objetos_3d/animais_folha.py [pasta_saida]   (padrão: qa/objetos_3d/animais_v1)
"""
import json
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
from montar_gif import read_png  # noqa: E402

SRC = ROOT / "qa/objetos_3d/animais_v1"
CELL, PIVOT = (64, 48), (32, 40)
BREEDS = ["cat_black", "cat_mau", "dog_tesem", "dog_guard"]  # mesma ordem das linhas de animals_v1
COLS = ([f"se_idle_{k}" for k in range(2)] + [f"se_walk_{k}" for k in range(8)] +
        [f"ne_idle_{k}" for k in range(2)] + [f"ne_walk_{k}" for k in range(8)] + ["se_sit", "se_lie", "se_react"])
# Passo do andar em px de chão por quadro (animais.py: PASSO_PX) — a pata não desliza.
PASSO_PX = {"dog": 1.8, "cat": 1.22}
# Na fuga (run_speed 110–125 px/s), passo maior para ~19 quadros/s; a pata desliza um pouco, mas não vira borrão.
PASSO_PX_FUGA = {"dog": 6.5, "cat": 6.0}
RETOQUES = {}


def _png(rows, path):
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(v for p in r for v in p) for r in rows)
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else SRC
    W, H = CELL[0] * len(COLS), CELL[1] * len(BREEDS)
    sheet = [[(0, 0, 0, 0)] * W for _ in range(H)]
    for r, breed in enumerate(BREEDS):
        for c, col in enumerate(COLS):
            name = f"{breed}_{col}"
            px = read_png(SRC / f"{name}.png")
            for y in range(CELL[1]):
                for x in range(CELL[0]):
                    q = px[y][x]
                    on = (len(q) > 3 and q[3] > 0) or (len(q) == 3 and tuple(q) != (0, 0, 0))
                    if on:
                        sheet[r * CELL[1] + y][c * CELL[0] + x] = (q[0], q[1], q[2], 255)
            for x, y, cor in RETOQUES.get(name, []):
                sheet[r * CELL[1] + y][c * CELL[0] + x] = (0, 0, 0, 0) if cor is None else \
                    tuple(int(cor[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    out.mkdir(parents=True, exist_ok=True)
    _png(sheet, out / "animals_3d_v1.png")
    meta = {"versao": "animals_3d_v1", "fonte": "tools/blender/objetos_3d/animais.py + animais_folha.py",
            "cell": list(CELL), "pivot": list(PIVOT), "rows": {b: i for i, b in enumerate(BREEDS)},
            "cols": {c: i for i, c in enumerate(COLS)}, "passo_px": PASSO_PX, "passo_px_fuga": PASSO_PX_FUGA, "retoques": len(RETOQUES)}
    (out / "animals_3d_v1.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print("FOLHA", W, H, out)


if __name__ == "__main__":
    main()
