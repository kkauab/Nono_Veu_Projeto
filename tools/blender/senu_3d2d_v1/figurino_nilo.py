"""Figurino "Guerreiro do Nilo" sobre o MESMO esqueleto da v12 (as animações continuam valendo).

- Capa verde-petróleo longa presa no ombro esquerdo: malha nova pesada nos ossos cape_* do rig.
- Ombreira de bronze no ombro esquerdo (presa ao upperarm_l).
- Duas pontas de faixa de cabeça com ossos novos (faixa_a/b_*) que seguem o movimento.
- Cabeça um pouco maior e ombros mais abertos, feitos no rig (pose), nunca no sprite.
- Contraste: pele mais quente/escura, linho mais claro, capa saturada.
"""
import math

import bpy
from mathutils import Matrix, Vector

# Multiplicadores de cor por material (aplicados antes da rampa toon).
TINT = {
    "MI_Superhero_Male": (0.74, 0.56, 0.44),
    "MI_Regular_Male": (0.74, 0.56, 0.44),
    "Senu_linho_clavi": (1.45, 1.40, 1.28),
    "Senu_linho_mangas": (1.45, 1.40, 1.28),
    "Senu2D_linen_light": (0.62, 0.55, 0.46),
}
CAPE_RGB = (0.009, 0.216, 0.195)    # verde-petróleo vivo (linear; sRGB 24,128,122)
CAPE_IN_RGB = (0.02, 0.10, 0.11)
BRONZE_RGB = (0.61, 0.26, 0.03)     # bronze polido (sRGB 205,140,50)
SASH_RGB = (0.40, 0.012, 0.017)     # vinho forte (sRGB 170,30,35)
HEAD_SCALE = 1.13
POSTURE = {"spine_02": ("pitch", -7), "spine_03": ("pitch", -7), "clavicle_l": ("twist", 9),
           "clavicle_r": ("twist", -9), "neck_01": ("pitch", -6), "Head": ("pitch", -5)}
SHOULDER_OUT = 0.03
# Pontas da faixa em espaço da armadura (nó atrás da cabeça -> costas).
RIBBONS = {"a": (Vector((-0.05, 0.11, 1.765)), Vector((-0.12, 0.37, 1.53)), 0.030),
           "b": (Vector((0.0, 0.11, 1.76)), Vector((0.04, 0.33, 1.50)), 0.026)}


def _material(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    return mat


def _skinned(name, verts, faces, weights, rig, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = rig
    obj.matrix_parent_inverse = Matrix.Identity(4)
    for i, ws in enumerate(weights):
        for bone, w in ws.items():
            group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
            group.add([i], w, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return obj


def _cape(rig):
    bones = rig.data.bones
    chains = []
    for c in range(3):
        pts = [bones[f"cape_{c}_{r}"].head_local.copy() for r in range(4)]
        tail = bones[f"cape_{c}_3"].tail_local.copy()
        pts.append(tail)
        pts.append(tail + (tail - bones[f"cape_{c}_3"].head_local) * 0.45)  # capa mais longa
        chains.append(pts)
    rows = len(chains[0])
    # 5 linhas verticais: borda interna (perto do pescoço), 3 cadeias, borda externa.
    columns = []
    for r in range(rows):
        inner = chains[0][r] + Vector((-0.11, 0.01, 0.0))
        outer = chains[2][r] + Vector((0.05, 0.02, 0.0))
        columns.append([inner, chains[0][r], chains[1][r], chains[2][r], outer])
    verts, weights = [], []
    for r in range(rows):
        for k, p in enumerate(columns[r]):
            # Dobras: colunas alternadas recuam/avançam para a rampa toon marcar o tecido.
            fold = (0.0, 0.03, -0.005, 0.035, 0.0)[k] * min(1.0, r / 2.0)
            verts.append(p + Vector((0, 0.035 + fold, 0.0)))
            c = min(max(k - 1, 0), 2)
            seg = min(r, 3)
            w = {f"cape_{c}_{seg}": 1.0}
            if r == 0:
                w = {f"cape_{c}_0": 0.5, "clavicle_l": 0.3, "spine_03": 0.2}
            weights.append(w)
    faces = []
    for r in range(rows - 1):
        for k in range(4):
            a = r * 5 + k
            faces.append((a, a + 1, a + 6, a + 5))
    obj = _skinned("Senu_Capa_Nilo", verts, faces, weights, rig, _material("Senu_capa_petroleo", CAPE_RGB))
    sol = obj.modifiers.new("Espessura", "SOLIDIFY")
    sol.thickness = 0.018
    # Modificador de espessura depois da armadura.
    return obj


def _pauldron(rig):
    """Meia casca de bronze pesada no braço/clavícula esquerdos (acompanha o ombro sem flutuar)."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1.0)
    tmp = bpy.context.active_object
    head = rig.data.bones["upperarm_l"].head_local
    center = head + Vector((0.025, 0.0, 0.035))
    verts, weights = [], []
    for v in tmp.data.vertices:
        co = v.co.copy()
        co.z = max(co.z, -0.15)
        # Inclina a casca para fora do ombro.
        co = Matrix.Rotation(math.radians(-28), 3, "Y") @ co
        verts.append(center + Vector((co.x * 0.115, co.y * 0.105, co.z * 0.075)))
        weights.append({"upperarm_l": 0.75, "clavicle_l": 0.25})
    faces = [tuple(p.vertices) for p in tmp.data.polygons]
    bpy.data.objects.remove(tmp, do_unlink=True)
    return _skinned("Senu_Ombreira_Bronze", verts, faces, weights, rig, _material("Senu_ombreira_bronze", BRONZE_RGB))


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
    mat = _material("Senu_faixa_cabeca_vinho", SASH_RGB)
    for key, (a, b, width) in RIBBONS.items():
        side = Vector((1, 0, 0)) * width
        verts, weights = [], []
        for i in range(4):
            p = a.lerp(b, i / 3)
            taper = 1.0 - 0.35 * i / 3
            verts += [p - side * taper, p + side * taper]
            bone = f"faixa_{key}_{min(i, 2)}" if i else "Head"
            weights += [{bone: 1.0}, {bone: 1.0}]
        faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(3)]
        _skinned(f"Senu_Faixa_{key}", verts, faces, weights, rig, mat)


def build(rig):
    _cape(rig)
    _pauldron(rig)
    _ribbons(rig)


def pose(rig, swing=(0.0, 0.0, 0.0)):
    """Ajustes de proporção no rig + faixa da cabeça com atraso (swing: graus pitch/roll de arrasto)."""
    import pose_ops as P
    rig.pose.bones["Head"].scale = (HEAD_SCALE,) * 3
    P.update()
    # Postura de guerreiro: coluna mais reta, peito aberto (ombros para trás) e queixo erguido.
    for bone, deg in POSTURE.items():
        axis, value = deg
        P.rotate_axis(rig, bone, axis, value)
    P.translate(rig, "upperarm_l", (SHOULDER_OUT, 0, 0.008))
    P.translate(rig, "upperarm_r", (-SHOULDER_OUT, 0, 0.008))
    for key in RIBBONS:
        for i in range(3):
            k = 0.6 + 0.4 * i
            P.rotate_axis(rig, f"faixa_{key}_{i}", "pitch", swing[0] * k - 14 * k)
            P.rotate_axis(rig, f"faixa_{key}_{i}", "roll", swing[1] * k + (6 if key == "a" else -4))
