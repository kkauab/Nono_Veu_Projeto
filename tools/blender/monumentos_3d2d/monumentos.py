"""Monumentos 3D+2D do Porto (fase 1 da ampliação, 13/12/2026) — protótipo.

Modela no Blender, por código, monumentos na escala dos personagens 3D+2D e os
renderiza com o mesmo material toon e o mesmo pós-processo do Senu (senu_rig).
A câmera é a do chão do mapa: isométrica 2:1 (azimute 45°, elevação 30°).
A escala vertical é calibrada pelo próprio glb do Senu, que mede 44 px em pé.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/monumentos_3d2d/monumentos.py -- farol obelisco
Saída: qa/monumentos_3d2d/<nome>.png e <nome>.json (pivô = canto da frente da base).
Não altera o atlas do jogo (assets/world/port_pixel_v7.png).
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "senu_3d2d_v1"))
import senu_rig as R  # noqa: E402

ROOT = R.ROOT
OUT = ROOT / "qa/monumentos_3d2d"
SCRATCH = ROOT / "tmp/monumento_render.png"
SENU_PX = 44.0
ELEVATION = math.radians(30.0)          # 2:1, igual aos losangos de 64 × 32
AZIMUTH = math.radians(45.0)

# Arenito do porto: ocre queimado, como o atlas v7 (cores colhidas de port_pixel_v7.png).
SANDSTONE = (0.42, 0.30, 0.17)
SANDSTONE_DARK = (0.28, 0.20, 0.12)
SAND = (0.50, 0.38, 0.21)
GRANITE = (0.26, 0.20, 0.17)
BRONZE = (0.12, 0.20, 0.19)      # bronze velho, esverdeado
GOLD = (0.55, 0.38, 0.17)        # ouro gasto
FIRE = (1.0, 0.62, 0.22)
GRIME = (0.20, 0.13, 0.08)       # fuligem e umidade que escorrem
MOSS = (0.30, 0.31, 0.18)        # oliva do salitre e do musgo seco
# Tons do toon mais contidos que os do Senu: pedra não brilha como pele e tecido.
TONES = ((0.40, 0.37, 0.38), (0.80, 0.75, 0.66), (1.10, 1.02, 0.86))
# Paleta final: cada pixel cai na cor mais próxima do atlas v7, com o contorno escuro dele.
PALETTE = ["14252c", "332e28", "4b3b2d", "5a623e", "674d34", "846443", "a27d50", "a49e66",
           "bdad89", "c39e65", "be733a", "e0a040", "f3d27a", "251f1b", "5e4630", "93714a", "3d3027", "b08a58", "2c5b61", "3c5659", "1e343a"]
OUTLINE = "251f1b"


def _rgb(hexa):
    return np.array([int(hexa[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32)


def palette_pass(px):
    """Contorno de 1 px e cada pixel opaco trocado pela cor mais próxima da paleta v7."""
    R.OUTLINE = _rgb(OUTLINE)
    out = R.pixel_pass(px)
    alpha = out[..., 3] > 0.5
    pal = np.stack([_rgb(h) for h in PALETTE])
    rgb = out[alpha, :3]
    # Distância com peso no verde (luminância) e no vermelho (ocres).
    weight = np.array([3.0, 4.0, 2.0], dtype=np.float32)
    dist = (((rgb[:, None, :] - pal[None, :, :]) ** 2) * weight).sum(-1)
    out[alpha, :3] = pal[dist.argmin(1)]
    return out


def _node(nt, kind, **inputs):
    node = nt.nodes.new(kind)
    for key, value in inputs.items():
        node.inputs[key].default_value = value
    return node


def _mix(nt, a, b, factor, blend="MIX"):
    node = nt.nodes.new("ShaderNodeMix")
    node.data_type = "RGBA"
    node.blend_type = blend
    for socket, value in ((node.inputs["A"], a), (node.inputs["B"], b), (node.inputs["Factor"], factor)):
        if isinstance(value, (tuple, list)):
            socket.default_value = value if len(value) == 4 else (*value, 1)
        elif isinstance(value, float):
            socket.default_value = value
        else:
            nt.links.new(value, socket)
    return node.outputs["Result"]


def _step(nt, value, low, high, scale=None):
    """Ruído → fator 0/1 com faixa estreita (mancha de borda dura, boa para pixel)."""
    remap = _node(nt, "ShaderNodeMapRange", **{"From Min": low, "From Max": high})
    remap.clamp = True
    nt.links.new(value, remap.inputs["Value"])
    return remap.outputs["Result"]


def material(name, color, blocks=None, weather=1.0):
    """Pedra envelhecida: fiadas com junta e pedras de tom desigual, fuligem que escorre,
    base suja de areia e manchas de salitre. Tudo em coordenadas do mundo (z = chão)."""
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    pos = nt.nodes.new("ShaderNodeNewGeometry").outputs["Position"]
    split = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(pos, split.inputs["Vector"])
    color4 = (*color, 1)
    base = None
    if blocks:
        add_xy = nt.nodes.new("ShaderNodeMath")
        add_xy.operation = "ADD"
        nt.links.new(split.outputs["X"], add_xy.inputs[0])
        nt.links.new(split.outputs["Y"], add_xy.inputs[1])
        join = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(add_xy.outputs["Value"], join.inputs["X"])
        nt.links.new(split.outputs["Z"], join.inputs["Y"])
        brick = _node(nt, "ShaderNodeTexBrick", Scale=1.0, **{"Brick Width": blocks[0], "Row Height": blocks[1],
                      "Mortar Size": 0.045, "Bias": 0.0})
        brick.inputs["Color1"].default_value = (*(c * 1.08 for c in color), 1)
        brick.inputs["Color2"].default_value = (color[0] * 0.80, color[1] * 0.80, color[2] * 0.78, 1)
        brick.inputs["Mortar"].default_value = (*(c * 0.45 for c in color), 1)
        brick.offset = 0.5
        brick.squash = 1.0
        nt.links.new(join.outputs["Vector"], brick.inputs["Vector"])
        base = brick.outputs["Color"]
    else:
        base = color4
    if weather > 0:
        # Manchas largas de desgaste (pedra mais escura e mais clara).
        blotch = _node(nt, "ShaderNodeTexNoise", Scale=0.55, Detail=2.0)
        nt.links.new(pos, blotch.inputs["Vector"])
        base = _mix(nt, base, (color[0] * 0.72, color[1] * 0.70, color[2] * 0.66), _step(nt, blotch.outputs["Fac"], 0.58, 0.60))
        bleach = _node(nt, "ShaderNodeTexNoise", Scale=0.9, Detail=1.0)
        nt.links.new(pos, bleach.inputs["Vector"])
        base = _mix(nt, base, (*SAND, 1), _step(nt, bleach.outputs["Fac"], 0.68, 0.69))
        # Fuligem e umidade escorrendo: ruído esticado na vertical.
        stretch = nt.nodes.new("ShaderNodeVectorMath")
        stretch.operation = "MULTIPLY"
        stretch.inputs[1].default_value = (3.2, 3.2, 0.22)
        nt.links.new(pos, stretch.inputs[0])
        streak = _node(nt, "ShaderNodeTexNoise", Scale=1.0, Detail=1.0)
        nt.links.new(stretch.outputs["Vector"], streak.inputs["Vector"])
        base = _mix(nt, base, (*GRIME, 1), _step(nt, streak.outputs["Fac"], 0.62, 0.63), "MIX")
        # Salitre/musgo seco nas juntas baixas.
        moss = _node(nt, "ShaderNodeTexNoise", Scale=1.6, Detail=2.0)
        nt.links.new(pos, moss.inputs["Vector"])
        low = _node(nt, "ShaderNodeMapRange", **{"From Min": 2.2, "From Max": 0.4})
        nt.links.new(split.outputs["Z"], low.inputs["Value"])
        moss_mask = nt.nodes.new("ShaderNodeMath")
        moss_mask.operation = "MULTIPLY"
        nt.links.new(_step(nt, moss.outputs["Fac"], 0.63, 0.64), moss_mask.inputs[0])
        nt.links.new(low.outputs["Result"], moss_mask.inputs[1])
        base = _mix(nt, base, (*MOSS, 1), moss_mask.outputs["Value"])
        # Areia acumulada no pé das paredes: faixa irregular até ~0,6 m.
        sand_edge = _node(nt, "ShaderNodeTexNoise", Scale=2.0, Detail=1.0)
        nt.links.new(pos, sand_edge.inputs["Vector"])
        height = nt.nodes.new("ShaderNodeMath")
        height.operation = "ADD"
        nt.links.new(split.outputs["Z"], height.inputs[0])
        nt.links.new(sand_edge.outputs["Fac"], height.inputs[1])
        base = _mix(nt, base, (*SAND, 1), _step(nt, height.outputs["Value"], 0.85, 0.82))
    if isinstance(base, tuple):
        bsdf.inputs["Base Color"].default_value = base
    else:
        nt.links.new(base, bsdf.inputs["Base Color"])
    return mat


def flat(name, color):
    return material(name, color, None, weather=0.0)


def add(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def box(size, at, mat, name="box", rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return add(obj, mat)


def frustum(bottom, top, height, z, mat, sides=4, name="frustum", at=(0, 0)):
    """Tronco de pirâmide (ou de prisma) com a base em z."""
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=bottom, radius2=top, depth=height,
                                    location=(at[0], at[1], z + height / 2), rotation=(0, 0, math.pi / sides))
    obj = bpy.context.object
    obj.name = name
    return add(obj, mat)


def cylinder(radius, height, z, mat, sides=16, at=(0, 0), name="cyl"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=height, location=(at[0], at[1], z + height / 2))
    obj = bpy.context.object
    obj.name = name
    return add(obj, mat)


# ---------------------------------------------------------------- desgaste

RNG = np.random.default_rng(7)


def cut(obj, cutter):
    """Diferença booleana aplicada; o cortador some."""
    mod = obj.modifiers.new("corte", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def chip(obj, count, size=(0.25, 0.55), min_z=0.15):
    """Lascas nas arestas: cubos girados arrancados de pontos ao longo das arestas da malha."""
    mesh = obj.data
    world = obj.matrix_world
    edges = []
    for e in mesh.edges:
        a, b = world @ mesh.vertices[e.vertices[0]].co, world @ mesh.vertices[e.vertices[1]].co
        if max(a.z, b.z) > min_z and (a - b).length > 0.3:
            edges.append((a, b))
    for _ in range(count):
        a, b = edges[RNG.integers(len(edges))]
        at = a.lerp(b, float(RNG.uniform(0.1, 0.9)))
        s = float(RNG.uniform(*size))
        bpy.ops.mesh.primitive_cube_add(size=1, location=at,
                                        rotation=tuple(float(v) for v in RNG.uniform(0, math.pi, 3)))
        cutter = bpy.context.object
        cutter.scale = (s, s * float(RNG.uniform(0.6, 1.2)), s * float(RNG.uniform(0.5, 1.0)))
        bpy.ops.object.transform_apply(scale=True)
        cut(obj, cutter)


def rubble(center, radius, count, mat, size=(0.18, 0.5), z=0.0):
    """Blocos caídos espalhados (pedra de cantaria quebrada)."""
    for _ in range(count):
        ang = float(RNG.uniform(0, math.tau))
        dist = float(RNG.uniform(radius * 0.55, radius))
        s = float(RNG.uniform(*size))
        box((s * float(RNG.uniform(1.0, 1.8)), s, s * float(RNG.uniform(0.6, 1.0))),
            (center[0] + math.cos(ang) * dist, center[1] + math.sin(ang) * dist, z + s * 0.35),
            mat, "entulho", rot=(float(RNG.uniform(-.4, .4)), float(RNG.uniform(-.4, .4)), float(RNG.uniform(0, math.pi))))


def dune(at, size, mat):
    """Monte de areia meio enterrado encostado na base."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(at[0], at[1], 0), segments=14, ring_count=8)
    obj = bpy.context.object
    obj.name = "duna"
    obj.scale = size
    obj.rotation_euler = (0, 0, float(RNG.uniform(-0.15, 0.15)))
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    return add(obj, mat)


