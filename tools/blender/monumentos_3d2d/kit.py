"""Peças de distrito 3D+2D (14/12/2026): o que dá identidade a cada parte do Porto.

Mesmo processo dos monumentos (monumentos.py): modeladas por código no Blender, toon
do Senu, paleta do atlas v7, escala do Senu. Cada peça tem o pivô no canto da frente
da base e um polígono de colisão medido aqui.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/monumentos_3d2d/kit.py -- [nomes]
Saída: qa/monumentos_3d2d/kit/<nome>.png e .json. Instale com instalar.py.
"""
import math
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import monumentos as M  # noqa: E402

OUT = M.ROOT / "qa/monumentos_3d2d/kit"
SMALL = ((192, 192), (96, 176))
MEDIUM = ((256, 256), (128, 236))
# Peças baixas que Senu atravessa (tapete, rede no chão): sem colisão.
PASSABLE = {"tapete", "papiro_moita", "sal_monte"}


def mats():
    return {
        "stone": M.material("arenito", M.SANDSTONE, (0.9, 0.45)),
        "trim": M.material("arenito_escuro", M.SANDSTONE_DARK, (1.4, 0.3)),
        "granite": M.material("granito", M.GRANITE, None, weather=0.6),
        "hole": M.flat("vao", (0.07, 0.05, 0.04)),
        "wood": M.flat("madeira", (0.24, 0.15, 0.08)),
        "wood_dark": M.flat("madeira_escura", (0.14, 0.09, 0.05)),
        "clay": M.flat("barro", (0.45, 0.22, 0.11)),
        "clay_light": M.flat("barro_claro", (0.55, 0.38, 0.22)),
        "cloth": M.flat("lona", (0.05, 0.17, 0.24)),
        "linen": M.flat("linho", (0.40, 0.33, 0.21)),
        "rope": M.flat("corda", (0.45, 0.34, 0.18)),
        "sand": M.flat("areia", M.SAND),
        "salt": M.flat("sal", (0.62, 0.58, 0.50)),
        "copper": M.flat("cobre", (0.55, 0.26, 0.10)),
        "bronze": M.flat("bronze", M.BRONZE),
        "gold": M.flat("ouro", M.GOLD),
        "fire": M.flat("fogo", M.FIRE),
        "green": M.flat("folha", (0.16, 0.22, 0.10)),
        "papyrus": M.flat("papiro", (0.66, 0.56, 0.34)),
        "red": M.flat("tinta_vermelha", (0.42, 0.12, 0.07)),
    }


def amphora(at, m, h=0.75, lean=0.0, z=0.0):
    x, y = at
    M.cylinder(0.2, h * 0.55, z + 0.12, m["clay"], 10, at=(x, y), name="anfora_corpo")
    M.frustum(0.2, 0.05, h * 0.25, z + 0.12 + h * 0.55, m["clay"], 10, "anfora_ombro", at=(x, y))
    M.cylinder(0.06, h * 0.15, z + 0.12 + h * 0.8, m["clay"], 8, at=(x, y), name="anfora_gargalo")
    M.frustum(0.03, 0.2, 0.12, z, m["clay"], 8, "anfora_pe", at=(x, y))


# ---------------------------------------------------------------- peças

def anforas():
    """Pilha de ânforas num suporte de madeira, para óleo, vinho e grão."""
    m = mats()
    base = M.box((1.6, 1.0, 0.12), (0, 0, 0.06), m["wood"], "estrado")
    for i in range(3):
        amphora((-0.5 + i * 0.5, -0.2), m)
    for i in range(2):
        amphora((-0.25 + i * 0.5, 0.25), m, 0.7)
    amphora((0.95, 0.5), m, 0.6)
    M.solid(base)
    return (1.6, 1.0)


