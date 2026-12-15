"""Senu 3D+2D v1 — base comum do Blender (cena, material toon, câmera, pós-processo).

Executado dentro do Blender 5.x. Não altera o glb da v12: importa uma cópia em memória.
"""
import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[3]
MODEL = ROOT / "assets/models/senu_quaternius_v12/senu.glb"

# Grade do sprite: tile fixo com o pivô dos pés sempre no mesmo pixel.
TILE = (136, 136)
PIVOT = (68, 96)
# 45 graus como a v12 (mesma projeção do chão do mapa).
ELEVATION = math.radians(45.0)
# Escala ortográfica calibrada para ~44 px de altura em pé (ver calibrate()).
PIXELS_PER_METER = 25.5
# Luz fixa da esquerda (mesmo vetor da v12, convertido de Godot Y-up para Blender Z-up).
LIGHT = Vector((-0.59, -0.32, 0.74)).normalized()
# Três tons (sombra fria/oliva, meio-tom, luz ocre) e limiares da v12.
TONES = ((0.42, 0.42, 0.52), (0.90, 0.86, 0.78), (1.38, 1.24, 0.98))
THRESHOLDS = (0.05, 0.55)
OUTLINE = np.array([0.075, 0.055, 0.06])


FIGURINO = None  # None = v1 (figurino da v12); "nilo" = prévia 2; "classico" = prévia 3


# Armas do glb que um figurino quer manter (ex.: as adagas do Corredor do porto). Padrão: só o Khopesh.
KEEP_WEAPONS = ("__nenhuma__",)


def reset_scene(figurino=None):
    global FIGURINO
    FIGURINO = figurino
    _FLAT.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MODEL))
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        name = obj.name
        if name == "Icosphere" or (name.startswith(("Weapon_Daggers_", "Weapon_Spear_")) and not name.startswith(KEEP_WEAPONS)):
            bpy.data.objects.remove(obj, do_unlink=True)
    rig = bpy.data.objects["Senu_Quaternius_Rig"]
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = None
    tint = {}
    if figurino:
        import importlib
        module = importlib.import_module("figurino_" + figurino)
        module.build(rig)
        tint = module.TINT
    _toon_materials(tint)
    _camera(scene)
    _render_settings(scene)
    return scene, rig


_FLAT = {}


def _flat_texture(image, size=48):
    """Reduz a textura a blocos de cor chapada: no sprite de 44 px só ficam as áreas de cor."""
    if image.name not in _FLAT:
        flat = image.copy()
        flat.name = image.name + "_chapada"
        flat.scale(size, size)
        _FLAT[image.name] = flat
    return _FLAT[image.name]


