"""Portões do porto em 3D → pixel (scripts/world/port_gate.gd) e a Guarita do Retorno sobre o portão do chefe
(scripts/world/gatekeeper_dressing.gd, a "moldura azul lisa" das Catacumbas).

Cada portão sai inteiro numa imagem, com o centro da linha (a posição do nó) no pivô; no jogo, cada fatia
(GateSlice) desenha só a sua faixa de colunas da imagem, e assim a ordem de profundidade por fatia continua.
Estados: fechado (grade de bronze com pontas de lança) e aberto (a grade desce no sulco da soleira; só as
pontas ficam de fora). A colisão continua o segmento do código.

Medidas: 1 tile = 2,39 m na tela (port_layout.gd: WORLD_SCALE 1,5); os portões vão ao longo do eixo x ou y dos
tiles (port_layout.gd GATES).

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/portoes.py -- [nomes]
Saída: qa/objetos_3d/portoes_v1/<nome>.png e .json
"""
import json
import math
import sys
from pathlib import Path

import bpy  # noqa: F401
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pecas_tex as P  # noqa: E402

M, T = P.M, P.T
tube, box = P.tube, P.box
OUT = M.ROOT / "qa/objetos_3d/portoes_v1"
CANVAS = ((300, 224), (150, 150))
TILE_M = 2.39
# id: (tiles, eixo dos tiles de a para b) — port_layout.gd GATES
GATES = {"shortcut": (3, "x"), "aqueduct": (2, "x"), "boss": (3, "y"), "boss_entry": (4, "y"), "echo": (2, "y")}
# Rumo no Blender do eixo local +X (de a para b): tile +x = tela para baixo-direita = Blender -y; tile +y = -x.
ROT = {"x": -90.0, "y": 180.0}
LATTICE_H = 1.25          # a altura de hoje (a grade fica abaixo do arco da entrada do chefe)
PILLAR_H = 2.45
PILLAR_W = 0.42           # 25% mais estreito que a r1
ANCORAS = {}


def _mats():
    return {
        "pedra": T.blocos("arenito_portao_v1", (0.50, 0.36, 0.19), block=(0.55, 0.32), mortar=0.03, joint=0.3),
        "pedra_esc": T.blocos("arenito_portao_esc_v1", (0.40, 0.28, 0.15), block=(0.8, 0.3), mortar=0.03),
        "soleira": T.blocos("arenito_soleira_v1", (0.44, 0.33, 0.18), block=(0.6, 0.5), mortar=0.03, along="x"),
        "bronze": T.bronze("bronze_portao_v1", (0.55, 0.34, 0.12), (0.18, 0.40, 0.31)),
        "ouro": T.liso("ouro_portao_v1", (0.82, 0.58, 0.16), 0.95, 3.0),
        "vao": T.liso("vao_portao_v1", (0.05, 0.04, 0.03), 0.9, 2.0),
    }


def _pilar(m, x, h=PILLAR_H):
    """Pilar de arenito: plinto, fuste com faixas, capitel em cornija (gola egípcia) e ponta de bronze."""
    w = PILLAR_W
    box((w + 0.16, w + 0.16, 0.22), (x, 0, 0.11), m["pedra_esc"], "plinto")
    box((w, w, h - 0.45), (x, 0, 0.22 + (h - 0.45) / 2), m["pedra"], "fuste")
    for z in (0.85, h - 0.45):
        box((w + 0.04, w + 0.04, 0.05), (x, 0, z), m["pedra_esc"], "faixa")
    box((w + 0.08, w + 0.08, 0.09), (x, 0, h - 0.18), m["pedra_esc"], "toro")
    box((w + 0.2, w + 0.2, 0.14), (x, 0, h - 0.06), m["pedra"], "gola")
    tube("ponta_pilar", [(x, 0, h + 0.01), (x, 0, h + 0.22)], lambda t: 0.12 * (1 - t) + 0.01, m["bronze"], 4)
    # Placa de bronze com o disco solar nas duas faces de frente (decoração fixa, não é símbolo de puzzle).
    box((0.03, 0.22, 0.22), (x, w / 2 + 0.01, 1.35), m["bronze"], "placa")
    box((0.22, 0.03, 0.22), (x, -w / 2 - 0.01, 1.35), m["bronze"], "placa")


def _girar_e_ancorar(name, axis, pontos):
    rot = Matrix.Rotation(math.radians(ROT[axis]), 4, "Z")
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.matrix_world = rot @ obj.matrix_world
    ANCORAS[name] = {k: tuple(rot @ Vector(v)) for k, v in pontos.items()}


