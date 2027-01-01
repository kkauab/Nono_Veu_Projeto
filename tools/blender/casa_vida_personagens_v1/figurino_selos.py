"""Guardião dos selos (Casa da Vida): túnica azul, nemes ocre, escudo alto e a mão que ergue o selo.

Desenho: o rascunho do canvas "Três dungeons para o Porto" (Kauã): capuz ocre, rosto escuro com os olhos claros,
túnica azul de cinto dourado, pernas nuas, escudo retangular com a tarja azul, a mão direita erguida.
"""
import math

import bpy
from mathutils import Vector

import figurino_escriba as E
import pose_ops as P
from figurino_escriba import _arm, _drape, _gaze, _loose, _palm, _place, _ribbon, _rings, _skirt
from figurino_porteiro import _Mesh, _material, _skinned

OCHRE = (0.56, 0.30, 0.075)
OCHRE_L = (0.78, 0.47, 0.13)
OCHRE_D = (0.27, 0.125, 0.030)
BLUE = (0.040, 0.120, 0.265)
BLUE_L = (0.085, 0.225, 0.430)
BLUE_D = (0.018, 0.052, 0.125)
SKIN = (0.120, 0.058, 0.034)
FACE = (0.030, 0.018, 0.016)
GOLD = (0.82, 0.52, 0.13)
LINEN = (0.62, 0.52, 0.36)
CLAY = (0.33, 0.13, 0.065)
LEATHER = (0.110, 0.052, 0.026)
EYE = (1.0, 0.80, 0.34)
SCALE = 1.27
HEAD = 1.16
TINT = {}
VECTORS = ("r", "l", "escudo")
LOOSE = ("livre", "solta")
POSTURE = (("spine_01", "pitch", -4), ("spine_02", "pitch", -5), ("spine_03", "pitch", -4), ("neck_01", "pitch", -10), ("Head", "pitch", -18))
# Túnica até o joelho: as mesmas frações da saia do Escriba, paradas a meio caminho.
SKIRT = ((0.0, 0.186, 0.156, 0.0), (0.10, 0.204, 0.176, 0.6), (0.22, 0.220, 0.196, 1.0), (0.34, 0.236, 0.214, 1.0), (0.43, 0.248, 0.226, 1.0), (0.46, 0.252, 0.230, 1.0), (0.52, 0.258, 0.236, 1.0))
APRON = ((0.02, 0.056), (0.20, 0.064), (0.42, 0.072), (0.415, 0.076), (0.47, 0.080))


def _flat_skin(names, mat):
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name.startswith(names):
            for slot in obj.material_slots:
                slot.material = mat


def _nemes(rig):
    """Nemes listrado: coroa, faixa de ouro com a naja, abas largas até o peito e o rabicho atrás."""
    head = lambda r, x, rx: {"Head": 1.0}  # noqa: E731
    ochre, light, deep, gold = (_material("Selos_" + n, c) for n, c in (("ocre", OCHRE), ("ocre_luz", OCHRE_L), ("ocre_fundo", OCHRE_D), ("ouro", GOLD)))
    _rings("Selos_Coroa", rig, ((1.852, 0.030, 0.034, 0.015), (1.842, 0.084, 0.092, 0.012), (1.805, 0.122, 0.132, 0.008), (1.752, 0.134, 0.144, 0.006)), head,
           [ochre, light, deep], mi=lambda r, i: (0, 1, 0, 2)[i % 4], seg=28, thick=0.018)
    seg, rings = 26, ((1.760, 0.134, 0.144, 0.008), (1.690, 0.156, 0.150, 0.014), (1.610, 0.186, 0.152, 0.016), (1.530, 0.206, 0.150, 0.010), (1.470, 0.200, 0.158, -0.004))
    verts, faces, mi, w = [], [], [], []
    for z, rx, ry, cy in rings:
        for i in range(seg + 1):
            a = math.radians(-124 + 248 * i / seg)
            verts.append(Vector((math.sin(a) * rx, math.cos(a) * ry + cy, z)))
            w.append({"Head": 1.0} if z > 1.6 else {"Head": 0.7, "spine_03": 0.3})
    for r in range(len(rings) - 1):
        for i in range(seg):
            a = r * (seg + 1) + i
            faces.append((a, a + 1, a + seg + 2, a + seg + 1))
            mi.append(3 if r == len(rings) - 2 else (0, 1, 0, 2)[(i + 2 * r) % 4])
    _skinned("Selos_Abas", verts, faces, w, rig, [ochre, light, deep, gold], mi).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.022
    _rings("Selos_Testeira", rig, ((1.776, 0.138, 0.148, 0.006), (1.746, 0.140, 0.150, 0.006)), head, [gold], seg=24)
    m = _Mesh(lambda p: Vector(p))
    m.box((0, -0.150, 1.796), (0.014, 0.018, 0.036), 0)
    m.box((0, -0.166, 1.828), (0.022, 0.012, 0.014), 0)
    _skinned("Selos_Naja", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [gold, light], m.mi)
    # O rosto fica no escuro do nemes; só os olhos se veem.
    E._oval("Selos_Rosto", rig, _material("Selos_rosto", FACE), 0.098, 0.116, 0.010, 0.0)
    eyes = bpy.data.materials.new("Selos_olhos")
    eyes.use_nodes = True
    nodes = eyes.node_tree.nodes
    nodes.clear()
    out, emit = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (*EYE, 1)
    eyes.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    m = _Mesh(lambda p: Vector(p))
    for x in (-0.040, 0.040):
        m.box((x, -0.146, 1.690), (0.024, 0.012, 0.012), 0)
    _skinned("Selos_Olhos", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [eyes], m.mi)