def rede():
    """Rede de pesca secando num cavalete, com boias de cortiça e um cesto."""
    m = mats()
    posts = []
    for y in (-0.9, 0.9):
        posts.append(M.cylinder(0.05, 1.5, 0, m["wood"], 6, at=(0, y), name="poste"))
    bar = M.cylinder(0.04, 2.0, 0, m["wood"], 6, name="travessa")
    bar.rotation_euler = (math.pi / 2, 0, 0)
    bar.location = (0, 0, 1.48)
    net = M.box((0.04, 1.8, 1.0), (0.02, 0, 0.95), m["rope"], "rede")
    for k in range(5):
        M.box((0.06, 0.12, 0.06), (0.03, -0.8 + k * 0.4, 0.45), m["clay_light"], "boia")
    M.cylinder(0.28, 0.32, 0, m["papyrus"], 10, at=(-0.55, 0.3), name="cesto")
    M.solid(*posts)
    return (0.6, 2.0)


def cestos():
    """Cestos de peixe e de tâmaras, um tapete de junco e um jarro."""
    m = mats()
    mat = M.box((1.3, 1.0, 0.03), (0, 0, 0.015), m["papyrus"], "esteira")
    for (x, y, r, c) in ((-0.35, -0.2, 0.25, "papyrus"), (0.2, -0.25, 0.22, "linen"), (-0.1, 0.25, 0.2, "papyrus")):
        M.cylinder(r, 0.3, 0.03, m[c], 10, at=(x, y), name="cesto")
        M.cylinder(r * 0.85, 0.05, 0.33, m["green" if c == "papyrus" else "salt"], 10, at=(x, y), name="carga")
    amphora((0.45, 0.25), m, 0.55)
    M.solid(mat)
    return (1.3, 1.0)


def corda():
    """Cabeço de amarração com rolos de corda."""
    m = mats()
    post = M.cylinder(0.16, 0.7, 0, m["wood_dark"], 8, name="cabeco")
    M.cylinder(0.2, 0.08, 0.7, m["wood_dark"], 8, name="topo")
    for (x, y, r) in ((0.45, 0.1, 0.32), (0.1, 0.5, 0.26)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.07, location=(x, y, 0.07))
        M.add(bpy.context.object, m["rope"])
        bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.7, minor_radius=0.06, location=(x, y, 0.18))
        M.add(bpy.context.object, m["rope"])
    M.solid(post)
    return (0.9, 0.9)


def sacos():
    """Sacos de grão ou de sal empilhados num estrado."""
    m = mats()
    base = M.box((1.4, 1.0, 0.1), (0, 0, 0.05), m["wood"], "estrado")
    for i in range(3):
        for j in range(2):
            b = M.box((0.42, 0.45, 0.32), (-0.45 + i * 0.45, -0.22 + j * 0.46, 0.27), m["linen"], "saco",
                      rot=(0, 0, float(M.RNG.uniform(-0.15, 0.15))))
            M.chip(b, 1, (0.1, 0.18), 0.3)
    for i in range(2):
        M.box((0.42, 0.45, 0.3), (-0.22 + i * 0.45, 0, 0.58), m["linen"], "saco")
    M.solid(base)
    return (1.4, 1.0)


def sal_monte():
    """Monte de sal raspado da salina, com rodo e cesto."""
    m = mats()
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.9, radius2=0.1, depth=0.75, location=(0, 0, 0.37))
    M.add(bpy.context.object, m["salt"])
    M.cylinder(0.25, 0.28, 0, m["papyrus"], 10, at=(0.85, 0.6), name="cesto")
    M.box((0.05, 0.05, 1.2), (0.7, -0.6, 0.35), m["wood"], "rodo", rot=(0.0, 0.9, 0.4))
    return (1.8, 1.8)


def carroca():
    """Carroça de duas rodas carregada de fardos."""
    m = mats()
    bed = M.box((1.0, 1.6, 0.12), (0, 0, 0.6), m["wood"], "leito")
    for y in (-0.85, 0.85):
        w = M.cylinder(0.42, 0.08, 0, m["wood_dark"], 12, at=(0, y), name="roda")
        w.rotation_euler = (math.pi / 2, 0, 0)
        w.location = (0, y, 0.42)
    M.box((0.08, 0.08, 1.6), (-0.9, 0, 0.45), m["wood"], "varal", rot=(0, 1.35, 0))
    for k in range(3):
        M.box((0.45, 0.45, 0.35), (0.1 - (k % 2) * 0.3, -0.45 + k * 0.45, 0.85), m["linen"], "fardo")
    M.solid(bed)
    return (1.0, 1.8)


