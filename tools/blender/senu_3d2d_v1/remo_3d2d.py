"""Senu 3D+2D remando no barco (14/12/2026; capa v4, pés dentro do casco e cabeça erguida em 01/01/2027).

Senu sentado de costas para a proa (como o remador do barco antigo), dois remos 3D presos aos toletes do casco,
16 direções do barco (as mesmas do casco `boat_v4`). Clipes:
  parado (4 quadros, respiração, pás pousadas na água), remar (8 fases: pegada, puxada, saída, volta),
  virar_estibordo (rema só o remo de bombordo, o outro segura a água) e virar_bombordo (o contrário).

Camadas por quadro, montadas no jogo nesta ordem (scripts/world/senu_remo_view.gd):
  1. fundo do casco (camada 1 de art/pixelorama/sea_v4/boat_v4.pxo, sem Senu nem remos);
  2. "base": Senu (capa v4, profundidade real) + remos, com o corpo recortado pelo fundo do casco;
  3. borda próxima do casco (camada 4 do .pxo);
  4. "fora": trecho externo do remo do lado da câmera, que passa por cima da borda.
O casco continua sendo a arte do Pixelorama; só Senu e remos são novos. Os toletes e o assento caem nos mesmos
pixels do casco: o casco projeta o chão com metade da altura (y * 0,5), então as âncoras são convertidas para o
mundo do Blender por direção (X = sx / 25,5 m, Y = -(u·sen + v·cos) / 36 m, Z = z / 18 m).

Uso: blender --background --factory-startup --python render_senu_3d2d.py -- --paleta v2 --remo [--dirs 0,1,...] [--previa]
"""
import json
import math
import time
import zipfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

HULL_PXO = "art/pixelorama/sea_v4/boat_v4.pxo"
# Casco com textura que o jogo desenha (casco.py --textura): é por ele que Senu é recortado.
HULL_TEX = "qa/objetos_3d/casco_v3"
HULL_CELL, HULL_PIVOT = (128, 96), (64, 64)
TILE, PIVOT = (128, 112), (64, 80)        # mesma origem do casco (+16 px de folga em cima para a cabeça)
DIRS = 16
PX_X, PX_DEPTH, PX_Z = 25.5, 36.0, 18.03  # px por metro: horizontal, profundidade do casco (y·0,5), altura

# Âncoras no casco v4 (unidades do casco = px): assento e toletes.
SEAT = (3.0, 0.0, 7.0)
LOCK_U, LOCK_V, LOCK_Z = -2.0, 13.0, 8.5
# Remo (metros): punho para dentro do tolete e trecho de fora até a ponta da pá.
L_IN, L_OUT, BLADE = 0.40, 0.92, 0.30

# Fases da remada (u = 0..8): varrida alfa (+ = pá para a proa), mergulho beta (+ = pá para baixo), tronco.
# 0 pegada, 1-3 puxada, 4 saída, 5-7 volta com as mãos baixas (pá no ar).
STROKE = [
    (34, 17, 17), (24, 22, 12), (6, 23, 3), (-14, 21, -7),
    (-26, 9, -13), (-18, -3, -7), (0, -5, 3), (20, -2, 12),
]
HOLD = (2, 19, 0)             # remo que segura a água na virada
REST = (-6, 9, 1)             # pás pousadas, parado
HEAD_UP = 20.0                # graus: a câmera é alta e, de frente, só se via o cabelo
FEET = (0.11, 0.42, 0.36)     # pés: afastamento, à frente e abaixo do quadril (m); cabem na popa estreita
FLOOR, CAPE_SIDE = 0.42, 0.33 # fundo do barco abaixo da pélvis e meia largura livre para o pano (m)

