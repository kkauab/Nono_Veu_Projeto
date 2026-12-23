"""Moradores e NPCs nomeados do Porto no rig do Senu (pipeline 3D+2D): um figurino paramétrico por pessoa.

Identidade tirada dos sprites do jogo (assets/world/townsfolk_v3*.png, interiors_v4.png, ankhet_v3.png):
roupa (saiote curto, túnica, vestido longo, avental, faixa, xale/capa), cabeça (toucado azul, lenço, turbante,
capuz, elmo, cabelo, careca, barba), objeto na mão (cajado, lança, rolo) e cores da paleta do Porto.
Escolha a pessoa em WHO antes de R.reset_scene("morador").
"""
import math
import random

import bpy
from mathutils import Vector

import figurino_porto as FPo
from figurino_porteiro import _Mesh, _material, _skinned
import figurino_porteiro as FP

WHO = "estivador"
CAPE_PREFIX = "Morador_Manto"
CAPE_IN_FRONT = {5, 6, 7}
ARM_PREFIXES = ("Male_Ranger_Arms", "Morador_Arma")

# Paleta (linear) próxima dos sprites v3
WHITE = (0.62, 0.55, 0.42)
CREAM = (0.50, 0.40, 0.25)
BLUE = (0.020, 0.090, 0.150)
TEAL = (0.018, 0.120, 0.120)
GREEN = (0.090, 0.130, 0.060)
SAGE = (0.150, 0.170, 0.110)
BROWN = (0.180, 0.090, 0.040)
OCHRE = (0.420, 0.220, 0.060)
DARK = (0.030, 0.025, 0.022)
GREY = (0.200, 0.190, 0.170)
WOOD = (0.13, 0.065, 0.028)
BRONZE = (0.50, 0.27, 0.06)

SKIN = {"dark": (0.60, 0.40, 0.28), "mid": (0.78, 0.55, 0.40), "light": (0.92, 0.70, 0.52)}