def _toon_materials(tint=None):
    """Emissão pura: N·L fixo em espaço de mundo, rampa constante de 3 tons, sem AA nem luzes."""
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        principled = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if principled is None:
            continue
        base_in = principled.inputs["Base Color"]
        link = base_in.links[0] if base_in.links else None
        src = link.from_socket if link else None
        color = tuple(base_in.default_value)
        for n in list(nt.nodes):
            if n.type in ("BSDF_PRINCIPLED", "OUTPUT_MATERIAL"):
                nt.nodes.remove(n)
            elif n.type == "TEX_IMAGE" and n.image is not None:
                n.interpolation = "Closest"
                n.image = _flat_texture(n.image)
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = LIGHT
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        els = ramp.color_ramp.elements
        els[0].position = 0.0
        els[0].color = (*TONES[0], 1)
        els[1].position = (THRESHOLDS[0] + 1) / 2
        els[1].color = (*TONES[1], 1)
        e3 = els.new((THRESHOLDS[1] + 1) / 2)
        e3.color = (*TONES[2], 1)
        remap = nt.nodes.new("ShaderNodeMapRange")  # [-1,1] -> [0,1]
        remap.inputs["From Min"].default_value = -1
        remap.inputs["From Max"].default_value = 1
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        nt.links.new(geo.outputs["Normal"], dot.inputs[0])
        nt.links.new(dot.outputs["Value"], remap.inputs["Value"])
        nt.links.new(remap.outputs["Result"], ramp.inputs["Fac"])
        if src is not None:
            nt.links.new(src, mul.inputs["A"])
        else:
            mul.inputs["A"].default_value = color
        nt.links.new(ramp.outputs["Color"], mul.inputs["B"])
        tinted = mul
        if tint and mat.name in tint:
            tinted = nt.nodes.new("ShaderNodeMix")
            tinted.data_type = "RGBA"
            tinted.blend_type = "MULTIPLY"
            tinted.inputs["Factor"].default_value = 1.0
            nt.links.new(mul.outputs["Result"], tinted.inputs["A"])
            tinted.inputs["B"].default_value = (*tint[mat.name], 1)
        nt.links.new(tinted.outputs["Result"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
        mat.use_backface_culling = False


def _camera(scene):
    cam_data = bpy.data.cameras.new("SpriteCam")
    cam_data.type = "ORTHO"
    w, h = TILE
    cam_data.ortho_scale = max(w, h) / PIXELS_PER_METER
    cam = bpy.data.objects.new("SpriteCam", cam_data)
    scene.collection.objects.link(cam)
    # Câmera olhando a origem de frente (-Y), elevada 45 graus.
    dist = 20.0
    cam.location = Vector((0, -dist * math.cos(ELEVATION), dist * math.sin(ELEVATION)))
    cam.rotation_euler = (math.pi / 2 - ELEVATION, 0, 0)
    # Desloca o quadro para que a origem do chão caia no centro do pixel PIVOT.
    span = max(w, h)
    cam_data.shift_x = -((PIVOT[0] + 0.5) - w / 2) / span
    cam_data.shift_y = ((PIVOT[1] + 0.5) - h / 2) / span
    scene.camera = cam


def _render_settings(scene):
    r = scene.render
    r.engine = "BLENDER_EEVEE"
    r.resolution_x, r.resolution_y = TILE
    r.resolution_percentage = 100
    r.film_transparent = True
    r.filter_size = 0.0
    r.image_settings.file_format = "PNG"
    r.image_settings.color_mode = "RGBA"
    r.image_settings.color_depth = "8"
    scene.eevee.taa_render_samples = 1
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.display_settings.display_device = "sRGB"
    world = bpy.data.worlds.new("Black")
    world.color = (0, 0, 0)
    scene.world = world
    scene.render.fps = 24


# ---------------------------------------------------------------- poses

def set_action(rig, name):
    act = bpy.data.actions[name]
    rig.animation_data.action = act
    if hasattr(rig.animation_data, "action_slot") and act.slots:
        rig.animation_data.action_slot = act.slots[0]
    return act


def sample_clip(scene, rig, clip, seconds):
    """Lê a pose local de todos os ossos do clipe no tempo dado (24 qps)."""
    set_action(rig, clip)
    scene.frame_set(int(math.floor(seconds * 24)), subframe=(seconds * 24) % 1.0)
    pose = {}
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pose[pb.name] = (pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy())
    rig.animation_data.action = None
    return pose


def blend(a, b, t):
    out = {}
    for name, (la, qa, sa) in a.items():
        lb, qb, sb = b[name]
        out[name] = (la.lerp(lb, t), qa.slerp(qb, t), sa.lerp(sb, t))
    return out


def apply_pose(rig, pose, offsets=None, root_offset=None):
    """Escreve a pose e soma ajustes do rig (rotações em graus por osso, eixo local XYZ)."""
    for pb in rig.pose.bones:
        loc, rot, scl = pose[pb.name]
        pb.rotation_mode = "QUATERNION"
        pb.location = loc
        q = rot.copy()
        if offsets and pb.name in offsets:
            ex, ey, ez = (math.radians(v) for v in offsets[pb.name])
            from mathutils import Euler
            q = q @ Euler((ex, ey, ez), "XYZ").to_quaternion()
        pb.rotation_quaternion = q
        pb.scale = scl
    if root_offset is not None:
        rig.pose.bones["root"].location = rig.pose.bones["root"].location + Vector(root_offset)


def face(rig, direction):
    """Direção 0=direita, 1=baixo-direita, 2=baixo ... 7=cima-direita (convenção do jogo)."""
    rig.rotation_mode = "XYZ"
    rig.rotation_euler = (rig.rotation_euler.x, rig.rotation_euler.y, math.radians((2 - direction) * 45.0))


# ---------------------------------------------------------------- render + pixel pass

def render_rgba(scene, scratch):
    bpy.context.view_layer.update()
    scene.render.filepath = str(scratch)
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(str(scratch), check_existing=False)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()
    bpy.data.images.remove(img)
    return px


def pixel_pass(px, palette_levels=24):
    """Alfa binário, cores quantizadas e contorno externo de 1 px escurecido pela cor vizinha."""
    alpha = px[..., 3] >= 0.5
    rgb = np.clip(np.round(px[..., :3] * palette_levels) / palette_levels, 0, 1)
    out = np.zeros_like(px)
    out[alpha, :3] = rgb[alpha]
    out[alpha, 3] = 1.0
    h, w = alpha.shape
    pad = np.pad(alpha, 1)
    neigh = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    ring = neigh & ~alpha
    # Cor do contorno: tom escuro levemente tingido pela cor do pixel vizinho.
    prgb = np.pad(out[..., :3], ((1, 1), (1, 1), (0, 0)))
    pal = np.pad(alpha, 1).astype(np.float32)[..., None]
    acc = (prgb[:-2, 1:-1] * pal[:-2, 1:-1] + prgb[2:, 1:-1] * pal[2:, 1:-1]
           + prgb[1:-1, :-2] * pal[1:-1, :-2] + prgb[1:-1, 2:] * pal[1:-1, 2:])
    cnt = pal[:-2, 1:-1] + pal[2:, 1:-1] + pal[1:-1, :-2] + pal[1:-1, 2:]
    tint = acc / np.maximum(cnt, 1)
    edge = OUTLINE + tint * 0.18
    out[ring, :3] = np.round(edge[ring] * palette_levels) / palette_levels
    out[ring, 3] = 1.0
    return out


def save_png(px, path):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    h, w = px.shape[:2]
    img = bpy.data.images.new(path.stem, w, h, alpha=True)
    img.pixels[:] = px[::-1].ravel()
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def used_rect(px):
    ys, xs = np.nonzero(px[..., 3] > 0.5)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)
