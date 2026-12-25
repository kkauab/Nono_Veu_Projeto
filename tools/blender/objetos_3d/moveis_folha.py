"""Junta os renders de moveis.py numa folha própria: assets/world/moveis_3d_v1.png + _manifest.json.

A interiors_v4.png e as fontes dela ficam intactas. Mesma célula (128×144), pivô (64,112) e 8 colunas da
interiors_v4. Cada móvel tem as 4 vistas da sala girada; o forno tem 3 quadros por vista, com o fps e a sequência
de hoje (8 fps, 0-1-2-1). "columns" guarda, por vista, as colunas pintadas a partir do pivô (como
painted_columns da interiors_v4), para as fatias de profundidade de house_interior.gd.

Uso: python tools/blender/objetos_3d/moveis_folha.py [nomes]   (sem nomes: todos os que tiverem as 4 vistas)
"""
import json
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "qa/objetos_3d/moveis_v1"
OUT_PNG = ROOT / "assets/world/moveis_3d_v1.png"
OUT_JSON = ROOT / "assets/world/moveis_3d_v1_manifest.json"
CELL, PIVOT, COLS = (128, 144), (64, 112), 8
TODOS = ["amphora", "table", "shelf_a", "shelf_b", "bed", "counter", "trade_chest", "furnace", "anvil", "rack",
         "cords", "easel", "tub", "saddle", "chest_closed", "chest_open"]
ANIM = {"furnace": {"frames": 3, "fps": 8.0, "sequence": [0, 1, 2, 1]}}

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sem_contorno_areia import ler, gravar  # noqa: E402


def main(names):
    cells, sprites = [], {}
    for name in names:
        anim = ANIM.get(name)
        views, columns = [], []
        for k in range(4):
            frames = []
            left, right = CELL[0], 0
            for f in range(anim["frames"] if anim else 1):
                stem = f"{name}_f{f}_v{k}" if anim else f"{name}_v{k}"
                path = SRC / f"{stem}.png"
                if not path.exists():
                    raise SystemExit(f"falta {path}")
                img = ler(path)
                meta = json.loads((SRC / f"{stem}.json").read_text(encoding="utf-8"))
                assert tuple(meta["canvas"]) == CELL and tuple(meta["pivot"]) == PIVOT, stem
                x, _, w, _ = meta["used"]
                left, right = min(left, x), max(right, x + w)
                frames.append(len(cells))
                cells.append(img)
            views.append(frames)
            columns.append([left - PIVOT[0], right - PIVOT[0]])
        entry = {"views": views, "columns": columns}
        if anim:
            entry.update({"fps": anim["fps"], "sequence": anim["sequence"]})
        sprites[name] = entry
    rows = (len(cells) + COLS - 1) // COLS
    sheet = [[[0, 0, 0, 0] for _ in range(CELL[0] * COLS)] for _ in range(CELL[1] * rows)]
    for i, img in enumerate(cells):
        ox, oy = (i % COLS) * CELL[0], (i // COLS) * CELL[1]
        for y in range(CELL[1]):
            sheet[oy + y][ox:ox + CELL[0]] = img[y]
    gravar(OUT_PNG, sheet)
    OUT_JSON.write_text(json.dumps({"version": 1, "source": "tools/blender/objetos_3d/moveis.py",
                                    "canvas": list(CELL), "pivot": list(PIVOT), "columns": COLS,
                                    "sprites": sprites}, indent=1), encoding="utf-8")
    print("FOLHA", len(cells), "quadros", len(sprites), "móveis", OUT_PNG)


if __name__ == "__main__":
    pedidos = sys.argv[1:]
    if not pedidos:
        pedidos = [n for n in TODOS if (SRC / (f"{n}_f0_v3.png" if n in ANIM else f"{n}_v3.png")).exists()]
    main(pedidos)