# Cada pessoa: pele, torso (None = peito nu), pernas, roupa, cabeça, extras.
LEATHER = (0.16, 0.085, 0.035)
PEOPLE = {
    # moradores (townsfolk_v3) ------------------------------------------------------------
    "estivador": {"skin": "dark", "torso": None, "kilt": (WHITE, 0.66), "head": ("toucado", BLUE), "scale": 1.04, "build": 1.05},
    "carregador": {"skin": "mid", "torso": WHITE, "kilt": (OCHRE, 0.74), "head": ("turbante", CREAM), "pano": WHITE},
    "peixeira": {"skin": "mid", "torso": BLUE, "dress": (BLUE, WHITE), "head": ("lenco", WHITE), "female": True},
    "mercador": {"skin": "mid", "torso": BROWN, "dress": (BROWN, OCHRE), "head": ("turbante", WHITE), "beard": GREY, "build": 1.04},
    "marinheiro": {"skin": "mid", "torso": WHITE, "kilt": (WHITE, 0.66), "head": ("toucado", BLUE), "sash": BLUE},
    "remador": {"fish": True, "skin": "dark", "torso": None, "kilt": (WHITE, 0.72), "head": ("cabelo", DARK), "scale": 0.98, "build": 0.94},
    "escriba": {"skin": "mid", "torso": WHITE, "dress": (WHITE, CREAM), "head": ("careca", None), "sash": BLUE, "prop": "rolo"},
    "peregrina": {"skin": "mid", "torso": CREAM, "dress": (CREAM, BLUE), "head": ("lenco", CREAM), "female": True, "shawl": BLUE},
    "velho": {"oud": True, "skin": "mid", "torso": SAGE, "dress": (SAGE, GREY), "head": ("capuz", SAGE), "beard": (0.55, 0.52, 0.48),
              "cape": (SAGE, GREY, 0.40), "prop": "cajado", "posture": {"spine_02": ("pitch", 10), "spine_03": ("pitch", 8)}},
    "aguadeira": {"skin": "mid", "torso": CREAM, "dress": (CREAM, WHITE), "head": ("cabelo_longo", DARK), "female": True},
    "padeira": {"skin": "mid", "torso": GREEN, "dress": (GREEN, WHITE), "apron": WHITE, "head": ("cabelo_longo", DARK), "female": True},
    "caravaneiro": {"skin": "mid", "torso": BLUE, "kilt": (WHITE, 0.62), "head": ("turbante", WHITE), "beard": DARK},
    # extra (townsfolk_v3_extra)
    "sacerdote": {"skin": "mid", "torso": WHITE, "dress": (WHITE, CREAM), "head": ("careca", None), "sash": OCHRE},
    "alquimista": {"skin": "mid", "torso": TEAL, "dress": (TEAL, DARK), "head": ("capuz", TEAL), "beard": GREY, "cape": (TEAL, DARK, 0.30)},
    "sentinela": {"skin": "mid", "torso": GREEN, "kilt": (GREEN, 0.62), "head": ("elmo", BRONZE), "prop": "lanca"},
    "mercadora": {"skin": "mid", "torso": TEAL, "dress": (TEAL, WHITE), "apron": CREAM, "head": ("lenco", WHITE), "female": True},
    # nomeados (interiors_v4) e Ankhet
    "hori": {"skin": "mid", "torso": WHITE, "dress": (WHITE, CREAM), "head": ("turbante", CREAM), "sash": OCHRE, "beard": GREY},
    "sabu": {"skin": "mid", "torso": WHITE, "dress": (BLUE, WHITE), "head": ("lenco", WHITE), "beard": GREY, "cape": (BLUE, DARK, 0.60)},
    "merit": {"skin": "mid", "torso": TEAL, "dress": (TEAL, OCHRE), "head": ("cabelo_longo", DARK), "female": True},
    "nakht": {"hammer": True, "skin": "dark", "torso": BROWN, "dress": (BROWN, DARK), "head": ("careca", None), "beard": DARK, "build": 1.10, "scale": 1.06,
              "apron": (0.10, 0.05, 0.025)},
    "adiam": {"skin": "mid", "torso": CREAM, "dress": (OCHRE, BROWN), "head": ("cabelo_longo", DARK), "shawl": CREAM, "female": True},
    # Tarek, guarda da Casa da Guarda: elmo de bronze, couraça de couro, saiote e faixa azul (sem lança dentro de casa)
    "tarek": {"skin": "mid", "torso": LEATHER, "kilt": (TEAL, 0.62), "head": ("elmo", BRONZE), "sash": BLUE, "build": 1.04},
    "ankhet": {"skin": "mid", "torso": WHITE, "dress": (WHITE, BLUE), "head": ("lenco", WHITE), "shawl": TEAL, "prop": "cajado",
               "beard": (0.62, 0.60, 0.56), "posture": {"spine_02": ("pitch", 6)}},
}
TOWNSFOLK = list(PEOPLE)[:16]
NAMED = list(PEOPLE)[16:]
TINT = {}


def who():
    return PEOPLE[WHO]


def _rgb_to_tint(rgb, base):
    """Fator de tinta para multiplicar a textura chapada do material (cor-alvo / cor-base aproximada)."""
    return tuple(max(0.05, c / max(b, 0.02)) for c, b in zip(rgb, base))


# cores médias aproximadas das texturas chapadas do Senu (linear)
_BASE_CLAVI = (0.40, 0.36, 0.30)
_BASE_LEGS = (0.30, 0.28, 0.25)


