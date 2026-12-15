"""Figurinos dos inimigos comuns do Porto dos Esquecidos no rig do Senu (pipeline 3D+2D).

Identidade a partir do atlas do jogo (assets/sprites/port_enemies_v12.png, fontes em art/pixelorama/enemies_v12):
  guard   Guarda do porto: corpulento, couraça de couro com tachas e ombreira de bronze, turbante, khopesh.
  runner  Corredor: magro e agachado, capuz e capa curta esfarrapada roxo-acinzentada, duas adagas.
  lancer  Lanceiro: elmo de bronze sob capuz verde-petróleo escuro, capa até a canela, lança de bronze.
  keeper  Guardião: túnica longa e capuz cinza-azulado, cajado com gancho e incensário em brasa.

Escolha o tipo em KIND antes de R.reset_scene("porto"). Camadas como no Senu/Porteiro: capa em camada própria
(prefixo Porto_Manto), braços e arma por cima da capa nas vistas de costas.
"""
import math
import random

import bpy
from mathutils import Vector

import figurino_porteiro as FP
from figurino_porteiro import _Mesh, _material, _skinned

KIND = "guard"
CAPE_PREFIX = "Porto_Manto"
CAPE_IN_FRONT = {5, 6, 7}
ARM_PREFIXES = ("Male_Ranger_Arms", "Weapon_", "Porto_Arma")

# Por tipo: escala, tinta dos materiais do rig, cores e peças.
KINDS = {
    "guard": {
        "scale": 1.12, "head": 1.10,
        "tint": {"MI_Superhero_Male": (0.66, 0.46, 0.34), "MI_Regular_Male": (0.66, 0.46, 0.34),
                 "Senu_linho_clavi": (0.55, 0.38, 0.26), "Senu_linho_mangas": (0.50, 0.36, 0.26),
                 "Senu2D_linen_light": (0.40, 0.30, 0.22), "Senu_faixa_vinho": (0.45, 0.30, 0.22),
                 "Senu_couro_e_faixas": (0.55, 0.42, 0.32),
                 "Senu2D_band": (1.1, 1.3, 1.6), "Senu2D_band_shadow": (1.4, 2.6, 3.2)},
        "posture": {"clavicle_l": ("roll", 5), "clavicle_r": ("roll", -5)},
    },
    "runner": {
        "scale": 1.07, "head": 1.12,
        "tint": {"MI_Superhero_Male": (0.55, 0.40, 0.32), "MI_Regular_Male": (0.55, 0.40, 0.32),
                 "Senu_linho_clavi": (0.36, 0.30, 0.34), "Senu_linho_mangas": (0.34, 0.28, 0.30),
                 "Senu2D_linen_light": (0.32, 0.26, 0.28), "Senu_faixa_vinho": (0.40, 0.30, 0.34),
                 "Senu_couro_e_faixas": (0.45, 0.36, 0.32)},
        "cape": ((0.060, 0.042, 0.072), (0.028, 0.020, 0.034), 0.78),
        "hood": (0.075, 0.055, 0.090),
        "posture": {"spine_01": ("pitch", 4), "spine_02": ("pitch", 4), "neck_01": ("pitch", -6), "Head": ("pitch", -4)},
    },
    "lancer": {
        "scale": 1.12, "head": 1.10,
        "tint": {"MI_Superhero_Male": (0.62, 0.45, 0.34), "MI_Regular_Male": (0.62, 0.45, 0.34),
                 "Senu_linho_clavi": (0.40, 0.40, 0.36), "Senu_linho_mangas": (0.42, 0.36, 0.30),
                 "Senu2D_linen_light": (0.34, 0.30, 0.26), "Senu_faixa_vinho": (0.40, 0.32, 0.26),
                 "Senu_couro_e_faixas": (0.50, 0.40, 0.32)},
        "cape": ((0.016, 0.056, 0.060), (0.008, 0.026, 0.030), 0.36),
        "hood": (0.020, 0.066, 0.070),
        "posture": {"neck_01": ("pitch", -2)},
    },
    "keeper": {
        "scale": 1.05, "head": 1.10,
        "tint": {"MI_Superhero_Male": (0.50, 0.38, 0.32), "MI_Regular_Male": (0.50, 0.38, 0.32),
                 "Senu_linho_clavi": (0.30, 0.34, 0.36), "Senu_linho_mangas": (0.30, 0.32, 0.34),
                 "Senu2D_linen_light": (0.28, 0.30, 0.32), "Senu_faixa_vinho": (0.36, 0.30, 0.28),
                 "Senu_couro_e_faixas": (0.40, 0.34, 0.30)},
        "cape": ((0.030, 0.042, 0.048), (0.014, 0.020, 0.024), 0.14),
        "hood": (0.036, 0.050, 0.056),
        "robe": ((0.050, 0.062, 0.066), (0.026, 0.032, 0.036)),
        "posture": {"spine_02": ("pitch", 3), "spine_03": ("pitch", 3), "Head": ("pitch", -4)},
    },
}
TINT = {}
# Os clipes do glb já vêm encurvados para a frente (guarda de luta): endireita como o figurino do Senu
# (figurino_classico.POSTURE) e soma o ajuste de cada tipo.
BASE_POSTURE = (("spine_01", "pitch", -5), ("spine_02", "pitch", -8), ("spine_03", "pitch", -8), ("neck_01", "pitch", -6),
                ("Head", "pitch", -4))
