"""O Arquivista (Casa da Vida), o guardião do Salão: manto escuro, bico de íbis e a estola de papiro.

Desenho: o rascunho do canvas "Três dungeons para o Porto" (Kauã): capuz quase negro, rosto vazio com dois olhos
violeta-azulados, longo bico dourado, colar e cinto de ouro, a tira de papiro escrita do peito à barra, a página
rasgada na esquerda e o cajado de ponta dourada (a pena longa) na direita.
"""
import math

import bpy
from mathutils import Vector

import figurino_escriba as E
import pose_ops as P
from figurino_escriba import _arm, _drape, _gaze, _loose, _palm, _place, _ribbon, _rings, _skirt
from figurino_porteiro import _Mesh, _material, _skinned

CLOAK = (0.060, 0.052, 0.088)
CLOAK_L = (0.118, 0.105, 0.165)
CLOAK_D = (0.026, 0.022, 0.042)
VOID = (0.006, 0.005, 0.012)
GOLD = (0.82, 0.52, 0.13)
GOLD_D = (0.42, 0.22, 0.045)
PAPYRUS = (0.72, 0.60, 0.37)
PAPYRUS_D = (0.46, 0.35, 0.19)
WRITING = (0.085, 0.060, 0.050)
WOOD = (0.19, 0.085, 0.035)
BLUE = (0.060, 0.120, 0.300)
TEAL = (0.030, 0.240, 0.250)
EYES_OFF, EYES_ON = Vector((0.24, 0.22, 0.52)), Vector((0.74, 0.70, 1.0))
LAMP_OFF, LAMP_ON = Vector((0.36, 0.20, 0.06)), Vector((1.0, 0.82, 0.36))
SCALE = 1.50
HEAD = 1.14
SKIN = (0.22, 0.17, 0.19)
TINT = {}
VECTORS = ("r", "l", "cajado", "pagina")
LOOSE = ("livre", "solta", "olhos", "luz", "abre")
POSTURE = (("spine_01", "pitch", -3), ("spine_02", "pitch", -3), ("spine_03", "pitch", -2), ("neck_01", "pitch", -6), ("Head", "pitch", -16))
SKIRT = ((0.0, 0.220, 0.186, 0.0), (0.16, 0.246, 0.214, 0.6), (0.36, 0.272, 0.244, 1.0), (0.58, 0.300, 0.274, 1.0), (0.78, 0.328, 0.304, 1.0),
         (0.90, 0.344, 0.322, 1.0), (0.935, 0.350, 0.328, 1.0), (1.0, 0.360, 0.338, 1.0))
# A estola desce até a barra; a cada linha larga, uma linha escrita (ver _stole_rows).
ROWS = 9
GLOW = {}


def _stole_rows():
    rows = []
    for n in range(ROWS + 1):
        rows.append((0.02 + 0.90 * n / ROWS, 0.088))
    for n in range(ROWS):
        t = 0.02 + 0.90 * (n + 0.42) / ROWS
        wide = (0.056, 0.040, 0.060, 0.048)[n % 4]
        rows += [(t, wide, 0.012), (t + 0.026, wide, 0.012)]
    return tuple(rows)


STOLE = _stole_rows()


def _glow(name, colour):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out, emit = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (*colour, 1)
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    GLOW[name] = emit
    return mat