CLIPS = {
    "parado": {"loop": True, "frames": [(0.0, 7), (1.0, 6), (2.0, 7), (3.0, 6)]},
    "remar": {"loop": True, "frames": [(float(i), 3) for i in range(8)]},
    "virar_estibordo": {"loop": True, "frames": [(float(i), 3) for i in range(8)]},
    "virar_bombordo": {"loop": True, "frames": [(float(i), 3) for i in range(8)]},
}
ORDER = ["parado", "remar", "virar_estibordo", "virar_bombordo"]
PRED = {"remar": ["parado", "virar_estibordo", "virar_bombordo"], "parado": ["remar"],
        "virar_estibordo": ["remar"], "virar_bombordo": ["remar"]}


def _lerp_cycle(table, u):
    """Catmull-Rom periódico: a remada não tem cantos."""
    n = len(table)
    i = int(math.floor(u)) % n
    f = u - math.floor(u)
    p0, p1, p2, p3 = (table[(i + k) % n] for k in (-1, 0, 1, 2))
    return tuple(0.5 * ((2 * b) + (-a + c) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (-a + 3 * b - 3 * c + d) * f ** 3)
                 for a, b, c, d in zip(p0, p1, p2, p3))


def oar_params(clip, u):
    """(alfa, beta) de cada lado (+1 estibordo, -1 bombordo), inclinação do tronco e torção."""
    if clip == "parado":
        breath = math.sin(u / 4.0 * math.tau)
        a, b, lean = REST
        return {1: (a, b), -1: (a, b)}, lean + 2.0 * breath, 0.0
    stroke = _lerp_cycle(STROKE, u)
    if clip == "remar":
        return {1: stroke[:2], -1: stroke[:2]}, stroke[2], 0.0
    # virar_estibordo: rema o remo de bombordo (-1), estibordo segura; o tronco gira para o lado que puxa.
    pull = -1 if clip == "virar_estibordo" else 1
    params = {pull: stroke[:2], -pull: HOLD[:2]}
    return params, stroke[2] * 0.7, 9.0 * pull * (0.6 + 0.4 * math.sin(u / 8.0 * math.tau))


# ------------------------------------------------------------------ casco (camadas do Pixelorama)

def hull_layers(root):
    """{direção: (fundo, borda)} em float RGBA (y para baixo), da tag parado (quadro 0) de cada direção."""
    out = {}
    with zipfile.ZipFile(root / HULL_PXO) as z:
        for d in range(DIRS):
            frame = d * 10 + 1
            imgs = []
            for layer in (1, 4):
                raw = np.frombuffer(z.read(f"image_data/frames/{frame}/layer_{layer}"), np.uint8)
                imgs.append(raw.reshape(HULL_CELL[1], HULL_CELL[0], 4).astype(np.float32) / 255.0)
            out[d] = tuple(imgs)
    return out


def hull_tex(root):
    """{direção: (fundo, borda)} do casco com textura, do mesmo jeito que hull_layers."""
    out = {}
    for d in range(DIRS):
        imgs = []
        for key in ("fundo", "borda"):
            img = bpy.data.images.load(str(root / HULL_TEX / f"{key}_{d:02d}.png"), check_existing=False)
            w, h = img.size
            imgs.append(np.array(img.pixels[:], np.float32).reshape(h, w, 4)[::-1].copy())
            bpy.data.images.remove(img)
        out[d] = tuple(imgs)
    return out


def prender_pano():
    """O pano da capa4 também respeita o barco: pousa no fundo e não atravessa o costado."""
    import figurino_capa4 as F4
    passo = F4._Pano.passo

    def dentro(self, x, v, alvo, seg, raio):
        y, _ = passo(self, x, v, alvo, seg, raio)
        solto = ~self.preso
        y[solto, 2] = np.maximum(y[solto, 2], seg[0, 0, 2] - FLOOR)
        y[solto, 0] = np.clip(y[solto, 0], -CAPE_SIDE, CAPE_SIDE)
        return y, (y - x) * 0.90
    F4._Pano.passo = dentro


def hull_screen(d, u, v, z):
    th = d * math.tau / DIRS
    c, s = math.cos(th), math.sin(th)
    return u * c - v * s, (u * s + v * c) * 0.5 - z