LEATHER = (0.17, 0.095, 0.045)
LEATHER_D = (0.040, 0.022, 0.012)
BRONZE = (0.50, 0.27, 0.06)
BRONZE_D = (0.26, 0.12, 0.03)
WOOD = (0.13, 0.065, 0.028)
LINEN = (0.30, 0.22, 0.13)
EMBER = (1.0, 0.42, 0.10)


_EMBER_NODES = []


def _ember_material(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    _EMBER_NODES.append(emit)
    return mat


def set_glow(level):
    """Brasa do incensário do guardião: aviva na antecipação do golpe."""
    dim = Vector((0.36, 0.10, 0.03))
    col = dim.lerp(Vector(EMBER), max(0.0, min(1.0, level)))
    for node in _EMBER_NODES:
        node.inputs["Color"].default_value = (*col, 1)


def cfg():
    return KINDS[KIND]


# ------------------------------------------------------------------ peças

def _hood(rig, rgb, helmet=False):
    """Capuz: casca elipsoide em volta da cabeça, aberta na frente, caindo sobre os ombros."""
    seg, rows = 20, 7
    verts, weights, faces = [], [], []
    for r in range(rows):
        t = r / (rows - 1)
        polar = math.radians(8 + 112 * t)               # 0 topo .. 120° abaixo da orelha
        rx, ry, rz = 0.128 + 0.07 * t * t, 0.142 + 0.05 * t * t, 0.20
        z = 1.69 + math.cos(polar) * rz - 0.10 * t * t
        for i in range(seg + 1):
            # arco pelas costas: de -150° a +150° (0 = nuca); a frente fica aberta (rosto)
            open_deg = 125 if t > 0.25 else 178
            a = math.radians(-open_deg + 2 * open_deg * i / seg)
            s = math.sin(polar)
            x, y = math.sin(a) * rx * max(s, 0.25), math.cos(a) * ry * max(s, 0.25) + 0.01
            verts.append(Vector((x, y, z)))
            weights.append({"Head": 1.0} if t < 0.55 else {"Head": 0.5, "neck_01": 0.3, "spine_03": 0.2} if t < 0.85
                           else {"spine_03": 0.8, "neck_01": 0.2})
    for r in range(rows - 1):
        for i in range(seg):
            a = r * (seg + 1) + i
            faces.append((a, a + 1, a + 1 + seg + 1, a + seg + 1))
    mats = [_material("Porto_capuz", rgb)]
    obj = _skinned("Porto_Capuz", verts, faces, weights, rig, mats)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.018
    if helmet:
        m = _Mesh(lambda p: Vector(p))
        m.tube(1.74, 1.86, 0.118, 0.07, 0, sides=12, axis="z")      # calota de bronze sob o capuz
        m.box((0.0, -0.118, 1.70), (0.012, 0.010, 0.05), 0)        # nasal
        _skinned("Porto_Elmo", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [_material("Porto_bronze_elmo", BRONZE)], m.mi)


def _cuirass(rig):
    """Couraça de couro com tachas de bronze e ombreira no ombro da arma (guarda)."""
    seg = 16
    rings = ((1.50, 0.170, 0.135), (1.38, 0.205, 0.160), (1.24, 0.200, 0.150), (1.08, 0.190, 0.145))
    verts, weights, faces = [], [], []
    for r, (z, rx, ry) in enumerate(rings):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            verts.append(Vector((math.sin(a) * rx, -math.cos(a) * ry + 0.02, z)))
            weights.append({"spine_03": 1.0} if r < 2 else {"spine_02": 0.6, "spine_01": 0.4} if r == 2 else {"spine_01": 0.5, "pelvis": 0.5})
    for r in range(len(rings) - 1):
        for i in range(seg):
            a, b = r * seg + i, r * seg + (i + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    obj = _skinned("Porto_Couraca", verts, faces, weights, rig, [_material("Porto_couro", LEATHER)])
    obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.014
    m = _Mesh(lambda p: Vector(p))
    for z in (1.40, 1.26, 1.12):
        for a in (-40, 0, 40):
            t = math.radians(a)
            m.box((math.sin(t) * 0.20, -math.cos(t) * 0.16 + 0.01, z), (0.014, 0.010, 0.014), 0)
    _skinned("Porto_Tachas", m.v, m.f, [{"spine_03": 1.0}] * len(m.v), rig, [_material("Porto_tacha", BRONZE)], m.mi)
    # ombreira de bronze no ombro direito (braço da arma) e saiote de tiras de couro
    m = _Mesh(lambda p: Vector(p))
    m.cone((-0.23, 0.02, 1.56), (-0.27, 0.02, 1.40), 0.10, 0, sides=10, flare=0.2)
    _skinned("Male_Ranger_Arms_Ombreira", m.v, m.f, [{"upperarm_r": 0.7, "clavicle_r": 0.3}] * len(m.v), rig,
             [_material("Porto_ombreira", BRONZE)], m.mi)
    _kilt(rig, LINEN, 0.66, strips=True, dark=LEATHER_D)


def _kilt(rig, rgb, bottom, strips=False, dark=None, name="Porto_Saiote", follow=1.0):
    """Saiote/túnica do quadril até `bottom` (z); pesos misturam pélvis e coxas (`follow` < 1: barra segue menos as pernas)."""
    rng = random.Random(len(name) + int(bottom * 100))
    zs = [1.04, 0.94, (0.94 + bottom) / 2, bottom]
    seg = 18
    verts, weights, faces, mi = [], [], [], []
    for r, z in enumerate(zs):
        rx, ry = 0.17 + 0.02 * r, 0.14 + 0.02 * r
        for i in range(seg):
            a = 2 * math.pi * i / seg
            x, y = math.sin(a) * rx, -math.cos(a) * ry + 0.03
            zz = z + (rng.uniform(0.0, 0.08) * (i % 2 == 0) if r == len(zs) - 1 else 0.0)
            verts.append(Vector((x, y, zz)))
            side = "l" if x > 0 else "r"
            k = min(1.0, abs(x) / (rx * 0.55)) * (0.0, 0.45, 0.65, 0.75)[r] * follow
            weights.append({"pelvis": 1.0 - k, f"thigh_{side}": k})
    for r in range(len(zs) - 1):
        for i in range(seg):
            if strips and r == len(zs) - 2 and i % 3 == 2:
                continue                                    # vãos entre as tiras
            a, b = r * seg + i, r * seg + (i + 1) % seg
            faces.append((a, b, b + seg, a + seg))
            mi.append(1 if dark and r == len(zs) - 2 else 0)
    mats = [_material(name + "_m", rgb)] + ([_material(name + "_barra", dark)] if dark else [])
    obj = _skinned(name, verts, faces, weights, rig, mats, mi if dark else None)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012


def _turban(rig):
    """Turbante de linho sujo com a ponta caída atrás (guarda)."""
    m = _Mesh(lambda p: Vector(p))
    m.tube(1.77, 1.85, 0.104, 0.110, 0, sides=14, axis="z")
    m.tube(1.85, 1.90, 0.110, 0.07, 0, sides=14, axis="z")
    m.tube(1.775, 1.80, 0.112, 0.112, 1, sides=14, axis="z")
    _skinned("Porto_Turbante", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig,
             [_material("Porto_turbante", (0.045, 0.030, 0.022)), _material("Porto_turbante_faixa", LINEN)], m.mi)
    tail = [Vector((-0.04, 0.10, 1.76)), Vector((0.04, 0.10, 1.76)), Vector((-0.05, 0.17, 1.56)), Vector((0.03, 0.17, 1.54))]
    _skinned("Porto_Turbante_Ponta", tail, [(0, 1, 3, 2)], [{"Head": 0.6, "neck_01": 0.4}] * 4, rig,
             [_material("Porto_turbante_ponta", (0.045, 0.030, 0.022))]).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012


def _spear(rig):
    """Lança comum do lanceiro: haste de madeira, ponteira e lâmina em folha de bronze (sem brilho)."""
    m = _Mesh(lambda p: FP.spear_point(*p))
    m.tube(FP.BUTT_X, 1.16, 0.024, 0.022, 0)
    m.tube(-1.10, -1.02, 0.030, 0.030, 1)
    m.cone((FP.BUTT_X - 0.10, 0, 0), (FP.BUTT_X + 0.01, 0, 0), 0.028, 1)
    m.tube(1.10, 1.20, 0.032, 0.036, 1)
    m.blade(1.18, 1.78, 0.070, 0.018, 1, widest=0.3)
    _skinned("Porto_Arma_Lanca", m.v, m.f, [{"hand_r": 1.0}] * len(m.v), rig,
             [_material("Porto_madeira", WOOD), _material("Porto_bronze", BRONZE)], m.mi)


STAFF_FLIP = False


def _staff(rig, flip=False):
    """Cajado do guardião: haste nodosa, gancho de bronze no topo e incensário pendurado com brasa."""
    # Gancho na ponta da lança: em pé no spear_power (golpe/repouso). Na caminhada (spear_walk) a ponta vai
    # para baixo, então usa a cópia espelhada (gancho na outra ponta) para o gancho continuar em cima.
    sx = -1 if flip else 1
    m = _Mesh(lambda p: FP.spear_point(sx * p[0], p[1], p[2]))
    m.tube(FP.BUTT_X, 1.02, 0.026, 0.022, 0)
    for x in (-0.7, -0.1, 0.5):
        m.tube(x - 0.03, x + 0.03, 0.032, 0.032, 0)
    m.tube(0.98, 1.10, 0.030, 0.030, 1)
    m.ring(1.26, 0.17, 0.15, 0.022, 1, a0=180, a1=470, seg=16)          # gancho (cajado curvo)
    # corrente e incensário pendurados na ponta do gancho (caem para o lado do chão com o cajado em pé)
    m.tube(1.08, 1.26, 0.006, 0.006, 1, sides=4, y=0.17)
    m.cone((1.08, 0.17, 0), (0.98, 0.17, 0), 0.055, 1, flare=0.3)
    m.cone((0.94, 0.17, 0), (1.02, 0.17, 0), 0.050, 1, flare=0.1)
    m.box((0.99, 0.17, 0), (0.030, 0.030, 0.030), 2)
    if flip:   # o espelho inverte as faces
        m.f = [tuple(reversed(f)) for f in m.f]
    _skinned("Porto_Arma_Cajado" + ("_Inv" if flip else ""), m.v, m.f, [{"hand_r": 1.0}] * len(m.v), rig,
             [_material("Porto_cajado", WOOD), _material("Porto_gancho", BRONZE_D), _ember_material("Porto_brasa")], m.mi)


def _cape(rig, colors):
    import figurino_capa as FA
    import figurino_capa2 as F2
    import figurino_classico as FC
    rgb, dark, bottom = colors
    FA.CAPE_PREFIX = F2.CAPE_PREFIX = CAPE_PREFIX
    FC.CAPE_RGB, FC.TRIM_RGB = rgb, dark
    FA.CAPE_RGB = rgb
    F2.JOINT_Z = [1.44 - (1.44 - bottom) * i / F2.N_BONES for i in range(F2.N_BONES + 1)]
    F2._cape(rig)
    cape = bpy.data.objects[CAPE_PREFIX + "_Capa"]
    rng = random.Random(hash(KIND) & 0xFFFF)
    zs = sorted({round(v.co.z, 3) for v in cape.data.vertices})
    for v in cape.data.vertices:
        if round(v.co.z, 3) in zs[:3]:
            v.co.z += rng.choice((0.0, 0.0, 0.04, 0.09, 0.13))           # barra esfarrapada
    FA._collar(rig)
    bpy.data.objects["Senu_Xale"].name = "Porto_Xale"


def build(rig):
    global TINT
    c = cfg()
    TINT = dict(c["tint"])
    _EMBER_NODES.clear()
    remove = ["Senu_Amuleto_de_Hematita", "Senu_Bolsa_de_Escrita"]
    if KIND != "guard":
        remove += ["Senu_Headband_v3", "Senu_Headband_v3_Knot"]
    for obj in list(bpy.data.objects):
        if obj.name in remove or (KIND != "guard" and obj.name.startswith("Weapon_Khopesh")) \
                or (KIND != "runner" and obj.name.startswith("Weapon_Daggers")) or obj.name.startswith("Weapon_Spear"):
            bpy.data.objects.remove(obj, do_unlink=True)
    if KIND == "guard":
        _cuirass(rig)
        _turban(rig)
    else:
        _cape(rig, c["cape"])
        _hood(rig, c["hood"])
    if KIND == "runner":
        _kilt(rig, (0.05, 0.036, 0.05), 0.74, strips=True, name="Porto_Saiote")
    if KIND == "lancer":
        _kilt(rig, LEATHER, 0.70, strips=True, dark=LEATHER_D)
        _spear(rig)
    if KIND == "keeper":
        robe, robe_d = c["robe"]
        _kilt(rig, robe, 0.16, dark=robe_d, name="Porto_Tunica")
        _staff(rig)
        _staff(rig, flip=True)
    rig.scale = (c["scale"],) * 3


def set_layer(layer):
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        is_cape = obj.name.startswith(CAPE_PREFIX)
        is_arm = obj.name.startswith(ARM_PREFIXES)
        obj.hide_render = ((layer == "corpo" and is_cape) or (layer == "capa" and not is_cape)
                           or (layer == "bracos" and not is_arm))
        if obj.name.startswith("Porto_Arma_Cajado") and obj.name.endswith("_Inv") != STAFF_FLIP:
            obj.hide_render = True


def has_cape():
    return KIND != "guard"


def pose(rig, glow=0.5, grip=None, narrow=0.0, flip=0.0):
    import pose_ops as P
    global STAFF_FLIP
    STAFF_FLIP = flip > 0.5
    set_layer("tudo")
    rig.pose.bones["Head"].scale = (cfg()["head"],) * 3
    P.update()
    for bone, axis, value in BASE_POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    for bone, (axis, value) in cfg()["posture"].items():
        P.rotate_axis(rig, bone, axis, value)
    if narrow:
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {s: ((pelvis.x - leg["ankle"].x) * narrow, (pelvis.y - leg["ankle"].y) * narrow * 0.5, 0.0)
                for s, leg in legs.items()}
        P.solve_legs(rig, legs, lift)
    if grip is not None and KIND in ("lancer", "keeper"):
        FP.two_hand(rig, grip)
    set_glow(glow)


def pose_cape(rig, state):
    if has_cape():
        import figurino_capa2 as F2
        F2.pose_cape(rig, state)