def estela():
    """Estela de pedra com hieróglifos e um disco solar no alto."""
    m = mats()
    base = M.box((0.7, 1.0, 0.25), (0, 0, 0.125), m["trim"], "base")
    slab = M.battered((0.3, 0.8, 1.6), 0.25, m["stone"], 0.03, name="estela")
    M.cylinder(0.4, 0.3, 1.7, m["stone"], 16, name="topo_arredondado").rotation_euler = (0, math.pi / 2, 0)
    for k in range(5):
        M.recess((-0.15, -0.2 + (k % 2) * 0.3, 0.55 + k * 0.22), (0.04, 0.18, 0.12), m["hole"], "glifo")
    M.box((0.04, 0.3, 0.12), (-0.16, 0, 1.6), m["gold"], "disco")
    M.chip(slab, 2, (0.1, 0.2), 0.8)
    M.solid(base)
    return (0.7, 1.0)


def oferenda():
    """Mesa de oferendas: pães, jarros, flores de lótus e um braseiro de incenso."""
    m = mats()
    top = M.box((0.8, 1.3, 0.12), (0, 0, 0.6), m["stone"], "tampo")
    M.box((0.6, 1.1, 0.55), (0, 0, 0.275), m["trim"], "pe")
    for k in range(3):
        M.cylinder(0.11, 0.1, 0.66, m["clay_light"], 8, at=(0.1, -0.4 + k * 0.4), name="pao")
    amphora((-0.2, 0.35), m, 0.4, z=0.66)
    M.cylinder(0.07, 0.25, 0.66, m["green"], 6, at=(-0.2, -0.35), name="lotus")
    M.cylinder(0.15, 0.12, 0.66, m["bronze"], 8, at=(0.2, 0.4), name="incenso")
    M.frustum(0.1, 0.02, 0.18, 0.78, m["fire"], 6, "brasa", at=(0.2, 0.4))
    M.solid(top)
    return (0.8, 1.3)


def esfinge():
    """Pequena esfinge de pedra num pedestal, gasta pelo vento."""
    m = mats()
    ped = M.box((1.0, 2.0, 0.45), (0, 0, 0.225), m["trim"], "pedestal")
    body = M.box((0.7, 1.5, 0.5), (0, 0.15, 0.7), m["stone"], "corpo")
    M.box((0.62, 0.6, 0.3), (0, -0.55, 0.6), m["stone"], "patas")
    head = M.box((0.5, 0.5, 0.6), (0, -0.45, 1.15), m["stone"], "cabeca")
    M.battered((0.62, 0.62, 0.55), 0.95, m["cloth"], 0.15, at=(0, -0.4), name="nemes")
    M.chip(head, 2, (0.1, 0.2), 1.0)
    M.chip(body, 3, (0.15, 0.25), 0.6)
    M.solid(ped)
    return (1.0, 2.0)


def estante():
    """Estante de papiros: nichos com rolos e potes de tinta."""
    m = mats()
    frame = M.box((0.5, 1.6, 1.7), (0, 0, 0.85), m["wood"], "estante")
    for row in range(3):
        M.recess((-0.22, 0, 0.35 + row * 0.5), (0.12, 1.4, 0.36), m["wood_dark"], "nicho")
        for k in range(5):
            c = M.cylinder(0.07, 0.3, 0, m["papyrus"], 8, name="rolo")
            c.rotation_euler = (0, math.pi / 2, 0)
            c.location = (-0.25, -0.55 + k * 0.27, 0.25 + row * 0.5)
    amphora((-0.3, 0.95), m, 0.45)
    M.solid(frame)
    return (0.6, 2.0)


def mesa_escriba():
    """Mesa baixa de escriba: paleta, rolo aberto, tinteiros e almofada."""
    m = mats()
    top = M.box((0.8, 1.2, 0.08), (0, 0, 0.42), m["wood"], "tampo")
    for (x, y) in ((-0.3, -0.5), (0.3, -0.5), (-0.3, 0.5), (0.3, 0.5)):
        M.box((0.07, 0.07, 0.4), (x, y, 0.2), m["wood_dark"], "perna")
    M.box((0.5, 0.7, 0.02), (0, -0.05, 0.47), m["papyrus"], "papiro_aberto")
    M.box((0.08, 0.3, 0.03), (0.25, 0.4, 0.48), m["wood_dark"], "paleta")
    M.cylinder(0.05, 0.08, 0.46, m["red"], 8, at=(-0.25, 0.45), name="tinteiro")
    M.box((0.5, 0.5, 0.12), (-0.75, 0, 0.06), m["cloth"], "almofada")
    M.solid(top)
    return (1.0, 1.2)