def anchor_world(d, u, v, z):
    """Ponto do casco (u proa, v estibordo, z altura, em px) no mundo do Blender, no mesmo pixel."""
    th = d * math.tau / DIRS
    c, s = math.cos(th), math.sin(th)
    return Vector(((u * c - v * s) / PX_X, -(u * s + v * c) / PX_DEPTH, z / PX_Z))


def boat_axes(d):
    th = d * math.tau / DIRS
    bow = Vector((math.cos(th) / PX_X, -math.sin(th) / PX_DEPTH, 0)).normalized()
    stbd = Vector((bow.y, -bow.x, 0))
    return bow, stbd


# ------------------------------------------------------------------ remos

def _box(bm, center, size, axes):
    import bmesh
    hx, hy, hz = (v / 2 for v in size)
    ex, ey, ez = axes
    verts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                verts.append(bm.verts.new(center + ex * hx * sx + ey * hy * sy + ez * hz * sz))
    idx = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    for f in idx:
        bm.faces.new([verts[i] for i in f])


def _oar_part(name, start, end, radius, blade, mats):
    """Haste ao longo de +X local (origem no tolete); com pá no fim se blade."""
    import bmesh
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    seg = 6
    rings = []
    for x in (start, end):
        ring = []
        for k in range(seg):
            a = k * math.tau / seg
            ring.append(bm.verts.new((x, math.cos(a) * radius, math.sin(a) * radius)))
        rings.append(ring)
    for k in range(seg):
        bm.faces.new([rings[0][k], rings[0][(k + 1) % seg], rings[1][(k + 1) % seg], rings[1][k]])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    if blade:
        _box(bm, Vector((end - BLADE / 2, 0, 0)), (BLADE, 0.11, 0.018),
             (Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))))
    if start < 0:       # punho mais grosso
        _box(bm, Vector((start + 0.06, 0, 0)), (0.12, 0.05, 0.05), (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    if blade:
        for poly in obj.data.polygons:
            poly.material_index = 1 if poly.center.x > end - BLADE - 0.01 else 0
    return obj


def build_oars():
    from figurino_nilo import _material
    wood = _material("Remo_madeira", (0.30, 0.19, 0.085))
    blade = _material("Remo_pa", (0.22, 0.14, 0.065))
    oars = {}
    for side, key in ((1, "estibordo"), (-1, "bombordo")):
        oars[side] = {"dentro": _oar_part(f"Remo_dentro_{key}", -L_IN, 0.0, 0.027, False, [wood]),
                      "fora": _oar_part(f"Remo_fora_{key}", 0.0, L_OUT, 0.026, True, [wood, blade])}
    return oars


def oar_dir(d, side, alpha, beta):
    bow, stbd = boat_axes(d)
    a, b = math.radians(alpha), math.radians(beta)
    return (bow * (math.sin(a) * math.cos(b)) + stbd * (side * math.cos(a) * math.cos(b))
            + Vector((0, 0, -math.sin(b)))).normalized()


def place_oar(objs, lock, direction):
    x = direction
    y = Vector((0, 0, 1)).cross(x)
    if y.length < 1e-4:
        y = Vector((0, 1, 0))
    y.normalize()
    z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = lock
    for o in objs.values():
        o.matrix_world = m


# ------------------------------------------------------------------ pose sentada

def _two_bone(rig, upper, lower, end_bone, target, pole):
    import pose_ops as P
    pb = rig.pose.bones
    a = pb[upper].head.copy()
    l1 = (pb[lower].head - a).length
    l2 = (pb[end_bone].head - pb[lower].head).length
    span = target - a
    dist = min(span.length, (l1 + l2) * 0.995)
    axis = span.normalized()
    pole = pole - axis * pole.dot(axis)
    if pole.length < 1e-5:
        pole = Vector((0, 0, 1)) - axis * axis.z
    pole.normalize()
    x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - x * x, 0.0))
    mid = a + axis * x + pole * h
    P.aim(rig, upper, pb[lower].head.copy(), mid)
    P.aim(rig, lower, pb[end_bone].head.copy(), a + axis * dist)


