"""Figurino do Porteiro Sem Nome (chefe A01) no rig do Senu, para o pipeline 3D+2D.

Referências: docs/PORTEIRO_SEM_NOME.md (seção 1), docs/concept_art/porteiro_sem_nome/concept_02.png e o atlas
porteiro_live_v9 (identidade do jogo). Homem envelhecido, alto e debilitado, curvado; cabelo longo escuro
com fios grisalhos, barba irregular; manto vinho rasgado sobre os dois ombros; túnica de linho bege rasgada
até a canela; cinto de couro com sinos e tabuletas de nomes; braços com ataduras.

Chave-Lança (primeira arma LENDÁRIA): haste de ébano com anéis de bronze, alça em forma de ankh dourada
(laço da chave), três dentes de chave em "E", lâmina cerimonial em folha, sinos pendurados no laço e
inscrições do Véu que brilham (material de emissão, fora da rampa toon, pulsando por quadro).

Tudo no mesmo esqueleto (escala 1,25: ~55 px de corpo como o Porteiro v9). A capa usa a mesma capa solta de
3 cadeias da figurino_capa2, recolorida, mais longa e com a barra rasgada; camada própria (prefixo
Porteiro_Manto), composta como a do Senu.
"""
import math
import random

import bpy
from mathutils import Vector

SCALE = 1.30
HEAD_SCALE = 1.12
TINT = {
    "MI_Superhero_Male": (1.0, 0.76, 0.58),      # pele castigada pelo tempo
    "MI_Regular_Male": (0.66, 0.50, 0.40),
    "Senu_linho_clavi": (0.85, 0.72, 0.58),        # túnica de linho bege
    "Senu_linho_mangas": (0.62, 0.50, 0.40),       # ataduras dos braços (bege escuro)
    "Senu2D_linen_light": (0.55, 0.45, 0.36),      # calça escura sob a túnica
    "Senu_faixa_vinho": (0.55, 0.40, 0.40),
    "Senu_couro_e_faixas": (0.70, 0.55, 0.45),     # sandálias/faixas
}
WINE_RGB = (0.20, 0.018, 0.022)      # manto vinho (sRGB ~124,36,40)
WINE_DARK = (0.10, 0.010, 0.014)     # barra/rasgos do manto
LINEN_RGB = (0.36, 0.28, 0.17)       # túnica bege (sRGB ~188,170,134)
LINEN_DARK = (0.20, 0.14, 0.08)      # barra suja da túnica
LEATHER_RGB = (0.07, 0.04, 0.025)
BRONZE_RGB = (0.50, 0.27, 0.06)
HAIR_RGB = (0.030, 0.026, 0.024)
GREY_RGB = (0.20, 0.185, 0.17)
TABLET_RGB = (0.42, 0.30, 0.12)
# Chave-Lança
EBONY_RGB = (0.030, 0.018, 0.014)
GOLD_RGB = (0.86, 0.56, 0.16)
GOLD_DARK = (0.48, 0.25, 0.05)
GLOW_RGB = (0.38, 1.0, 0.84)          # inscrições do Véu (ciano-turquesa, paleta do poder do Senu)

CAPE_PREFIX = "Porteiro_Manto"
CAPE_IN_FRONT = {5, 6, 7}
ARM_PREFIXES = ("Male_Ranger_Arms", "Chave_Lanca")
# Postura: velho alto e curvado, cabeça baixa (olha o chão até a luta começar).
POSTURE = {"spine_01": ("pitch", 4), "spine_02": ("pitch", 6), "spine_03": ("pitch", 5), "neck_01": ("pitch", 6),
           "Head": ("pitch", -2), "clavicle_l": ("roll", 4), "clavicle_r": ("roll", -4)}

_GLOW_NODES = []


