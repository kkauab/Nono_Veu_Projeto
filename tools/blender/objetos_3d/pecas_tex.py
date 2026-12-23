"""Peças no método com textura (textura.py): navio mercante, casa, caixa e barril (v3, 22/12/2026).

Tamanho e ângulo das antigas do atlas v7 (desenhadas 1:1 no jogo): navio ~105 px de largura com a proa
curva para cima à direita, casa ~107 × 100 px, caixa ~45 px. Câmera, pivô e escala dos monumentos.

Uso (raiz do projeto, UM processo por vez):
  D:\\blender.exe --background --factory-startup --python tools/blender/objetos_3d/pecas_tex.py -- [nomes]
Saída: qa/objetos_3d/pecas_v3/<nome>.png, .json e .blend (o modelo salvo junto do render).
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "monumentos_3d2d"))
sys.path.insert(0, str(HERE))
import monumentos as M  # noqa: E402
import textura as T  # noqa: E402

OUT = M.ROOT / "qa/objetos_3d/pecas_v3"
SMALL = ((192, 192), (96, 176))
LARGE = ((320, 320), (160, 290))


def mats():
    return {
        "hull": T.madeira("casco_v3", (0.20, 0.11, 0.05), along="x", across="z", plank=0.16, length=1.8, gap=0.18, knots=True, below=0.75),
        "deck": T.madeira("conves_v3", (0.33, 0.21, 0.11), along="x", across="y", plank=0.16, length=1.2, ground=False),
        "wood": T.madeira("madeira_v3", (0.36, 0.23, 0.11), along="z", across="xy", plank=0.14, length=1.0, ground=False),
        "beam": T.madeira("viga_v3", (0.22, 0.13, 0.07), along="x", across="z", plank=0.5, length=3.0, gap=0.0, ground=False),
        "post": T.madeira("poste_v3", (0.20, 0.12, 0.06), along="z", across="xy", plank=0.5, length=3.0, gap=0.0, ground=False),
        "crate": T.madeira("tabua_caixa_v3", (0.09, 0.05, 0.025), along="xy", across="z", plank=0.2, length=0.9, gap=0.18, grain=False),
        "frame": T.madeira("quadro_caixa_v3", (0.34, 0.22, 0.10), along="z", across="xy", plank=0.5, length=2.0, gap=0.0),
        "stave": T.madeira("aduela_v3", (0.22, 0.12, 0.05), along="z", across="ang", plank=0.12, length=2.0, gap=0.16, grain=False),
        "lid": T.madeira("tampa_v3", (0.12, 0.07, 0.035), along="x", across="y", plank=0.09, length=2.0, ground=False),
        "plaster": T.reboco("reboco_v3", (0.46, 0.33, 0.17), (0.22, 0.11, 0.05)),
        "shadow": T.liso("sombra_parede_v3", (0.12, 0.08, 0.05), 0.9),
        "stone": T.blocos("arenito_v3", (0.42, 0.31, 0.17), block=(0.4, 0.24), mortar=0.07, joint=0.25),
        "wall_stone": T.blocos("muro_arenito_v3", (0.32, 0.24, 0.13), block=(0.55, 0.26)),
        "stone_dark": T.blocos("arenito_escuro_v3", (0.40, 0.29, 0.17), block=(0.5, 0.2)),
        "bronze": T.bronze(),
        "iron": T.liso("ferragem_v3", (0.03, 0.028, 0.028), 0.7, 4.0),
        "rail": T.madeira("borda_v3", (0.42, 0.27, 0.12), along="x", across="z", plank=0.5, length=3.0, gap=0.0, ground=False, grain=False),
        "hoop": T.liso("aro_v3", (0.025, 0.02, 0.018), 0.8, 4.0),
        "clay": T.barro("barro_v3", (0.30, 0.11, 0.04), band=(0.02, 0.06, 0.08), band_z=(0.62, 0.68),
                        band2=(0.45, 0.34, 0.18), band2_z=(0.5, 0.56)),
        "awning": T.tecido("lona_v3", (0.018, 0.075, 0.09), stripe=(0.22, 0.30, 0.27), along="x", period=0.42, stripe_width=0.12, folds=0),
        "cloth": T.tecido("pano_v3", (0.018, 0.075, 0.09), stripe=(0.22, 0.30, 0.27), along="x", period=0.5, stripe_width=0.1, folds=0.16),
        "sail": T.tecido("vela_v3", (0.74, 0.64, 0.44), stripe=(0.20, 0.06, 0.025), along="y", period=1.1, stripe_width=0.06, folds=0.32),
        "sail_open": T.tecido("vela_aberta_v3", (0.74, 0.64, 0.44), stripe=(0.20, 0.06, 0.025), along="y", period=0.6, stripe_width=0.07, folds=0.18),
        "sail_band": T.tecido("faixa_vela_v3", (0.28, 0.06, 0.025), stripe=None, along="x", folds=0.32),
        "rope": T.corda(),
        "rope_dark": T.corda("corda_escura_v3", (0.07, 0.045, 0.025)),
        "papyrus": T.liso("papiro_v3", (0.36, 0.34, 0.12), 0.8),
        "strap": T.tecido("cinta_v3", (0.018, 0.075, 0.09), stripe=None, along="z", folds=0),
        "reed": T.tecido("esteira_v3", (0.56, 0.44, 0.22), stripe=(0.38, 0.28, 0.13), along="z", period=0.1, stripe_width=0.4, folds=0),
        "red": T.liso("ocre_vermelho_v3", (0.28, 0.06, 0.025), 0.8),
        "blue": T.liso("azul_gasto_v3", (0.018, 0.075, 0.09), 0.8),
        "gold": T.liso("ouro_v3", (0.78, 0.56, 0.22), 0.75, 3.0),
        "white": T.liso("branco_v3", (0.86, 0.80, 0.64), 0.92),
        "black": T.liso("preto_v3", (0.05, 0.04, 0.04), 1.0),
        "hole": T.liso("vao_v3", (0.05, 0.04, 0.05), 1.0),
        "sand": T.areia(),
        "sack": T.liso("saco_v3", (0.62, 0.52, 0.34), 0.8, 2.5),
    }


def obj_from_bm(bm, name, mat):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def tube(name, points, radius, mat, sides=6):
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(points):
        p = Vector(p)
        d = (Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])).normalized()
        a = d.orthogonal().normalized()
        b = d.cross(a)
        r = radius(i / (len(points) - 1)) if callable(radius) else radius
        rings.append([bm.verts.new(p + (a * math.cos(k * math.tau / sides) + b * math.sin(k * math.tau / sides)) * r)
                      for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new([r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]])
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    return obj_from_bm(bm, name, mat)


def box(size, at, mat, name="box", rot=(0, 0, 0)):
    return M.box(size, at, mat, name, rot)


def nails(points, m):
    for p in points:
        box((0.05, 0.05, 0.05), p, m["iron"], "prego")


# ---------------------------------------------------------------- carga

def caixa(at=(0.0, 0.0), z=0.0, s=1.0, m=None, rope=True):
    """Caixa de tábuas escuras numa moldura de madeira clara, com a cinta de lona azul do Porto."""
    m = m or mats()
    x0, y0 = at
    w, h = 0.78 * s, 0.7 * s
    body = box((w, w, h), (x0, y0, z + h / 2), m["crate"], "caixa")
    e = w / 2 + 0.01
    for dx in (-e, e):
        for dy in (-e, e):
            box((0.1 * s, 0.1 * s, h + 0.02), (x0 + dx, y0 + dy, z + h / 2), m["frame"], "montante")
    for zz in (z + 0.05 * s, z + h - 0.05 * s):
        for dy in (-e, e):
            box((w + 0.1, 0.1 * s, 0.1 * s), (x0, y0 + dy, zz), m["frame"], "travessa")
        for dx in (-e, e):
            box((0.1 * s, w + 0.1, 0.1 * s), (x0 + dx, y0, zz), m["frame"], "travessa")
    # Só três elementos: moldura clara, tábuas escuras e uma cinta azul-petróleo (as cargas do Porto).
    if rope:
        box((0.22 * s, w + 0.08, h + 0.08), (x0 + 0.14 * s, y0, z + h / 2 + 0.01), m["strap"], "cinta")
    return body


def barril(at=(0.0, 0.0), z=0.0, s=1.0, m=None):
    """Tonel de aduelas escuras com dois aros de bronze e tampa de tábuas."""
    m = m or mats()
    x0, y0 = at
    r, h = 0.3 * s, 0.82 * s
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=r, depth=h, location=(x0, y0, z + h / 2))
    body = bpy.context.object
    body.name = "tonel"
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 0.01], cuts=3)
    for v in bm.verts:
        bulge = 1 + 0.2 * math.cos(v.co.z / (h / 2) * math.pi / 2)
        v.co.x *= bulge
        v.co.y *= bulge
    bm.to_mesh(body.data)
    bm.free()
    M.add(body, m["stave"])

    def radius_at(zz):
        return r * (1 + 0.2 * math.cos((zz - h / 2) / (h / 2) * math.pi / 2))
    M.cylinder(r * 0.98, 0.07 * s, z, m["hoop"], 16, at=(x0, y0), name="base_escura")
    for zz, mat in ((0.22 * h, m["hoop"]), (0.78 * h, m["hoop"])):
        M.cylinder(radius_at(zz) + 0.025, 0.1 * s, z + zz - 0.03 * s, mat, 16, at=(x0, y0), name="aro")
    M.cylinder(r * 0.92, 0.03, z + h - 0.02, m["lid"], 16, at=(x0, y0), name="tampa")
    box((0.12 * s, 0.05 * s, 0.03), (x0 + 0.05, y0 - 0.05, z + h + 0.02), m["iron"], "batoque")
    return body


def anfora_pequena(at, z, m, h=0.6):
    x, y = at
    M.cylinder(0.17 * h / 0.6, h * 0.5, z + 0.08, m["clay"], 12, at=(x, y), name="anfora")
    M.frustum(0.17 * h / 0.6, 0.05, h * 0.25, z + 0.08 + h * 0.5, m["clay"], 12, "ombro", at=(x, y))
    M.cylinder(0.055, h * 0.14, z + 0.08 + h * 0.75, m["clay"], 8, at=(x, y), name="gargalo")
    M.frustum(0.03, 0.15 * h / 0.6, 0.09, z, m["clay"], 8, "pe", at=(x, y))


def carga_caixa():
    m = mats()
    body = caixa(m=m)
    M.solid(body)
    return (0.9, 0.9)


def carga_barril():
    m = mats()
    body = barril(m=m)
    M.solid(body)
    return (0.7, 0.7)


# ---------------------------------------------------------------- navio

def navio(vela="enrolada", carga=True):
    """Barco de carga do Nilo: casco escuro de tábuas com faixa ocre-vermelha, proa e popa em umbela de
    papiro amarradas com corda, olho de Hórus na proa, mastro com a vela de linho enrolada na verga e
    amarrada, estais e ovéns, remo-leme na popa, cabine de esteira com toldo e carga no convés."""
    m = mats()
    length, beam = 4.3, 1.7

    def hw(x):
        return beam / 2 * max(0.0, 1 - abs(x / (length / 2)) ** 2.2)

    def sheer(x):
        t = abs(x) / (length / 2)
        return 1.0 + 0.45 * max(0.0, t - 0.6) / 0.4

    bm = bmesh.new()
    xs = [-length / 2 + length * i / 24 for i in range(25)]
    rows = []
    for x in xs:
        w = hw(x)
        ring = []
        for k in range(11):
            a = -math.pi / 2 + k * math.pi / 10
            keel = 0.05 + 1.0 * (abs(x) / (length / 2)) ** 2.6
            sa = math.sin(a)
            full = math.copysign(abs(sa) ** 0.45 * (1 + 0.15 * math.cos(a)), sa) if abs(sa) > 1e-6 else 0.0
            ring.append(bm.verts.new((x, w * full, sheer(x) - (sheer(x) - keel) * max(0.0, math.cos(a)) ** 0.55)))
        rows.append(ring)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(10):
            bm.faces.new([r0[k], r1[k], r1[k + 1], r0[k + 1]])
    hull = obj_from_bm(bm, "casco", m["hull"])
    # Interior do casco (pouco visível) e convés de tábuas.
    box((length * 0.7, beam * 0.78, 0.05), (0, 0, 0.62), m["deck"], "conves")
    # Amurada: verdugo escuro e faixa pintada logo abaixo, dos dois lados.
    for side in (-1, 1):
        rail = [(x, side * (hw(x) + 0.015), sheer(x)) for x in xs[2:-2]]
        tube("verdugo", rail, 0.05, m["rail"], 5)
        band = [(x, side * (hw(x) * 0.97 + 0.02), sheer(x) - 0.17) for x in xs[3:-3]]
        tube("faixa", band, 0.05, m["red"], 5)
        for x in xs[4:-4:3]:
            box((0.06, 0.06, 0.25), (x, side * (hw(x) - 0.02), sheer(x) - 0.08), m["beam"], "baliza")
    # Bancadas atravessadas.
    for x in (-0.9, 0.2, 1.1):
        box((0.14, hw(x) * 2 - 0.05, 0.08), (x, 0, 0.74), m["beam"], "bancada")
    # Proa (+X) e popa em umbela de papiro curvada, com amarrações de corda.
    bow = [(length / 2 - 0.35, 0, 0.95), (length / 2 + 0.05, 0, 1.3), (length / 2 + 0.2, 0, 1.65), (length / 2 + 0.12, 0, 1.92), (length / 2 - 0.08, 0, 1.98)]
    bow = [(length / 2 - 0.35, 0, 1.1), (length / 2 + 0.05, 0, 1.45), (length / 2 + 0.22, 0, 1.8), (length / 2 + 0.12, 0, 2.05), (length / 2 - 0.1, 0, 2.08)]
    tube("proa", bow, lambda t: 0.1 - 0.05 * t, m["rail"], 7)
    stern = [(-length / 2 + 0.35, 0, 1.1), (-length / 2 - 0.05, 0, 1.35), (-length / 2 - 0.12, 0, 1.7), (-length / 2 + 0.05, 0, 1.88)]
    tube("popa", stern, lambda t: 0.09 - 0.04 * t, m["rail"], 7)
    # Flor de papiro pequena e clara no alto da proa: cálice verde-oliva aberto para cima.
    flower = M.frustum(0.03, 0.12, 0.13, 0, m["papyrus"], 10, "flor_papiro")
    flower.location = (bow[-1][0] - 0.02, 0, bow[-1][2] - 0.02)
    # Linhas de tábua escuras e contínuas no costado à vista, acompanhando a curva do casco.
    for k in (2, 3, 4):
        a = -math.pi / 2 + k * math.pi / 10
        sa = math.sin(a)
        full = -(abs(sa) ** 0.45) * (1 + 0.15 * math.cos(a))
        pts = []
        for x in xs[3:-3]:
            keel = 0.05 + 1.0 * (abs(x) / (length / 2)) ** 2.6
            pts.append((x, hw(x) * full * 1.015 - 0.01, sheer(x) - (sheer(x) - keel) * max(0.0, math.cos(a)) ** 0.55))
        tube("linha_tabua", pts, 0.022, m["hole"], 4)
    # Olho de Hórus na proa, lado à vista (-Y).
    ex = length / 2 - 0.55
    # Nos dois bordos: o navio gira nas oito direções e qualquer bordo pode ficar à vista.
    for side in (-1, 1):
        box((0.22, 0.02, 0.1), (ex, side * (hw(ex) + 0.03), 0.62), m["white"], "olho", (0, 0, -0.35 * side))
        box((0.08, 0.02, 0.08), (ex, side * (hw(ex) + 0.05), 0.62), m["black"], "pupila", (0, 0, -0.35 * side))
    # Mastro, verga com a vela enrolada e amarrada, retranca.
    mx = 0.35
    M.cylinder(0.075, 2.6, 0.6, m["post"], 8, at=(mx, 0), name="mastro")
    M.cylinder(0.1, 0.14, 3.1, m["beam"], 8, at=(mx, 0), name="topo")
    yard = [(mx + 0.12, -1.3, 2.75), (mx + 0.12, 0.0, 2.85), (mx + 0.12, 1.3, 2.75)]
    tube("verga", yard, 0.05, m["beam"], 6)
    if vela == "enrolada":
        furl = [(mx + 0.18, -1.2, 2.62), (mx + 0.18, -0.6, 2.47), (mx + 0.18, 0.0, 2.42), (mx + 0.18, 0.6, 2.47), (mx + 0.18, 1.2, 2.62)]
        tube("vela", furl, lambda t: 0.2 + 0.13 * math.sin(t * math.pi), m["sail"], 12)
        for y in (-0.8, -0.27, 0.27, 0.8):
            zc = 2.42 + 0.2 * (abs(y) / 1.2) ** 2
            tube("amarra_vela", [(mx + 0.18, y - 0.04, zc), (mx + 0.18, y + 0.04, zc)], 0.23 + 0.12 * math.cos(y * 1.3), m["rope_dark"], 10)
    else:
        # Vela aberta: pano largo entre a verga e a retranca, bojado para a proa pelo vento de popa.
        boom_z = 1.3
        bm = bmesh.new()
        nu, nv = 14, 8
        grid = []
        for i in range(nu + 1):
            u = i / nu
            y = -1.22 + 2.44 * u
            col = []
            for j in range(nv + 1):
                v = j / nv
                top_z = 2.75 + 0.1 * (1 - (2 * u - 1) ** 2)
                z = top_z + (boom_z - top_z) * v
                belly = 0.42 * math.sin(math.pi * u) * math.sin(math.pi * min(1.0, v * 1.15))
                col.append(bm.verts.new((mx + 0.16 + belly, y, z)))
            grid.append(col)
        for i in range(nu):
            for j in range(nv):
                bm.faces.new([grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]])
        sail = obj_from_bm(bm, "vela_aberta", m["sail_open"])
        sol = sail.modifiers.new("espessura", "SOLIDIFY")
        sol.thickness = 0.03
        tube("retranca", [(mx + 0.16, -1.3, boom_z), (mx + 0.16, 0.0, boom_z - 0.04), (mx + 0.16, 1.3, boom_z)], 0.045, m["beam"], 6)
        for y in (-1.25, 1.25):
            tube("escota", [(mx + 0.16, y, boom_z), (mx - 0.9, y * 0.6, 1.15)], 0.022, m["rope_dark"], 4)
    # Estais e ovéns (cordas grossas o bastante para 1 px).
    top = (mx, 0, 3.2)
    for end in ((length / 2 - 0.25, 0, 1.4), (-length / 2 + 0.3, 0, 1.3)):
        tube("estai", [top, end], 0.028, m["rope_dark"], 4)
    for side in (-1, 1):
        for dx in (-0.2,):
            tube("oven", [top, (mx + dx, side * (hw(mx + dx) + 0.02), 1.0)], 0.026, m["rope_dark"], 4)
    # Remo-leme na popa, num poste inclinado.
    sx = -length / 2 + 0.3
    box((0.08, 0.08, 0.7), (sx, -0.2, 1.35), m["post"], "poste_leme")
    tube("leme", [(sx + 0.15, -0.22, 1.65), (sx - 0.55, -0.32, 0.25)], 0.045, m["beam"], 5)
    tube("pa_leme", [(sx - 0.42, -0.3, 0.5), (sx - 0.6, -0.33, 0.12)], 0.1, m["beam"], 4)
    # Cabine de esteira com toldo listrado, à ré do mastro.
    cx = -0.95
    box((0.65, 0.7, 0.45), (cx, 0, 0.84), m["reed"], "cabine")
    for dy in (-0.36, 0.36):
        for dx in (-0.33, 0.33):
            box((0.05, 0.05, 0.7), (cx + dx, dy, 0.98), m["post"], "estaca")
    box((0.78, 0.82, 0.04), (cx, 0, 1.33), m["awning"], "toldo", (0, 0.08, 0))
    # Pano azul pendurado na amurada (lado à vista).
    for side in (-1, 1):
        box((0.85, 0.04, 0.85), (-0.2, side * (hw(-0.2) + 0.1), 0.62), m["cloth"], "pano")
    # Carga no convés: caixas, sacos e ânforas (o convés vazio é um quadro à parte da cena do cais).
    if not carga:
        M.solid(hull)
        return (length, beam)
    caixa((1.15, -0.2), 0.6, 0.55, m, rope=False)
    caixa((1.15, 0.25), 0.6, 0.5, m, rope=False)
    caixa((1.15, 0.0), 0.98, 0.45, m, rope=False)
    for (x, y) in ((0.75, -0.3), (0.72, 0.3)):
        M.cylinder(0.17, 0.26, 0.6, m["sack"], 8, at=(x, y), name="saco")
        M.frustum(0.17, 0.08, 0.1, 0.86, m["sack"], 8, "boca_saco", at=(x, y))
    anfora_pequena((-0.35, 0.3), 0.6, m, 0.5)
    anfora_pequena((-0.35, -0.05), 0.6, m, 0.5)
    M.solid(hull)
    return (length, beam)


# ---------------------------------------------------------------- casa

def casa():
    """Casa-armazém de tijolo de barro rebocado no tamanho da antiga: soco de arenito, faixa azul pintada,
    torre de dois andares com janelas fundas, cabeças de viga de palmeira saindo da parede, porta funda de
    tábuas com verga de pedra, toldo listrado em varas, terraço com alçapão, ânforas e carga no pé."""
    m = mats()
    W, D, H = 2.3, 1.9, 1.7          # bloco baixo (frente)
    main = M.battered((W, D, H), 0.0, m["plaster"], 0.04, name="corpo")
    tower = M.battered((1.25, 1.25, 2.5), 0.0, m["wall_stone"], 0.05, at=(0.62, 0.65), name="torre")
    # Soco de arenito em blocos.
    box((W + 0.08, D + 0.08, 0.5), (0, 0, 0.25), m["stone"], "soco")
    # Cunhais de arenito nas três quinas à vista, alternando o comprimento (lê como pedra assentada).
    for (cx_, cy_) in ((-W / 2, -D / 2), (W / 2, -D / 2), (-W / 2, D / 2)):
        for k in range(4):
            z = 0.5 + k * 0.28
            long = 0.36 if k % 2 == 0 else 0.22
            box((long if cy_ < 0 or k % 2 else 0.22, 0.22 if cy_ < 0 or k % 2 == 0 else long, 0.26),
                (cx_ + (0.0), cy_, z + 0.13), m["stone"], "cunhal")
    box((1.33, 1.33, 0.32), (0.62, 0.65, 0.16), m["stone_dark"], "soco_torre")
    # Faixa azul pintada e cornija de arenito no topo de cada volume.
    box((W + 0.02, D + 0.02, 0.1), (0, 0, H - 0.2), m["blue"], "faixa_azul")
    box((1.27, 1.27, 0.1), (0.62, 0.65, 2.2), m["blue"], "faixa_azul_torre")
    box((W + 0.14, D + 0.14, 0.12), (0, 0, H + 0.02), m["stone"], "cornija")
    box((1.37, 1.37, 0.12), (0.62, 0.65, 2.54), m["stone"], "cornija_torre")
    # Parapeito do terraço baixo (só nas bordas, para ver o piso).
    for (sx, sy, x, y) in ((W + 0.1, 0.1, 0, -D / 2), (0.1, D + 0.1, -W / 2, 0)):
        box((sx, sy, 0.22), (x, y, H + 0.18), m["plaster"], "parapeito")
    # Cabeças de viga de palmeira saindo das faces à vista, logo abaixo da cornija.
    for k in range(5):
        x = -W / 2 + 0.25 + k * 0.45
        c = M.cylinder(0.06, 0.22, 0, m["beam"], 6, name="viga")
        c.rotation_euler = (math.pi / 2, 0, 0)
        c.location = (x, -D / 2 - 0.08, H - 0.06)
    for k in range(4):
        y = -D / 2 + 0.25 + k * 0.45
        c = M.cylinder(0.06, 0.22, 0, m["beam"], 6, name="viga")
        c.rotation_euler = (0, math.pi / 2, 0)
        c.location = (-W / 2 - 0.08, y, H - 0.06)
    # Porta funda de tábuas na face -Y, com ombreiras e verga de pedra.
    dx = -0.35
    box((0.62, 0.3, 1.0), (dx, -D / 2 + 0.1, 0.82), m["hole"], "vao_porta")
    box((0.24, 0.05, 0.9), (dx - 0.17, -D / 2 + 0.02, 0.78), m["wood"], "folha_porta")
    for k in (-1, 1):
        box((0.12, 0.16, 1.05), (dx + k * 0.37, -D / 2 - 0.02, 0.84), m["stone"], "ombreira")
    box((0.9, 0.18, 0.14), (dx, -D / 2 - 0.03, 1.38), m["stone"], "verga")
    box((0.9, 0.3, 0.08), (dx, -D / 2 - 0.12, 0.34), m["stone"], "soleira")
    # Toldo listrado sobre a porta, inclinado, em duas varas, com amarras.
    aw = box((1.55, 0.8, 0.05), (dx, -D / 2 - 0.38, 1.6), m["awning"], "toldo", (0.42, 0, 0))
    for k in (-1, 1):
        M.cylinder(0.035, 1.5, 0.0, m["post"], 6, at=(dx + k * 0.72, -D / 2 - 0.72), name="vara")
        tube("amarra", [(dx + k * 0.72, -D / 2 - 0.72, 1.42), (dx + k * 0.72, -D / 2 - 0.72, 1.48)], 0.06, m["rope"], 6)
    box((1.5, 0.04, 0.1), (dx, -D / 2 - 0.74, 1.44), m["awning"], "franja")
    # Sombra projetada do toldo e do beiral nas faces à vista (placas finas de tom escuro).
    box((1.3, 0.01, 0.42), (dx, -D / 2 - 0.035, 1.42), m["shadow"], "sombra_toldo")
    box((W, 0.01, 0.12), (0.1, -D / 2 - 0.035, H - 0.14), m["shadow"], "sombra_beiral")
    box((0.01, D, 0.12), (-W / 2 - 0.035, 0.0, H - 0.14), m["shadow"], "sombra_beiral")
    # Janelas fundas com grade de madeira e peitoril de pedra.
    def window(x, y, z, face, w=0.28, h=0.4):
        if face == "y":
            box((w, 0.14, h), (x, y + 0.03, z), m["hole"], "janela")
            for k in (-1, 1):
                box((0.04, 0.05, h), (x + k * w * 0.22, y - 0.02, z), m["post"], "grade")
            box((w + 0.12, 0.14, 0.06), (x, y - 0.05, z - h / 2 - 0.03), m["stone"], "peitoril")
            box((w + 0.1, 0.12, 0.06), (x, y - 0.04, z + h / 2 + 0.03), m["post"], "verga_j")
        else:
            box((0.14, w, h), (x + 0.03, y, z), m["hole"], "janela")
            for k in (-1, 1):
                box((0.05, 0.04, h), (x - 0.02, y + k * w * 0.22, z), m["post"], "grade")
            box((0.14, w + 0.12, 0.06), (x - 0.05, y, z - h / 2 - 0.03), m["stone"], "peitoril")
            box((0.12, w + 0.1, 0.06), (x - 0.04, y, z + h / 2 + 0.03), m["post"], "verga_j")
    window(0.6, -D / 2, 0.95, "y")
    window(-W / 2, -0.3, 0.95, "x")
    window(-W / 2, 0.45, 0.95, "x", 0.24, 0.32)
    window(0.62 - 0.08, 0.02, 2.0, "y", 0.22, 0.32)
    window(0.0, 0.62, 2.0, "x", 0.22, 0.32)
    # Terraço: alçapão de tábuas, jarras e esteira enrolada; torre com mureta e toldo de canto.
    box((0.5, 0.5, 0.05), (-0.65, -0.2, H + 0.1), m["lid"], "alcapao")
    anfora_pequena((-0.6, 0.45), H + 0.08, m, 0.5)
    anfora_pequena((-0.2, 0.5), H + 0.08, m, 0.42)
    tube("esteira", [(-0.95, -0.7, H + 0.2), (-0.15, -0.7, H + 0.2)], 0.1, m["reed"], 8)
    for (x, y) in ((0.62, 0.65),):
        box((1.35, 0.1, 0.24), (x, y - 0.62, 2.72), m["wall_stone"], "mureta")
        box((0.1, 1.35, 0.24), (x - 0.62, y, 2.72), m["wall_stone"], "mureta")
        # Telhado da torre: vigas de palmeira, esteira e alçapão.
        for k in range(4):
            tube("viga_torre", [(x - 0.66, y - 0.45 + k * 0.3, 2.66), (x + 0.66, y - 0.45 + k * 0.3, 2.66)], 0.05, m["beam"], 6)
        box((0.7, 0.55, 0.04), (x + 0.15, y + 0.15, 2.7), m["reed"], "esteira_torre")
        box((0.35, 0.35, 0.05), (x - 0.25, y - 0.2, 2.7), m["lid"], "alcapao_torre")
    # Escada de madeira encostada na lateral do bloco baixo até o terraço.
    ladder_x = W / 2 + 0.15
    for k in (-1, 1):
        box((0.06, 0.06, 2.0), (ladder_x + 0.1, -0.5 + k * 0.2, 0.98), m["post"], "banzo", (0, -0.12, 0))
    for k in range(5):
        z = 0.3 + k * 0.33
        box((0.05, 0.42, 0.05), (ladder_x + 0.1 + 0.12 - z * 0.12, -0.5, z), m["post"], "degrau")
    # Pé: carga, ânfora e areia.
    caixa((-1.42, -0.55), 0.0, 0.62, m)
    caixa((-1.36, 0.15), 0.0, 0.5, m)
    barril((0.55, -1.45), 0.0, 0.85, m)
    anfora_pequena((-0.95, -1.35), 0.0, m, 0.65)
    M.solid(main, tower)
    return (W + 0.5, D + 0.5)


BUILDERS = {"navio": navio, "casa": casa, "caixa": carga_caixa, "barril": carga_barril}
CANVAS = {"navio": LARGE, "casa": LARGE, "caixa": SMALL, "barril": SMALL}


# ---------------------------------------------------------------- mecanismos, ânfora e cão (método com textura)

import objetos as O  # noqa: E402


def mats_mec():
    m = mats()
    m.update({
        "granite": T.blocos("granito_v3", (0.10, 0.08, 0.075), block=(0.5, 0.3), mortar=0.05, joint=0.4),
        "sandstone": T.blocos("arenito_claro_v3", (0.55, 0.40, 0.22), block=(0.5, 0.26), mortar=0.05, joint=0.3),
        "bell": T.bronze("bronze_sino_v3", (0.14, 0.075, 0.025), (0.07, 0.20, 0.16)),
        "arm": T.bronze("bronze_braco_v3", (0.30, 0.17, 0.05), (0.10, 0.26, 0.20)),
        "turq": T.liso("turquesa_v3", (0.05, 0.42, 0.36), 0.8, 3.0),
        "fur": T.liso("pelo_v3", (0.30, 0.15, 0.055), 0.72, 4.0),
        "fur_light": T.liso("pelo_claro_v3", (0.55, 0.36, 0.17), 0.85, 4.0),
        "fur_dark": T.liso("pelo_escuro_v3", (0.05, 0.03, 0.02), 0.8, 4.0),
    })
    return m


def sino(swing=0.0):
    """Sino de bronze escuro (pátina nos vãos, brilho pontual) pendurado num pórtico de arenito claro com
    juntas, verga de granito escuro e a placa azul-petróleo do sol em ouro: sino e pórtico separados em
    valor e cor. O balanço é um quadro de verdade."""
    m = mats_mec()
    for x in (-0.55, 0.55):
        M.battered((0.26, 0.34, 1.75), 0.0, m["sandstone"], 0.05, at=(x, 0), name="pe")
    lintel = box((1.45, 0.42, 0.22), (0, 0, 1.86), m["granite"], "verga")
    box((1.55, 0.5, 0.08), (0, 0, 2.0), m["sandstone"], "cornija")
    plate = M.cylinder(0.19, 0.05, 0, m["blue"], 14, name="placa")
    plate.rotation_euler = (math.pi / 2, 0, 0)
    plate.location = (0, -0.24, 1.86)
    disc = M.cylinder(0.11, 0.05, 0, m["gold"], 14, name="sol")
    disc.rotation_euler = (math.pi / 2, 0, 0)
    disc.location = (0, -0.28, 1.86)
    for x in (-0.55, 0.55):
        box((0.34, 0.42, 0.12), (x, 0, 0.06), m["granite"], "base")
    yoke = box((0.36, 0.12, 0.1), (0, 0, 1.7), m["post"], "cepo")
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.3, radius2=0.14, depth=0.46, location=(0, 0, 1.38))
    bell = M.add(bpy.context.object, m["bell"])
    lip = M.cylinder(0.32, 0.06, 1.12, m["arm"], 14, name="boca")
    mouth = M.cylinder(0.27, 0.02, 1.11, m["hole"], 14, name="boca_escura")
    top = M.cylinder(0.08, 0.08, 1.6, m["bell"], 10, name="coroa")
    clapper = M.cylinder(0.05, 0.16, 1.0, m["gold"], 8, name="badalo")
    O.group([yoke, bell, lip, mouth, top, clapper], (0, 0, 1.74), (0, swing, 0))
    M.solid(lintel)
    return (1.5, 0.7)


def alavanca(down=False):
    """Alavanca de puzzle: bloco de granito escuro com tampo de arenito, fenda, eixo e braço de bronze com
    punho turquesa; em cima (fechada) inclinada para trás, em baixo (aberta) deitada para a frente."""
    m = mats_mec()
    base = M.battered((0.66, 0.5, 0.5), 0.0, m["granite"], 0.06, name="bloco")
    box((0.72, 0.56, 0.08), (0, 0, 0.54), m["sandstone"], "tampo")
    box((0.5, 0.12, 0.06), (0, 0, 0.6), m["hole"], "fenda")
    hub = M.cylinder(0.12, 0.62, 0, m["arm"], 10, name="eixo")
    hub.rotation_euler = (0, math.pi / 2, 0)
    hub.location = (-0.31, 0, 0.64)
    arm = box((0.08, 0.08, 0.78), (0, 0, 1.03), m["arm"], "braco")
    knob = M.cylinder(0.11, 0.18, 1.38, m["turq"], 10, name="punho")
    O.group([arm, knob], (0, 0, 0.64), (-0.4, 0, 0) if not down else (1.25, 0, 0))
    M.solid(base)
    return (0.8, 0.6)


def obelisco_giro(turn=0):
    """Obelisco de puzzle (nunca confundido com o totem): base de granito escuro, fuste de arenito com duas
    faixas azul-petróleo, tambor que gira de 90 em 90 graus com o sol e a seta em ouro numa placa azul
    (legível no tamanho do jogo) e piramídio de ouro."""
    m = mats_mec()
    base = M.battered((0.78, 0.78, 0.3), 0.0, m["granite"], 0.08, name="base")
    M.battered((0.44, 0.44, 0.5), 0.3, m["sandstone"], 0.04, name="fuste_baixo")
    box((0.46, 0.46, 0.08), (0, 0, 0.62), m["blue"], "faixa")
    drum = M.cylinder(0.3, 0.42, 0.68, m["sandstone"], 16, name="tambor")
    panel = box((0.36, 0.06, 0.32), (0, -0.29, 0.89), m["blue"], "placa")
    sun = M.cylinder(0.08, 0.04, 0, m["gold"], 12, name="sol")
    sun.rotation_euler = (math.pi / 2, 0, 0)
    sun.location = (-0.05, -0.33, 0.92)
    arrow = box((0.2, 0.04, 0.05), (0.07, -0.33, 0.83), m["gold"], "seta")
    tip = M.frustum(0.07, 0.0, 0.1, 0, m["gold"], 3, "ponta")
    tip.rotation_euler = (0, math.pi / 2, 0)
    tip.location = (0.17, -0.33, 0.83)
    O.group([drum, panel, sun, arrow, tip], (0, 0, 0.8), (0, 0, turn * math.pi / 2))
    box((0.46, 0.46, 0.08), (0, 0, 1.14), m["blue"], "faixa")
    M.battered((0.36, 0.36, 0.45), 1.18, m["sandstone"], 0.06, name="fuste_alto")
    M.frustum(0.17, 0.0, 0.26, 1.63, m["gold"], 4, "piramidion")
    M.solid(base)
    return (0.8, 0.8)


def anfora():
    """Ânfora de barro escuro com faixa azul-petróleo e faixa ocre pintadas (em z do mundo, para
    aparecerem no bojo), alças grossas viradas para a câmera e boca selada; sem chão nem anel no pé."""
    m = mats_mec()
    clay = T.barro("barro_anfora_v3", (0.22, 0.075, 0.03), band=(0.018, 0.075, 0.09), band_z=(0.6, 0.68),
                   band2=(0.45, 0.30, 0.10), band2_z=(0.5, 0.54), world=True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.23, location=(0, 0, 0.42))
    body = M.add(bpy.context.object, clay)
    body.scale = (1, 1, 1.45)
    M.frustum(0.2, 0.07, 0.2, 0.7, clay, 14, "ombro")
    M.cylinder(0.065, 0.16, 0.88, clay, 12, name="gargalo")
    M.cylinder(0.09, 0.04, 1.02, m["hole"], 12, name="boca")
    M.cylinder(0.085, 0.06, 1.04, m["sandstone"], 12, name="selo")
    M.frustum(0.05, 0.12, 0.14, 0.0, clay, 12, "pe")
    # Alças nos lados que a câmera vê de perfil (eixo x−y), grossas o bastante para ler a 1x.
    side = Vector((0.7071, -0.7071, 0))
    for s in (-1, 1):
        d = side * s
        pts = [tuple(d * r + Vector((0, 0, z))) for r, z in ((0.06, 0.96), (0.2, 0.95), (0.26, 0.84), (0.22, 0.7))]
        tube("asa", pts, 0.035, clay, 6)
    return (0.5, 0.5)


def cao(phase=None, sit=False, turn=0):
    """Cão tesem: magro e alto, orelhas grandes em pé, focinho comprido e escuro, peito e pernas claros,
    rabo enrolado; pernas afastadas para ler o passo. phase 0..3 = ciclo de andar; turn = direção (×45°)."""
    m = mats_mec()
    fur, light, dark = m["fur"], m["fur_light"], m["fur_dark"]
    lift = 0.0 if phase is None else 0.025 * abs(math.sin(phase * math.pi / 2))
    z = 0.44 + lift
    parts = []
    parts.append(tube("tronco", [(-0.3, 0, z + (0.12 if sit else 0)), (0.0, 0, z + 0.02), (0.24, 0, z + 0.05)],
                      lambda t: 0.12 + 0.03 * math.sin(t * math.pi), fur, 8))
    parts.append(tube("peito", [(0.18, 0, z - 0.02), (0.28, 0, z + 0.02)], 0.1, light, 8))
    parts.append(tube("pescoco", [(0.24, 0, z + 0.05), (0.36, 0, z + 0.24)], 0.08, fur, 6))
    parts.append(tube("cabeca", [(0.33, 0, z + 0.28), (0.42, 0, z + 0.28)], 0.085, fur, 8))
    parts.append(tube("focinho", [(0.42, 0, z + 0.26), (0.6, 0, z + 0.22)], lambda t: 0.055 - 0.02 * t, dark, 6))
    for sgn in (-1, 1):
        parts.append(M.frustum(0.05, 0.008, 0.17, z + 0.32, fur, 4, "orelha", at=(0.36, sgn * 0.055)))
        parts.append(M.frustum(0.03, 0.005, 0.12, z + 0.34, light, 4, "orelha_dentro", at=(0.375, sgn * 0.055)))
    parts.append(tube("rabo", [(-0.34, 0, z + 0.06), (-0.46, 0, z + 0.22), (-0.4, 0, z + 0.34), (-0.3, 0, z + 0.3)], 0.04, dark, 5))
    swing = 0.0 if phase is None else math.sin(phase * math.pi / 2) * 0.55
    for (x, side, sign) in ((0.2, -1, 1), (0.2, 1, -1), (-0.22, -1, -1), (-0.22, 1, 1)):
        hip = Vector((x, side * 0.09, z))
        mat = light if x > 0 else fur
        if sit and x < 0:
            tube("perna", [hip, hip + Vector((0.12, 0, -0.26)), hip + Vector((0.2, 0, -0.42))], 0.05, mat, 5)
            continue
        a = swing * sign
        foot = hip + Vector((math.sin(a) * 0.42, 0, -math.cos(a) * 0.42))
        tube("perna", [hip, hip.lerp(foot, 0.5) + Vector((-0.02, 0, 0)), foot], 0.048, mat, 5)
        tube("pata", [foot + Vector((0, 0, 0.02)), foot + Vector((0.06, 0, 0.0))], 0.04, dark, 5)
    if sit:
        O.group(parts, (-0.3, 0, 0.3), (0, -0.45, 0))
    if turn:
        rot = Matrix.Rotation(turn * math.pi / 4, 4, "Z")
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.matrix_world = rot @ obj.matrix_world
    return (0.6, 0.6)


MEDIUM = ((256, 256), (128, 236))
BUILDERS.update({
    "sino": lambda: sino(0.0), "sino_balanco": lambda: sino(0.42),
    "alavanca_cima": lambda: alavanca(False), "alavanca_baixo": lambda: alavanca(True),
    "obelisco_0": lambda: obelisco_giro(0), "obelisco_1": lambda: obelisco_giro(1),
    "anfora": anfora,
})
for _d in range(8):
    BUILDERS[f"cao_d{_d}"] = (lambda d: (lambda: cao(None, turn=d)))(_d)
for _f in range(4):
    BUILDERS[f"cao_andar_{_f}"] = (lambda f: (lambda: cao(f, turn=7)))(_f)
BUILDERS["cao_sentado"] = lambda: cao(None, True, turn=7)
for _k in BUILDERS:
    CANVAS.setdefault(_k, MEDIUM if _k.startswith("sino") else SMALL)



# ---------------------------------------------------------------- escala nova (Kauã, 22/12 11h15)

def escalar(fn, sx, sy, sz):
    """Constrói a peça e aplica a escala na malha (não no objeto): a textura continua em metros, então a
    densidade de pixels não muda e o espaço a mais vira detalhe, nunca imagem esticada."""
    def build():
        extent = fn()
        S = Matrix.Diagonal((sx, sy, sz, 1.0))
        bpy.context.view_layer.update()
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.data.transform(S @ obj.matrix_world)
                obj.matrix_world = Matrix.Identity(4)
        return (extent[0] * sx, extent[1] * sy)
    return build


def espelhar(fn):
    """Mesma peça vista com a proa para o noroeste: troca x e y (o lado à vista continua à vista) e
    corrige as normais, para a luz continuar vindo do mesmo lado em vez de espelhar a imagem."""
    def build():
        extent = fn()
        S = Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
        bpy.context.view_layer.update()
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                # Na matriz do objeto, não na malha: a textura (coordenadas do objeto) acompanha a peça.
                obj.matrix_world = S @ obj.matrix_world
        return (extent[1], extent[0])
    return build


def encalhar(fn):
    """Navio do Recife: o mesmo casco adernado e assentado no recife, vela ainda içada."""
    def build():
        extent = fn()
        R = Matrix.Translation((0, 0, -0.3)) @ Matrix.Rotation(math.radians(-9), 4, "X") @ Matrix.Rotation(math.radians(4), 4, "Y")
        bpy.context.view_layer.update()
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.data.transform(R @ obj.matrix_world)
                obj.matrix_world = Matrix.Identity(4)
        return extent
    return build


HUGE = ((512, 640), (256, 600))
BUILDERS.update({"casa_x15": escalar(casa, 1.5, 1.5, 2.1), "navio_x2": escalar(navio, 2.0, 2.0, 2.0)})
CANVAS.update({"casa_x15": HUGE, "navio_x2": HUGE})
# Navio mercante na escala nova, em oito direções de verdade (o modelo gira; a luz fica onde está):
# proa para a direção da tela, 0 = nordeste e +45° no sentido anti-horário (n, nw, w, sw, s, se, e).
HEADINGS = {"ne": 0, "n": 45, "nw": 90, "w": 135, "sw": 180, "s": 225, "se": 270, "e": 315}
GROUND = {}


def girar(fn, degrees, name):
    """Gira a peça em z pela matriz do objeto (a textura acompanha) e guarda a pegada inteira no chão:
    a envoltória de todos os vértices, de qualquer altura, projetada no chão (vergas, remo e pontas)."""
    def build():
        extent = fn()
        R = Matrix.Rotation(math.radians(degrees), 4, "Z")
        bpy.context.view_layer.update()
        pts = []
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.matrix_world = R @ obj.matrix_world
        bpy.context.view_layer.update()
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                for v in obj.data.vertices:
                    w = obj.matrix_world @ v.co
                    pts.append((w.x, w.y))
        GROUND[name] = pts
        return extent
    return build


def _ground_hull(pts, ppm):
    proj = sorted({(round((x - y) * math.cos(M.AZIMUTH) * ppm, 1), round(-(x + y) * math.sin(M.AZIMUTH) * math.sin(M.ELEVATION) * ppm, 1)) for x, y in pts})
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in proj:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(proj):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return [list(p) for p in lower[:-1] + upper[:-1]]


for _vela in ("aberta", "enrolada"):
    for _carga in ("cheio", "vazio"):
        for _dir, _deg in HEADINGS.items():
            _key = f"navio_{_dir}_{_vela}_{_carga}"
            _fn = escalar((lambda v, c: (lambda: navio(v, c == "cheio")))(_vela, _carga), 2.0, 2.0, 2.0)
            BUILDERS[_key] = girar(_fn, _deg, _key)
            CANVAS[_key] = HUGE
RIG = ("mastro", "verga", "vela", "amarra_vela", "escota", "estai", "oven", "retranca", "topo")


def casco_so(fn):
    """O mesmo navio sem mastro, verga, vela e cordas: a camada opaca desenhada por cima quando o
    aparelho fica translúcido (alguém atrás do navio)."""
    def build():
        extent = fn()
        for obj in list(bpy.data.objects):
            if obj.type == "MESH" and obj.name.split(".")[0] in RIG:
                bpy.data.objects.remove(obj, do_unlink=True)
        return extent
    return build


for _dir, _deg in HEADINGS.items():
    _key = f"navio_{_dir}_casco_cheio"
    BUILDERS[_key] = girar(casco_so(escalar(lambda: navio("enrolada", True), 2.0, 2.0, 2.0)), _deg, _key)
    CANVAS[_key] = HUGE
BUILDERS["navio_encalhado_casco"] = encalhar(casco_so(escalar(lambda: navio("aberta", False), 2.0, 2.0, 2.0)))
CANVAS["navio_encalhado_casco"] = HUGE
BUILDERS["navio_encalhado"] = encalhar(escalar(lambda: navio("aberta", False), 2.0, 2.0, 2.0))
CANVAS["navio_encalhado"] = HUGE


# ---------------------------------------------------------------- barcos pequenos (bacias fechadas)

def _casco_pequeno(m, length, beam, alto, rise, mat, name="casco", rings=9):
    """Casco aberto pequeno (sem convés): seções em U ao longo de X, pontas subindo `rise`."""
    def hw(x):
        return beam / 2 * max(0.0, 1 - abs(x / (length / 2)) ** 2.0)
    bm = bmesh.new()
    xs = [-length / 2 + length * i / 18 for i in range(19)]
    rows = []
    for x in xs:
        t = abs(x) / (length / 2)
        top = alto + rise * max(0.0, t - 0.55) / 0.45
        keel = 0.02 + (top - 0.05) * t ** 3
        ring = []
        for k in range(rings):
            a = -math.pi / 2 + k * math.pi / (rings - 1)
            ring.append(bm.verts.new((x, hw(x) * math.sin(a), top - (top - keel) * max(0.0, math.cos(a)) ** 0.6)))
        rows.append(ring)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(rings - 1):
            bm.faces.new([r0[k], r1[k], r1[k + 1], r0[k + 1]])
    obj = obj_from_bm(bm, name, mat)
    sol = obj.modifiers.new("espessura", "SOLIDIFY")
    sol.thickness = 0.04
    M.solid(obj)
    return hw, xs


def barco_canoa():
    """Canoa de junco amarrada: feixes de papiro com amarrações escuras, pontas curvadas, dois remos
    atravessados, rede enrolada e cesto de peixe."""
    m = mats()
    hw, xs = _casco_pequeno(m, 2.7, 0.62, 0.32, 0.35, m["reed"])
    for x in xs[2:-2:2]:
        tube("amarra", [(x, -hw(x) - 0.02, 0.18), (x, 0.0, 0.0), (x, hw(x) + 0.02, 0.18)], 0.018, m["rope_dark"], 4)
    for sx in (-1, 1):
        tube("ponta", [(sx * 1.25, 0, 0.55), (sx * 1.42, 0, 0.78), (sx * 1.38, 0, 0.92)], lambda t: 0.07 - 0.04 * t, m["reed"], 6)
    for y in (-0.08, 0.1):
        tube("remo", [(-0.7, y, 0.36), (0.75, y + 0.12, 0.4)], 0.02, m["wood"], 4)
        box((0.3, 0.1, 0.02), (0.85, y + 0.13, 0.4), m["wood"], "pa_remo", (0, 0, 0.1))
    elipse_ = M.cylinder(0.15, 0.1, 0.12, m["rope"], 10, at=(-0.45, 0.0), name="rede")
    M.frustum(0.11, 0.14, 0.16, 0.1, m["reed"], 10, "cesto", at=(0.35, 0.02))
    M.cylinder(0.12, 0.02, 0.26, m["white"], 10, at=(0.35, 0.02), name="peixes")
    return (2.7, 0.62)


def barco_canoa2():
    """Segunda canoa do Cais dos Esquecidos: casco de tábuas pintado de azul com faixa ocre, olho de Hórus na
    proa e carga de jarros e fardos amarrados (outra cor e outra carga, mesma base da canoa de junco)."""
    m = mats()
    hw, xs = _casco_pequeno(m, 2.7, 0.62, 0.3, 0.28, m["blue"])
    for side in (-1, 1):
        tube("faixa", [(x, side * (hw(x) * 0.96 + 0.02), 0.24) for x in xs[3:-3]], 0.025, m["gold"], 4)
        tube("borda", [(x, side * (hw(x) + 0.01), 0.3 + 0.28 * max(0.0, abs(x) / 1.35 - 0.55) / 0.45) for x in xs[2:-2]], 0.025, m["rail"], 4)
        box((0.12, 0.02, 0.05), (0.95, side * (hw(0.95) + 0.03), 0.28), m["white"], "olho")
        box((0.04, 0.02, 0.04), (0.95, side * (hw(0.95) + 0.04), 0.28), m["black"], "pupila")
    box((0.08, hw(0.0) * 2 - 0.04, 0.04), (0.0, 0, 0.27), m["beam"], "bancada")
    for x, y in ((-0.6, -0.08), (-0.35, 0.1), (-0.6, 0.12)):
        M.cylinder(0.08, 0.2, 0.08, m["clay"], 10, at=(x, y), name="jarro")
        M.cylinder(0.04, 0.05, 0.28, m["clay"], 8, at=(x, y), name="gargalo")
    box((0.36, 0.3, 0.16), (0.45, 0.0, 0.16), m["sack"], "fardo")
    tube("corda_fardo", [(0.45, -0.16, 0.25), (0.45, 0.0, 0.33), (0.45, 0.16, 0.25)], 0.015, m["rope_dark"], 4)
    tube("remo", [(-0.9, 0.05, 0.32), (0.9, -0.05, 0.36)], 0.02, m["wood"], 4)
    return (2.7, 0.62)


def barco_pesca():
    """Barco de pesca sem mastro: casco de tábuas com faixa vermelha, olho na proa, dois remos nos
    toletes, rede com boias secando na borda, cesto de peixe e um jarro."""
    m = mats()
    hw, xs = _casco_pequeno(m, 3.2, 0.95, 0.42, 0.3, m["hull"])
    for side in (-1, 1):
        tube("verdugo", [(x, side * (hw(x) + 0.01), 0.42 + 0.3 * max(0.0, abs(x) / 1.6 - 0.55) / 0.45) for x in xs[2:-2]], 0.03, m["rail"], 4)
        tube("faixa", [(x, side * (hw(x) * 0.96 + 0.02), 0.32) for x in xs[3:-3]], 0.03, m["red"], 4)
        box((0.14, 0.02, 0.06), (1.05, side * (hw(1.05) + 0.03), 0.38), m["white"], "olho")
        box((0.05, 0.02, 0.05), (1.05, side * (hw(1.05) + 0.04), 0.38), m["black"], "pupila")
    for x in (-0.6, 0.4):
        box((0.1, hw(x) * 2 - 0.04, 0.05), (x, 0, 0.36), m["beam"], "bancada")
    for side in (-1, 1):
        tube("remo", [(-0.1, side * 0.3, 0.42), (0.2, side * 0.95, 0.12)], 0.022, m["wood"], 4)
    # Rede dobrada em monte na popa (camadas de malha escura e clara, alta o bastante para aparecer acima
    # da borda), boias douradas por cima e uma ponta de rede pendurada na borda.
    for k, (w, h) in enumerate(((0.62, 0.1), (0.54, 0.09), (0.44, 0.08), (0.32, 0.07))):
        box((w, w * 0.9, h), (-0.95 + 0.02 * k, 0.02 * (k % 2), 0.4 + sum(hh for _, hh in ((0.62, 0.1), (0.54, 0.09), (0.44, 0.08))[:k])),
            m["rope"] if k % 2 == 0 else m["rope_dark"], "rede_dobrada", (0, 0, 0.18 * (k % 2) - 0.09))
    for x, y in ((-1.1, -0.12), (-0.9, 0.16), (-0.82, -0.18)):
        M.cylinder(0.05, 0.06, 0.74, m["gold"], 8, at=(x, y), name="boia")
    tube("rede_borda", [(-0.7, -0.3, 0.6), (-0.55, -0.5, 0.48), (-0.45, -0.52, 0.3)], 0.045, m["rope"], 6)
    # Cesto de junco alto e largo com os peixes prateados saindo por cima (cabeças e caudas).
    M.frustum(0.18, 0.24, 0.34, 0.12, m["reed"], 12, "cesto", at=(0.72, 0.0))
    tube("aro_cesto", [(0.72 + 0.24 * math.cos(a), 0.24 * math.sin(a), 0.46) for a in [i * math.pi / 6 for i in range(13)]], 0.025, m["strap"], 4)
    for k, (dx, dy, ang) in enumerate(((-0.08, -0.06, 0.4), (0.07, 0.05, -0.6), (0.0, 0.1, 1.4), (0.1, -0.09, 2.3))):
        a0 = (0.72 + dx, dy, 0.44)
        tube("peixe", [a0, (a0[0] + 0.2 * math.cos(ang), a0[1] + 0.2 * math.sin(ang), 0.56 + 0.03 * k)], lambda t: 0.05 - 0.035 * t, m["white"], 6)
    M.cylinder(0.09, 0.22, 0.06, m["clay"], 10, at=(-0.9, 0.18), name="jarro")
    return (3.2, 0.95)


def barco_balsa():
    """Balsa de travessia: estrado de tábuas sobre dois troncos, guarda de corda em pilaretes, a vara
    comprida deitada e o anel do cabo-guia na proa."""
    m = mats()
    L, W = 3.0, 1.5
    logs = []
    for y in (-0.45, 0.45):
        log = M.cylinder(0.17, L, 0.0, m["post"], 10, name="tronco")
        log.rotation_euler = (0, math.pi / 2, 0)
        log.location = (0, y, 0.12)
        logs.append(log)
    M.solid(*logs)
    for k in range(11):
        box((L / 11 - 0.02, W, 0.06), (-L / 2 + (k + 0.5) * L / 11, 0, 0.32), m["deck"], "tabua")
    for y in (-W / 2 + 0.06, W / 2 - 0.06):
        pts = []
        for x in (-1.3, -0.45, 0.45, 1.3):
            box((0.07, 0.07, 0.42), (x, y, 0.55), m["beam"], "pilarete")
            pts.append((x, y, 0.74))
        tube("guarda", pts, 0.018, m["rope"], 4)
    # Vara recolhida no convés, dentro do tablado (nada passa da borda), e o cabo-guia enrolado na proa.
    tube("vara", [(-1.25, 0.12, 0.4), (1.25, -0.05, 0.41)], 0.035, m["rail"], 5)
    tube("argola", [(1.3, -0.1, 0.6), (1.3, 0.1, 0.6)], 0.03, m["iron"], 5)
    tube("cabo_guia", [(1.15 + 0.12 * math.cos(a), 0.3 + 0.12 * math.sin(a), 0.37 + 0.004 * i) for i, a in enumerate([j * math.pi / 5 for j in range(21)])], 0.015, m["rope_dark"], 3)
    box((0.5, 0.4, 0.3), (-0.8, 0.25, 0.5), m["crate"], "caixa_travessia")
    return (L, W)


for _nome, _fn in (("canoa", barco_canoa), ("canoa2", barco_canoa2), ("pesca", barco_pesca), ("balsa", barco_balsa)):
    for _dir in ("ne", "nw", "se", "sw"):
        _key = f"barco_{_nome}_{_dir}"
        BUILDERS[_key] = girar(_fn, HEADINGS[_dir], _key)
        CANVAS[_key] = LARGE


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    names = names or list(BUILDERS)
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        T.render(name, BUILDERS[name], ppm, OUT, CANVAS[name])
        if name in GROUND:
            path = OUT / f"{name}.json"
            meta = json.loads(path.read_text(encoding="utf-8"))
            meta["chao_inteiro"] = _ground_hull(GROUND[name], ppm)
            path.write_text(json.dumps(meta, indent=1), encoding="utf-8")
        print("PECA_OK", name, flush=True)


if __name__ == "__main__":
    main()