def _head(rig, kind, rgb):
    if kind in ("toucado", "lenco"):
        # toucado/lenço: calota sobre a cabeça e abas que caem atrás até os ombros
        m = _Mesh(lambda p: Vector(p))
        m.tube(1.79, 1.88, 0.106, 0.09, 0, sides=14, axis="z")
        m.tube(1.88, 1.91, 0.09, 0.03, 0, sides=14, axis="z")
        _skinned("Morador_Toucado", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [_material("Morador_toucado", rgb)], m.mi)
        flap = [Vector((-0.11, 0.05, 1.82)), Vector((0.11, 0.05, 1.82)), Vector((-0.10, 0.14, 1.81)), Vector((0.10, 0.14, 1.81)),
                Vector((-0.15, 0.13, 1.50)), Vector((0.15, 0.13, 1.50)), Vector((-0.11, 0.18, 1.48)), Vector((0.11, 0.18, 1.48))]
        faces = [(0, 4, 6, 2), (1, 3, 7, 5), (2, 6, 7, 3)]
        w = [{"Head": 1.0}] * 4 + [{"Head": 0.4, "neck_01": 0.3, "spine_03": 0.3}] * 4
        obj = _skinned("Morador_Toucado_Abas", flap, faces, w, rig, [_material("Morador_toucado_abas", rgb)])
        obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012
    elif kind == "turbante":
        m = _Mesh(lambda p: Vector(p))
        m.tube(1.79, 1.88, 0.110, 0.115, 0, sides=14, axis="z")
        m.tube(1.88, 1.93, 0.115, 0.06, 0, sides=14, axis="z")
        _skinned("Morador_Turbante", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [_material("Morador_turbante", rgb)], m.mi)
    elif kind == "capuz":
        FPo._hood(rig, rgb)
    elif kind == "elmo":
        m = _Mesh(lambda p: Vector(p))
        m.tube(1.79, 1.87, 0.112, 0.105, 0, sides=14, axis="z")
        m.tube(1.87, 1.92, 0.105, 0.04, 0, sides=14, axis="z")
        _skinned("Morador_Elmo", m.v, m.f, [{"Head": 1.0}] * len(m.v), rig, [_material("Morador_elmo", rgb)], m.mi)
    elif kind == "cabelo_longo":
        rng = random.Random(len(WHO))
        cols, rows = 13, 4
        verts, weights, faces = [], [], []
        for r in range(rows):
            t = r / (rows - 1)
            for k in range(cols):
                a = math.radians(-82 + 164 * k / (cols - 1))
                rx, ry = 0.102 + 0.02 * t, 0.110 + 0.03 * t
                z = 1.80 - 0.34 * t - (rng.uniform(0, 0.06) if r == rows - 1 else 0)
                verts.append(Vector((math.sin(a) * rx, math.cos(a) * ry + 0.012, z)))
                weights.append({"Head": 1.0} if r < 2 else {"Head": 0.6, "neck_01": 0.4})
        for r in range(rows - 1):
            for k in range(cols - 1):
                a = r * cols + k
                faces.append((a, a + 1, a + 1 + cols, a + cols))
        obj = _skinned("Morador_Cabelo", verts, faces, weights, rig, [_material("Morador_cabelo", rgb)])
        obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012
    if kind in ("careca", "toucado", "lenco", "turbante", "capuz", "elmo"):
        obj = bpy.data.objects.get("Senu_Hair_v3_Scalp")
        if obj and kind == "careca":
            bpy.data.objects.remove(obj, do_unlink=True)


def _beard(rig, rgb):
    bv = [(-0.075, -0.075, 1.63), (0.075, -0.075, 1.63), (-0.06, -0.118, 1.60), (0.06, -0.118, 1.60),
          (0.0, -0.13, 1.585), (-0.035, -0.115, 1.53), (0.04, -0.112, 1.535), (0.0, -0.12, 1.51)]
    bf = [(0, 2, 5), (1, 6, 3), (2, 4, 7, 5), (4, 3, 6, 7), (0, 5, 7, 6, 1)]
    _skinned("Morador_Barba", [Vector(p) for p in bv], bf, [{"Head": 1.0}] * len(bv), rig, [_material("Morador_barba", rgb)])


def _sash(rig, rgb):
    """Faixa diagonal do ombro esquerdo ao quadril direito (escriba, sacerdote, marinheiro)."""
    pts = [((0.14, -0.13, 1.47), (0.06, -0.15, 1.49)), ((0.02, -0.17, 1.28), (-0.06, -0.16, 1.30)),
           ((-0.12, -0.16, 1.08), (-0.18, -0.12, 1.12))]
    verts, w = [], []
    for a, b in pts:
        verts += [Vector(a), Vector(b)]
        w += [{"spine_03": 1.0}] * 2 if a[2] > 1.4 else [{"spine_02": 1.0}] * 2 if a[2] > 1.2 else [{"spine_01": 0.5, "pelvis": 0.5}] * 2
    faces = [(0, 1, 3, 2), (2, 3, 5, 4)]
    obj = _skinned("Morador_Faixa", verts, faces, w, rig, [_material("Morador_faixa", rgb)])
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012


