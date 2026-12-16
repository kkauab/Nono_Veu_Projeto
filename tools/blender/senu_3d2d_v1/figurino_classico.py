"""Figurino "Senu clássico" (prévia 3): o Senu antigo das folhas originais, limpo e mais marcante.

Referência: art/pixelorama/senu/sources/*.png e assets/ui/senu_portrait_v7.png.
- Manto verde-petróleo sobre os DOIS ombros, longo, com barra recortada e debrum dourado.
- Ombreiras pequenas de bronze nos dois ombros.
- Faixa de cabeça de linho claro com pontas longas (ossos próprios, arrastam no movimento).
- Túnica e calça de linho claro, cinto de couro, pele morena; cabeça maior (proporção do antigo).
- Postura ereta e base de luta mais fechada. Tudo no rig; o mesmo esqueleto da v12.
"""
import math

import bpy
from mathutils import Matrix, Vector

from figurino_nilo import _material, _skinned

TINT = {
    "MI_Superhero_Male": (0.70, 0.52, 0.40),
    "MI_Regular_Male": (0.70, 0.52, 0.40),
    "Senu_linho_clavi": (1.50, 1.46, 1.34),
    "Senu_linho_mangas": (1.50, 1.46, 1.34),
    "Senu2D_linen_light": (1.95, 1.88, 1.72),
    "Senu_faixa_vinho": (0.95, 2.2, 1.5),          # faixa vinho -> cinto de couro castanho
    "Senu2D_band": (2.5, 3.6, 4.8),                 # faixa de cabeça -> linho claro
    "Senu2D_band_shadow": (3.5, 9.0, 11.0),
}
CAPE_RGB = (0.009, 0.20, 0.185)     # verde-petróleo (sRGB ~24,124,119)
TRIM_RGB = (0.78, 0.50, 0.13)       # debrum dourado da barra
BRONZE_RGB = (0.72, 0.38, 0.06)     # ombreiras (sRGB ~220,165,70)
BAND_RGB = (0.80, 0.72, 0.52)       # pontas da faixa (linho claro, sRGB ~231,221,190)
HEAD_SCALE = 1.32
POSTURE = {"spine_01": ("pitch", -5), "spine_02": ("pitch", -8), "spine_03": ("pitch", -8), "clavicle_l": ("twist", 7),
           "clavicle_r": ("twist", -7), "neck_01": ("pitch", -6), "Head": ("pitch", -4)}
SHOULDER_OUT = 0.015
RIBBONS = {"a": (Vector((-0.05, 0.11, 1.765)), Vector((-0.16, 0.44, 1.46)), 0.036),
           "b": (Vector((0.0, 0.11, 1.76)), Vector((0.06, 0.41, 1.42)), 0.032)}


def _mantle(rig):
    bones = rig.data.bones
    chains = []
    for c in range(3):
        pts = [bones[f"cape_{c}_{r}"].head_local.copy() for r in range(4)]
        tail = bones[f"cape_{c}_3"].tail_local.copy()
        pts += [tail, tail + (tail - bones[f"cape_{c}_3"].head_local) * 0.30]
        # Manto estreito e colado às costas (como nas folhas originais): encolhe a abertura lateral.
        top = pts[0]
        pts = [Vector((p.x * (0.62 - 0.12 * i / 5), top.y + (p.y - top.y) * 0.55, p.z)) for i, p in enumerate(pts)]
        chains.append(pts)
    rows = len(chains[0])
    # Colunas: espelho das cadeias no ombro direito + centro + cadeias reais no ombro esquerdo.
    cols = []  # (função ponto(r), osso da cadeia, lado)
    def mirror(c):
        return lambda r: Vector((-chains[c][r].x, chains[c][r].y, chains[c][r].z))
    specs = [(mirror(2), 2, "r", 0.05), (mirror(1), 1, "r", 0.0), (mirror(0), 0, "r", 0.0),
             (lambda r: (chains[0][r] + mirror(0)(r)) / 2 + Vector((0, 0.02, 0)), 0, "c", 0.0),
             (lambda r: chains[0][r], 0, "l", 0.0), (lambda r: chains[1][r], 1, "l", 0.0),
             (lambda r: chains[2][r], 2, "l", 0.05)]
    ncol = len(specs)
    verts, weights = [], []
    for r in range(rows):
        for k, (point, chain, side, out) in enumerate(specs):
            p = point(r) + Vector((0, 0.04, 0))
            if k in (0, ncol - 1):
                p.x += out if side == "l" else -out
            if r == rows - 1 and k % 2:
                p.z += 0.07  # barra recortada (dentes alternados)
            verts.append(p)
            seg = min(r, 3)
            if r == 0:
                w = {"spine_03": 0.5, ("clavicle_r" if side == "r" else "clavicle_l"): 0.5}
            else:
                w = {f"cape_{chain}_{seg}": 0.85 if r > 1 else 0.6, "spine_03": 0.15 if r > 1 else 0.4}
            weights.append(w)
    faces, trim = [], []
    for r in range(rows - 1):
        for k in range(ncol - 1):
            a = r * ncol + k
            faces.append((a, a + 1, a + 1 + ncol, a + ncol))
            trim.append(r == rows - 2)
    obj = _skinned("Senu_Manto_Classico", verts, faces, weights, rig, _material("Senu_manto_petroleo", CAPE_RGB))
    obj.data.materials.append(_material("Senu_manto_debrum", TRIM_RGB))
    for poly, is_trim in zip(obj.data.polygons, trim):
        if is_trim:
            poly.material_index = 1
    sol = obj.modifiers.new("Espessura", "SOLIDIFY")
    sol.thickness = 0.018
    return obj