def _torso(rig):
    blue, light, deep, gold, linen = (_material("Selos_" + n, c) for n, c in (("azul", BLUE), ("azul_luz", BLUE_L), ("azul_fundo", BLUE_D), ("cinto", GOLD), ("barra", LINEN)))

    def bones(r, x, rx):
        return ({"spine_03": 1.0}, {"spine_03": 1.0}, {"spine_03": 0.5, "spine_02": 0.5}, {"spine_02": 0.5, "spine_01": 0.5}, {"spine_01": 0.5, "pelvis": 0.5})[min(r, 4)]

    _rings("Selos_Peitoral", rig, ((1.50, 0.165, 0.126, 0.010), (1.42, 0.205, 0.158, 0.000), (1.30, 0.198, 0.158, 0.002), (1.18, 0.184, 0.150, 0.012), (1.07, 0.186, 0.154, 0.022)), bones,
           [blue, light, deep], mi=lambda r, i: 1 if i % 7 == 3 else 2 if i % 7 == 6 else 0, seg=28, thick=0.014)
    beads = [_material("Selos_conta_" + n, c) for n, c in (("ouro", GOLD), ("azul", BLUE_L), ("barro", CLAY), ("linho", LINEN))]
    _rings("Selos_Colar", rig, ((1.545, 0.090, 0.088, 0.02), (1.520, 0.132, 0.116, 0.01), (1.488, 0.172, 0.144, 0.0), (1.446, 0.206, 0.166, -0.006), (1.398, 0.228, 0.180, -0.010)),
           lambda r, x, rx: {"spine_03": 1.0}, beads, mi=lambda r, i: (0, 1, 3, 0)[r] if r != 2 or i % 2 else 2, seg=24)
    _rings("Selos_Cinto", rig, ((1.115, 0.196, 0.162, 0.022), (1.030, 0.206, 0.174, 0.022)), lambda r, x, rx: {"spine_01": 0.3, "pelvis": 0.7}, [gold, deep], mi=lambda r, i: 1 if i % 6 == 5 else 0, seg=24, thick=0.020)
    _skirt("Selos_Tunica", len(SKIRT), lambda r, i: 3 if r == 4 else 4 if r == 5 else (2, 0, 1, 0)[i % 4], [blue, light, deep, gold, linen], 0.014)
    _ribbon("Selos_Faixa_Ponta", [(0, 1, 3, 2), (2, 3, 5, 4), (6, 7, 9, 8)], [0, 0, 1], [_material("Selos_avental", OCHRE), gold], 0.018)
    # Correia de couro a tiracolo.
    path = ((0.160, -0.040, 1.49), (0.085, -0.172, 1.37), (-0.030, -0.178, 1.24), (-0.150, -0.118, 1.12), (-0.200, 0.030, 1.07))
    verts = [Vector((x + dx, y, z + dz)) for x, y, z in path for dx, dz in ((0.020, -0.024), (-0.020, 0.024))]
    w = [v for b in ("spine_03", "spine_03", "spine_02", "spine_01", "spine_01") for v in [{b: 1.0}] * 2]
    _skinned("Selos_Correia", verts, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(4)], w, rig, [_material("Selos_couro", LEATHER)]).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.014
    # Os selos de barro pendurados no cinto, cada um no seu cordão.
    m = _Mesh(lambda p: Vector(p))
    for a, z in ((-62, 0.90), (-40, 0.86), (44, 0.88), (66, 0.92), (150, 0.88), (196, 0.91)):
        x, y = math.sin(math.radians(a)) * 0.236, -math.cos(math.radians(a)) * 0.206 + 0.02
        m.tube(z + 0.03, 1.04, 0.007, 0.007, 1, sides=4, y=x, z=y, axis="z")
        m.tube(z - 0.040, z + 0.040, 0.028, 0.028, 0, sides=8, y=x, z=y, axis="z")
        m.tube(z - 0.008, z + 0.010, 0.031, 0.031, 2, sides=8, y=x, z=y, axis="z")
    _skinned("Selos_Selos", m.v, m.f, [{"pelvis": 1.0}] * len(m.v), rig, [_material("Selos_barro", CLAY), _material("Selos_cordao", LINEN), gold], m.mi)