def _hood(rig):
    cloak, light, deep, gold = (_material("Arq_" + n, c) for n, c in (("manto", CLOAK), ("manto_luz", CLOAK_L), ("manto_fundo", CLOAK_D), ("ouro", GOLD)))
    seg = 28
    rings = ((1.895, 0.026, 0.030, 0.045, 180), (1.880, 0.082, 0.088, 0.030, 180), (1.835, 0.128, 0.140, 0.016, 180), (1.770, 0.152, 0.164, 0.006, 148),
             (1.690, 0.164, 0.170, 0.004, 136), (1.610, 0.166, 0.160, 0.008, 134), (1.540, 0.180, 0.152, 0.010, 140), (1.480, 0.214, 0.170, 0.004, 150))
    verts, faces, mi, w = [], [], [], []
    for z, rx, ry, cy, opening in rings:
        for i in range(seg + 1):
            a = math.radians(-opening + 2 * opening * i / seg)
            fold = 1.0 + 0.022 * (i % 2)
            verts.append(Vector((math.sin(a) * rx * fold, math.cos(a) * ry * fold + cy, z)))
            w.append({"Head": 1.0} if z > 1.60 else {"Head": 0.5, "spine_03": 0.5} if z > 1.5 else {"spine_03": 1.0})
    for r in range(len(rings) - 1):
        for i in range(seg):
            a = r * (seg + 1) + i
            faces.append((a, a + 1, a + seg + 2, a + seg + 1))
            mi.append(3 if r in (3, 4, 5) and i in (0, seg - 1) else 1 if i % 5 == 2 and r > 0 else 2 if i % 5 == 4 and r > 1 else 0)
    _skinned("Arq_Capuz", verts, faces, w, rig, [cloak, light, deep, gold], mi).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.022
    E._oval("Arq_Vazio", rig, _material("Arq_vazio", VOID), 0.122, 0.136, 0.004, 0.0)
    m = _Mesh(lambda p: Vector(p))
    for x in (-0.050, 0.050):
        m.box((x, -0.146, 1.712), (0.030, 0.012, 0.013), 0)
    _skinned("Arq_Olhos", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [_glow("olhos", EYES_OFF)], m.mi)
    # O bico de íbis: nasce largo entre os olhos, avança e cai em curva até a ponta.
    path = ((-0.125, 1.668, 0.042), (-0.185, 1.672, 0.037), (-0.255, 1.655, 0.030), (-0.325, 1.615, 0.024), (-0.385, 1.555, 0.018), (-0.425, 1.485, 0.010))
    sides, verts, faces, mi = 8, [], [], []
    for n, (y, z, r) in enumerate(path):
        before, after = path[max(0, n - 1)], path[min(len(path) - 1, n + 1)]
        way = Vector((0, after[0] - before[0], after[1] - before[1])).normalized()
        up = way.cross(Vector((1, 0, 0)))
        for i in range(sides):
            a = 2 * math.pi * i / sides
            verts.append(Vector((math.cos(a) * r, y, z)) + up * math.sin(a) * r * 0.9)
    for n in range(len(path) - 1):
        for i in range(sides):
            a, b = n * sides + i, n * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
            mi.append(1 if i in (0, sides // 2 - 1, sides // 2, sides - 1) and n > 0 else 0)
    faces += [tuple(range(sides)), tuple(range((len(path) - 1) * sides, len(path) * sides))]
    mi += [0, 1]
    _skinned("Arq_Bico", verts, faces, [{"Head": 1.0}] * len(verts), rig, [gold, _material("Arq_ouro_fundo", GOLD_D)], mi)


def _torso(rig):
    cloak, light, deep, gold, gold_d = (_material("Arq_t_" + n, c) for n, c in (("manto", CLOAK), ("luz", CLOAK_L), ("fundo", CLOAK_D), ("ouro", GOLD), ("ouro_fundo", GOLD_D)))

    def bones(r, x, rx):
        return ({"spine_03": 1.0}, {"spine_03": 1.0}, {"spine_03": 0.5, "spine_02": 0.5}, {"spine_02": 0.5, "spine_01": 0.5}, {"spine_01": 0.4, "pelvis": 0.6})[min(r, 4)]

    _rings("Arq_Peito", rig, ((1.52, 0.180, 0.140, 0.010), (1.42, 0.236, 0.180, 0.000), (1.30, 0.226, 0.178, 0.002), (1.18, 0.214, 0.172, 0.012), (1.06, 0.220, 0.182, 0.022)), bones,
           [cloak, light, deep], mi=lambda r, i: (0, 1, 0, 2)[i % 4], seg=28, thick=0.016)
    beads = [gold, _material("Arq_conta_azul", BLUE), _material("Arq_conta_turquesa", TEAL), gold_d]
    _rings("Arq_Colar", rig, ((1.545, 0.150, 0.130, 0.012), (1.515, 0.200, 0.168, 0.004), (1.478, 0.246, 0.196, -0.002), (1.440, 0.272, 0.210, -0.006), (1.405, 0.284, 0.218, -0.008)),
           lambda r, x, rx: {"spine_03": 1.0}, beads, mi=lambda r, i: 0 if r in (0, 3) else (1, 0)[i % 2] if r == 1 else (2, 3)[i % 2], seg=28, thick=0.018)
    _rings("Arq_Cinto", rig, ((1.120, 0.226, 0.188, 0.022), (1.030, 0.236, 0.200, 0.022)), lambda r, x, rx: {"spine_01": 0.3, "pelvis": 0.7}, [gold, gold_d], mi=lambda r, i: 1 if i % 7 == 6 else 0, seg=28, thick=0.022)
    # O papiro sobre o peito, entre o colar e o cinto, com as suas linhas.
    m = _Mesh(lambda p: Vector(p))
    for z0, z1, y0, y1 in ((1.40, 1.26, -0.224, -0.204), (1.26, 1.10, -0.204, -0.196)):
        m._add([(-0.082, y0, z0), (0.082, y0, z0), (0.082, y1, z1), (-0.082, y1, z1)], [(0, 1, 2, 3)], 0)
    for z, wide in ((1.355, 0.050), (1.300, 0.040), (1.235, 0.054), (1.175, 0.038)):
        y = -0.236 if z > 1.26 else -0.216
        m._add([(-wide, y, z + 0.010), (wide, y, z + 0.010), (wide, y, z - 0.010), (-wide, y, z - 0.010)], [(0, 1, 2, 3)], 1)
    _skinned("Arq_Estola_Peito", m.v, m.f, [{"spine_03": 0.6, "spine_02": 0.4} if v.z > 1.24 else {"spine_02": 0.4, "spine_01": 0.6} for v in m.v], rig,
             [_material("Arq_papiro", PAPYRUS), _material("Arq_escrita", WRITING)], m.mi).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012
    _skirt("Arq_Tunica", len(SKIRT), lambda r, i: 3 if r == 5 else 2 if r == 6 else (2, 0, 1, 0)[i % 4], [cloak, light, deep, gold], 0.016)
    faces = [(2 * n, 2 * n + 1, 2 * n + 3, 2 * n + 2) for n in range(ROWS)]
    index = [0] * ROWS
    for n in range(ROWS):
        a = 2 * (ROWS + 1) + 4 * n
        faces.append((a, a + 1, a + 3, a + 2))
        index.append(1)
    _ribbon("Arq_Faixa_Ponta", faces, index, [_material("Arq_papiro_b", PAPYRUS), _material("Arq_escrita_b", WRITING)], 0.014)
    # Plaquinhas de nomes penduradas no cinto: as que ele recolheu.
    m = _Mesh(lambda p: Vector(p))
    for a, z in ((-58, 0.90), (-38, 0.86), (40, 0.87), (60, 0.91), (142, 0.90), (180, 0.86), (218, 0.90)):
        x, y = math.sin(math.radians(a)) * 0.290, -math.cos(math.radians(a)) * 0.258 + 0.022
        out = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0))
        m.tube(z + 0.05, 1.04, 0.007, 0.007, 2, sides=4, y=x, z=y, axis="z")
        m.tube(z - 0.070, z + 0.055, 0.032, 0.032, 0, sides=8, y=x, z=y, axis="z")
        m.box((x + out.x * 0.030, y + out.y * 0.030, z - 0.005), (0.009, 0.009, 0.040), 1)
    _skinned("Arq_Placas", m.v, m.f, [{"pelvis": 1.0}] * len(m.v), rig, [_material("Arq_placa", PAPYRUS), _glow("nome", (0.16, 0.08, 0.40)), gold_d], m.mi)
    # Às costas, a capa do manto em pregas, presa por dois rolos de registro.
    m = _Mesh(lambda p: Vector(p))
    for z, half in ((1.40, 0.200), (1.315, 0.180)):
        m.tube(-half, half, 0.046, 0.046, 0, sides=9, y=0.235, z=z)
        for x in (-half - 0.030, half):
            m.tube(x, x + 0.030, 0.056, 0.056, 1, sides=9, y=0.235, z=z)
        m.tube(-0.030, 0.030, 0.051, 0.051, 2, sides=9, y=0.235, z=z)
    _skinned("Arq_Rolos", m.v, m.f, [{"spine_03": 1.0}] * len(m.v), rig, [_material("Arq_rolo", PAPYRUS_D), gold, _material("Arq_lacre", (0.34, 0.055, 0.035))], m.mi)