def _endireitar(rig):
    """Tira a torção da guarda de combate (clipe idle): quadril, ombros e rosto de frente para a popa, tronco no eixo."""
    import pose_ops as P
    pb = rig.pose.bones

    def giro(a, b):
        v = pb[a].head - pb[b].head
        return math.degrees(math.atan2(v.y, v.x))
    P.rotate_axis(rig, "pelvis", "twist", -giro("thigh_l", "thigh_r"))
    ombros = giro("upperarm_l", "upperarm_r")
    for bone in P.SPINE:
        P.rotate_axis(rig, bone, "twist", -ombros / 3.0)
    v = pb["neck_01"].head - pb["spine_01"].head
    P.rotate_axis(rig, "spine_01", "roll", math.degrees(math.atan2(v.x, v.z)))
    head = pb["Head"]
    olhar = (head.matrix.to_3x3() @ rig.data.bones["Head"].matrix_local.to_3x3().inverted()) @ Vector((0, -1, 0))
    P.rotate_axis(rig, "neck_01", "twist", -math.degrees(math.atan2(olhar.x, -olhar.y)))


def pose_rower(R, rig, d, clip, u, cape_state):
    """Posa o Senu sentado e os remos para a direção d do barco e a fase u do clipe."""
    import figurino_capa3 as F3
    import figurino_capa4 as F4
    import figurino_classico as FC
    import pose_ops as P
    scene = bpy.context.scene
    base = R.sample_clip(scene, rig, "idle", 0.4)
    R.apply_pose(rig, base)
    rig.rotation_mode = "XYZ"
    rig.rotation_euler = (0.0, 0.0, 0.0)
    rig.location = (0.0, 0.0, 0.0)
    P.update()
    _endireitar(rig)
    rig.pose.bones["Head"].scale = (FC.HEAD_SCALE,) * 3
    P.update()
    for bone, (axis, value) in F3.FA.POSTURE.items():
        P.rotate_axis(rig, bone, axis, value)
    P.translate(rig, "upperarm_l", (FC.SHOULDER_OUT, 0, 0.005))
    P.translate(rig, "upperarm_r", (-FC.SHOULDER_OUT, 0, 0.005))
    params, lean, twist = oar_params(clip, u)
    # Pernas: sentado no banco, pés no fundo do barco à frente (frente do Senu = -Y da armadura).
    pb = rig.pose.bones
    feet = {}
    for s, x in (("l", FEET[0]), ("r", -FEET[0])):
        hip = pb["thigh_" + s].head
        feet[s] = (pb["foot_" + s].matrix.to_quaternion().normalized(),
                   Vector((x, hip.y - FEET[1], hip.z - FEET[2])))
    for s, (rot, target) in feet.items():
        _two_bone(rig, "thigh_" + s, "calf_" + s, "foot_" + s, target, Vector((0.25 if s == "l" else -0.25, -1, 1)))
        cur = pb["foot_" + s].matrix.to_quaternion().normalized()
        P.rotate(rig, "foot_" + s, rot @ cur.inverted())
    # Tronco: inclina na remada; torção na virada; cabeça devolve parte (olhar no horizonte).
    for bone in P.SPINE:
        P.rotate_axis(rig, bone, "pitch", lean / 3.0)
        if twist:
            P.rotate_axis(rig, bone, "twist", twist / 3.0)
    P.rotate_axis(rig, "neck_01", "pitch", -lean * 0.6 - HEAD_UP)
    # Lugar do corpo: pélvis 0,10 m acima do banco, de frente para a popa.
    bow, _ = boat_axes(d)
    face = -bow
    rig.rotation_euler = (0.0, 0.0, math.atan2(face.x, -face.y))
    P.update()
    seat = anchor_world(d, *SEAT)
    pelvis_w = rig.matrix_world @ pb["pelvis"].head
    rig.location = Vector(rig.location) + (seat + Vector((0, 0, 0.10)) - pelvis_w)
    P.update()
    inv = rig.matrix_world.inverted()
    # Remos e mãos: mão direita do Senu no remo de bombordo (ele olha para a popa).
    grips = {}
    for side in (1, -1):
        lock = anchor_world(d, LOCK_U, side * LOCK_V, LOCK_Z)
        alpha, beta = params[side]
        od = oar_dir(d, side, alpha, beta)
        place_oar(OARS[side], lock, od)
        grips[side] = lock - od * (L_IN - 0.06)
    for side, s in ((1, "l"), (-1, "r")):
        grip = inv @ grips[side]
        shoulder = pb["upperarm_" + s].head
        wrist = grip + (shoulder - grip).normalized() * 0.07
        out = 1 if s == "l" else -1
        _two_bone(rig, "upperarm_" + s, "lowerarm_" + s, "hand_" + s, wrist, Vector((out * 1.0, 0.7, -0.6)))
    # Capa: pousa no banco atrás (não atravessa o assento).
    F3.PISO_Z = pb["pelvis"].head.z - FLOOR
    F3.pose_cape(rig, cape_state)
    F3.FA.pose_ribbons(rig, cape_state[:4] if cape_state else (F3.BASE_ANGLE, 0.0, F3.BASE_ANGLE, 0.0))
    if cape_state is not None and len(cape_state) > 9:
        mesh = bpy.data.objects[F4.MALHA].data
        mesh.vertices.foreach_set("co", cape_state[9].astype(np.float32).ravel())
        mesh.update()
    P.update()
    return grips


