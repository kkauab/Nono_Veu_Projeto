"""Pedra única do Porto e peças de cantaria no método com textura (textura.py), 22/12/2026.

Pedra do Porto: a mesma família de arenito claro oliva das lajes do chão do jogo (lajes 160,148,113;
claras 189,166,123; juntas 129,124,98), em fiadas de 0,45 × 0,25 m (11 × 6 px), juntas escuras,
lascas claras e manchas de limo só nas fiadas de baixo. Toda peça de pedra nova usa `pedra()`.

Portal de bairro (docs/PORTO_NATURAL.md §5 e §6): a rua passa ENTRE os pés. Um tile = 2,39 m na
escala do jogo (48 × 24 px de meio-losango); a rua principal tem 1,35 tile (3,2 m), a de bairro
0,85; o vão livre é de 3,6 m (1,5 tile, ~80 px ao longo da borda) e 4,0 m de altura no fecho
(~98 px; o Senu tem 44). Pés de 1,0 × 1,1 m nas beiras, aduelas à vista, friso azul com ouro gasto,
cornija em gola, tocos de muro quebrado dos dois lados, soleira e blocos caídos. Sem chão na base.

Uso (raiz do projeto, UM processo Blender por vez):
  D:\\blender.exe --background --factory-startup --python tools/blender/objetos_3d/pecas_porto.py -- [nomes]
Saída: qa/objetos_3d/porto_v1/<nome>.png, .json (com "base" medida para a sessão do mapa) e .blend.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "monumentos_3d2d"))
sys.path.insert(0, str(HERE))
import monumentos as M  # noqa: E402
import textura as T  # noqa: E402
import pecas_tex as P  # noqa: E402

OUT = M.ROOT / "qa/objetos_3d/porto_v1"
PORTAL_CANVAS = ((288, 272), (144, 196))

TILE_M = 2.39          # um tile do mapa em metros, na escala do jogo
VAO = 3.6              # vão livre entre os pés (1,5 tile)
PE = 1.0               # largura de cada pé (ao longo do vão)
FUNDO = 1.1            # espessura do portal (ao longo da rua)
NASCENCA = 2.2         # altura onde o arco começa
FECHO = NASCENCA + VAO / 2   # altura livre no meio do arco (4,0 m)

PEDRA_COR = (0.33, 0.29, 0.165)
PEDRA_ESCURA = (0.21, 0.19, 0.115)


def mats():
    m = P.mats()
    m.update({
        "pedra": T.blocos("pedra_porto", PEDRA_COR, block=(0.45, 0.25), mortar=0.05, joint=0.32),
        "aduela": T.blocos("pedra_porto_aduela", tuple(c * 1.18 for c in PEDRA_COR), block=(0.9, 0.5), mortar=0.03, joint=0.5),
        "pedra_lisa": T.blocos("pedra_porto_lisa", PEDRA_COR, block=(0.9, 0.5), mortar=0.03, joint=0.5),
        "pedra_escura": T.blocos("pedra_porto_escura", PEDRA_ESCURA, block=(0.6, 0.3), mortar=0.05, joint=0.4),
        "limo": T.liso("limo_porto", (0.13, 0.15, 0.06), 0.7, 3.0),
        "azul": T.liso("azul_friso", (0.025, 0.11, 0.15), 0.75, 3.0),
        "ouro": T.liso("ouro_gasto", (0.62, 0.43, 0.15), 0.65, 4.0),
    })
    return m


def bloco(size, at, mat, name="bloco", rot=(0, 0, 0)):
    return M.box(size, at, mat, name, rot)


def aduelas(m, cx, y, r_in, r_out, depth, keep=None, z0=NASCENCA):
    """Arco de aduelas em leque (semicírculo em XZ, centro em (cx, z0)), cada uma uma pedra com junta.
    `keep` limita quais aduelas ficam (ruína)."""
    n = 11
    out = []
    for i in range(n):
        if keep is not None and i not in keep:
            continue
        a0 = math.pi - i * math.pi / n - 0.012
        a1 = math.pi - (i + 1) * math.pi / n + 0.012
        rout = r_out + (0.14 if i == n // 2 else 0.0)  # fecho saliente
        bm = bmesh.new()
        verts = []
        for yy in (y - depth / 2, y + depth / 2):
            for (r, a) in ((r_in, a0), (rout, a0), (rout, a1), (r_in, a1)):
                verts.append(bm.verts.new((cx + r * math.cos(a), yy, z0 + r * math.sin(a))))
        f, b = verts[:4], verts[4:]
        bm.faces.new(f[::-1])
        bm.faces.new(b)
        for k in range(4):
            bm.faces.new((f[k], f[(k + 1) % 4], b[(k + 1) % 4], b[k]))
        out.append(P.obj_from_bm(bm, "aduela", m["aduela"]))
    return out


def toco(m, x0, x1, y, depth, tops, seed=0):
    """Toco de muro quebrado de x0 a x1: fiadas de blocos de 0,45 × 0,25 m; `tops` dá a altura (fiadas)
    de cada coluna de blocos, para o topo sair em degraus quebrados."""
    objs = []
    w = 0.45
    cols = max(1, round(abs(x1 - x0) / w))
    step = (x1 - x0) / cols
    for c in range(cols):
        h = tops[c % len(tops)]
        for r in range(h):
            shift = (step * 0.5 if r % 2 else 0.0) * (1 if c < cols - 1 else 0)
            bx = x0 + step * (c + 0.5) + shift * 0.0
            sz = (abs(step) - 0.03, depth - (0.06 if r == h - 1 else 0.0), 0.24)
            mat = m["pedra_escura"] if r == 0 else m["pedra"]
            objs.append(bloco(sz, (bx, y, 0.125 + r * 0.25), mat, "toco"))
    if objs:
        M.chip(objs[-1], 1, (0.12, 0.22), 0.0)
    # Limo na fiada de baixo, do lado da sombra.
    bloco((abs(x1 - x0), 0.02, 0.16), ((x0 + x1) / 2, y - depth / 2 - 0.005, 0.09), m["limo"], "limo")
    return objs


def friso(m, half, y, z):
    """Faixa azul com disco alado de ouro gasto no meio e contas de ouro espaçadas."""
    bloco((2 * half, 0.06, 0.3), (0, y - 0.03, z), m["azul"], "friso")
    disco = M.cylinder(0.17, 0.05, 0, m["ouro"], 14, name="disco")
    disco.rotation_euler = (math.pi / 2, 0, 0)
    disco.location = (0, y - 0.07, z)
    for s in (-1, 1):
        bloco((0.55, 0.04, 0.09), (s * 0.45, y - 0.07, z + 0.05), m["ouro"], "asa")
        bloco((0.4, 0.04, 0.06), (s * 0.4, y - 0.07, z - 0.06), m["ouro"], "asa")
    k = 0.75
    while k < half - 0.2:
        for s in (-1, 1):
            if (int(k * 10) % 3) != 1:  # ouro gasto: falta uma conta aqui e ali
                bloco((0.1, 0.04, 0.1), (s * k, y - 0.07, z), m["ouro"], "conta")
        k += 0.32


def portal(ruina=False):
    """Portal de bairro: a rua corre em Y (passa entre os pés, que ficam em ±X)."""
    m = mats()
    half_in = VAO / 2
    xs = [-(half_in + PE / 2), half_in + PE / 2]
    feet = []
    for i, x in enumerate(xs):
        top = NASCENCA if not ruina else (NASCENCA if i == 0 else 1.25)
        base = bloco((PE + 0.24, FUNDO + 0.24, 0.3), (x, 0, 0.15), m["pedra_escura"], "base_pe")
        pe = M.battered((PE, FUNDO, top - 0.3), 0.3, m["pedra"], 0.03, at=(x, 0), name="pe")
        if ruina and i == 1:
            M.chip(pe, 4, (0.3, 0.5), 0.9)
        else:
            M.chip(pe, 2, (0.12, 0.22), 0.6)
        cap = None
        if not ruina or i == 0:
            cap = bloco((PE + 0.16, FUNDO + 0.12, 0.18), (x, 0, top + 0.09), m["pedra_lisa"], "imposta")
        # Faixa de limo na base, nas faces à vista.
        bloco((PE + 0.02, 0.02, 0.22), (x, -FUNDO / 2 - 0.01, 0.41), m["limo"], "limo")
        feet.append([base, pe] + ([cap] if cap else []))
    if not ruina:
        # Arco de aduelas, tímpano de pedra até o friso, friso e cornija em gola.
        aduelas(m, 0.0, 0.0, half_in, half_in + 0.62, FUNDO)
        outer = half_in + PE
        top_z = FECHO + 0.85
        for s in (-1, 1):
            # Tímpano: blocos entre o extradorso e o retângulo (cortados pelo cilindro do arco).
            t = bloco((PE + 0.62, FUNDO - 0.04, top_z - NASCENCA - 0.18), (s * (outer - (PE + 0.62) / 2), 0, (NASCENCA + 0.18 + top_z) / 2), m["pedra"], "timpano")
            bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=half_in + 0.6, depth=FUNDO + 0.4,
                                                location=(0, 0, NASCENCA), rotation=(math.pi / 2, 0, 0))
            M.cut(t, bpy.context.object)
        bloco((2 * outer - 0.04, FUNDO - 0.04, top_z - (FECHO + 0.62)), (0, 0, (FECHO + 0.62 + top_z) / 2), m["pedra"], "fecho_alto")
        friso(m, outer, -FUNDO / 2, top_z - 0.25)
        # Toro e gola egípcia em degraus que abrem para cima, e a capa.
        bloco((2 * outer + 0.16, FUNDO + 0.16, 0.1), (0, 0, top_z + 0.05), m["pedra_lisa"], "toro")
        for k, grow in enumerate((0.24, 0.36, 0.48)):
            bloco((2 * outer + grow, FUNDO + grow, 0.11), (0, 0, top_z + 0.155 + k * 0.11), m["pedra"], "gola")
        bloco((2 * outer + 0.52, FUNDO + 0.52, 0.08), (0, 0, top_z + 0.52), m["pedra_lisa"], "capa")
        M.chip(bpy.data.objects["fecho_alto"], 2, (0.15, 0.25), 4.0)
    else:
        # Três aduelas ainda presas ao pé esquerdo; as outras no chão.
        aduelas(m, 0.0, 0.0, half_in, half_in + 0.62, FUNDO, keep=(0, 1, 2))
        for k, (x, y, rz) in enumerate(((0.6, -0.9, 0.5), (-0.4, 1.1, -0.9), (1.6, -1.4, 1.3), (2.6, 0.9, 0.2))):
            bloco((0.62, 0.5, 0.42), (x, y, 0.2), m["aduela"], "aduela_caida", (0.15 * (k % 2), 0.1, rz))
        bloco((1.2, 0.8, 0.45), (1.3, -1.9, 0.22), m["pedra"], "bloco_caido", (0.0, 0.12, 0.4))
    # Soleira gasta entre os pés (baixa: não muda a passagem).
    bloco((VAO, FUNDO + 0.3, 0.08), (0, 0, 0.04), m["pedra_escura"], "soleira")
    for k in range(4):
        bloco((0.04, FUNDO + 0.28, 0.081), (-VAO / 2 + 0.72 * (k + 1), 0, 0.041), m["limo"], "junta_soleira")
    # Tocos de muro quebrado dos dois lados, alinhados com o portal (a divisória continua deles).
    outer = half_in + PE
    stubs = [
        toco(m, -outer - 0.05, -outer - 1.85, 0.0, 0.7, [8, 6, 7, 3] if not ruina else [4, 2, 3, 1]),
        toco(m, outer + 0.05, outer + 1.85, 0.0, 0.7, [7, 7, 4, 5] if not ruina else [3, 1, 2, 1]),
    ]
    # Blocos caídos do muro ao pé dos tocos.
    for (x, y, s, rz) in ((-outer - 2.2, -0.6, 0.34, 0.6), (-outer - 1.4, -0.75, 0.26, 1.2), (outer + 2.15, -0.5, 0.3, 0.3), (outer + 1.0, 0.75, 0.24, 0.8)):
        bloco((s * 1.6, s, s * 0.8), (x, y, s * 0.4), m["pedra"], "caido", (0.1, 0.18, rz))
    for i in range(2):
        M.solid(*(feet[i] + stubs[i]))
    return (0.0, 0.0)


def girar(fn, degrees):
    def build():
        extent = fn()
        rot = Matrix.Rotation(math.radians(degrees), 4, "Z")
        for obj in bpy.data.objects:
            if obj.type == "MESH" and obj.parent is None:
                obj.matrix_world = rot @ obj.matrix_world
        bpy.context.view_layer.update()
        return extent
    return build


BUILDERS = {
    # "x": rua no eixo x do mapa (Blender -y): o vão abre em Blender X. "y": rua no eixo y do mapa.
    "portal_x": lambda: portal(False),
    "portal_y": girar(lambda: portal(False), 90),
    "portal_ruina_x": lambda: portal(True),
    "portal_ruina_y": girar(lambda: portal(True), 90),
}
CANVAS = {k: PORTAL_CANVAS for k in BUILDERS}


def _base(meta, ppm):
    """Medidas da base para a sessão do mapa: pés (polígonos em px do pivô), vão e alturas."""
    vh = ppm * math.cos(M.ELEVATION)
    meta["base"] = {
        "tile_m": TILE_M, "vao_livre_m": VAO, "vao_livre_tiles": round(VAO / TILE_M, 2),
        "altura_livre_m": FECHO, "altura_livre_px": round(FECHO * vh),
        "pe_m": [PE, FUNDO], "pes_centro_m": [-(VAO + PE) / 2, (VAO + PE) / 2],
        "pes_centro_tiles": round((VAO + PE) / 2 / TILE_M, 2),
        "pivo": "centro da soleira, no chão", "colisao": "foundations: um polígono por pé + toco de muro",
    }


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    names = names or list(BUILDERS)
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        T.render(name, BUILDERS[name], ppm, OUT, CANVAS[name])
        path = OUT / f"{name}.json"
        meta = json.loads(path.read_text(encoding="utf-8"))
        if name.startswith("portal"):
            _base(meta, ppm)
        path.write_text(json.dumps(meta, indent=1, ensure_ascii=False), encoding="utf-8")
        print("PECA_OK", name, flush=True)


if __name__ == "__main__":
    main()