def _sleeves(rig):
    """Mangas largas que caem do punho: dois cones abertos, com a boca debruada de ouro."""
    cloak, light, gold, void = _material("Arq_manga", CLOAK), _material("Arq_manga_luz", CLOAK_L), _material("Arq_manga_ouro", GOLD), _material("Arq_manga_vazio", VOID)
    for s in "lr":
        for bone, r0, r1, a0, a1, drop in (("upperarm_" + s, 0.088, 0.094, -0.10, 1.05, 0.0), ("lowerarm_" + s, 0.088, 0.142, -0.05, 0.92, 0.055)):
            b = rig.data.bones[bone]
            at, way, span = b.head_local, (b.tail_local - b.head_local).normalized(), (b.tail_local - b.head_local).length
            down = Vector((0, 0, -1)) - way * way.dot(Vector((0, 0, -1)))
            down = down.normalized() if down.length > 0.2 else Vector((0, 1, 0))
            side = way.cross(down)
            seg, rows, verts, faces, mi = 12, 5, [], [], []
            for r in range(rows):
                t = r / (rows - 1)
                rad = r0 + (r1 - r0) * t ** 1.4
                centre = at + way * span * (a0 + (a1 - a0) * t) + down * drop * t ** 1.5
                for i in range(seg):
                    a = 2 * math.pi * i / seg
                    verts.append(centre + (down * math.cos(a) * (1.25 if drop else 1.0) + side * math.sin(a)) * rad)
            for r in range(rows - 1):
                for i in range(seg):
                    c, d = r * seg + i, r * seg + (i + 1) % seg
                    faces.append((c, d, d + seg, c + seg))
                    mi.append(2 if drop and r == rows - 2 else 1 if i % 4 == 1 else 0)
            if drop:
                faces.append(tuple(range((rows - 1) * seg, rows * seg)))
                mi.append(3)
            _skinned("Arq_Manga_" + bone, verts, faces, [{bone: 1.0}] * len(verts), rig, [cloak, light, gold, void], mi)