OARS = {}


def senu_dir8(d):
    """Direção de 8 do Senu (para a regra da capa): ele olha para a popa."""
    th = d * math.tau / DIRS + math.pi
    sx, sy = math.cos(th), math.sin(th) * 0.5
    return int(round(math.atan2(sy, sx) / (math.pi / 4))) % 8


def near_side(d):
    """Lado do barco (+1 estibordo, -1 bombordo) mais perto da câmera."""
    _, stbd = boat_axes(d)
    return 1 if stbd.y < 0 else -1


# ------------------------------------------------------------------ render

def _set_visible(names_pred):
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.hide_render = not names_pred(obj.name)


def render_cel(RS, scene, rig, d, clip, u, cape_state, hull):
    import figurino_capa4 as F4
    R = RS.R
    pose_rower(R, rig, d, clip, u, cape_state)
    oar_names = {o.name for objs in OARS.values() for o in objs.values()}
    is_oar = lambda n: n in oar_names
    near_out = OARS[near_side(d)]["fora"].name
    # Senu sem remos: a capa4 não entra no corpo, então vale a profundidade real
    camada = F4.set_layer

    def sem_remos(layer, sem_bolsa=False):
        camada(layer, sem_bolsa)
        for n in oar_names:
            bpy.data.objects[n].hide_render = True
    F4.set_layer = sem_remos
    senu = RS.compor_real(scene, F4.bolsa_embaixo(rig))
    F4.set_layer = camada
    _set_visible(lambda n: is_oar(n) and n != near_out)
    oars = R.pixel_pass(R.render_rgba(scene, RS.SCRATCH))
    _set_visible(lambda n: n == near_out)
    fora = R.pixel_pass(R.render_rgba(scene, RS.SCRATCH))
    F4.set_layer("tudo")
    all_raw = R.render_rgba(scene, RS.SCRATCH)
    # Corpo recortado pelo fundo do casco (pés e capa ficam dentro do barco, nunca na água).
    fundo, borda = hull[d]
    mask = np.zeros(TILE[::-1], bool)
    oy = PIVOT[1] - HULL_PIVOT[1]
    hull_a = (fundo[..., 3] > 0) | (borda[..., 3] > 0)
    mask[oy:oy + HULL_CELL[1], :] = hull_a
    pelvis_y = PIVOT[1] + int(round(hull_screen(d, *SEAT)[1])) - 2
    for x in range(TILE[0]):
        ys = np.nonzero(mask[:, x])[0]
        floor = ys.max() - 1 if len(ys) else pelvis_y
        senu[max(pelvis_y, floor):, x] = 0.0
    abaixo = np.zeros_like(mask)
    abaixo[pelvis_y:] = True
    senu[abaixo & ~mask] = 0.0          # abaixo do banco, só dentro do casco
    # Remo x Senu pela profundidade real (mão por cima do punho, remo por trás do braço etc.)
    both = (senu[..., 3] > 0) & (oars[..., 3] > 0)
    oar_front = both & (np.abs(all_raw[..., :3] - oars[..., :3]).sum(-1) < np.abs(all_raw[..., :3] - senu[..., :3]).sum(-1))
    base = np.where(senu[..., 3:4] > 0, senu, oars)
    base[oar_front] = oars[oar_front]
    return base, fora