def sarcofago():
    """Sarcófago de pedra com tampa pintada, entreaberto."""
    m = mats()
    box_ = M.box((0.8, 2.0, 0.6), (0, 0, 0.3), m["granite"], "caixa")
    lid = M.box((0.85, 2.05, 0.18), (0.12, 0.1, 0.7), m["stone"], "tampa", rot=(0, 0, 0.12))
    M.box((0.5, 0.5, 0.06), (0.12, -0.6, 0.81), m["gold"], "mascara")
    M.box((0.5, 1.0, 0.04), (0.12, 0.25, 0.8), m["cloth"], "pintura")
    M.chip(box_, 2, (0.1, 0.2), 0.3)
    M.solid(box_)
    return (0.9, 2.1)


def forno():
    """Forno de bronze: cúpula de tijolo com boca acesa, fole e lingotes."""
    m = mats()
    brick = M.material("tijolo", (0.40, 0.20, 0.10), (0.35, 0.18))
    dome = M.frustum(1.0, 0.35, 1.5, 0, brick, 12, "cupula")
    M.cylinder(0.3, 0.8, 1.5, brick, 10, name="chamine")
    M.recess((-0.95, 0, 0.45), (0.25, 0.55, 0.5), m["fire"], "boca")
    M.box((0.7, 0.4, 0.25), (-1.3, 0.6, 0.12), m["wood_dark"], "fole")
    for k in range(4):
        M.box((0.4, 0.15, 0.1), (-1.2, -0.7 + (k % 2) * 0.17, 0.05 + (k // 2) * 0.1), m["copper"], "lingote")
    M.solid(dome)
    return (2.2, 2.2)


def bigorna():
    """Bigorna sobre tora, malhos e um cocho de têmpera."""
    m = mats()
    log = M.cylinder(0.3, 0.45, 0, m["wood_dark"], 10, name="tora")
    M.box((0.3, 0.6, 0.22), (0, 0, 0.56), m["granite"], "bigorna")
    M.box((0.06, 0.06, 0.5), (0.2, 0.25, 0.8), m["wood"], "malho", rot=(0.6, 0.2, 0))
    trough = M.box((0.5, 1.0, 0.35), (0.1, 0.9, 0.175), m["stone"], "cocho")
    M.box((0.38, 0.85, 0.02), (0.1, 0.9, 0.34), m["cloth"], "agua")
    M.solid(log, trough)
    return (0.8, 1.6)


def tenda():
    """Tenda de caravana: lona listrada sobre varas, com fardos e tapete."""
    m = mats()
    stripe = M.material("lona_listrada", (0.55, 0.45, 0.30), (0.5, 20.0), weather=0.0)
    poles = []
    for (x, y) in ((-1.0, -1.2), (1.0, -1.2), (-1.0, 1.2), (1.0, 1.2)):
        poles.append(M.cylinder(0.05, 1.7, 0, m["wood"], 6, at=(x, y), name="vara"))
    roof = M.battered((2.4, 2.8, 0.6), 1.6, stripe, 0.9, name="teto")
    M.box((0.04, 2.6, 1.1), (1.08, 0, 1.0), stripe, "parede_fundo")
    M.box((1.6, 1.4, 0.03), (-0.3, 0, 0.015), m["red"], "tapete")
    for k in range(2):
        M.box((0.5, 0.5, 0.4), (0.6, -0.6 + k * 0.7, 0.2), m["linen"], "fardo")
    M.solid(*poles)
    return (2.4, 2.8)


def poco():
    """Poço com parapeito de pedra, roldana e balde, e um cocho para os animais."""
    m = mats()
    ring = M.cylinder(0.65, 0.6, 0, m["stone"], 12, name="parapeito")
    M.cylinder(0.5, 0.05, 0.58, m["hole"], 12, name="boca")
    for y in (-0.55, 0.55):
        M.box((0.08, 0.08, 1.2), (0, y, 1.1), m["wood"], "esteio")
    axle = M.cylinder(0.05, 1.2, 0, m["wood"], 6, name="eixo")
    axle.rotation_euler = (math.pi / 2, 0, 0)
    axle.location = (0, 0, 1.68)
    M.cylinder(0.02, 0.5, 1.15, m["rope"], 4, name="corda")
    M.cylinder(0.12, 0.18, 1.0, m["wood_dark"], 8, name="balde")
    trough = M.box((0.5, 1.4, 0.35), (0.9, 0.5, 0.175), m["stone"], "cocho")
    M.box((0.38, 1.25, 0.02), (0.9, 0.5, 0.34), m["cloth"], "agua")
    M.chip(ring, 2, (0.1, 0.2), 0.3)
    M.solid(ring, trough)
    return (1.6, 1.6)


def shaduf():
    """Shaduf: alavanca de tirar água com contrapeso de barro, sobre dois pilares."""
    m = mats()
    piers = []
    for y in (-0.3, 0.3):
        piers.append(M.box((0.3, 0.2, 1.8), (0, y, 0.9), m["stone"], "pilar"))
    M.cylinder(0.05, 0.8, 1.75, m["wood"], 6, name="eixo").rotation_euler = (math.pi / 2, 0, 0)
    arm = M.cylinder(0.05, 3.4, 0, m["wood"], 6, name="braco")
    arm.rotation_euler = (0, math.radians(70), 0)
    arm.location = (0, 0, 1.8)
    M.box((0.35, 0.35, 0.35), (1.45, 0, 2.3), m["clay"], "contrapeso")
    M.cylinder(0.02, 1.0, 0.65, m["rope"], 4, at=(-1.5, 0), name="corda")
    M.cylinder(0.15, 0.25, 0.4, m["clay"], 8, at=(-1.5, 0), name="balde")
    M.solid(*piers)
    return (3.0, 0.8)


def esfera():
    """Esfera armilar de bronze sobre coluna: o instrumento do Observatório."""
    m = mats()
    col = M.cylinder(0.25, 1.1, 0, m["stone"], 10, name="coluna")
    M.box((0.7, 0.7, 0.2), (0, 0, 0.1), m["trim"], "base")
    for (rx, ry) in ((0, 0), (math.pi / 2, 0), (0.4, 0.9), (math.pi / 2, 0.6)):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.03, location=(0, 0, 1.75), rotation=(rx, ry, 0))
        M.add(bpy.context.object, m["bronze"])
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12, location=(0, 0, 1.75), segments=10, ring_count=6)
    M.add(bpy.context.object, m["gold"])
    M.solid(col)
    return (0.7, 0.7)


def papiro_moita():
    """Moita de papiro e lótus na beira d'água."""
    m = mats()
    for k in range(9):
        x = float(M.RNG.uniform(-0.5, 0.5))
        y = float(M.RNG.uniform(-0.5, 0.5))
        h = float(M.RNG.uniform(0.9, 1.6))
        M.cylinder(0.025, h, 0, m["green"], 4, at=(x, y), name="caule")
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.18, radius2=0.02, depth=0.25, location=(x, y, h + 0.05), rotation=(math.pi, 0, 0))
        M.add(bpy.context.object, m["green"] if k % 3 else m["papyrus"])
    return (1.2, 1.2)


