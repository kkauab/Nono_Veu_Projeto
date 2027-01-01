"""Estátua do vigia (Casa da Vida): pedra que anda quando ninguém olha.

Desenho: o rascunho do canvas "Três dungeons para o Porto" (Kauã): granito cinza, nemes, cinto de ouro, lança com
ponta de ouro, rachaduras no peito e na perna, o pedestal nos pés e os olhos que acendem em violeta.

Nada aqui dobra: cada osso leva um bloco rígido (o corpo do Senu é cortado nas juntas), por isso a figura se
move como pedra articulada e, na morte, os blocos se soltam um a um.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector

import pose_ops as P
from figurino_escriba import _arm, _gaze, _palm
from figurino_porteiro import _Mesh, _material

STONE = (0.150, 0.170, 0.190)
STONE_L = (0.270, 0.295, 0.315)
STONE_D = (0.070, 0.080, 0.096)
CRACK = (0.028, 0.030, 0.040)
GOLD = (0.78, 0.47, 0.11)
GOLD_D = (0.42, 0.21, 0.04)
BEAM = (0.50, 0.30, 1.0)
SCALE = 1.40
HEAD = 1.20
TINT = {}
VECTORS = ("r", "l", "lanca")
LOOSE = ("olhos", "quebra", "cabeca")
# Engrossa o bloco em volta do osso.
THICK = {"upperarm": 1.34, "lowerarm": 1.30, "hand": 1.25, "thigh": 1.22, "calf": 1.34, "foot": 1.25, "spine_02": 1.10, "spine_03": 1.12, "neck": 1.3}
POSTURE = (("spine_01", "pitch", -6), ("spine_02", "pitch", -7), ("spine_03", "pitch", -5), ("neck_01", "pitch", -8), ("Head", "pitch", -26))
PIECES = []        # (objeto, osso, centro em repouso, sorte)
EYES = []


def _piece(name, bone, verts, faces, mats, index, rig):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    for m in mats:
        mesh.materials.append(m)
    mesh.polygons.foreach_set("material_index", index)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    centre = sum((Vector(v) for v in verts), Vector()) / len(verts)
    PIECES.append((obj, bone, centre, random.Random(name)))
    return obj


def _mesh_piece(name, bone, m, mats, rig):
    return _piece(name, bone, m.v, m.f, mats, m.mi, rig)


def _cut(rig, stone):
    """Corta as malhas do rig nos ossos: cada face vai inteira para o osso que mais pesa nela."""
    home = rig.matrix_world.inverted()
    parts = {}
    for obj in [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]:
        names = {g.index: g.name for g in obj.vertex_groups}
        to = home @ obj.matrix_world
        own = []
        for v in obj.data.vertices:
            g = max(v.groups, key=lambda g: g.weight, default=None)
            own.append(_block(names[g.group]) if g else "pelvis")
        for poly in obj.data.polygons:
            votes = [own[i] for i in poly.vertices]
            bone = max(set(votes), key=votes.count)
            verts, faces, seen = parts.setdefault(bone, ([], [], {}))
            face = []
            for i in poly.vertices:
                key = (obj.name, i)
                if key not in seen:
                    seen[key] = len(verts)
                    verts.append(to @ obj.data.vertices[i].co)
                face.append(seen[key])
            faces.append(tuple(face))
        bpy.data.objects.remove(obj, do_unlink=True)
    for bone, (verts, faces, _) in parts.items():
        b = rig.data.bones[bone]
        a, way = b.head_local, (b.tail_local - b.head_local).normalized()
        k = next((v for n, v in THICK.items() if bone.startswith(n)), 1.0)
        for i, v in enumerate(verts):
            on = a + way * (v - a).dot(way)
            verts[i] = on + (v - on) * k
        _piece("Vigia_" + bone, bone, verts, faces, [stone], [0] * len(faces), rig)


def _block(bone):
    """Dedos e torções vão com o bloco maior."""
    for root in ("upperarm", "lowerarm", "thigh", "calf"):
        if bone.startswith(root):
            return f"{root}_{'l' if '_l' in bone[len(root):] else 'r'}"
    side = "l" if bone.endswith("_l") else "r"
    if bone.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")):
        return "hand_" + side
    if bone.startswith(("foot", "ball", "toe")):
        return "foot_" + side
    if bone.startswith("clavicle"):
        return "spine_03"
    return bone if bone in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head") else "pelvis" if bone == "root" else "spine_03"


def _shell(name, bone, rings, mats, mi, rig, seg=20, opening=180.0, power=2.6):
    """Casca de seção quase quadrada (superelipse): a pedra tem quina."""
    verts, faces, index = [], [], []
    closed = opening >= 180
    n = seg if closed else seg + 1
    for z, rx, ry, cy in rings:
        for i in range(n):
            a = math.radians(-opening + 2 * opening * i / seg)
            c, s = math.cos(a), math.sin(a)
            r = (abs(s) ** power + abs(c) ** power) ** (-1 / power)
            verts.append(Vector((s * r * rx, c * r * ry + cy, z)))
    for r in range(len(rings) - 1):
        for i in range(seg):
            a, b = r * n + i, r * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
            index.append(mi(r, i))
    obj = _piece(name, bone, verts, faces, mats, index, rig)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.026
    return obj


def _crack(name, bone, points, rig, mat, wide=0.011):
    m = _Mesh(lambda p: Vector(p))
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        side = (b - a).cross(Vector((0, 1, 0))).normalized() * wide
        m._add([tuple(a - side), tuple(a + side), tuple(b + side), tuple(b - side)], [(0, 1, 2, 3)], 0)
    _mesh_piece(name, bone, m, [mat], rig).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.03


def _eye_material():
    mat = bpy.data.materials.new("Vigia_olhos")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out, emit = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeEmission")
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    EYES[:] = [emit]
    return mat


def build(rig):
    PIECES.clear()
    for obj in list(bpy.data.objects):
        if obj.name.startswith(("Senu_Amuleto", "Senu_Bolsa", "Senu_Headband", "Senu_Hair", "Weapon_", "Ranger_Head_Eye", "Male_Ranger_Body_Belt", "Male_Ranger_Body")) and not obj.name == "Male_Ranger_Body":
            bpy.data.objects.remove(obj, do_unlink=True)
    stone, light, dark = _material("Vigia_pedra", STONE), _material("Vigia_pedra_luz", STONE_L), _material("Vigia_pedra_funda", STONE_D)
    gold, gold_d, crack = _material("Vigia_ouro", GOLD), _material("Vigia_ouro_fundo", GOLD_D), _material("Vigia_racha", CRACK)
    _cut(rig, stone)
    # Peito e ventre em bloco, com o peitoral mais claro.
    _shell("Vigia_Peito", "spine_03", ((1.53, 0.150, 0.110, 0.02), (1.47, 0.235, 0.150, 0.0), (1.34, 0.225, 0.158, 0.0), (1.24, 0.200, 0.148, 0.01)), [stone, light], lambda r, i: 1 if r == 1 and i in (0, 1, 2, 17, 18, 19) else 0, rig)
    _shell("Vigia_Ventre", "spine_02", ((1.26, 0.190, 0.140, 0.01), (1.06, 0.178, 0.136, 0.015)), [stone], lambda r, i: 0, rig)
    # Colar largo talhado, em três voltas.
    _shell("Vigia_Colar", "spine_03", ((1.560, 0.105, 0.100, 0.02), (1.525, 0.165, 0.135, 0.01), (1.480, 0.215, 0.168, 0.0), (1.425, 0.250, 0.182, -0.005)),
           [light, dark], lambda r, i: (0, 1, 0)[r] if r < 2 or i % 2 else 1, rig, power=2.1)
    # Saiote de pregas talhadas, o cinto e a ponta de ouro.
    _shell("Vigia_Cinto", "pelvis", ((1.10, 0.200, 0.158, 0.015), (1.02, 0.208, 0.166, 0.015)), [gold], lambda r, i: 0, rig)
    _shell("Vigia_Cinto_Fio", "pelvis", ((1.075, 0.212, 0.170, 0.015), (1.050, 0.214, 0.172, 0.015)), [gold_d], lambda r, i: 0, rig)
    _shell("Vigia_Saiote", "pelvis", ((1.03, 0.200, 0.158, 0.015), (0.86, 0.226, 0.186, 0.01), (0.70, 0.244, 0.208, 0.0)), [stone, dark, light], lambda r, i: (0, 1, 0, 2)[i % 4], rig, seg=24)
    m = _Mesh(lambda p: Vector(p))
    m.box((0, -0.212, 0.86), (0.050, 0.020, 0.170), 0)
    m.box((0, -0.236, 0.94), (0.026, 0.008, 0.050), 1)
    m.box((0, -0.236, 0.77), (0.026, 0.008, 0.050), 1)
    _mesh_piece("Vigia_Avental", "pelvis", m, [light, gold], rig)
    # Ombreiras e braceletes: blocos.
    for s, x in (("l", 1), ("r", -1)):
        b = rig.data.bones["upperarm_" + s]
        way = (b.tail_local - b.head_local).normalized()
        at = b.head_local
        m = _Mesh(lambda p: at + way * p[0] + way.orthogonal().normalized() * p[1] + way.cross(way.orthogonal().normalized()) * p[2])
        m.tube(-0.060, 0.120, 0.094, 0.100, 0, sides=8)
        m.tube(0.105, 0.135, 0.106, 0.106, 1, sides=8)
        _mesh_piece("Vigia_Ombro_" + s, "upperarm_" + s, m, [light, dark], rig)
        b = rig.data.bones["lowerarm_" + s]
        way2 = (b.tail_local - b.head_local).normalized()
        at2, span = b.head_local, (b.tail_local - b.head_local).length
        m = _Mesh(lambda p: at2 + way2 * p[0] + way2.orthogonal().normalized() * p[1] + way2.cross(way2.orthogonal().normalized()) * p[2])
        m.tube(span * 0.62, span * 0.95, 0.060, 0.056, 0, sides=8)
        m.tube(span * 0.70, span * 0.80, 0.065, 0.064, 1, sides=8)
        _mesh_piece("Vigia_Bracelete_" + s, "lowerarm_" + s, m, [light, gold_d], rig)
        # O pedestal partiu ao meio: cada pé leva a sua metade.
        foot = rig.data.bones["foot_" + s].head_local
        m = _Mesh(lambda p: Vector(p))
        m.box((foot.x + 0.018 * x, foot.y - 0.055, 0.020), (0.112, 0.190, 0.050), 0)
        m.box((foot.x + 0.018 * x, foot.y - 0.055, 0.074), (0.098, 0.172, 0.010), 1)
        _mesh_piece("Vigia_Pedestal_" + s, "foot_" + s, m, [dark, light], rig)
    # Nemes: coroa reta, faixa na testa, abas que descem até o peito, listras talhadas.
    _shell("Vigia_Nemes", "Head", ((1.845, 0.050, 0.060, 0.02), (1.842, 0.112, 0.118, 0.015), (1.790, 0.126, 0.136, 0.010), (1.735, 0.134, 0.142, 0.010)), [stone, light], lambda r, i: (i // 2) % 2, rig, seg=24)
    _shell("Vigia_Abas", "Head", ((1.745, 0.136, 0.144, 0.012), (1.660, 0.158, 0.146, 0.018), (1.575, 0.186, 0.146, 0.020), (1.490, 0.200, 0.140, 0.010)), [stone, light, dark], lambda r, i: 2 if r == 2 and i in (0, 23) else (i + r) % 2, rig, seg=24, opening=128)
    _shell("Vigia_Testeira", "Head", ((1.768, 0.136, 0.144, 0.010), (1.738, 0.138, 0.146, 0.010)), [gold], lambda r, i: 0, rig, seg=24)
    m = _Mesh(lambda p: Vector(p))
    m.box((0, -0.146, 1.790), (0.014, 0.018, 0.034), 0)                       # a naja da testa
    m.box((0, -0.118, 1.655), (0.078, 0.022, 0.090), 1)                       # o rosto, um bloco
    m.box((0, -0.144, 1.668), (0.014, 0.016, 0.030), 2)                       # nariz
    m.box((0, -0.142, 1.606), (0.036, 0.006, 0.006), 3)                       # boca
    m.box((0, -0.140, 1.540), (0.022, 0.022, 0.046), 1)                       # barba postiça
    _mesh_piece("Vigia_Rosto", "Head", m, [gold, light, stone, crack], rig)
    m = _Mesh(lambda p: Vector(p))
    for x in (-0.044, 0.044):
        m.box((x, -0.152, 1.676), (0.031, 0.014, 0.020), 0)
    _mesh_piece("Vigia_Olhos", "Head", m, [_eye_material()], rig)
    _crack("Vigia_Racha_1", "spine_03", ((0.095, -0.172, 1.44), (0.050, -0.178, 1.38), (0.082, -0.176, 1.33), (0.040, -0.170, 1.26)), rig, crack)
    _crack("Vigia_Racha_2", "spine_02", ((0.040, -0.160, 1.26), (0.070, -0.158, 1.18), (0.045, -0.156, 1.10)), rig, crack)
    _crack("Vigia_Racha_3", "pelvis", ((-0.130, -0.214, 0.92), (-0.100, -0.222, 0.84), (-0.140, -0.226, 0.76)), rig, crack)
    _crack("Vigia_Racha_4", "Head", ((0.060, -0.146, 1.640), (0.040, -0.146, 1.610), (0.062, -0.146, 1.585)), rig, crack, 0.007)
    for side, y in (("Vigia_Racha_5", 0.178),):
        _crack(side, "spine_03", ((-0.10, y, 1.46), (-0.03, y, 1.40), (-0.07, y, 1.32), (0.0, y - 0.01, 1.25)), rig, crack)
    # A lança: eixo +Z, a mão em z = 0.
    m = _Mesh(lambda p: Vector(p))
    m.tube(-1.02, 0.66, 0.024, 0.024, 0, sides=6, axis="z")
    for z in (-0.16, 0.14, 0.52):
        m.tube(z, z + 0.05, 0.034, 0.034, 1, sides=6, axis="z")
    m.tube(0.62, 0.70, 0.062, 0.050, 2, sides=6, axis="z")
    m._add([(-0.100, 0, 0.72), (0, 0.030, 0.70), (0.100, 0, 0.72), (0, -0.030, 0.70), (0, 0, 1.00)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], 2)
    _mesh_piece("Vigia_Lanca", None, m, [stone, dark, gold], rig)
    rig.scale = (SCALE,) * 3


def _fall(at, luck, q):
    """Onde o bloco está depois de `q` (0 a 1) da queda. Os de baixo cedem primeiro."""
    delay = 0.06 + 0.20 * min(1.0, at.z / 1.8) + 0.10 * luck.random()
    t = max(0.0, min(1.0, (q - delay) / max(0.05, 0.72 - delay)))
    way = Vector((at.x * 1.1 + luck.uniform(-0.28, 0.28), at.y * 1.1 + luck.uniform(-0.26, 0.26), 0))
    to = Vector((at.x + way.x * t, at.y + way.y * t, at.z + (0.085 + 0.05 * luck.random() - at.z) * t * t))
    axis = Vector((luck.uniform(-1, 1), luck.uniform(-1, 1), luck.uniform(-0.4, 0.4))).normalized()
    return Matrix.Translation(to) @ Matrix.Rotation(luck.uniform(0.9, 2.0) * t, 4, axis) @ Matrix.Translation(-at)


def pose(rig, k):
    P.update()
    for bone, axis, value in POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    _gaze(rig, 1.0)
    P.rotate_axis(rig, "Head", "pitch", k.get("cabeca", 0.0))
    for side, pole in (("r", (-0.6, 0.35, -0.6)), ("l", (0.6, 0.35, -0.6))):
        base = rig.pose.bones["upperarm_" + side].head
        _arm(rig, side, base + Vector(k[side]), pole)
    P.update()
    q = k.get("quebra", 0.0)
    for obj, bone, centre, luck in PIECES:
        luck.seed(obj.name)
        if bone:
            b = rig.pose.bones[bone]
            place = b.matrix @ b.bone.matrix_local.inverted()
            if bone == "Head":
                neck = Matrix.Translation(b.bone.head_local)
                place = place @ neck @ Matrix.Scale(HEAD, 4) @ neck.inverted()
        else:
            z = Vector(k["lanca"]).normalized()
            x = (Vector((1, 0, 0)) - z * z.x).normalized()
            place = Matrix((x, z.cross(x), z)).transposed().to_4x4()
            place.translation = _palm(rig, "r")
        if q > 0:
            place = _fall(place @ centre, luck, q) @ place
        obj.matrix_world = rig.matrix_world @ place
    off, on = Vector((0.42, 0.36, 0.24)), Vector(BEAM)
    glow = k.get("olhos", 0.0)
    colour = off.lerp(on, min(1.0, glow * 1.6)).lerp(Vector((0.93, 0.88, 1.0)), max(0.0, glow - 0.6) * 2.0)
    EYES[0].inputs["Color"].default_value = (*colour, 1)
    P.update()