def _props():
    # O cajado é a pena longa: eixo +X para cima, a mão em 0, a ponta de ouro em chama.
    m = _Mesh(lambda p: Vector(p))
    m.tube(-1.10, 0.62, 0.025, 0.025, 0, sides=7)
    for x in (-0.95, -0.20, 0.16, 0.50):
        m.tube(x, x + 0.045, 0.035, 0.035, 1, sides=7)
    m.tube(0.60, 0.68, 0.066, 0.078, 1, sides=8)
    m.tube(0.68, 0.78, 0.078, 0.050, 1, sides=8)
    m.tube(0.78, 1.02, 0.050, 0.006, 1, sides=8)
    for z in (-0.072, 0.072):
        m._add([(0.64, 0.0, z * 0.8), (0.80, 0.014, z * 1.5), (0.80, -0.014, z * 1.5), (0.74, 0.0, z * 0.5)], [(0, 1, 3), (0, 3, 2), (0, 2, 1), (1, 2, 3)], 1)
    m.box((0.80, 0, 0), (0.060, 0.056, 0.010), 2)
    _loose("Arq_Cajado", m, [_material("Arq_madeira", WOOD), _material("Arq_cajado_ouro", GOLD), _glow("ponta", LAMP_OFF)])
    # A página rasgada: uma folha larga no plano YZ local, com a borda comida, e a luz presa no canto.
    m = _Mesh(lambda p: Vector(p))
    edge = (0.165, 0.150, 0.172, 0.140, 0.158, 0.120, 0.100)
    for n in range(6):
        z0, z1 = 0.20 - n * 0.085, 0.20 - (n + 1) * 0.085
        bend0, bend1 = 0.030 * math.sin(n * 0.9), 0.030 * math.sin((n + 1) * 0.9)
        m._add([(bend0, -0.130, z0), (bend0, edge[n], z0), (bend1, edge[n + 1], z1), (bend1, -0.130 + 0.012 * n, z1)], [(0, 1, 2, 3)], 0)
        if n < 5:
            for sign in (1, -1):
                y1 = edge[n] - 0.05 - 0.03 * (n % 3)
                zc = (z0 + z1) / 2
                m._add([(bend0 + 0.014 * sign, -0.090, zc + 0.012), (bend0 + 0.014 * sign, y1, zc + 0.012), (bend0 + 0.014 * sign, y1, zc - 0.012), (bend0 + 0.014 * sign, -0.090, zc - 0.012)], [(0, 1, 2, 3)], 1)
    _loose("Arq_Pagina", m, [_material("Arq_pagina", PAPYRUS), _glow("linhas", WRITING)]).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.008
    m = _Mesh(lambda p: Vector(p))
    m.tube(-0.052, 0.0, 0.020, 0.058, 0, sides=8)
    m.tube(0.0, 0.052, 0.058, 0.020, 0, sides=8)
    _loose("Arq_Luz", m, [_glow("luz", LAMP_ON)])