def armas():
    """Cavalete de lanças e escudos da guarda."""
    m = mats()
    rack = M.box((0.3, 1.6, 0.12), (0, 0, 1.0), m["wood"], "travessa")
    feet = []
    for y in (-0.75, 0.75):
        feet.append(M.box((0.5, 0.1, 1.05), (0, y, 0.52), m["wood_dark"], "pe"))
    for k in range(4):
        sp = M.cylinder(0.025, 2.0, 0, m["wood"], 4, at=(0.12, -0.55 + k * 0.36), name="lanca")
        sp.rotation_euler = (0, -0.15, 0)
        M.frustum(0.06, 0.0, 0.2, 1.95, m["bronze"], 4, "ponta", at=(-0.03, -0.55 + k * 0.36))
    for k in range(2):
        sh = M.cylinder(0.32, 0.06, 0, m["cloth"], 12, name="escudo")
        sh.rotation_euler = (0, math.pi / 2 - 0.2, 0)
        sh.location = (-0.25, -0.4 + k * 0.8, 0.45)
    M.solid(*feet)
    return (0.8, 1.7)


def lenha():
    """Pilha de lenha e jarras de óleo: o combustível do farol."""
    m = mats()
    logs = []
    for row in range(3):
        for k in range(4 - row):
            c = M.cylinder(0.11, 1.2, 0, m["wood_dark"] if (k + row) % 2 else m["wood"], 8, name="tora")
            c.rotation_euler = (0, math.pi / 2, 0)
            c.location = (0, -0.33 + k * 0.22 + row * 0.11, 0.11 + row * 0.19)
            logs.append(c)
    amphora((0.2, 0.75), m, 0.7)
    amphora((-0.25, 0.8), m, 0.6)
    M.solid(*logs)
    return (1.2, 1.2)


