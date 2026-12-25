"""Junta os renders de moveis.py, moveis_decor.py e moveis_parede.py numa folha própria:
assets/world/moveis_3d_v1.png + _manifest.json.

A interiors_v4, a interiors_decor_v1 e as fontes delas ficam intactas. Mesma célula (128×144), pivô (64,112) e 8
colunas da interiors_v4. Cada móvel de chão tem as 4 vistas da sala girada; os animados têm os quadros de cada vista,
com o fps e a sequência de hoje. "columns" guarda, por vista, as colunas pintadas a partir do pivô (como
painted_columns da interiors_v4), para as fatias de profundidade de house_interior.gd. As peças de parede têm um
quadro por lado em que a parede aparece: "sides": {"right": v0, "left": v3}.

A folha que já existe é aproveitada: só as peças pedidas são trocadas (no mesmo lugar) ou acrescentadas no fim.

Uso: python tools/blender/objetos_3d/moveis_folha.py [nomes]   (sem nomes: todas as que tiverem renders)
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
DECOR = ["workbench", "bellows", "crucible", "ingots", "ore_basket", "charcoal_sacks", "incense", "spear_rack",
         "water_jar", "senet", "mats", "mortar", "spice_baskets", "lotus_basin", "waterskins", "cushions", "bales",
         "salt_slabs", "amphora_rack", "crate_stack", "sealed_jars", "rope_coils", "grain_sacks", "great_balance",
         "weights_table", "scribe_desk", "lamp_stand", "offering_table", "naos", "salting_vat", "fish_rack",
         "salt_heap", "fish_baskets", "anchor_stones", "oars_rack", "copper_vessels", "crate", "barrel"]
PAREDE = ["amulet_strings_l", "blades_board_r", "bow_quiver_l", "cloak_pegs_l", "cubit_rods_r", "djed_relief_r",
          "dried_fish_l", "flap_l", "herbs_l", "khopesh_pair_r", "kilim_r", "manifest_board_r", "nefertem_r",
          "net_hooks_l", "patrol_map_r", "perfume_niche_r", "ptah_relief_r", "recipe_scrolls_l", "route_hide_r",
          "salt_tools_r", "seal_tags_l", "shelf_molds_r", "ship_relief_r", "tack_l", "tariff_tablet_l",
          "thoth_relief_l", "tools_board_l", "vestment_pegs_l", "weighing_scene_r", "window_l", "window_r"]
ANIM = {"furnace": {"frames": 3, "fps": 8.0, "sequence": [0, 1, 2, 1]},
        "bellows": {"frames": 2, "fps": 2.5, "sequence": [0, 1]},
        "crucible": {"frames": 2, "fps": 3.0, "sequence": [0, 1, 0, 0, 1]},
        "incense": {"frames": 3, "fps": 4.0, "sequence": [0, 1, 2]},
        "lamp_stand": {"frames": 2, "fps": 3.0, "sequence": [0, 1, 0, 1, 1]}}
## A fumaça do incenso é a da interiors_decor_v1 (sem contorno), pousada na taça nova.
DECOR_PNG = ROOT / "assets/world/interiors_decor_v1.png"
DECOR_JSON = ROOT / "assets/world/interiors_decor_v1_manifest.json"
FUMACA_ATE = 66

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sem_contorno_areia import ler, gravar  # noqa: E402


def _celula(folha, i):
    ox, oy = (i % COLS) * CELL[0], (i // COLS) * CELL[1]
    return [linha[ox:ox + CELL[0]] for linha in folha[oy:oy + CELL[1]]]


def _quadro(stem):
    path = SRC / f"{stem}.png"
    if not path.exists():
        raise SystemExit(f"falta {path}")
    meta = json.loads((SRC / f"{stem}.json").read_text(encoding="utf-8"))
    assert tuple(meta["canvas"]) == CELL and tuple(meta["pivot"]) == PIVOT, stem
    return ler(path), meta["used"]


def _fumaca(img, f):
    """Põe acima da taça a fumaça do quadro `f` do incensário antigo."""
    indice = json.loads(DECOR_JSON.read_text(encoding="utf-8"))["sprites"]["incense"]["frames"][f]
    antiga = _celula(ler(DECOR_PNG), indice)
    pinta = [(x, y) for y in range(FUMACA_ATE) for x in range(CELL[0]) if antiga[y][x][3]]
    topo = min(y for y in range(CELL[1]) if any(p[3] for p in img[y]))
    desce = topo - 1 - max(y for _, y in pinta)
    for x, y in pinta:
        if y + desce >= 0 and not img[y + desce][x][3]:
            img[y + desce][x] = list(antiga[y][x])


def main(names):
    cells, sprites = [], {}
    if OUT_PNG.exists() and OUT_JSON.exists():
        sprites = json.loads(OUT_JSON.read_text(encoding="utf-8"))["sprites"]
        folha = ler(OUT_PNG)
        indices = [i for e in sprites.values() for lista in e.get("views", []) for i in lista]
        indices += [i for e in sprites.values() for i in e.get("sides", {}).values()]
        cells = [_celula(folha, i) for i in range(max(indices) + 1)]

    def guardar(img, antigo):
        if antigo is not None:
            cells[antigo] = img
            return antigo
        cells.append(img)
        return len(cells) - 1

    for name in names:
        velho = sprites.get(name, {})
        if name in PAREDE:
            fonte = "window" if name.startswith("window_") else name
            if fonte == "window" and name == "window_r" and "window_l" in sprites:
                sprites[name] = dict(sprites["window_l"])   # a mesma janela serve aos dois lados
                continue
            lados = {lado: guardar(_quadro(f"{fonte}_v{v}")[0], velho.get("sides", {}).get(lado))
                     for lado, v in (("right", 0), ("left", 3))}
            sprites[name] = {"sides": lados}
            continue
        anim = ANIM.get(name)
        views, columns = [], []
        for k in range(4):
            frames = []
            left, right = CELL[0], 0
            for f in range(anim["frames"] if anim else 1):
                img, (x, _, w, _) = _quadro(f"{name}_f{f}_v{k}" if anim else f"{name}_v{k}")
                if name == "incense":
                    _fumaca(img, f)
                left, right = min(left, x), max(right, x + w)
                frames.append(guardar(img, velho["views"][k][f] if velho else None))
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


def _tem_render(n):
    if n in PAREDE:
        return (SRC / f"{'window' if n.startswith('window_') else n}_v3.png").exists()
    return (SRC / (f"{n}_f0_v3.png" if n in ANIM else f"{n}_v3.png")).exists()


if __name__ == "__main__":
    pedidos = sys.argv[1:]
    if not pedidos:
        pedidos = [n for n in TODOS + DECOR + PAREDE if _tem_render(n)]
    main(pedidos)