def build(RS, dirs=None, preview=False, rapido=False):
    """RS: o módulo render_senu_3d2d (R, SCRATCH, compor_profundidade, ROOT...)."""
    import figurino_capa3 as F3
    import figurino_capa4 as F4
    R = RS.R
    root = RS.ROOT
    R.TILE, R.PIVOT = TILE, PIVOT
    scene, rig = R.reset_scene("capa4")
    for obj in list(bpy.data.objects):
        if obj.name.startswith("Weapon_"):
            bpy.data.objects.remove(obj, do_unlink=True)
    OARS.clear()
    OARS.update(build_oars())
    R._toon_materials({})
    if rapido:
        import passos_3d2d
        passos_3d2d.rapido(scene)      # Cycles, para máquina sem placa de vídeo
    antigo, hull = hull_layers(root), hull_tex(root)
    prender_pano()
    dirs = list(range(DIRS)) if dirs is None else dirs
    # Sinais da capa e molas (mesmas da capa v3; o pano é da capa4; o clipe "parado" é o repouso).
    F3.FA.PRED.update(PRED)

    def pose_fn(name, u):
        pose_rower(R, rig, 4, name, u, None)
    F4.preparar_sinais(CLIPS, pose_fn, rig, rest=("parado", 0.0))
    states, _ = F4.simular_todos(CLIPS, lambda n, u: oar_params(n, u)[2])
    out_dir = RS.OUT_DIR
    qa = root / "qa/senu_campanha/remo"
    qa.mkdir(parents=True, exist_ok=True)
    cels, manifest = [], {"versao": "senu_3d2d_v1_remo", "fps": 24, "tile": list(TILE), "pivo": list(PIVOT),
                          "direcoes": DIRS, "casco_pivo": list(HULL_PIVOT),
                          "fonte_casco": HULL_PXO + " (camadas 1 e 4, quadro parado de cada direção)",
                          "nota": "Senu olha para a popa; direção = boat_v4 (sea_boat.direction())",
                          "clipes": {}, "casco": {"fundo": {}, "borda": {}}}
    started = time.time()
    for d in dirs:
        for key, img in zip(("fundo", "borda"), antigo[d]):
            cels.append(img)
            manifest["casco"][key][str(d)] = len(cels) - 1
    for name in ORDER:
        clip = CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        info = manifest["clipes"].setdefault(name, {"loop": clip["loop"], "ticks": [f[1] for f in frames],
                                                     "direcoes": {}, "fora": {}})
        for d in dirs:
            rects, fora_rects = [], []
            for fr, st in zip(frames, states[name]):
                base, fora = render_cel(RS, scene, rig, d, name, fr[0], st, hull)
                if preview:
                    COMPOSTOS.setdefault((name, d), []).append(compose(hull[d], base, fora))
                cels.append(base)
                rects.append(len(cels) - 1)
                if fora[..., 3].any():
                    cels.append(fora)
                    fora_rects.append(len(cels) - 1)
                else:
                    fora_rects.append(-1)
            info["direcoes"][str(d)] = rects
            info["fora"][str(d)] = fora_rects
            print(f"REMO {name} dir {d} ({time.time() - started:.0f}s)")
    _pack(R, cels, manifest, out_dir, qa, preview)
    if preview or "--gif" in __import__("sys").argv:
        folha(R, RS, dirs, qa)


COMPOSTOS = {}