def build(rig):
    for obj in list(bpy.data.objects):
        if obj.name.startswith(("Senu_Amuleto", "Senu_Bolsa", "Senu_Headband", "Senu_Hair", "Weapon_", "Ranger_Head_Eye", "Male_Ranger_Feet", "Male_Ranger_Legs", "Male_Ranger_Body_Belt")):
            bpy.data.objects.remove(obj, do_unlink=True)
    skin, cloth = _material("Arq_pele", SKIN), _material("Arq_forro", CLOAK_D)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and not obj.name.startswith("Arq_"):
            for slot in obj.material_slots:
                slot.material = cloth if obj.name.startswith("Male_Ranger_") and "Arms" not in obj.name else skin
    _hood(rig)
    _torso(rig)
    _sleeves(rig)
    _props()
    rig.scale = (SCALE,) * 3


def _light(name, off, on, amount):
    GLOW[name].inputs["Color"].default_value = (*off.lerp(on, max(0.0, min(1.0, amount))), 1)


def pose(rig, k):
    """k: "r", "l": palma a partir do ombro; "cajado": para onde a ponta aponta; "pagina": para onde a folha olha;
    "olhos", "luz": 0 a 1; "abre": abertura das mangas não usada aqui, só no jogo."""
    rig.pose.bones["Head"].scale = (HEAD,) * 3
    P.update()
    for bone, axis, value in POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    free = k.get("solta", 0.0)
    _gaze(rig, 1.0 - k.get("livre", 0.0))
    if k.get("livre", 0.0) < 0.5:
        for side, pole in (("r", (-0.75, 0.30, -0.5)), ("l", (0.75, 0.30, -0.5))):
            _arm(rig, side, rig.pose.bones["upperarm_" + side].head + Vector(k[side]), pole)
    P.update()
    _drape(rig, SKIRT, STOLE, "Arq")
    staff, way = _palm(rig, "r"), Vector(k["cajado"])
    if free > 0:
        staff = staff.lerp(Vector((-0.62, -0.25, 0.04)), free)
        way = way.lerp(Vector((0.25, -1.0, 0.0)), free)
    _place(rig, "Arq_Cajado", staff, way, (0, 1, 0))
    page, face = _palm(rig, "l"), Vector(k["pagina"])
    _place(rig, "Arq_Pagina", page + face.normalized() * 0.03 + Vector((0, 0, -0.10)), face, (0, 0, 1))
    _place(rig, "Arq_Luz", page + face.normalized() * 0.075 + Vector((0, 0, 0.06)), face, (0, 0, 1))
    _light("olhos", EYES_OFF, EYES_ON, k.get("olhos", 0.5))
    _light("luz", LAMP_OFF, LAMP_ON, k.get("luz", 0.8))
    _light("ponta", LAMP_OFF, LAMP_ON, k.get("luz", 0.8) * 0.6)
    _light("linhas", Vector(WRITING), Vector(LAMP_ON), k.get("luz", 0.0) - 0.5)
    _light("nome", Vector((0.16, 0.08, 0.40)), Vector((0.62, 0.45, 1.0)), k.get("olhos", 0.5))
    P.update()