def _apron(rig, rgb):
    verts = [Vector((-0.12, -0.17, 1.06)), Vector((0.12, -0.17, 1.06)), Vector((-0.14, -0.21, 0.62)), Vector((0.14, -0.21, 0.62))]
    w = [{"pelvis": 1.0}] * 2 + [{"pelvis": 0.5, "thigh_l": 0.25, "thigh_r": 0.25}] * 2
    obj = _skinned("Morador_Avental", verts, [(0, 1, 3, 2)], w, rig, [_material("Morador_avental", rgb)])
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.010


def _prop(rig, kind):
    if kind == "lanca":
        FPo._spear(rig)
        bpy.data.objects["Porto_Arma_Lanca"].name = "Morador_Arma_Lanca"
    elif kind == "cajado":
        m = _Mesh(lambda p: FP.spear_point(p[0], p[1], p[2]))
        m.tube(FP.BUTT_X, 1.12, 0.022, 0.020, 0)
        m.cone((1.12, 0, 0), (1.22, 0, 0), 0.034, 0)
        _skinned("Morador_Arma_Cajado", m.v, m.f, [{"hand_r": 1.0}] * len(m.v), rig, [_material("Morador_cajado", WOOD)], m.mi)
    elif kind == "rolo":
        # rolo de papiro na mão direita: posição de repouso do osso da mão (espaço do rig)
        hand = rig.data.bones["hand_r"]
        at = hand.head_local + (hand.tail_local - hand.head_local) * 0.6
        m = _Mesh(lambda p: Vector((at.x + p[2], at.y + p[1], at.z + p[0])))
        m.tube(-0.09, 0.09, 0.028, 0.028, 0)
        _skinned("Morador_Arma_Rolo", m.v, m.f, [{"hand_r": 1.0}] * len(m.v), rig, [_material("Morador_papiro", CREAM)], m.mi)


# Objetos de poses extras (carga no ombro, vara de pesca, alaúde): sempre construídos, visíveis só quando
# a pose pede (pose(): glow > 0,75 mostra a carga; flip >= 0,5 mostra a vara/alaúde e esconde o cajado).
EXTRA_PREFIX = "Morador_Extra_"
SHOW = set()
BURLAP = (0.62, 0.52, 0.36)
OUD = (0.50, 0.24, 0.08)