def recess(at, size, mat, name="vao"):
    """Vão escuro (janela, porta, seteira) levemente afundado na parede."""
    return box(size, at, mat, name)


def battered(size, z, mat, taper=0.18, at=(0, 0), name="talude"):
    """Bloco de paredes inclinadas (talude dos pilones egípcios): o topo recua `taper` de cada lado."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0], at[1], z + size[2] / 2))
    obj = bpy.context.object
    obj.name = name
    for v in obj.data.vertices:
        if v.co.z > 0:
            v.co.x *= 1 - 2 * taper / size[0]
            v.co.y *= 1 - 2 * taper / size[1]
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return add(obj, mat)


# Grupos sólidos: cada grupo vira um polígono de colisão no chão (envoltória dos pés).
SOLID = []


def solid(*objs):
    SOLID.append(list(objs))
    return objs[0]


# ---------------------------------------------------------------- monumentos

def farol():
    """Farol Partido: base quadrada, fuste octogonal e lanterna aberta à moda de Alexandria,
    gasto pelo sal e pela areia, com a cúpula rachada e colunas caídas. Cerca de 13 m."""
    stone = material("arenito", SANDSTONE, (0.9, 0.45))
    trim = material("arenito_escuro", SANDSTONE_DARK, (1.4, 0.3))
    sand = flat("areia", SAND)
    hole = flat("vao", (0.07, 0.05, 0.04))
    bronze = flat("bronze", BRONZE)
    gold = flat("ouro", GOLD)
    fire = flat("fogo", FIRE)
    plinth = solid(box((5.6, 5.6, 0.5), (0, 0, 0.25), trim, "embasamento"))
    chip(plinth, 7, (0.3, 0.6))
    body = frustum(2.55 * math.sqrt(2), 2.25 * math.sqrt(2), 5.2, 0.5, stone, 4, "corpo_quadrado")
    chip(body, 16, (0.3, 0.8), 0.8)
    cornice = box((4.9, 4.9, 0.3), (0, 0, 5.85), trim, "cornija_1")
    chip(cornice, 6, (0.3, 0.55))
    # Janelas estreitas e a porta (só as faces que a câmera vê: -X e -Y).
    for zz in (2.0, 3.8):
        for off in (-0.95, 0.95):
            recess((off, -2.42 + (zz - 0.5) * 0.058, zz), (0.32, 0.3, 0.75), hole, "janela")
            recess((-2.42 + (zz - 0.5) * 0.058, off, zz), (0.3, 0.32, 0.75), hole, "janela")
    recess((0, -2.5, 1.25), (0.95, 0.35, 1.5), hole, "porta")
    box((1.3, 0.25, 0.22), (0, -2.55, 2.1), trim, "verga")
    shaft = frustum(1.95, 1.75, 3.6, 6.0, stone, 8, "corpo_octogonal")
    chip(shaft, 10, (0.25, 0.6), 6.1)
    for i in range(3):
        a = math.radians(200 + i * 35)
        recess((math.cos(a) * 1.8, math.sin(a) * 1.8, 7.6 + (i % 2) * 0.6), (0.26, 0.26, 0.6), hole, "seteira")
    box((3.6, 3.6, 0.25), (0, 0, 9.72), trim, "cornija_2")
    cylinder(1.3, 0.2, 9.85, trim, 16, name="piso_lanterna")
    # Lanterna partida: cinco das oito colunas em pé, uma quebrada ao meio.
    for i in (0, 1, 2, 5, 6):
        a = i * math.pi / 4 + math.pi / 8
        height = 0.7 if i == 6 else 1.3
        box((0.28, 0.28, height), (math.cos(a) * 1.18, math.sin(a) * 1.18, 10.05 + height / 2), trim, "coluna")
    cylinder(0.65, 0.3, 10.05, bronze, 12, name="braseiro")
    frustum(0.55, 0.08, 0.9, 10.35, fire, 7, "fogo")
    # Cúpula rachada: um gomo arrancado deixa ver o fogo.
    ring = cylinder(1.4, 0.22, 11.35, bronze, 16, name="cupula_base")
    dome = frustum(1.25, 0.25, 0.85, 11.57, bronze, 16, "cupula")
    for part in (ring, dome):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.9, -0.9, 11.75), rotation=(0.3, -0.4, 0.8))
        cutter = bpy.context.object
        cutter.scale = (1.3, 1.0, 1.1)
        bpy.ops.object.transform_apply(scale=True)
        cut(part, cutter)
    cylinder(0.12, 0.8, 12.4, gold, 8, name="haste")
    box((0.3, 0.18, 0.5), (0.05, 0, 13.4), gold, "estatua", rot=(0.15, 0.2, 0.3))
    # Colunas e telhas caídas no terraço da lanterna e no chão.
    rubble((0, 0), 1.65, 5, trim, (0.12, 0.28), z=9.85)
    rubble((0, 0), 4.4, 14, trim, (0.2, 0.55))
    rubble((0, 0), 3.9, 4, bronze, (0.15, 0.3))
    # Areia que o vento empilhou nos cantos e junto da porta.
    dune((2.0, -2.9), (1.5, 0.45, 0.28), sand)
    dune((-2.95, 1.2), (0.45, 1.6, 0.3), sand)
    dune((-3.0, -2.9), (0.55, 0.55, 0.2), sand)
    return 5.6  # lado da base, em metros


def obelisco():
    """Obelisco de granito sobre pedestal de arenito, com hieróglifos gastos e piramídio de ouro
    sem brilho. Cerca de 7 m."""
    stone = material("arenito", SANDSTONE, (0.9, 0.45))
    granite = material("granito", GRANITE, None, weather=1.0)
    sand = flat("areia", SAND)
    hole = flat("vao", (0.07, 0.05, 0.04))
    gold = flat("ouro", GOLD)
    step = box((2.0, 2.0, 0.35), (0, 0, 0.175), stone, "degrau")
    chip(step, 5, (0.2, 0.4))
    ped = solid(box((1.45, 1.45, 0.9), (0, 0, 0.8), stone, "pedestal"))
    chip(ped, 6, (0.2, 0.4))
    shaft = frustum(0.62 * math.sqrt(2), 0.42 * math.sqrt(2), 5.6, 1.25, granite, 4, "fuste")
    chip(shaft, 6, (0.15, 0.3), 1.5)
    # Coluna de hieróglifos nas duas faces visíveis.
    for k in range(9):
        z = 1.7 + k * 0.5
        half = 0.62 - (z - 1.25) / 5.6 * 0.20
        w = 0.22 if k % 3 else 0.32
        recess((0, -half + 0.02, z), (w, 0.06, 0.22), hole, "glifo")
        recess((-half + 0.02, 0, z + 0.2), (0.06, w, 0.22), hole, "glifo")
    frustum(0.42 * math.sqrt(2), 0.0, 0.55, 6.85, gold, 4, "piramidio")
    rubble((0, 0), 1.6, 4, stone, (0.12, 0.25))
    dune((0.4, -1.05), (0.7, 0.25, 0.18), sand)
    dune((-1.05, 0.4), (0.25, 0.7, 0.18), sand)
    return 2.0


def templo():
    """Templo de pilone: duas torres em talude ladeando o portal (fachada em -X, como o v7),
    escadaria, salão de colunas atrás e mastros com flâmulas. Pilones de 8,5 m."""
    stone = material("arenito", SANDSTONE, (0.9, 0.45))
    trim = material("arenito_escuro", SANDSTONE_DARK, (1.4, 0.3))
    sand = flat("areia", SAND)
    hole = flat("vao", (0.07, 0.05, 0.04))
    paint = flat("pintura", (0.05, 0.17, 0.24))
    gold = flat("ouro", GOLD)
    cloth = flat("pano", (0.05, 0.17, 0.24))
    wood = flat("madeira", (0.22, 0.14, 0.08))
    W, D = 8.0, 7.0          # largura (Y) e profundidade (X)
    pylon_w = 3.1
    gate_w = W - 2 * pylon_w
    pylons = []
    for side in (-1, 1):
        y = side * (gate_w / 2 + pylon_w / 2)
        p = battered((2.4, pylon_w, 8.0), 0.6, stone, 0.35, at=(-D / 2 + 1.5, y), name="pilone")
        chip(p, 12, (0.3, 0.7), 1.0)
        pylons.append(p)
        c = battered((2.0, pylon_w - 0.6, 0.45), 8.6, paint, -0.15, at=(-D / 2 + 1.5, y), name="cornija")
        # Mastro com flâmula no nicho da fachada.
        cylinder(0.08, 9.4, 0.6, wood, 6, at=(-D / 2 + 0.2, y - side * 0.6), name="mastro")
        box((0.04, 0.9, 1.5), (-D / 2 + 0.2, y - side * 0.6 + 0.45 * (1 if side < 0 else -1), 8.6), cloth, "flamula",
            rot=(0.1 * side, 0, 0))
        # Relevo gasto: faraó em silhueta (vão raso) na face da fachada.
        recess((-D / 2 + 0.33 + 0.35, y, 4.0), (0.12, 1.2, 2.2), hole, "relevo")
    gate = box((1.6, gate_w + 0.2, 5.4), (-D / 2 + 1.5, 0, 0.6 + 2.7), stone, "portal")
    chip(gate, 4, (0.25, 0.45), 4.0)
    recess((-D / 2 + 0.75, 0, 0.6 + 1.9), (0.3, gate_w - 0.7, 3.8), hole, "porta")
    lintel = box((1.9, gate_w + 0.5, 0.55), (-D / 2 + 1.5, 0, 6.3), paint, "verga")
    box((0.08, 1.2, 0.3), (-D / 2 + 0.5, 0, 6.3), gold, "disco_alado")
    hall = battered((D - 2.7, W - 0.8, 5.2), 0.6, stone, 0.12, at=(-D / 2 + 2.7 + (D - 2.7) / 2, 0), name="salao")
    chip(hall, 8, (0.3, 0.6), 1.0)
    box((D - 2.5, W - 0.6, 0.3), (-D / 2 + 2.7 + (D - 2.7) / 2, 0, 5.95), trim, "telhado")
    base = box((D + 0.4, W + 0.4, 0.6), (0, 0, 0.3), trim, "embasamento")
    chip(base, 8, (0.3, 0.6))
    for k in range(3):
        box((0.45, gate_w + 0.8, 0.2 * (3 - k)), (-D / 2 - 0.25 - 0.45 * (2 - k), 0, 0.1 * (3 - k)), trim, "degrau")
    solid(base, *pylons, hall)
    rubble((0, 0), 5.6, 12, trim, (0.2, 0.5))
    dune((-D / 2 - 0.2, W / 2 - 0.4), (0.5, 1.6, 0.35), sand)
    dune((D / 2 - 1.5, -W / 2 - 0.2), (1.8, 0.5, 0.3), sand)
    return (D, W)


def armazem():
    """Armazém do cais: bloco de dois andares de pedra e reboco, torre de guarda num canto,
    toldo de lona azul-esverdeada na porta da fachada (-X), fardos e ânforas. Cerca de 7 m."""
    stone = material("arenito", SANDSTONE, (0.9, 0.45))
    trim = material("arenito_escuro", SANDSTONE_DARK, (1.4, 0.3))
    plaster = material("reboco", (0.47, 0.36, 0.22), None, weather=1.0)
    sand = flat("areia", SAND)
    hole = flat("vao", (0.07, 0.05, 0.04))
    cloth = flat("lona", (0.05, 0.17, 0.24))
    wood = flat("madeira", (0.22, 0.14, 0.08))
    clay = flat("barro", (0.42, 0.20, 0.10))
    D, W = 5.2, 7.0
    body = box((D, W, 4.6), (0, 0, 2.3), plaster, "corpo")
    chip(body, 12, (0.3, 0.7), 0.6)
    tower = box((2.6, 2.6, 7.0), (0.8, W / 2 - 1.3, 3.5), stone, "torre")
    chip(tower, 8, (0.3, 0.6), 4.7)
    for k in range(4):
        box((0.5, 0.5, 0.5), (0.8 - 1.0 + (k % 2) * 2.0, W / 2 - 1.3 - 1.0 + (k // 2) * 2.0, 7.25), stone, "ameia")
    box((D + 0.2, W + 0.2, 0.28), (0, 0, 4.7), trim, "cornija")
    for k in range(6):
        box((0.6, 0.18, 0.18), (-D / 2 - 0.15, -W / 2 + 0.6 + k * 0.9, 4.3), wood, "viga")
    recess((-D / 2 - 0.02, -0.9, 1.3), (0.3, 1.8, 2.5), hole, "porta")
    for y in (-2.7, 1.2):
        recess((-D / 2 - 0.02, y, 3.4), (0.3, 0.45, 0.7), hole, "janela")
    recess((0.8 - 1.32, W / 2 - 1.3, 5.6), (0.3, 0.4, 0.8), hole, "janela_torre")
    recess((-0.6, -W / 2 - 0.02, 3.3), (0.45, 0.3, 0.7), hole, "janela")
    # Toldo inclinado sobre a porta, em dois postes.
    box((1.6, 3.0, 0.08), (-D / 2 - 0.85, -0.9, 3.05), cloth, "toldo", rot=(0, -0.28, 0))
    for y in (-2.3, 0.5):
        cylinder(0.07, 2.9, 0.0, wood, 6, at=(-D / 2 - 1.55, y), name="poste")
    box((0.06, 3.0, 0.22), (-D / 2 - 1.6, -0.9, 2.7), cloth, "franja")
    # Carga na frente: caixotes, fardos e ânforas.
    crates = []
    for (x, y, sz) in ((-D / 2 - 0.7, 1.7, 0.8), (-D / 2 - 0.6, 2.6, 0.7), (-D / 2 - 0.65, 2.1, 0.55)):
        crates.append(box((sz, sz, sz), (x, y, sz / 2 + (0.75 if sz < 0.6 else 0)), wood, "caixote", rot=(0, 0, float(RNG.uniform(-.2, .2)))))
    for (x, y) in ((-D / 2 - 0.5, -3.0), (-D / 2 - 0.9, -2.75), (-D / 2 - 0.4, -2.5)):
        cylinder(0.22, 0.8, 0.0, clay, 10, at=(x, y), name="anfora")
        frustum(0.22, 0.08, 0.3, 0.8, clay, 10, "gargalo", at=(x, y))
    base = box((D + 0.3, W + 0.3, 0.25), (0, 0, 0.125), trim, "soleira")
    solid(base, body, tower, *crates)
    rubble((0, 0), 4.6, 8, trim, (0.18, 0.4))
    dune((D / 2 - 0.8, -W / 2 - 0.15), (1.4, 0.4, 0.3), sand)
    dune((-D / 2 - 0.25, W / 2 - 0.3), (0.4, 0.9, 0.3), sand)
    return (D, W)


def arco():
    """Portal egípcio arruinado: dois pilares com capitel, verga com disco alado e um canto
    desabado. A passagem corre em X (como o arco v7). Cerca de 5 m."""
    stone = material("arenito", SANDSTONE, (0.9, 0.45))
    trim = material("arenito_escuro", SANDSTONE_DARK, (1.4, 0.3))
    sand = flat("areia", SAND)
    hole = flat("vao", (0.07, 0.05, 0.04))
    paint = flat("pintura", (0.05, 0.17, 0.24))
    gold = flat("ouro", GOLD)
    P, gap = 1.15, 2.4
    W = 2 * P + gap
    piers = []
    for side in (-1, 1):
        y = side * (gap / 2 + P / 2)
        foot = box((P + 0.3, P + 0.3, 0.35), (P / 2, y, 0.175), trim, "base_pilar")
        pier = battered((P, P, 4.0), 0.35, stone, 0.08, at=(P / 2, y), name="pilar")
        chip(pier, 6, (0.25, 0.5), 0.8)
        box((P + 0.25, P + 0.25, 0.3), (P / 2, y, 4.5), paint, "capitel")
        for k in range(4):
            recess((-0.02 + 0.03, y, 1.2 + k * 0.7), (0.06, 0.35, 0.3), hole, "glifo")
        piers.append(solid(foot, pier))
    lintel = box((P + 0.3, W + 0.5, 0.75), (P / 2, 0, 5.0), stone, "verga")
    # O canto direito da verga caiu.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(P / 2, W / 2 + 0.2, 5.4), rotation=(0.5, 0, 0.2))
    cutter = bpy.context.object
    cutter.scale = (2.0, 1.3, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    cut(lintel, cutter)
    chip(lintel, 4, (0.2, 0.4), 4.7)
    box((0.08, 1.4, 0.35), (-0.17 + 0.02, -0.2, 5.0), gold, "disco_alado")
    box((P + 0.5, W + 0.7, 0.2), (P / 2, -0.15, 5.47), paint, "cornija")
    rubble((P / 2, W / 2 + 0.6), 1.2, 6, stone, (0.25, 0.5))
    rubble((P / 2, 0), 3.2, 5, trim, (0.15, 0.3))
    dune((P / 2 - 0.4, -W / 2 - 0.3), (0.9, 0.4, 0.25), sand)
    return (P, W)


BUILDERS = {"farol": farol, "obelisco": obelisco, "templo": templo, "armazem": armazem, "arco": arco}


def foundations(ppm, offset):
    """Polígonos do chão (px relativos ao pivô) de cada grupo sólido: envoltória convexa dos
    vértices até 0,6 m de altura, projetada na isometria 2:1."""
    out = []
    for group in SOLID:
        pts = []
        for obj in group:
            for v in obj.data.vertices:
                w = obj.matrix_world @ v.co
                if w.z < 0.6:
                    x, y = w.x + offset[0], w.y + offset[1]
                    pts.append((round((x - y) * math.cos(AZIMUTH) * ppm, 1),
                                round(-(x + y) * math.sin(AZIMUTH) * math.sin(ELEVATION) * ppm, 1)))
        pts = sorted(set(pts))
        if len(pts) < 3:
            continue
        def cross(o, a, b):
            return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
        lower, upper = [], []
        for p in pts:
            while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
                lower.pop()
            lower.append(p)
        for p in reversed(pts):
            while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
                upper.pop()
            upper.append(p)
        out.append([list(p) for p in lower[:-1] + upper[:-1]])
    return out


# ---------------------------------------------------------------- câmera e calibração

def senu_height():
    """Altura em pé do glb do Senu, em metros (referência dos 44 px)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(R.MODEL))
    low, high = math.inf, -math.inf
    for obj in bpy.data.objects:
        if obj.type != "MESH" or obj.name == "Icosphere" or obj.name.startswith("Weapon_"):
            continue
        for corner in obj.bound_box:
            z = (obj.matrix_world @ Vector(corner)).z
            low, high = min(low, z), max(high, z)
    return high - low