def cabeca_soterrada():
    """Cabeça colossal de faraó meio enterrada na areia."""
    m = mats()
    head = M.box((1.6, 1.4, 1.5), (0, 0, 0.45), m["stone"], "cabeca", rot=(0.15, -0.2, 0.3))
    nemes = M.battered((1.75, 1.6, 0.55), 1.05, m["trim"], 0.35, name="nemes")
    nemes.rotation_euler = (0.15, -0.2, 0.3)
    for k in range(3):
        M.box((0.06, 1.62, 0.08), (0, 0, 1.15 + k * 0.15), m["cloth"], "listra").rotation_euler = (0.15, -0.2, 0.3)
    M.recess((-0.8, -0.3, 0.75), (0.08, 0.25, 0.12), m["hole"], "olho")
    M.recess((-0.8, 0.3, 0.75), (0.08, 0.25, 0.12), m["hole"], "olho")
    M.chip(head, 5, (0.2, 0.45), 0.2)
    M.dune((0, 0), (1.5, 1.4, 0.45), m["sand"])
    M.dune((-0.9, 0.6), (0.8, 0.7, 0.3), m["sand"])
    M.solid(head)
    return (2.2, 2.2)


def tapete():
    """Tapete de mercado com potes, cestos e tecidos à venda (atravessável)."""
    m = mats()
    M.box((1.4, 1.8, 0.03), (0, 0, 0.015), m["red"], "tapete")
    M.box((1.2, 1.6, 0.032), (0, 0, 0.016), m["cloth"], "barra")
    for (x, y) in ((-0.35, -0.5), (0.3, -0.45), (-0.3, 0.5)):
        M.cylinder(0.16, 0.25, 0.03, m["clay_light"], 8, at=(x, y), name="pote")
    M.box((0.4, 0.5, 0.12), (0.3, 0.45, 0.09), m["linen"], "tecidos")
    return (1.4, 1.8)


BUILDERS = {
    "anforas": anforas, "rede": rede, "cestos": cestos, "corda": corda, "sacos": sacos,
    "sal_monte": sal_monte, "carroca": carroca, "estela": estela, "oferenda": oferenda,
    "esfinge": esfinge, "estante": estante, "mesa_escriba": mesa_escriba, "sarcofago": sarcofago,
    "forno": forno, "bigorna": bigorna, "tenda": tenda, "poco": poco, "shaduf": shaduf,
    "esfera": esfera, "papiro_moita": papiro_moita, "armas": armas, "lenha": lenha,
    "cabeca_soterrada": cabeca_soterrada, "tapete": tapete,
}
MEDIUM_PIECES = {"forno", "tenda", "shaduf", "cabeca_soterrada", "poco", "esfinge"}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = names or list(BUILDERS)
    M.BUILDERS.update(BUILDERS)
    for name in BUILDERS:
        M.CANVAS[name] = MEDIUM if name in MEDIUM_PIECES else SMALL
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        M.render(name, ppm, OUT)


if __name__ == "__main__":
    main()