def portao(gate, opened):
    tiles, axis = GATES[gate]
    m = _mats()
    L = tiles * TILE_M
    half = L / 2
    # Soleira rente ao chão ao longo da linha, com o sulco por onde a grade desce.
    box((L, 0.5, 0.03), (0, 0, 0.015), m["soleira"], "soleira")
    box((L - 0.3, 0.1, 0.01), (0, 0, 0.032), m["vao"], "sulco")
    if opened:
        # Aberto: a grade desceu inteira; só um fio de bronze no fundo do sulco.
        box((L - 0.4, 0.03, 0.006), (0, 0, 0.038), m["bronze"], "brilho_sulco")
    else:
        n = max(6, round((L - 0.4) / 0.26))
        xs = [-half + 0.2 + k * (L - 0.4) / (n - 1) for k in range(n)]
        top = 0.03 + LATTICE_H
        for x in xs:
            tube("barra", [(x, 0, 0.03), (x, 0, top)], 0.028, m["bronze"], 6)
            tube("lanca", [(x, 0, top), (x, 0, top + 0.15)], lambda t: 0.055 * (1 - t) + 0.004, m["bronze"], 4)
        for z in (0.42, 1.02):
            box((L - 0.3, 0.06, 0.07), (0, 0, z), m["bronze"], "trave")
        for x in xs[1::2]:
            box((0.09, 0.09, 0.09), (x, 0, 1.02), m["ouro"], "rebite")
    # Pilares fora da passagem: o centro passa da ponta da linha (port_gate.gd não tem colisão no pilar;
    # assim o Senu não atravessa pedra com o portão aberto, e a passagem não estreita).
    out = PILLAR_W / 2 + 0.08
    for x in (-half - out, half + out):
        _pilar(m, x)
    _girar_e_ancorar(f"portao_{gate}_{'aberto' if opened else 'fechado'}", axis,
                     {"pilar_a": (-half - out, 0, 0), "pilar_b": (half + out, 0, 0)})
    return (0.0, 0.0)


def guarita():
    """Guarita do Retorno (gatekeeper_dressing.gd Monument), sobre o portão do chefe: dois pilones de arenito com
    nicho de braseiro na face de frente, lintel estreito com cornija em gola e friso dourado na frente, corrente de
    bronze em festão e o sino no meio. As chamas seguem no código, nas âncoras "chama_a"/"chama_b"."""
    tiles, axis = GATES["boss"]
    m = _mats()
    L = tiles * TILE_M
    half = L / 2
    H = 3.45
    out = 0.42
    # Rumo 180°: a face local +Y fica de frente para a câmera (Blender -Y).
    fy = 1.0
    chamas = {}
    for name, x in (("a", -half - out), ("b", half + out)):
        box((0.9, 0.9, 0.28), (x, 0, 0.14), m["pedra_esc"], "base")
        tube("pilone", [(x, 0, 0.28), (x, 0, H)], lambda t: 0.36 - 0.07 * t, m["pedra"], 4)
        for z in (0.95, 1.95, 2.75):
            box((0.66, 0.66, 0.05), (x, 0, z), m["pedra_esc"], "fiada")
        # Nicho do braseiro na face de frente e a bacia de bronze dentro.
        box((0.32, 0.1, 0.4), (x, fy * 0.28, 1.45), m["vao"], "nicho")
        tube("bacia", [(x, fy * 0.3, 1.27), (x, fy * 0.3, 1.36)], lambda t: 0.09 + 0.04 * t, m["bronze"], 8)
        chamas["chama_" + name] = (x, fy * 0.32, 1.38)
    D = 0.36
    box((L + 2 * out + 0.7, D, 0.3), (0, 0, H + 0.1), m["pedra_esc"], "lintel")
    # Cornija em gola: três degraus que avançam para cima.
    for k, (dz, grow) in enumerate(((0.28, 0.06), (0.34, 0.12), (0.4, 0.18))):
        box((L + 2 * out + 0.7 + grow, D + grow, 0.06), (0, 0, H + dz), m["pedra"], "gola")
    box((L + 2 * out + 0.72, 0.03, 0.09), (0, fy * (D / 2 + 0.012), H + 0.12), m["ouro"], "friso")
    for i in range(21):
        t = i / 20
        x = -half + t * L
        z = H - 0.12 - math.sin(t * math.pi) * 0.6
        tube("elo", [(x - 0.07, 0, z), (x + 0.07, 0, z)], 0.06, m["bronze"], 6)
    tube("haste", [(0, 0, H - 0.05), (0, 0, H - 0.42)], 0.05, m["bronze"], 6)
    tube("sino", [(0, 0, H - 0.42), (0, 0, H - 0.86)], lambda t: 0.12 + 0.2 * t ** 1.4, m["bronze"], 14)
    tube("boca", [(0, 0, H - 0.86), (0, 0, H - 0.92)], 0.33, m["ouro"], 14)
    _girar_e_ancorar("guarita_retorno", axis, chamas)
    return (0.0, 0.0)


BUILDERS = {}
for _g in GATES:
    for _o in (False, True):
        BUILDERS[f"portao_{_g}_{'aberto' if _o else 'fechado'}"] = (
            (lambda g, o: lambda: portao(g, o))(_g, _o), CANVAS)
BUILDERS["guarita_retorno"] = (guarita, ((320, 288), (160, 214)))


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    sel = []
    for n in names or list(BUILDERS):
        sel += [k for k in BUILDERS if k == n or (n.endswith("*") and k.startswith(n[:-1]))]
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in sel:
        fn, canvas = BUILDERS[name]
        T.render(name, fn, ppm, OUT, canvas)
        if name in ANCORAS:
            path = OUT / f"{name}.json"
            meta = json.loads(path.read_text(encoding="utf-8"))
            meta["ancoras"] = _ancoras_px(ANCORAS[name], ppm)
            path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
        print("PECA_OK", name, flush=True)


def _ancoras_px(pts, ppm):
    """A mesma projeção de bairros.py: px a partir do pivô."""
    out = {}
    for label, (x, y, z) in pts.items():
        px = (x - y) * math.cos(M.AZIMUTH) * ppm
        py = -(x + y) * math.sin(M.AZIMUTH) * math.sin(M.ELEVATION) * ppm - z * ppm * math.cos(M.ELEVATION)
        out[label] = [round(px, 1), round(py, 1)]
    return out


if __name__ == "__main__":
    main()