def camera(scene, size, ppm, pivot):
    data = bpy.data.cameras.new("Iso")
    data.type = "ORTHO"
    data.ortho_scale = max(size) / ppm
    cam = bpy.data.objects.new("Iso", data)
    scene.collection.objects.link(cam)
    dist = 60.0
    horizontal = dist * math.cos(ELEVATION)
    cam.location = Vector((-horizontal * math.sin(AZIMUTH), -horizontal * math.cos(AZIMUTH), dist * math.sin(ELEVATION)))
    cam.rotation_euler = (math.pi / 2 - ELEVATION, 0, -AZIMUTH)
    span = max(size)
    data.shift_x = -((pivot[0] + 0.5) - size[0] / 2) / span
    data.shift_y = ((pivot[1] + 0.5) - size[1] / 2) / span
    scene.camera = cam


# Tela de cada peça (tamanho, pivô). Os monumentos usam a grande; as peças de
# distrito (kit.py) registram telas menores aqui.
CANVAS = {}


def render(name, ppm, out=None):
    global RNG
    RNG = np.random.default_rng(7)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    SOLID.clear()
    extent = BUILDERS[name]()
    if not isinstance(extent, tuple):
        extent = (extent, extent)
    # O pivô do jogo é o canto da frente da base: leva esse canto à origem.
    offset = (extent[0] / 2, extent[1] / 2)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.location += Vector((offset[0], offset[1], 0))
    bpy.context.view_layer.update()
    feet = foundations(ppm, (0, 0))
    R.TONES = TONES
    R._toon_materials()
    size, pivot = CANVAS.get(name, ((448, 512), (224, 470)))
    R.TILE = size
    R._render_settings(scene)
    camera(scene, size, ppm, pivot)
    px = palette_pass(R.render_rgba(scene, SCRATCH))
    used = R.used_rect(px)
    out = out or OUT
    out.mkdir(parents=True, exist_ok=True)
    R.save_png(px, out / f"{name}.png")
    meta = {"name": name, "canvas": list(size), "pivot": list(pivot), "used": list(used), "base_m": list(extent), "foundations": feet,
            "pixels_per_meter_vertical": round(ppm * math.cos(ELEVATION), 2), "height_px": used[3]}
    (out / f"{name}.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print("MONUMENTO", json.dumps(meta))


def main():
    names = [a for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else list(BUILDERS)
    height = senu_height()
    vertical = SENU_PX / height
    ppm = vertical / math.cos(ELEVATION)
    print(f"CALIBRACAO senu={height:.2f} m  vertical={vertical:.2f} px/m  ortho={ppm:.2f} px/m")
    for name in names or list(BUILDERS):
        render(name, ppm)


if __name__ == "__main__":
    main()