def _extras(rig):
    p = who()
    # saco de estopa no ombro esquerdo (segue o tronco e a clavícula)
    cx, cy, cz = 0.17, 0.02, 1.56
    rings = [(-0.16, 0.05), (-0.11, 0.11), (0.0, 0.14), (0.11, 0.11), (0.16, 0.05)]
    seg = 10
    verts, faces = [], []
    for dx, r in rings:
        for i in range(seg):
            a = 2 * math.pi * i / seg
            verts.append(Vector((cx + dx, cy + math.sin(a) * r * 0.9, cz + math.cos(a) * r * 0.8 + 0.06)))
    for k in range(len(rings) - 1):
        for i in range(seg):
            a, b = k * seg + i, k * seg + (i + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    w = [{"spine_03": 0.6, "clavicle_l": 0.4}] * len(verts)
    _skinned(EXTRA_PREFIX + "Carga", verts, faces, w, rig, [_material("Morador_estopa", BURLAP)])
    if p.get("pano"):
        # dobra grossa sobre o ombro direito, caindo na frente e atrás
        perfil = [(-0.185, 1.29), (-0.170, 1.43), (-0.06, 1.545), (0.09, 1.545), (0.150, 1.44), (0.150, 1.33)]
        v = [Vector((x, y, z - (0.04 if x < -0.2 else 0))) for y, z in perfil for x in (-0.23, -0.10)]
        f = [(i, i + 1, i + 3, i + 2) for i in range(0, len(v) - 2, 2)]
        ob = _skinned("Morador_Pano", v, f, [{"spine_03": 0.8, "clavicle_r": 0.2}] * len(v), rig, [_material("Morador_pano", p["pano"])])
        ob.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.035
    if p.get("fish"):
        v = _Mesh(lambda q: FP.spear_point(q[0], q[1], q[2]))
        v.tube(-0.30, 1.90, 0.018, 0.008, 0)
        _skinned(EXTRA_PREFIX + "Arma_Vara", v.v, v.f, [{"hand_r": 1.0}] * len(v.v), rig, [_material("Morador_vara", WOOD)], v.mi)
    if p.get("hammer"):
        # martelo de bronze: cabo curto na mão direita e cabeça atravessada na ponta
        h = _Mesh(lambda q: FP.spear_point(q[0] - 0.255, q[1] - 0.104, q[2] + 0.188))      # palma da mão direita
        h.tube(-0.12, 0.46, 0.022, 0.022, 0)
        h.box((0.48, 0, 0), (0.060, 0.125, 0.060), 1)
        _skinned(EXTRA_PREFIX + "Arma_Martelo", h.v, h.f, [{"hand_r": 1.0}] * len(h.v), rig,
                 [_material("Morador_cabo", WOOD), _material("Morador_martelo", BRONZE)], h.mi)
    if p.get("oud"):
        # alaúde no peito: caixa em gota e braço inclinado para a esquerda
        verts, faces = [], []
        seg = 10
        for k, (dz, r) in enumerate([(-0.13, 0.05), (-0.08, 0.12), (0.0, 0.14), (0.08, 0.10), (0.13, 0.04)]):
            for i in range(seg):
                a = 2 * math.pi * i / seg
                verts.append(Vector((0.08 + math.cos(a) * r * 2.3 - dz * 1.0, -0.44 + math.sin(a) * r * 0.6, 1.18 + dz * 2.1)))
        for k in range(4):
            for i in range(seg):
                a, b = k * seg + i, k * seg + (i + 1) % seg
                faces.append((a, b, b + seg, a + seg))
        n = len(verts)
        verts += [Vector((-0.08, -0.47, 1.40)), Vector((0.0, -0.47, 1.45)), Vector((-0.50, -0.47, 1.70)), Vector((-0.44, -0.47, 1.76))]
        faces.append((n, n + 1, n + 3, n + 2))
        w = [{"spine_02": 0.5, "spine_03": 0.5}] * len(verts)
        obj = _skinned(EXTRA_PREFIX + "Alaude", verts, faces, w, rig, [_material("Morador_alaude", OUD)])
        obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.02


def build(rig):
    global TINT
    p = who()
    skin = SKIN[p["skin"]]
    torso = p["torso"]
    TINT = {"MI_Superhero_Male": skin, "MI_Regular_Male": skin, "Senu_couro_e_faixas": (0.50, 0.38, 0.28),
            "Senu_faixa_vinho": (0.55, 0.40, 0.30), "Senu2D_band": (1.0, 1.0, 1.0), "Senu2D_band_shadow": (1.0, 1.0, 1.0)}
    if torso is None:      # peito nu: túnica e mangas na cor da pele
        TINT["Senu_linho_clavi"] = _rgb_to_tint(tuple(c * 0.85 for c in skin), _BASE_CLAVI)
        TINT["Senu_linho_mangas"] = TINT["Senu_linho_clavi"]
    else:
        TINT["Senu_linho_clavi"] = _rgb_to_tint(torso, _BASE_CLAVI)
        TINT["Senu_linho_mangas"] = _rgb_to_tint(tuple(c * 0.9 for c in torso), _BASE_CLAVI)
    # pernas: nuas (cor da pele) sob o saiote; sob o vestido, a cor do vestido
    TINT["Senu2D_linen_light"] = _rgb_to_tint(tuple(c * 0.75 for c in skin), _BASE_LEGS) if "kilt" in p \
        else _rgb_to_tint(p["dress"][0], _BASE_LEGS) if "dress" in p else (0.6, 0.5, 0.4)
    FPo._EMBER_NODES.clear()
    FP._GLOW_NODES.clear()
    for obj in list(bpy.data.objects):
        if obj.name in ("Senu_Amuleto_de_Hematita", "Senu_Bolsa_de_Escrita", "Senu_Headband_v3", "Senu_Headband_v3_Knot") \
                or obj.name.startswith("Weapon_"):
            bpy.data.objects.remove(obj, do_unlink=True)
    kind, rgb = p["head"]
    _head(rig, kind, rgb)
    if p.get("beard"):
        _beard(rig, p["beard"])
    if "kilt" in p:
        rgb, bottom = p["kilt"]
        FPo._kilt(rig, rgb, bottom, name="Morador_Saiote")
    if "dress" in p:
        rgb, dark = p["dress"]
        FPo._kilt(rig, rgb, 0.14 if p.get("female") else 0.20, dark=dark, name="Morador_Vestido", follow=0.55)
    if p.get("apron"):
        _apron(rig, p["apron"])
    if p.get("sash"):
        _sash(rig, p["sash"])
    if p.get("cape") or p.get("shawl"):
        rgb, dark, bottom = p.get("cape") or (p["shawl"], tuple(c * 0.5 for c in p["shawl"]), 1.02)
        FPo.CAPE_PREFIX = CAPE_PREFIX
        FPo.KIND = WHO
        FPo._cape(rig, (rgb, dark, bottom))
    if p.get("prop"):
        _prop(rig, p["prop"])
    _extras(rig)
    rig.scale = (p.get("scale", 1.0) * (0.96 if p.get("female") else 1.0),) * 3


def has_cape():
    return bool(who().get("cape") or who().get("shawl"))


def set_layer(layer):
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        is_cape = obj.name.startswith(CAPE_PREFIX)
        is_arm = obj.name.startswith(ARM_PREFIXES) or obj.name.startswith((EXTRA_PREFIX + "Arma", EXTRA_PREFIX + "Alaude"))
        hidden_extra = obj.name.startswith(EXTRA_PREFIX) and obj.name[len(EXTRA_PREFIX):] not in SHOW
        hidden_prop = obj.name.startswith("Morador_Arma_") and "sem_arma" in SHOW
        obj.hide_render = ((layer == "corpo" and is_cape) or (layer == "capa" and not is_cape)
                           or (layer == "bracos" and not is_arm) or hidden_extra or hidden_prop)


BASE_POSTURE = (("spine_01", "pitch", -5), ("spine_02", "pitch", -8), ("spine_03", "pitch", -8), ("neck_01", "pitch", -6),
                ("Head", "pitch", -4))


def pose(rig, glow=0.5, grip=None, narrow=0.0, flip=0.0):
    import pose_ops as P
    p = who()
    rig.pose.bones["Head"].scale = (1.14,) * 3
    P.update()
    for bone, axis, value in BASE_POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    for bone, (axis, value) in p.get("posture", {}).items():
        P.rotate_axis(rig, bone, axis, value)
    if narrow:
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {s: ((pelvis.x - leg["ankle"].x) * narrow, (pelvis.y - leg["ankle"].y) * narrow * 0.5, 0.0)
                for s, leg in legs.items()}
        P.solve_legs(rig, legs, lift)
    SHOW.clear()
    if glow > 0.75:
        SHOW.add("Carga")
    if flip < -0.05:
        SHOW.add("sem_arma")
    if flip >= 0.5:
        if p.get("hammer"):
            SHOW.add("Arma_Martelo")
        if p.get("fish"):
            SHOW.update({"Arma_Vara", "sem_arma"})
        if p.get("oud"):
            SHOW.update({"Alaude", "sem_arma"})
    if grip is not None and (p.get("prop") in ("lanca", "cajado") or "Arma_Vara" in SHOW):
        FP.two_hand(rig, grip)
    # Quem não tem capa nunca passa por set_layer: a visibilidade dos extras se aplica aqui também.
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name.startswith(EXTRA_PREFIX):
            obj.hide_render = obj.name[len(EXTRA_PREFIX):] not in SHOW
        elif obj.type == "MESH" and obj.name.startswith("Morador_Arma_"):
            obj.hide_render = "sem_arma" in SHOW


def pose_cape(rig, state):
    if has_cape():
        import figurino_capa2 as F2
        F2.pose_cape(rig, state)