def _material(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    return mat


def _glow_material(name, rgb):
    """Emissão pura: não passa pela rampa toon (o pixel sai na cor do brilho)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (*rgb, 1)
    emit.inputs["Strength"].default_value = 1.0
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    _GLOW_NODES.append(emit)
    return mat


def set_glow(level):
    """0..1: intensidade das inscrições (pulso lento no repouso, acende na carga e no contato)."""
    base = Vector(GLOW_RGB)
    dim = Vector((0.10, 0.34, 0.30))
    col = dim.lerp(base, max(0.0, min(1.0, level)))
    for node in _GLOW_NODES:
        node.inputs["Color"].default_value = (*col, 1)


def _skinned(name, verts, faces, weights, rig, mats, mat_index=None):
    from mathutils import Matrix
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    if mat_index:
        for poly, idx in zip(obj.data.polygons, mat_index):
            poly.material_index = idx
    obj.parent = rig
    obj.matrix_parent_inverse = Matrix.Identity(4)
    for i, ws in enumerate(weights):
        for bone, w in ws.items():
            if w <= 0:
                continue
            group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
            group.add([i], w, "REPLACE")
    obj.modifiers.new("Armature", "ARMATURE").object = rig
    return obj


class _Mesh:
    """Acumula peças (tubos, anéis, caixas, cones) num quadro local e gera uma malha só."""

    def __init__(self, to_world):
        self.v, self.f, self.mi, self.to_world = [], [], [], to_world

    def _add(self, verts, faces, mat):
        base = len(self.v)
        self.v += [self.to_world(p) for p in verts]
        for face in faces:
            self.f.append(tuple(base + i for i in face))
            self.mi.append(mat)

    def tube(self, x0, x1, r0, r1, mat, sides=8, y=0.0, z=0.0, axis="x"):
        verts = []
        for x, r in ((x0, r0), (x1, r1)):
            for i in range(sides):
                a = 2 * math.pi * (i + 0.5) / sides
                c, s = math.cos(a) * r, math.sin(a) * r
                verts.append((x, y + c, z + s) if axis == "x" else (y + c, x, z + s) if axis == "y" else (y + c, z + s, x))
        faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        faces += [tuple(range(sides))[::-1], tuple(range(sides, 2 * sides))]
        self._add(verts, faces, mat)

    def ring(self, cx, ra, rs, minor, mat, a0=0.0, a1=360.0, seg=20, sides=6, z=0.0):
        """Anel (laço) no plano (x, y) centrado em (cx, 0); ra/rs raios ao longo de x/y."""
        verts, closed = [], abs(a1 - a0) >= 359.9
        n = seg if closed else seg + 1
        for i in range(n):
            t = math.radians(a0 + (a1 - a0) * i / seg)
            cx_i, cy_i = cx + math.cos(t) * ra, math.sin(t) * rs
            nx, ny = math.cos(t), math.sin(t)
            for j in range(sides):
                b = 2 * math.pi * j / sides
                verts.append((cx_i + nx * math.cos(b) * minor, cy_i + ny * math.cos(b) * minor, z + math.sin(b) * minor))
        faces = []
        for i in range(seg if closed else seg):
            i2 = (i + 1) % n
            for j in range(sides):
                j2 = (j + 1) % sides
                faces.append((i * sides + j, i * sides + j2, i2 * sides + j2, i2 * sides + j))
        self._add(verts, faces, mat)

    def box(self, c, half, mat):
        x, y, z = c
        hx, hy, hz = half
        verts = [(x + sx * hx, y + sy * hy, z + sz * hz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        self._add(verts, faces, mat)

    def blade(self, x0, x1, width, thick, mat, widest=0.35):
        """Lâmina em folha (losango alongado) no plano (x, y)."""
        xm = x0 + (x1 - x0) * widest
        verts = [(x0, 0, 0), (xm, width, 0), (x1, 0, 0), (xm, -width, 0), (xm, 0, thick), (xm, 0, -thick)]
        faces = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)]
        self._add(verts, faces, mat)

    def cone(self, apex, base_c, r, mat, sides=8, flare=0.0):
        a, b = Vector(apex), Vector(base_c)
        axis = (b - a).normalized()
        u = axis.orthogonal().normalized()
        w = axis.cross(u)
        verts = [tuple(a)]
        mid = a.lerp(b, 0.55)
        for ring_c, rr in ((mid, r * 0.62), (b, r * (1 + flare))):
            for i in range(sides):
                t = 2 * math.pi * i / sides
                verts.append(tuple(ring_c + (u * math.cos(t) + w * math.sin(t)) * rr))
        faces = [(0, 1 + (i + 1) % sides, 1 + i) for i in range(sides)]
        faces += [(1 + i, 1 + (i + 1) % sides, 1 + sides + (i + 1) % sides, 1 + sides + i) for i in range(sides)]
        faces += [tuple(1 + sides + i for i in range(sides))]
        self._add(verts, faces, mat)


# ------------------------------------------------------------------ Chave-Lança

# Eixo da haste no repouso da armadura (mesma pegada da lança-chave do glb da v12, cujos clipes spear_*
# já seguram a arma com as duas mãos). x = ao longo da haste (+ = ponta), y = lado do laço, z = normal.
SHAFT_C = Vector((-0.88, -0.152, 1.635))
SHAFT_A = Vector((-0.256, -0.967, -0.005)).normalized()
_HEAD_DIR = Vector((-0.915, -0.401, -0.053))
SHAFT_S = (_HEAD_DIR - SHAFT_A * _HEAD_DIR.dot(SHAFT_A)).normalized()
SHAFT_N = SHAFT_A.cross(SHAFT_S)
BUTT_X, HEAD_X, TIP_X = -1.18, 0.98, 2.02


def spear_point(x, y=0.0, z=0.0):
    """Ponto da Chave-Lança no repouso (para smears/IK): x ao longo da haste."""
    return SHAFT_C + SHAFT_A * x + SHAFT_S * y + SHAFT_N * z


def _key_spear(rig):
    mats = [_material("Chave_ebano", EBONY_RGB), _material("Chave_ouro", GOLD_RGB),
            _material("Chave_bronze", GOLD_DARK), _glow_material("Chave_veu", GLOW_RGB)]
    EB, GO, BR, GL = range(4)
    m = _Mesh(lambda p: spear_point(*p))
    # haste de ébano com anéis de bronze e três inscrições do Véu perto da cabeça
    m.tube(BUTT_X, HEAD_X, 0.026, 0.024, EB)
    for x in (-1.08, -0.62, -0.12, 0.38):
        m.tube(x - 0.025, x + 0.025, 0.034, 0.034, BR)
    for x in (0.58, 0.72, 0.86):
        m.tube(x - 0.016, x + 0.016, 0.031, 0.031, GL)
    m.cone((BUTT_X - 0.16, 0, 0), (BUTT_X + 0.01, 0, 0), 0.036, GO)          # ponteira de ouro
    m.tube(HEAD_X - 0.04, HEAD_X + 0.08, 0.042, 0.05, GO)                    # colar
    # laço da chave em forma de ankh (oval) atravessado pela haste
    ring_c, ra, rs = HEAD_X + 0.31, 0.22, 0.17
    m.ring(ring_c, ra, rs, 0.030, GO, seg=24)
    m.ring(ring_c, ra - 0.040, rs - 0.040, 0.012, GL, seg=24)                # núcleo que brilha
    m.tube(HEAD_X + 0.06, ring_c + ra + 0.02, 0.021, 0.021, GO)              # haste passa pelo laço
    # barra do ankh (braços) e os dentes da chave em "E" do lado de fora
    m.box((ring_c - ra * 0.15, 0, 0), (0.020, rs + 0.06, 0.020), GO)
    for i, x in enumerate((ring_c - 0.12, ring_c - 0.02, ring_c + 0.08)):
        m.box((x, rs + 0.11, 0), (0.022, 0.07 + 0.015 * (i == 1), 0.022), GO)
    m.box((ring_c - 0.02, rs + 0.18, 0), (0.12, 0.020, 0.022), GO)
    # lâmina cerimonial em folha, com o sulco central do Véu
    m.blade(ring_c + ra - 0.02, TIP_X, 0.085, 0.020, GO)
    m.blade(ring_c + ra + 0.05, TIP_X - 0.12, 0.022, 0.026, GL)
    # sinos presos ao laço, pendurados para o lado da haste (ficam embaixo com a lança em pé)
    for y in (-(rs + 0.03), -(rs - 0.02)):
        x = ring_c - 0.06 if y < -rs else ring_c + 0.08
        m.tube(x - 0.10, x, 0.006, 0.006, BR, sides=4, y=y)
        m.cone((x - 0.10, y, 0), (x - 0.19, y, 0), 0.045, BR, flare=0.25)
    weights = [{"hand_r": 1.0}] * len(m.v)
    obj = _skinned("Chave_Lanca", m.v, m.f, weights, rig, mats, m.mi)
    return obj


# ------------------------------------------------------------------ corpo

def _robe(rig):
    """Túnica de linho até a canela, barra rasgada; pesos misturam pélvis e coxas (abre ao andar)."""
    rng = random.Random(7)
    rings = ((1.06, 0.155, 0.125), (0.84, 0.175, 0.145), (0.64, 0.19, 0.16), (0.46, 0.20, 0.17), (0.38, 0.20, 0.17))
    seg = 18
    verts, weights, faces, mi = [], [], [], []
    for r, (z, rx, ry) in enumerate(rings):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            x, y = math.sin(a) * rx, -math.cos(a) * ry + 0.03
            zz = z
            if r == len(rings) - 1:
                zz += rng.uniform(0.0, 0.12) * (i % 2 == 0) + 0.03
            elif r == len(rings) - 2:
                zz += rng.uniform(-0.02, 0.03)
            verts.append(Vector((x, y, zz)))
            side = "l" if x > 0 else "r"
            k = min(1.0, abs(x) / (rx * 0.55))
            if r == 0:
                weights.append({"pelvis": 1.0})
            else:
                leg = (0.0, 0.55, 0.72, 0.72, 0.72)[r] * k
                calf = (0.0, 0.0, 0.0, 0.18, 0.22)[r] * k
                weights.append({"pelvis": 1.0 - leg - calf, f"thigh_{side}": leg, f"calf_{side}": calf})
    for r in range(len(rings) - 1):
        for i in range(seg):
            a, b = r * seg + i, r * seg + (i + 1) % seg
            faces.append((a, b, b + seg, a + seg))
            mi.append(1 if r >= len(rings) - 2 else 0)
    obj = _skinned("Porteiro_Tunica", verts, faces, weights, rig,
                   [_material("Porteiro_linho", LINEN_RGB), _material("Porteiro_linho_sujo", LINEN_DARK)], mi)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012


def _belt(rig):
    """Cinto de couro com sinos de bronze e tabuletas de nomes pendurados na frente."""
    m = _Mesh(lambda p: Vector(p))
    seg = 16
    verts = []
    for z in (1.02, 1.09):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            verts.append((math.sin(a) * 0.185, -math.cos(a) * 0.15 + 0.03, z))
    faces = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)]
    m._add(verts, faces, 0)
    # tabuletas (placas de nomes) e sinos: frente e lado direito
    for x, y, h in ((0.07, -0.14, 0.13), (-0.03, -0.155, 0.10), (-0.13, -0.10, 0.12)):
        m.box((x, y, 1.0 - h / 2), (0.022, 0.006, h / 2), 1)
    for x, y in ((0.13, -0.11), (-0.08, -0.15), (0.0, -0.16)):
        m.cone((x, y, 1.02), (x, y, 0.94), 0.026, 2, flare=0.3)
    weights = [{"pelvis": 1.0}] * len(m.v)
    _skinned("Porteiro_Cinto", m.v, m.f, weights, rig,
             [_material("Porteiro_couro", LEATHER_RGB), _material("Porteiro_tabuleta", TABLET_RGB),
              _material("Porteiro_sino", BRONZE_RGB)], m.mi)


def _hair_beard(rig):
    """Cabelo longo e desgrenhado (cortina atrás e dos lados) e barba irregular. Peso na cabeça."""
    rng = random.Random(3)
    cols, rows = 15, 4
    verts, weights, faces, mi = [], [], [], []
    for r in range(rows):
        t = r / (rows - 1)
        z = 1.76 - 0.30 * t
        rx, ry = 0.100 + 0.025 * t, 0.108 + 0.03 * t
        for k in range(cols):
            a = math.radians(-78 + 156 * k / (cols - 1))
            x, y = math.sin(a) * rx, math.cos(a) * ry + 0.012
            zz = z - (rng.uniform(0.0, 0.10) * (k % 2) if r == rows - 1 else 0.0) + 0.04 * (abs(math.sin(a)) ** 2) * t * 0
            verts.append(Vector((x, y, zz)))
            weights.append({"Head": 1.0} if r < 2 else {"Head": 0.65, "neck_01": 0.35})
    for r in range(rows - 1):
        for k in range(cols - 1):
            a = r * cols + k
            faces.append((a, a + 1, a + 1 + cols, a + cols))
            mi.append(1 if k == 9 else 0)          # mechas grisalhas
    hair = _skinned("Porteiro_Cabelo", verts, faces, weights, rig,
                    [_material("Porteiro_cabelo", HAIR_RGB), _material("Porteiro_grisalho", GREY_RGB)], mi)
    hair.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012
    # barba: cunha sob o queixo, irregular
    bv = [(-0.075, -0.075, 1.63), (0.075, -0.075, 1.63), (-0.06, -0.118, 1.60), (0.06, -0.118, 1.60),
          (0.0, -0.13, 1.585), (-0.035, -0.115, 1.52), (0.04, -0.112, 1.53), (0.0, -0.12, 1.50)]
    bf = [(0, 2, 5), (1, 6, 3), (2, 4, 7, 5), (4, 3, 6, 7), (0, 5, 7, 6, 1)]
    _skinned("Porteiro_Barba", [Vector(p) for p in bv], bf, [{"Head": 1.0}] * len(bv), rig,
             [_material("Porteiro_barba", (0.075, 0.062, 0.055))])


def _stole(rig):
    """Estola vinho que cai dos ombros pela frente até os joelhos (como no concept), rasgada na ponta."""
    rng = random.Random(5)
    verts, weights, faces = [], [], []
    for side, sx in (("l", 1), ("r", -1)):
        base = len(verts)
        rows = ((1.47, 0.10, -0.10), (1.25, 0.115, -0.150), (1.04, 0.11, -0.165), (0.82, 0.105, -0.19), (0.62, 0.10, -0.20))
        for r, (z, x, y) in enumerate(rows):
            for dx in (-0.045, 0.045):
                zz = z + (rng.uniform(0.0, 0.10) if r == len(rows) - 1 and dx > 0 else 0.0)
                verts.append(Vector((sx * (x + dx), y, zz)))
                if r <= 1:
                    weights.append({"spine_03": 0.8, f"clavicle_{side}": 0.2})
                elif r == 2:
                    weights.append({"spine_02": 0.6, "pelvis": 0.4})
                else:
                    k = 0.3 + 0.2 * (r - 3)
                    weights.append({"pelvis": 1.0 - k, f"thigh_{side}": k})
        for r in range(len(rows) - 1):
            a = base + 2 * r
            faces.append((a, a + 1, a + 3, a + 2))
    obj = _skinned("Porteiro_Estola", verts, faces, weights, rig, [_material("Porteiro_estola", WINE_RGB)])
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.014


def _cape(rig):
    """Manto vinho: a capa solta de 3 cadeias (figurino_capa2), mais longa e com a barra rasgada."""
    import figurino_capa as FA
    import figurino_capa2 as F2
    import figurino_classico as FC
    FA.CAPE_PREFIX = F2.CAPE_PREFIX = CAPE_PREFIX
    FC.CAPE_RGB, FC.TRIM_RGB = WINE_RGB, WINE_DARK
    FA.CAPE_RGB = WINE_RGB
    F2.JOINT_Z = [1.44 - (1.44 - 0.16) * i / F2.N_BONES for i in range(F2.N_BONES + 1)]
    F2._cape(rig)
    cape = bpy.data.objects[CAPE_PREFIX + "_Capa"]
    rng = random.Random(11)
    zs = sorted({round(v.co.z, 3) for v in cape.data.vertices})
    low = zs[:3]
    for v in cape.data.vertices:
        if round(v.co.z, 3) in low:
            v.co.z += rng.choice((0.0, 0.0, 0.05, 0.11, 0.16))       # barra rasgada, tiras irregulares
    FA._collar(rig)                                                   # xale vinho sobre os ombros
    bpy.data.objects["Senu_Xale"].name = "Porteiro_Xale"


def build(rig):
    for name in ("Senu_Headband_v3", "Senu_Headband_v3_Knot", "Senu_Amuleto_de_Hematita", "Senu_Bolsa_de_Escrita"):
        obj = bpy.data.objects.get(name)
        if obj:
            bpy.data.objects.remove(obj, do_unlink=True)
    _GLOW_NODES.clear()
    _robe(rig)
    _belt(rig)
    _hair_beard(rig)
    _cape(rig)
    _stole(rig)
    _key_spear(rig)
    rig.scale = (SCALE,) * 3


def set_layer(layer):
    """'corpo', 'capa', 'bracos' (braços + Chave-Lança) ou 'tudo'."""
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        is_cape = obj.name.startswith(CAPE_PREFIX)
        is_arm = obj.name.startswith(ARM_PREFIXES)
        obj.hide_render = ((layer == "corpo" and is_cape) or (layer == "capa" and not is_cape)
                           or (layer == "bracos" and not is_arm))


def two_hand(rig, x_grip):
    """IK do braço esquerdo: leva a mão esquerda ao ponto x_grip da haste (pegada de duas mãos)."""
    import pose_ops as P
    hand = rig.pose.bones["hand_r"]
    rest = rig.data.bones["hand_r"].matrix_local
    ua, la, hl = rig.pose.bones["upperarm_l"], rig.pose.bones["lowerarm_l"], rig.pose.bones["hand_l"]
    l1 = (la.head - ua.head).length
    l2 = (hl.head - la.head).length
    shoulder = ua.head.copy()
    to_pose = hand.matrix @ rest.inverted()
    # pega no ponto pedido; se o braço não alcança, desliza a mão pela haste até o ponto alcançável mais próximo
    best = None
    for i in range(41):
        x = x_grip + (-0.05 - x_grip) * i / 40
        p = to_pose @ spear_point(x)
        dist = (p - shoulder).length
        if dist <= (l1 + l2) * 0.96:
            best = p
            break
        if best is None or dist < (best - shoulder).length:
            best = p
    target = best
    span = target - shoulder
    d = min(span.length, (l1 + l2) * 0.995)
    axis = span.normalized()
    pole = (la.head - shoulder)
    pole = pole - axis * pole.dot(axis)
    if pole.length < 1e-5:
        pole = Vector((0, 0, -1))
    pole.normalize()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    elbow = shoulder + axis * a + pole * h
    P.aim(rig, "upperarm_l", la.head.copy(), elbow)
    P.aim(rig, "lowerarm_l", hl.head.copy(), shoulder + axis * d)
    import os
    if os.environ.get("PORTEIRO_IK_DEBUG"):
        print("IK", round((rig.pose.bones["hand_l"].head - target).length, 3), round(span.length, 3), round(l1 + l2, 3))


def pose(rig, glow=0.5, grip=None, narrow=0.0):
    import pose_ops as P
    rig.pose.bones["Head"].scale = (HEAD_SCALE,) * 3
    P.update()
    for bone, (axis, value) in POSTURE.items():
        P.rotate_axis(rig, bone, axis, value)
    if narrow > 0.0:
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {s: ((pelvis.x - leg["ankle"].x) * narrow, (pelvis.y - leg["ankle"].y) * narrow * 0.5, 0.0)
                for s, leg in legs.items()}
        P.solve_legs(rig, legs, lift)
    if grip is not None:
        two_hand(rig, grip)
    set_glow(glow)


def pose_cape(rig, state):
    import figurino_capa2 as F2
    F2.pose_cape(rig, state)