def _pauldrons(rig):
    for side, sign in (("l", 1), ("r", -1)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=7, radius=1.0)
        tmp = bpy.context.active_object
        head = rig.data.bones[f"upperarm_{side}"].head_local
        center = head + Vector((0.02 * sign, 0.0, 0.03))
        verts, weights = [], []
        for v in tmp.data.vertices:
            co = v.co.copy()
            co.z = max(co.z, -0.15)
            co = Matrix.Rotation(math.radians(-26 * sign), 3, "Y") @ co
            verts.append(center + Vector((co.x * 0.088, co.y * 0.085, co.z * 0.06)))
            weights.append({f"upperarm_{side}": 0.75, f"clavicle_{side}": 0.25})
        faces = [tuple(p.vertices) for p in tmp.data.polygons]
        bpy.data.objects.remove(tmp, do_unlink=True)
        _skinned(f"Senu_Ombreira_{side}", verts, faces, weights, rig, _material(f"Senu_ombreira_{side}", BRONZE_RGB))


def _ribbons(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for key, (a, b, _) in RIBBONS.items():
        parent = eb["Head"]
        for i in range(3):
            bone = eb.new(f"faixa_{key}_{i}")
            bone.head = a.lerp(b, i / 3)
            bone.tail = a.lerp(b, (i + 1) / 3)
            bone.parent = parent
            bone.use_connect = i > 0
            parent = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    mat = _material("Senu_faixa_linho", BAND_RGB)
    for key, (a, b, width) in RIBBONS.items():
        side = Vector((1, 0, 0)) * width
        verts, weights = [], []
        for i in range(4):
            p = a.lerp(b, i / 3)
            taper = 1.0 - 0.3 * i / 3
            verts += [p - side * taper, p + side * taper]
            bone = f"faixa_{key}_{min(i, 2)}" if i else "Head"
            weights += [{bone: 1.0}, {bone: 1.0}]
        faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(3)]
        _skinned(f"Senu_Faixa_{key}", verts, faces, weights, rig, mat)


def build(rig):
    _mantle(rig)
    _pauldrons(rig)
    _ribbons(rig)


def pose(rig, swing=(0.0, 0.0, 0.0), narrow=0.0):
    import pose_ops as P
    rig.pose.bones["Head"].scale = (HEAD_SCALE,) * 3
    P.update()
    for bone, (axis, value) in POSTURE.items():
        P.rotate_axis(rig, bone, axis, value)
    P.translate(rig, "upperarm_l", (SHOULDER_OUT, 0, 0.005))
    P.translate(rig, "upperarm_r", (-SHOULDER_OUT, 0, 0.005))
    if narrow > 0.0:
        # Base de luta mais fechada: tornozelos aproximam-se da linha do quadril (só no plano do chão).
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {}
        for s, leg in legs.items():
            a = leg["ankle"]
            lift[s] = ((pelvis.x - a.x) * narrow, (pelvis.y - a.y) * narrow * 0.5, 0.0)
        P.solve_legs(rig, legs, lift)
    for key in RIBBONS:
        for i in range(3):
            k = 0.6 + 0.4 * i
            P.rotate_axis(rig, f"faixa_{key}_{i}", "pitch", swing[0] * k - 14 * k)
            P.rotate_axis(rig, f"faixa_{key}_{i}", "roll", swing[1] * k + (8 if key == "a" else -6))


# ---------------------------------------------------------------- paleta v2 (13/12/2026)
# Pedido do Kauã: Senu destoava dos moradores/inimigos 3D+2D por estar claro demais. Linho cru terroso no lugar do
# bege quase branco, calça e faixa da cabeça mais escuras, capa verde-petróleo mais fechada, bronze e couro gastos.
# Alvos tirados da paleta de figurino_morador.py (WHITE/CREAM/BRONZE/LEATHER); a pele não muda.
PALETA = "v1"


def paleta_v2():
    global CAPE_RGB, TRIM_RGB, BRONZE_RGB, BAND_RGB, PALETA
    PALETA = "v2"
    TINT.update({
        "Senu_linho_clavi": (0.94, 0.82, 0.62),      # túnica: linho cru terroso
        "Senu_linho_mangas": (0.90, 0.78, 0.59),
        "Senu2D_linen_light": (0.78, 0.62, 0.43),     # calça: areia escura terrosa
        "Senu_faixa_vinho": (0.62, 1.30, 0.86),       # cinto: couro gasto
        "Senu2D_band": (1.35, 1.85, 2.35),            # faixa da cabeça: linho escuro
        "Senu2D_band_shadow": (1.9, 4.6, 5.6),
    })
    CAPE_RGB = (0.007, 0.135, 0.128)    # verde-petróleo fechado (sRGB ~20,103,100)
    TRIM_RGB = (0.50, 0.30, 0.075)      # debrum de bronze gasto
    BRONZE_RGB = (0.46, 0.25, 0.055)    # ombreiras gastas (= BRONZE dos moradores)
    BAND_RGB = (0.40, 0.32, 0.20)       # pontas da faixa em linho escuro