def _limbs(rig):
    gold, blue = _material("Selos_bracelete", GOLD), _material("Selos_bracelete_azul", BLUE_L)
    for s in "lr":
        for bone, parts in (("upperarm_" + s, ((0.46, 0.60, 0.060),)), ("lowerarm_" + s, ((0.56, 0.92, 0.052),)), ("calf_" + s, ((0.14, 0.70, 0.078),))):
            b = rig.data.bones[bone]
            at, way, span = b.head_local, (b.tail_local - b.head_local).normalized(), (b.tail_local - b.head_local).length
            u = way.orthogonal().normalized()
            v = way.cross(u)
            m = _Mesh(lambda p: at + way * p[0] + u * p[1] + v * p[2])
            for a0, a1, rad in parts:
                m.tube(span * a0, span * a1, rad, rad * 0.94, 0, sides=10)
                mid = (a0 + a1) / 2
                m.tube(span * (mid - 0.05), span * (mid + 0.05), rad * 1.07, rad * 1.07, 1, sides=10)
            _skinned("Selos_Metal_" + bone, m.v, m.f, [{bone: 1.0}] * len(m.v), rig, [gold, blue], m.mi)


def _shield():
    """Escudo alto: madeira ocre, aro de ouro, tarja azul e cravos. A face olha para +X; o punho, na origem."""
    m = _Mesh(lambda p: Vector(p))
    half, tall = 0.215, 0.360
    m.box((0.050, 0, 0), (0.016, half, tall), 0)
    for y in (-half, half):
        m.box((0.052, y, 0), (0.026, 0.022, tall + 0.022), 1)
    for z in (-tall, tall):
        m.box((0.052, 0, z), (0.026, half, 0.022), 1)
    for y in (-0.125, 0.125):
        m.box((0.068, y, 0), (0.006, 0.006, tall - 0.03), 2)
    m.box((0.070, 0, 0), (0.010, 0.050, tall - 0.085), 3)
    m.box((0.078, 0, 0), (0.008, 0.018, tall - 0.130), 4)
    for y in (-0.170, 0.170):
        for z in (-0.28, -0.10, 0.10, 0.28):
            m.box((0.074, y, z), (0.010, 0.017, 0.017), 1)
    m.box((0.010, 0, 0), (0.020, 0.030, 0.120), 2)
    _loose("Selos_Escudo", m, [_material("Selos_madeira", OCHRE), _material("Selos_aro", OCHRE_L), _material("Selos_madeira_funda", OCHRE_D), _material("Selos_tarja", BLUE), _material("Selos_tarja_luz", BLUE_L)])


def build(rig):
    for obj in list(bpy.data.objects):
        if obj.name.startswith(("Senu_Amuleto", "Senu_Bolsa", "Senu_Headband", "Senu_Hair", "Weapon_", "Ranger_Head_Eye", "Male_Ranger_Body_Belt")):
            bpy.data.objects.remove(obj, do_unlink=True)
    skin = _material("Selos_pele", SKIN)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and not obj.name.startswith("Selos"):
            for slot in obj.material_slots:
                slot.material = skin
    _flat_skin(("Male_Ranger_Feet",), _material("Selos_sandalia", LEATHER))
    _flat_skin(("Male_Ranger_Body",), _material("Selos_forro", BLUE_D))
    _nemes(rig)
    _torso(rig)
    _limbs(rig)
    _shield()
    rig.scale = (SCALE,) * 3


def pose(rig, k):
    """k: "r", "l": palma a partir do ombro; "escudo": para onde a face do escudo olha."""
    rig.pose.bones["Head"].scale = (HEAD,) * 3
    P.update()
    for bone, axis, value in POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    free = k.get("solta", 0.0)
    _gaze(rig, 1.0 - k.get("livre", 0.0))
    if k.get("livre", 0.0) < 0.5:
        for side, pole in (("r", (-0.7, 0.35, -0.5)), ("l", (0.7, 0.35, -0.5))):
            _arm(rig, side, rig.pose.bones["upperarm_" + side].head + Vector(k[side]), pole)
    P.update()
    _drape(rig, SKIRT, APRON, "Selos")
    hold, face, up = _palm(rig, "l") + Vector((0, 0, 0.02)), Vector(k["escudo"]), Vector((0, 0, 1))
    if free > 0:
        hold = hold.lerp(Vector((0.50, -0.10, 0.03)), free)
        face = face.lerp(Vector((0.05, 0.05, 1.0)), free)
        up = Vector((0.5, 1, 0.1)) if free > 0.3 else up
    hold.z = max(hold.z, 0.42 if free < 0.3 else 0.03)
    _place(rig, "Selos_Escudo", hold, face, up)
    P.update()