def compose(hull_pair, base, fora):
    """Como o jogo desenha: fundo do casco, base (Senu + remos), borda, trecho de fora do remo próximo."""
    out = np.zeros((TILE[1], TILE[0], 4), np.float32)
    oy = PIVOT[1] - HULL_PIVOT[1]
    for layer in (("casco", hull_pair[0]), ("base", base), ("casco", hull_pair[1]), ("base", fora)):
        img = layer[1]
        if layer[0] == "casco":
            full = np.zeros_like(out)
            full[oy:oy + HULL_CELL[1]] = img
            img = full
        a = img[..., 3:4]
        out = img * a + out * (1 - a)
    return out


def folha(R, RS, dirs, qa):
    """Folha (linhas = direções, colunas = quadros de remar + virar) e GIF de remada nas direções pares."""
    import sys
    sys.path.insert(0, str(RS.ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    water = (0.16, 0.30, 0.31)
    rows = []
    for d in dirs:
        cells = COMPOSTOS.get(("remar", d), []) + COMPOSTOS.get(("virar_estibordo", d), [])[:4] + COMPOSTOS.get(("parado", d), [])[:1]
        if cells:
            rows.append(np.concatenate([c[8:104, 8:120] for c in cells], axis=1))
    if rows:
        R.save_png(RS._sheet(rows, water, 3), qa / "remo_direcoes.png")
    gif_dirs = [d for d in dirs if d % 2 == 0][:8] or dirs[:8]
    frames = []
    for i in range(8 * 3):
        clip = "remar" if i < 16 else "virar_estibordo"
        k = i % 8
        cells = [COMPOSTOS[(clip, d)][k][8:104, 8:120] for d in gif_dirs if (clip, d) in COMPOSTOS]
        if not cells:
            continue
        half = (len(cells) + 1) // 2
        top = np.concatenate(cells[:half], axis=1)
        bot = np.concatenate(cells[half:] + [np.zeros_like(cells[0])] * (half - len(cells[half:])), axis=1)
        frames.append(RS._gif_rgb(np.concatenate([top, bot], axis=0).repeat(3, 0).repeat(3, 1), water))
    if frames:
        G.write_gif(frames, qa / "remo_8_direcoes_3x.gif", [12] * len(frames))
    print(f"FOLHA_OK {len(rows)} linhas")


def _pack(R, cels, manifest, out_dir, qa, preview):
    """Recorta cada célula, empacota em prateleiras e troca índices por [x, y, w, h, ox, oy] (ox/oy: canto - pivô)."""
    rects = []
    for img in cels:
        rect = R.used_rect(img)
        rects.append(rect or (0, 0, 1, 1))
    width, cursor, shelf, places = 2048, [1, 1], 0, []
    for (x, y, w, h) in rects:
        if cursor[0] + w + 1 > width:
            cursor = [1, cursor[1] + shelf + 1]
            shelf = 0
        places.append(tuple(cursor))
        cursor[0] += w + 1
        shelf = max(shelf, h)
    height = cursor[1] + shelf + 1
    atlas = np.zeros((height, width, 4), np.float32)
    for img, (x, y, w, h), (px, py) in zip(cels, rects, places):
        atlas[py:py + h, px:px + w] = img[y:y + h, x:x + w]

    def entry(i, pivot):
        if i < 0:
            return []
        x, y, w, h = rects[i]
        return [places[i][0], places[i][1], w, h, x - pivot[0], y - pivot[1]]
    for key in ("fundo", "borda"):
        manifest["casco"][key] = {d: entry(i, HULL_PIVOT) for d, i in manifest["casco"][key].items()}
    for info in manifest["clipes"].values():
        for k in ("direcoes", "fora"):
            info[k] = {d: [entry(i, PIVOT) for i in idx] for d, idx in info[k].items()}
    name = "senu_3d2d_v1_remo" + ("_previa" if preview else "")
    target = (qa if preview else out_dir)
    R.save_png(atlas, target / (name + ".png"))
    (target / (name + ".json")).write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"REMO_OK {len(cels)} células {width}x{height} -> {target / name}")
