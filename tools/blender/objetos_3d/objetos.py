"""Objetos 3D+2D do Porto (22/12/2026): o que ainda era desenhado no modelo antigo (atlas v7 ou código).

Mesmo processo dos monumentos e do kit de distrito (tools/blender/monumentos_3d2d): modelagem por código,
toon de 3 tons, câmera 2:1 do chão, paleta v7, contorno de 1 px, pivô no canto da frente da base. Peças com
estado (sino, alavanca, obelisco giratório, cão) saem em quadros separados "<peça>_<estado>".

Uso (na raiz do projeto, UM processo por vez):
  D:\\blender.exe --background --factory-startup --python tools/blender/objetos_3d/objetos.py -- [nomes]
Saída: qa/objetos_3d/pecas/<nome>.png e .json.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "monumentos_3d2d"))
import monumentos as M  # noqa: E402
import kit as K  # noqa: E402
sys.path.insert(0, str(HERE))
import estilo  # noqa: E402

OUT = M.ROOT / "qa/objetos_3d/pecas"
if "--v1" in sys.argv:
    OUT = M.ROOT / "qa/objetos_3d/pecas"
else:
    OUT = M.ROOT / "qa/objetos_3d/pecas_v2"
SMALL = ((192, 192), (96, 176))
MEDIUM = ((256, 256), (128, 236))
LARGE = ((448, 512), (224, 470))


def mats():
    m = K.mats()
    m["wood_light"] = M.flat("madeira_clara", (0.36, 0.24, 0.12))
    m["plank"] = M.material("tabuas", (0.21, 0.13, 0.07), (0.9, 0.13), weather=0.2)
    m["mud"] = M.material("adobe", (0.31, 0.21, 0.12), (0.36, 0.16), weather=0.25)
    m["plaster"] = M.material("reboco", (0.44, 0.35, 0.22), None, weather=0.2)
    m["palm"] = M.flat("palha", (0.30, 0.24, 0.12))
    m["sail"] = M.flat("vela", (0.58, 0.52, 0.38))
    m["teal"] = M.flat("verde_agua", (0.20, 0.38, 0.34))
    m["white"] = M.flat("branco", (0.70, 0.66, 0.56))
    m["black"] = M.flat("preto", (0.05, 0.04, 0.04))
    m["dog"] = M.flat("pelo_ocre", (0.42, 0.24, 0.11))
    m["dog_dark"] = M.flat("pelo_escuro", (0.20, 0.13, 0.08))
    return m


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


def group(objs, pivot, rot=(0, 0, 0)):
    """Gira um conjunto de objetos em volta de um ponto (balanço do sino, alavanca, tampo do obelisco)."""
    empty = bpy.data.objects.new("eixo", None)
    bpy.context.scene.collection.objects.link(empty)
    empty.location = pivot
    bpy.context.view_layer.update()
    for o in objs:
        o.parent = empty
        o.matrix_parent_inverse = empty.matrix_world.inverted()
    empty.rotation_euler = rot
    bpy.context.view_layer.update()
    for o in objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    return empty


# ---------------------------------------------------------------- carga

def caixa():
    """Caixa de carga de tábuas de acácia com travessas, corda e o selo vermelho do armazém."""
    m = mats()
    body = M.box((0.8, 0.8, 0.7), (0, 0, 0.35), m["plank"], "caixa")
    for x in (-0.41, 0.41):
        for y in (-0.41, 0.41):
            M.box((0.08, 0.08, 0.72), (x, y, 0.36), m["wood_dark"], "quina")
    for z in (0.05, 0.66):
        M.box((0.84, 0.84, 0.07), (0, 0, z), m["wood_dark"], "travessa")
    M.box((0.06, 0.86, 0.04), (0.12, 0, 0.72), m["rope"], "corda")
    M.box((0.86, 0.06, 0.04), (0, -0.1, 0.72), m["rope"], "corda")
    M.box((0.02, 0.22, 0.22), (-0.42, 0.05, 0.38), m["red"], "selo")
    M.dune((0.2, 0.25), (0.45, 0.4, 0.05), m["sand"])
    M.solid(body)
    return (0.9, 0.9)


def barril():
    """Tonel de madeira de palmeira com aros de corda trançada e tampa de barro."""
    m = mats()
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.3, depth=0.8, location=(0, 0, 0.4))
    body = bpy.context.object
    body.name = "tonel"
    bm = bmesh.new()
    bm.from_mesh(body.data)
    for v in bm.verts:
        bulge = 1 + 0.16 * math.cos(v.co.z / 0.4 * math.pi / 2)
        v.co.x *= bulge
        v.co.y *= bulge
    bm.to_mesh(body.data)
    bm.free()
    M.add(body, m["plank"])
    for z in (0.12, 0.4, 0.68):
        r = 0.3 * (1 + 0.16 * math.cos((z - 0.4) / 0.4 * math.pi / 2)) + 0.02
        M.cylinder(r, 0.06, z - 0.03, m["rope"], 12, name="aro")
    M.cylinder(0.26, 0.05, 0.8, m["clay"], 12, name="tampa")
    M.solid(body)
    return (0.7, 0.7)


def anfora():
    """Ânfora alta de barro num anel de corda, com a boca selada."""
    m = mats()
    M.cylinder(0.24, 0.06, 0.0, m["rope"], 10, name="anel")
    K.amphora((0, 0), m, 1.0, z=0.04)
    M.cylinder(0.075, 0.04, 1.02, m["clay_light"], 8, name="selo")
    for side in (-1, 1):
        tube("asa", [(0.0, side * 0.08, 0.86), (0.0, side * 0.2, 0.84), (0.0, side * 0.21, 0.7)], 0.025, m["clay"], 4)
    return (0.5, 0.5)


# ---------------------------------------------------------------- mecanismos

def _bell_frame(m, symbol):
    """Pórtico de granito escuro com cornija de cavetto e o disco do símbolo do sino (sol, lua, estrela)."""
    for x in (-0.62, 0.62):
        M.battered((0.26, 0.36, 1.9), 0.0, m["granite"], 0.06, at=(x, 0), name="pe")
    lintel = M.box((1.6, 0.46, 0.24), (0, 0, 2.0), m["granite"], "verga")
    M.box((1.72, 0.56, 0.1), (0, 0, 2.17), m["trim"], "cornija")
    plate = M.cylinder(0.2, 0.05, 1.86, m["wood_dark"], 14, at=(0, -0.26), name="placa")
    plate.rotation_euler = (math.pi / 2, 0, 0)
    plate.location = (0, -0.25, 2.06)
    if symbol == "sol":
        disc = M.cylinder(0.14, 0.04, 0, m["gold"], 14, name="sol")
        disc.rotation_euler = (math.pi / 2, 0, 0)
        disc.location = (0, -0.29, 2.06)
    elif symbol == "lua":
        for k, x in enumerate((-0.05, 0.0, 0.05)):
            M.box((0.05, 0.04, 0.24 - abs(x) * 1.6), (x - 0.04 + abs(x) * 0.5, -0.29, 2.06), m["salt"], "lua")
    else:
        for a in range(4):
            M.box((0.26, 0.03, 0.05), (0, -0.29, 2.06), m["gold"], "raio").rotation_euler = (0, a * math.pi / 4, 0)
    M.dune((0, 0.1), (1.0, 0.6, 0.08), m["sand"])
    M.solid(lintel)
    return (1.6, 0.8)


def sino(symbol="sol", swing=0.0, rung=False):
    """Sino de bronze gasto pendurado no pórtico; o balanço é um quadro de verdade (giro no eixo)."""
    m = mats()
    extent = _bell_frame(m, symbol)
    bronze = m["teal"] if rung else M.flat("bronze_sino", (0.62, 0.43, 0.17))
    yoke = M.box((0.5, 0.14, 0.12), (0, 0, 1.82), m["wood_dark"], "cepo")
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.42, radius2=0.2, depth=0.62, location=(0, 0, 1.42))
    bell = M.add(bpy.context.object, bronze)
    lip = M.cylinder(0.46, 0.07, 1.08, bronze, 12, name="boca")
    top = M.cylinder(0.12, 0.08, 1.72, bronze, 10, name="coroa")
    clapper = M.cylinder(0.06, 0.22, 0.96, m["gold"], 8, name="badalo")
    group([yoke, bell, lip, top, clapper], (0, 0, 1.86), (0, swing, 0))
    return extent


def alavanca(down=False):
    """Alavanca de bronze num bloco de arenito com engrenagem dentada; em cima = fechada, em baixo = aberta."""
    m = mats()
    base = M.battered((0.7, 0.5, 0.55), 0.0, m["stone"], 0.08, name="bloco")
    M.box((0.76, 0.56, 0.08), (0, 0, 0.58), m["trim"], "tampo")
    M.box((0.12, 0.3, 0.06), (0, 0, 0.63), m["hole"], "fenda")
    hub = M.cylinder(0.15, 0.12, 0.58, m["bronze"], 10, name="eixo")
    hub.rotation_euler = (0, math.pi / 2, 0)
    hub.location = (-0.06, 0, 0.66)
    arm = M.box((0.07, 0.07, 0.75), (0, 0, 1.02), m["bronze"], "braco")
    knob = M.cylinder(0.09, 0.14, 1.36, m["gold"], 8, name="punho")
    group([arm, knob], (0, 0, 0.66), (0.0, 0.0, 0.0) if not down else (1.05, 0, 0))
    if not down:
        group([arm, knob], (0, 0, 0.66), (-0.45, 0, 0))
    M.dune((0.1, 0.15), (0.5, 0.4, 0.06), m["sand"])
    M.solid(base)
    return (0.8, 0.6)


def obelisco_giro(turn=0):
    """Obelisco baixo de puzzle: base fixa e um tambor que gira em 4 posições, com a seta e o olho de Rá
    gravados. Silhueta própria (tambor e capitel), nunca confundida com o totem das torres."""
    m = mats()
    base = M.battered((0.75, 0.75, 0.35), 0.0, m["trim"], 0.1, name="base")
    shaft = M.battered((0.42, 0.42, 1.25), 0.35, m["stone"], 0.12, name="fuste")
    M.frustum(0.2, 0.02, 0.28, 1.6, m["gold"], 4, "piramidion")
    drum = M.cylinder(0.33, 0.3, 0.72, m["stone"], 16, name="tambor")
    ring = M.cylinder(0.35, 0.05, 0.98, m["bronze"], 16, name="aro")
    arrow = M.box((0.36, 0.05, 0.08), (0.2, -0.33, 0.86), m["gold"], "seta")
    tip = M.box((0.1, 0.05, 0.16), (0.38, -0.33, 0.86), m["gold"], "ponta")
    eye = M.box((0.12, 0.04, 0.07), (-0.05, -0.34, 0.86), m["teal"], "olho")
    group([drum, ring, arrow, tip, eye], (0, 0, 0.8), (0, 0, turn * math.pi / 2))
    M.dune((0.1, 0.15), (0.55, 0.5, 0.06), m["sand"])
    M.solid(base)
    return (0.8, 0.8)


# ---------------------------------------------------------------- barcos e construções

def navio():
    """Barco de carga do Nilo: casco de tábuas com proa e popa em umbela de papiro, mastro com vela
    quadrada de linho e faixa vermelha, cabine de esteira, remos de leme na popa e carga no convés."""
    m = mats()
    length, beam = 5.6, 1.5

    def hw(x):
        t = (x / (length / 2))
        return beam / 2 * max(0.0, 1 - abs(t) ** 2.4)

    def sheer_z(x):
        t = abs(x) / (length / 2)
        return 0.75 + 0.55 * max(0.0, t - 0.7) / 0.3

    bm = bmesh.new()
    xs = [-length / 2 + length * i / 20 for i in range(21)]
    rows = []
    for x in xs:
        w = hw(x)
        ring = []
        for k in range(9):
            a = -math.pi / 2 + k * math.pi / 8
            ring.append(bm.verts.new((x, w * math.sin(a), sheer_z(x) - (sheer_z(x) - 0.05) * max(0.0, math.cos(a)) ** 0.8)))
        rows.append(ring)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(8):
            bm.faces.new([r0[k], r1[k], r1[k + 1], r0[k + 1]])
    hull = obj_from_bm(bm, "casco", m["plank"])
    M.box((length * 0.78, beam * 0.86, 0.06), (0, 0, 0.62), m["wood"], "convés")
    for side in (-1, 1):
        pts = [(x, side * (hw(x) + 0.02), sheer_z(x) - 0.1) for x in xs[2:-2]]
        tube("faixa", pts, 0.05, m["red"], 4)
    tube("proa", [(length / 2 - 0.3, 0, 0.9), (length / 2 + 0.15, 0, 1.4), (length / 2 + 0.25, 0, 1.75), (length / 2 + 0.05, 0, 1.95)],
         lambda t: 0.14 - 0.06 * t + 0.1 * max(0.0, t - 0.75) / 0.25, m["wood"], 6)
    tube("popa", [(-length / 2 + 0.3, 0, 0.9), (-length / 2 - 0.1, 0, 1.4), (-length / 2 - 0.15, 0, 1.7), (-length / 2 + 0.05, 0, 1.85)],
         lambda t: 0.13 - 0.05 * t + 0.08 * max(0.0, t - 0.75) / 0.25, m["wood"], 6)
    # Mastro, verga e vela.
    M.cylinder(0.06, 3.6, 0.62, m["wood_dark"], 8, at=(0.3, 0), name="mastro")
    M.box((0.08, 2.4, 0.08), (0.32, 0, 3.9), m["wood_dark"], "verga")
    M.box((0.08, 2.2, 0.08), (0.32, 0, 1.9), m["wood_dark"], "retranca")
    M.box((0.04, 2.2, 1.95), (0.36, 0, 2.9), m["sail"], "vela")
    M.box((0.05, 2.2, 0.18), (0.37, 0, 3.1), m["cloth"], "faixa_vela")
    M.box((0.05, 2.2, 0.12), (0.37, 0, 2.2), m["red"], "faixa_vela2")
    for side in (-1, 1):
        tube("estai", [(0.3, 0, 4.1), (length / 2 - 0.4, side * 0.1, 0.9)], 0.015, m["rope"], 4)
        tube("leme", [(-length / 2 + 0.6, side * 0.55, 1.3), (-length / 2 - 0.2, side * 0.8, 0.2)], 0.04, m["wood_dark"], 4)
    # Cabine de esteira e carga.
    M.box((0.9, 0.9, 0.55), (-1.4, 0, 0.92), m["palm"], "cabine")
    M.box((1.0, 1.0, 0.06), (-1.4, 0, 1.22), m["wood_dark"], "teto")
    for (x, y) in ((1.4, -0.25), (1.4, 0.25), (1.85, 0)):
        M.box((0.4, 0.4, 0.35), (x, y, 0.82), m["plank"], "fardo")
    K.amphora((-0.6, 0.3), m, 0.5, z=0.65)
    K.amphora((-0.6, -0.25), m, 0.5, z=0.65)
    M.solid(hull)
    return (length, beam)


def casa():
    """Casa de adobe do Porto: dois volumes rebocados de ocre, janelas altas com grade, porta com verga
    de pedra, escada externa para o terraço, toldo de palha e captador de vento (malqaf)."""
    m = mats()
    main = M.battered((3.6, 3.2, 2.6), 0.0, m["mud"], 0.05, name="corpo")
    M.box((3.7, 3.3, 0.18), (0, 0, 2.66), m["plaster"], "parapeito")
    M.box((3.4, 3.0, 0.2), (0, 0, 2.62), m["trim"], "terraco")
    annex = M.battered((1.8, 1.6, 1.7), 0.0, m["mud"], 0.04, at=(1.4, -1.9), name="anexo")
    M.box((1.9, 1.7, 0.12), (1.4, -1.9, 1.74), m["plaster"], "beiral")
    # Porta com verga e soleira de pedra (face -Y, para a rua).
    M.recess((-0.6, -1.62, 0.75), (0.7, 0.12, 1.5), m["hole"], "porta")
    # Toldo de lona sobre a porta, apoiado em duas varas (como as lonas azuis das bancas do Porto).
    awning = M.box((1.4, 0.9, 0.06), (-0.6, -2.0, 1.85), m["cloth"], "toldo_porta")
    awning.rotation_euler = (-0.35, 0, 0)
    for x in (-1.2, 0.0):
        M.cylinder(0.04, 1.75, 0.0, m["wood_dark"], 6, at=(x, -2.4), name="vara")
    M.box((1.0, 0.16, 0.18), (-0.6, -1.66, 1.58), m["stone"], "verga")
    M.box((1.0, 0.4, 0.06), (-0.6, -1.8, 0.03), m["stone"], "soleira")
    for (x, y, rot) in ((-1.3, -1.62, 0), (0.5, -1.62, 0), (-1.82, 0.4, math.pi / 2), (-1.82, -0.8, math.pi / 2)):
        M.recess((x, y, 2.0), (0.4, 0.12, 0.3), m["hole"], "janela").rotation_euler = (0, 0, rot)
        M.box((0.04, 0.13, 0.3), (x, y, 2.0), m["wood_dark"], "grade").rotation_euler = (0, 0, rot)
    # Escada externa encostada na lateral, subindo para o terraço.
    for k in range(7):
        M.box((0.55, 0.35, 0.37 * (k + 1)), (1.95 + 0.0, 0.9 - k * 0.32, 0.185 * (k + 1)), m["mud"], "degrau")
    # Toldo de palha sobre estacas no terraço e malqaf.
    for (x, y) in ((-1.3, 0.2), (-1.3, 1.3), (0.2, 0.2), (0.2, 1.3)):
        M.cylinder(0.05, 0.9, 2.72, m["wood_dark"], 6, at=(x, y), name="estaca")
    M.box((1.8, 1.4, 0.08), (-0.55, 0.75, 3.64), m["cloth"], "toldo")
    M.box((0.6, 0.6, 1.0), (1.0, 1.0, 3.2), m["mud"], "malqaf")
    M.recess((1.0, 0.68, 3.5), (0.4, 0.1, 0.35), m["hole"], "boca_vento")
    M.box((0.7, 0.7, 0.08), (1.0, 1.0, 3.72), m["plaster"], "tampa_malqaf")
    K.amphora((0.6, -2.0), m, 0.55)
    M.dune((0, -1.7), (2.8, 0.8, 0.14), m["sand"])
    M.chip(main, 2, (0.2, 0.35), 0.6)
    M.solid(main, annex)
    return (4.0, 4.4)


# ---------------------------------------------------------------- animais

def cao(phase=None, sit=False):
    """Cão tesem: magro, orelhas em pé, rabo enrolado. phase None = parado; 0..3 = passo; sit = sentado."""
    m = mats()
    fur, dark = m["dog"], m["dog_dark"]
    lift = 0.0 if phase is None else 0.02 * abs(math.sin(phase * math.pi / 2))
    body_z = 0.42 + lift
    tilt = -0.45 if sit else 0.0
    torso = tube("tronco", [(-0.3, 0, body_z + (0.12 if sit else 0)), (0.0, 0, body_z + 0.02), (0.26, 0, body_z + 0.04)],
                 lambda t: 0.11 + 0.03 * math.sin(t * math.pi), fur, 8)
    neck = tube("pescoco", [(0.24, 0, body_z + 0.04), (0.36, 0, body_z + 0.2)], 0.075, fur, 6)
    head = tube("cabeca", [(0.34, 0, body_z + 0.24), (0.42, 0, body_z + 0.24), (0.55, 0, body_z + 0.2)],
                lambda t: 0.085 - 0.045 * t, fur, 8)
    nose = M.box((0.04, 0.04, 0.04), (0.57, 0, body_z + 0.2), dark, "focinho")
    ears = [M.frustum(0.035, 0.005, 0.12, body_z + 0.28, dark, 4, "orelha", at=(0.36, s * 0.04)) for s in (-1, 1)]
    tail = tube("rabo", [(-0.34, 0, body_z + 0.06), (-0.46, 0, body_z + 0.2), (-0.4, 0, body_z + 0.32), (-0.3, 0, body_z + 0.28)], 0.04, dark, 5)
    swing = 0.0 if phase is None else math.sin(phase * math.pi / 2) * 0.5
    legs = []
    for (x, side, sign) in ((0.2, -1, 1), (0.2, 1, -1), (-0.22, -1, -1), (-0.22, 1, 1)):
        hip = Vector((x, side * 0.06, body_z))
        if sit and x < 0:
            leg = tube("perna", [hip, hip + Vector((0.12, 0, -0.25)), hip + Vector((0.18, 0, -0.4))], 0.042, fur, 5)
        else:
            a = swing * sign
            foot = hip + Vector((math.sin(a) * 0.4, 0, -math.cos(a) * 0.4 + 0.0))
            leg = tube("perna", [hip, hip.lerp(foot, 0.5) + Vector((-0.02, 0, 0)), foot], 0.042, fur, 5)
        legs.append(leg)
    parts = [torso, neck, head, nose, tail, *ears]
    if sit:
        group(parts, (-0.3, 0, 0.3), (0, tilt, 0))
    return (0.9, 0.4)


BUILDERS = {
    "caixa": caixa, "barril": barril, "anfora": anfora,
    "sino_sol": lambda: sino("sol"), "sino_sol_balanco": lambda: sino("sol", 0.45), "sino_lua": lambda: sino("lua"),
    "alavanca_cima": lambda: alavanca(False), "alavanca_baixo": lambda: alavanca(True),
    "obelisco_giro_0": lambda: obelisco_giro(0), "obelisco_giro_1": lambda: obelisco_giro(1),
    "navio": navio, "casa": casa,
    "cao_parado": lambda: cao(None), "cao_andar_1": lambda: cao(1), "cao_sentado": lambda: cao(None, True),
}
CANVAS = {"navio": LARGE, "casa": LARGE}
CANVAS.update({k: MEDIUM for k in BUILDERS if k.startswith("sino")})


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    names = names or list(BUILDERS)
    if "--v1" not in sys.argv:
        estilo.aplicar()
    M.BUILDERS.update(BUILDERS)
    for name in BUILDERS:
        M.CANVAS[name] = CANVAS.get(name, SMALL)
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        M.render(name, ppm, OUT)
        print("PECA_OK", name, flush=True)


if __name__ == "__main__":
    main()
