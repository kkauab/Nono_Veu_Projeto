"""Método com textura dos objetos 3D+2D (v3, 22/12/2026).

Kauã viu a amostra v1: "ainda parece que não renderizou direto as coisas, sem cor, parece muito simples".
Diferenças para o processo dos monumentos (que continua valendo para eles):
- BIBLIOTECA DE MATERIAIS procedurais com textura em escala exagerada (traços de 2 px ou mais a ~25 px/m):
  madeira em tábuas com veio e nós, tijolo de barro com reboco caído, arenito em blocos, bronze com pátina,
  barro cozido com faixa pintada e fuligem, tecido listrado com dobras, linho de vela, corda trançada, pelo.
- TOON DE 5 TONS com sombra fria (azul/roxo) e luz quente (ocre), e oclusão nos vãos (nó AO do EEVEE).
- RENDER 2× e redução por blocos 2×2 (cor média; a linha escura vence quando ocupa metade do bloco),
  depois paleta v7 ampliada e contorno externo quase preto, sem suavização.
- LINHAS INTERNAS (Freestyle) só onde há separação real: silhueta, borda e contorno, sem as quinas de um
  mesmo bloco, que ganham luz pelo tom, não linha.
Tudo em coordenadas do objeto (o padrão anda junto com a peça) ou do mundo (areia e umidade no pé).
"""
import json
import math

import bpy
import numpy as np
from mathutils import Vector

import monumentos as M

R = M.R

# Rampa de 5 tons sobre N·L remapeado para [0, 1]. Faces: topo 0,87; esquerda (-X) 0,80; direita (-Y) 0,66.
TONES5 = (
    (0.16, 0.16, 0.28),   # sombra funda, fria
    (0.30, 0.28, 0.40),   # sombra
    (0.42, 0.39, 0.46),   # face da direita, longe da luz: bem escura
    (0.80, 0.75, 0.68),   # face da esquerda
    (0.96, 0.88, 0.72),   # topo, quente
)
RIM = 1.42  # luz só nas quinas: borda de cima/esquerda de cada superfície recortada
STOPS5 = (0.0, 0.46, 0.62, 0.74, 0.84)
AO_DISTANCE = 0.3
AO_STRENGTH = 0.0
SS = 2
OUTLINE = np.array([0.063, 0.051, 0.043], dtype=np.float32)  # 100d0b
LINE = (0.035, 0.028, 0.024)
PALETTE = [
    # atlas v7 (barco, armazém, carga)
    "332e28", "4b3b2d", "674d34", "14252c", "846443", "a49e66", "a27d50", "2c5b61", "bdad89", "1f444b",
    "3c5659", "c39e65", "1e343a", "2b4449", "7d8051", "5a623e", "343b38", "dbcfaa", "be733a", "a09a7e",
    "526765", "e0bd7e", "646b60", "81816e", "4b5553", "6d7b70", "e69d4a", "eee0ba", "3e7373", "8c9380",
    "609087", "f5cc76",
    # monumentos aprovados e acentos egípcios gastos
    "100d0b", "251f1b", "5e4630", "93714a", "3d3027", "b08a58", "6b2a1c", "8f3b26", "a84f2c", "c7a46a",
    "2f3a4a", "45506a", "6a5a4a", "d8b878", "7a3a22", "3b2a22", "584033", "26343c",
]


# ---------------------------------------------------------------- nós

def _n(nt, kind, **inputs):
    node = nt.nodes.new(kind)
    for key, value in inputs.items():
        node.inputs[key].default_value = value
    return node


def _mix(nt, a, b, fac, blend="MIX"):
    node = nt.nodes.new("ShaderNodeMix")
    node.data_type = "RGBA"
    node.blend_type = blend
    for sock, val in ((node.inputs[6], a), (node.inputs[7], b), (node.inputs[0], fac)):
        if isinstance(val, (tuple, list)):
            sock.default_value = val if len(val) == 4 else (*val, 1)
        elif isinstance(val, float):
            sock.default_value = val
        else:
            nt.links.new(val, sock)
    return node.outputs[2]


def _step(nt, value, low, high):
    node = _n(nt, "ShaderNodeMapRange", **{"From Min": low, "From Max": high})
    node.clamp = True
    nt.links.new(value, node.inputs["Value"])
    return node.outputs["Result"]


def _math(nt, op, a, b=0.0):
    node = nt.nodes.new("ShaderNodeMath")
    node.operation = op
    for sock, val in ((node.inputs[0], a), (node.inputs[1], b)):
        if isinstance(val, (int, float)):
            sock.default_value = val
        else:
            nt.links.new(val, sock)
    return node.outputs[0]


def _combine(nt, x, y, z=0.0):
    node = nt.nodes.new("ShaderNodeCombineXYZ")
    for sock, val in zip(node.inputs, (x, y, z)):
        if isinstance(val, (int, float)):
            sock.default_value = val
        else:
            nt.links.new(val, sock)
    return node.outputs[0]


def _noise(nt, vec, scale, detail=1.0):
    node = _n(nt, "ShaderNodeTexNoise", Scale=scale, Detail=detail)
    nt.links.new(vec, node.inputs["Vector"])
    return node.outputs["Fac"]


def _shade(c, k):
    return tuple(max(0.0, min(1.0, v * k)) for v in c)


def _new(name):
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return None, mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord")
    obj = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], obj.inputs[0])
    world = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(nt.nodes.new("ShaderNodeNewGeometry").outputs["Position"], world.inputs[0])
    return {"nt": nt, "o": obj.outputs, "w": world.outputs, "ov": tc.outputs["Object"]}, mat


# Areia/umidade grudada no pé: desligada (22/12) para as peças servirem em piso, grama e areia; o pé
# sujo, se for preciso, vira camada separada.
GROUND_SAND = False


def _finish(ctx, mat, color, ground=True):
    nt = ctx["nt"]
    if ground and GROUND_SAND:
        # Umidade e areia no pé (mundo z < 0,35 m).
        low = _step(nt, ctx["w"]["Z"], 0.16, 0.06)
        grain = _step(nt, _noise(nt, ctx["ov"], 3.0), 0.45, 0.47)
        sand = _math(nt, "MULTIPLY", low, grain)
        color = _mix(nt, color, (0.55, 0.42, 0.24), sand)
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if isinstance(color, tuple):
        bsdf.inputs["Base Color"].default_value = (*color, 1)
    else:
        nt.links.new(color, bsdf.inputs["Base Color"])
    return mat


def _axes(ctx, along, across):
    """Vetor 2D (ao longo, através) a partir dos eixos do objeto: 'x', 'y', 'z', 'xy' (diagonal)."""
    nt, o = ctx["nt"], ctx["o"]

    def pick(a):
        if a == "xy":
            return _math(nt, "ADD", o["X"], o["Y"])
        if a == "ang":
            return _math(nt, "MULTIPLY", _math(nt, "ARCTAN2", o["Y"], o["X"]), 0.32)
        return o[a.upper()]
    return pick(along), pick(across)


# ---------------------------------------------------------------- biblioteca

def madeira(name, color, along="x", across="z", plank=0.17, length=1.4, gap=0.10, ground=True, grain=True, knots=False, bleach=False, below=None, streak=(0.67, 0.69)):
    """Tábuas separadas por fresta escura, tom variando de tábua para tábua, veio comprido e nós."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt = ctx["nt"]
    u, v = _axes(ctx, along, across)
    vec = _combine(nt, u, v)
    brick = _n(nt, "ShaderNodeTexBrick", Scale=1.0, **{"Brick Width": length, "Row Height": plank,
               "Mortar Size": plank * gap, "Bias": 0.0, "Mortar Smooth": 0.0})
    brick.offset = 0.37
    brick.inputs["Color1"].default_value = (*_shade(color, 1.12), 1)
    brick.inputs["Color2"].default_value = (*_shade((color[0] * 0.92, color[1] * 0.86, color[2] * 0.80), 0.86), 1)
    brick.inputs["Mortar"].default_value = (*_shade(color, 0.28), 1)
    nt.links.new(vec, brick.inputs["Vector"])
    base = brick.outputs["Color"]
    # Veio: ruído esticado ao longo da tábua, poucos traços escuros.
    grain_vec = _combine(nt, _math(nt, "MULTIPLY", u, 0.6), _math(nt, "MULTIPLY", v, 9.0))
    if grain:
        streak = _step(nt, _noise(nt, grain_vec, 1.2, 1.0), streak[0], streak[1])
        base = _mix(nt, base, _shade(color, 0.66), _math(nt, "MULTIPLY", streak, 0.85))
    # Nós: manchas pequenas e raras.
    if below is not None:
        # Bojo quase preto embaixo (z do objeto abaixo de `below`), clareando para a borda.
        low = _step(nt, ctx["o"]["Z"], below, below - 0.3)
        base = _mix(nt, base, _shade(color, 0.32), low)
    if not knots:
        return _finish(ctx, mat, base, ground) if not bleach else _bleach(ctx, mat, base, color, ground)
    knot = _step(nt, _noise(nt, _combine(nt, _math(nt, "MULTIPLY", u, 2.0), _math(nt, "MULTIPLY", v, 6.0)), 2.4, 0.0), 0.74, 0.75)
    base = _mix(nt, base, _shade(color, 0.45), knot)
    return _bleach(ctx, mat, base, color, ground) if bleach else _finish(ctx, mat, base, ground)


def _bleach(ctx, mat, base, color, ground):
    """Madeira gasta e clareada pelo sol em manchas largas."""
    nt = ctx["nt"]
    b = _step(nt, _noise(nt, ctx["ov"], 0.9, 1.0), 0.64, 0.66)
    base = _mix(nt, base, _shade((color[0] * 1.2, color[1] * 1.15, color[2] * 1.05), 1.1), _math(nt, "MULTIPLY", b, 0.8))
    return _finish(ctx, mat, base, ground)


def reboco(name, plaster, brick_color, ground=True):
    """Tijolo de barro com reboco caído em placas, sujeira escorrendo e pé úmido."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt, o = ctx["nt"], ctx["o"]
    vec = _combine(nt, _math(nt, "ADD", o["X"], o["Y"]), o["Z"])
    brick = _n(nt, "ShaderNodeTexBrick", Scale=1.0, **{"Brick Width": 0.42, "Row Height": 0.16,
               "Mortar Size": 0.035, "Bias": 0.0})
    brick.offset = 0.5
    brick.inputs["Color1"].default_value = (*brick_color, 1)
    brick.inputs["Color2"].default_value = (*_shade(brick_color, 0.82), 1)
    brick.inputs["Mortar"].default_value = (*_shade(brick_color, 0.42), 1)
    nt.links.new(vec, brick.inputs["Vector"])
    # Reboco com tom variando em manchas largas.
    tone = _step(nt, _noise(nt, ctx["ov"], 0.7, 1.0), 0.48, 0.52)
    wall = _mix(nt, plaster, _shade((plaster[0] * 0.95, plaster[1] * 0.9, plaster[2] * 0.82), 0.88), tone)
    # Placas de reboco caídas mostrando o tijolo, com a borda do reboco mais escura.
    hole_n = _noise(nt, ctx["ov"], 1.3, 2.0)
    hole = _step(nt, hole_n, 0.545, 0.55)
    rim = _step(nt, hole_n, 0.515, 0.52)
    wall = _mix(nt, wall, _shade(plaster, 0.66), rim)
    wall = _mix(nt, wall, brick.outputs["Color"], hole)
    # Sujeira escorrendo das vigas e do parapeito.
    st = _combine(nt, _math(nt, "MULTIPLY", _math(nt, "ADD", o["X"], o["Y"]), 4.0), _math(nt, "MULTIPLY", o["Z"], 0.35))
    streak = _step(nt, _noise(nt, st, 1.2, 1.0), 0.64, 0.66)
    wall = _mix(nt, wall, _shade(plaster, 0.72), _math(nt, "MULTIPLY", streak, 0.9))
    # Pé úmido e escuro.
    damp = _step(nt, ctx["w"]["Z"], 0.55, 0.25)
    damp_edge = _step(nt, _noise(nt, ctx["ov"], 2.5), 0.4, 0.42)
    wall = _mix(nt, wall, _shade(plaster, 0.62), _math(nt, "MULTIPLY", damp, damp_edge))
    return _finish(ctx, mat, wall, ground)


def blocos(name, color, block=(0.62, 0.30), ground=True, mortar=0.04, joint=0.36, along="xy"):
    """Arenito em fiadas com junta escura, blocos de tom desigual e lascas claras.
    along="x": juntas verticais pelo X só (paredes em diagonal, onde X+Y é constante numa face)."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt, o = ctx["nt"], ctx["o"]
    vec = _combine(nt, o["X"] if along == "x" else _math(nt, "ADD", o["X"], o["Y"]), o["Z"])
    brick = _n(nt, "ShaderNodeTexBrick", Scale=1.0, **{"Brick Width": block[0], "Row Height": block[1],
               "Mortar Size": mortar, "Bias": -0.1})
    brick.offset = 0.5
    brick.inputs["Color1"].default_value = (*_shade(color, 1.08), 1)
    brick.inputs["Color2"].default_value = (*_shade((color[0] * 0.96, color[1] * 0.9, color[2] * 0.84), 0.88), 1)
    brick.inputs["Mortar"].default_value = (*_shade(color, joint), 1)
    nt.links.new(vec, brick.inputs["Vector"])
    base = brick.outputs["Color"]
    stain = _step(nt, _noise(nt, ctx["ov"], 1.1, 2.0), 0.62, 0.64)
    base = _mix(nt, base, _shade(color, 0.74), stain)
    chip = _step(nt, _noise(nt, ctx["ov"], 3.2, 0.0), 0.71, 0.72)
    base = _mix(nt, base, _shade(color, 1.3), chip)
    return _finish(ctx, mat, base, ground)


def bronze(name="bronze_v3", color=(0.30, 0.17, 0.07), patina=(0.16, 0.34, 0.29)):
    """Bronze escuro com pátina esverdeada em manchas (vãos e partes baixas)."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt = ctx["nt"]
    p = _step(nt, _noise(nt, ctx["ov"], 4.0, 2.0), 0.56, 0.58)
    base = _mix(nt, color, patina, p)
    return _finish(ctx, mat, base, False)


def barro(name, color, band=None, band_z=(0.5, 0.6), band2=None, band2_z=None, world=False):
    """Barro cozido com faixa pintada (z do objeto) e fuligem/escorrido."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt, o = ctx["nt"], ctx["o"]
    base = _mix(nt, color, _shade(color, 0.78), _step(nt, _noise(nt, ctx["ov"], 1.4, 1.0), 0.55, 0.57))
    for b, zz in ((band, band_z), (band2, band2_z)):
        if b is None:
            continue
        z = ctx["w"]["Z"] if world else o["Z"]
        inside = _math(nt, "MULTIPLY", _math(nt, "GREATER_THAN", z, zz[0]), _math(nt, "LESS_THAN", z, zz[1]))
        base = _mix(nt, base, b, inside)
    soot = _step(nt, _noise(nt, _combine(nt, _math(nt, "MULTIPLY", o["X"], 5.0), _math(nt, "MULTIPLY", o["Z"], 0.6), _math(nt, "MULTIPLY", o["Y"], 5.0)), 1.3), 0.64, 0.66)
    base = _mix(nt, base, _shade(color, 0.55), soot)
    return _finish(ctx, mat, base, False)


def tecido(name, color, stripe=None, along="x", period=0.28, stripe_width=0.3, folds=0.55):
    """Lona/tecido com listras largas e dobras (faixas de sombra suave em degraus)."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt, o = ctx["nt"], ctx["o"]
    u = o[along.upper()] if along != "xy" else _math(nt, "ADD", o["X"], o["Y"])
    base = color
    if stripe is not None:
        phase = _math(nt, "FRACT", _math(nt, "DIVIDE", u, period))
        s = _math(nt, "LESS_THAN", phase, stripe_width)
        base = _mix(nt, color, stripe, s)
    if folds:
        f = _math(nt, "SINE", _math(nt, "MULTIPLY", u, 2 * math.pi / folds))
        dark = _step(nt, f, 0.55, 0.6)
        base = _mix(nt, base, (0.0, 0.0, 0.0), _math(nt, "MULTIPLY", dark, 0.22), "MIX")
    frayed = _step(nt, _noise(nt, ctx["ov"], 2.0), 0.66, 0.68)
    base = _mix(nt, base, (0.0, 0.0, 0.0), _math(nt, "MULTIPLY", frayed, 0.25))
    return _finish(ctx, mat, base, False)


def corda(name="corda_v3", color=(0.52, 0.40, 0.22), period=0.09):
    """Corda trançada: faixas diagonais claras e escuras."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt, o = ctx["nt"], ctx["o"]
    d = _math(nt, "ADD", _math(nt, "ADD", o["X"], o["Y"]), o["Z"])
    s = _math(nt, "LESS_THAN", _math(nt, "FRACT", _math(nt, "DIVIDE", d, period)), 0.5)
    return _finish(ctx, mat, _mix(nt, color, _shade(color, 0.66), s), False)


def liso(name, color, mottle=0.82, scale=1.5):
    """Cor com manchas (pelo, palha, pedra lisa): nunca uma cor só."""
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt = ctx["nt"]
    base = _mix(nt, color, _shade(color, mottle), _step(nt, _noise(nt, ctx["ov"], scale, 1.0), 0.54, 0.56))
    return _finish(ctx, mat, base, False)


def areia(name="areia_v3"):
    ctx, mat = _new(name)
    if ctx is None:
        return mat
    nt = ctx["nt"]
    base = _mix(nt, (0.56, 0.43, 0.25), (0.47, 0.35, 0.20), _step(nt, _noise(nt, ctx["ov"], 2.2, 1.0), 0.5, 0.52))
    return _finish(ctx, mat, base, False)


# ---------------------------------------------------------------- toon de 5 tons

def toon5():
    light = R.LIGHT
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        base_in = bsdf.inputs["Base Color"]
        src = base_in.links[0].from_socket if base_in.links else None
        color = tuple(base_in.default_value)
        for n in list(nt.nodes):
            if n.type in ("BSDF_PRINCIPLED", "OUTPUT_MATERIAL"):
                nt.nodes.remove(n)
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = light
        nt.links.new(geo.outputs["Normal"], dot.inputs[0])
        fac = _math(nt, "MULTIPLY_ADD", dot.outputs["Value"], 0.5)
        fac.node.inputs[2].default_value = 0.5
        if AO_STRENGTH <= 0:
            ao = None
        else:
            ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        if ao is not None:
            ao.inputs["Distance"].default_value = AO_DISTANCE
            ao.samples = 8
            occl = _math(nt, "MULTIPLY_ADD", ao.outputs["AO"], AO_STRENGTH)
            occl.node.inputs[2].default_value = 1.0 - AO_STRENGTH
            fac = _math(nt, "MULTIPLY", fac, occl)
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        els = ramp.color_ramp.elements
        els[0].position = STOPS5[0]
        els[0].color = (*TONES5[0], 1)
        els[1].position = STOPS5[1]
        els[1].color = (*TONES5[1], 1)
        for pos, tone in zip(STOPS5[2:], TONES5[2:]):
            e = els.new(pos)
            e.color = (*tone, 1)
        nt.links.new(fac, ramp.inputs["Fac"])
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs[0].default_value = 1.0
        if src is not None:
            nt.links.new(src, mul.inputs[6])
        else:
            mul.inputs[6].default_value = color
        nt.links.new(ramp.outputs["Color"], mul.inputs[7])
        nt.links.new(mul.outputs[2], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
        mat.use_backface_culling = False


def linhas(scene, thickness):
    scene.render.use_freestyle = True
    scene.render.line_thickness_mode = "ABSOLUTE"
    scene.render.line_thickness = thickness
    layer = scene.view_layers[0]
    layer.use_freestyle = True
    fs = layer.freestyle_settings
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("linhas")
    ls.select_by_visibility = True
    ls.select_by_edge_types = True
    ls.select_silhouette = True
    ls.select_border = True
    ls.select_crease = False
    ls.select_external_contour = True
    style = ls.linestyle or bpy.data.linestyles.new("linhas")
    ls.linestyle = style
    style.color = LINE
    style.alpha = 1.0
    style.thickness = thickness


# ---------------------------------------------------------------- linhas internas por profundidade

DEPTH_NEAR, DEPTH_RANGE = 45.0, 30.0
LINE_GAP = 0.18   # m: só há linha onde a peça da frente se separa de verdade da de trás


def profundidade(scene):
    """Segundo render com um material único que emite a distância à câmera (16 bits)."""
    mat = bpy.data.materials.new("profundidade")
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    cam = nt.nodes.new("ShaderNodeCameraData")
    rng = _n(nt, "ShaderNodeMapRange", **{"From Min": DEPTH_NEAR, "From Max": DEPTH_NEAR + DEPTH_RANGE})
    nt.links.new(cam.outputs["View Z Depth"], rng.inputs["Value"])
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(rng.outputs["Result"], emit.inputs["Color"])
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    layer = scene.view_layers[0]
    layer.material_override = mat
    scene.render.image_settings.color_depth = "16"
    scene.view_settings.view_transform = "Raw" if "Raw" in [i.identifier for i in type(scene.view_settings).bl_rna.properties["view_transform"].enum_items] else "Standard"
    px = R.render_rgba(scene, M.SCRATCH.with_name("profundidade.png"))
    layer.material_override = None
    scene.render.image_settings.color_depth = "8"
    scene.view_settings.view_transform = "Standard"
    d = DEPTH_NEAR + px[..., 0] * DEPTH_RANGE
    d[px[..., 3] < 0.5] = np.inf
    return d


def marcar_linhas(px, depth, gap=LINE_GAP, width=SS):
    """Pinta de LINE os pixels da peça da frente na borda com uma peça bem mais funda (2 px no render 2×)."""
    alpha = px[..., 3] >= 0.5
    line = np.zeros_like(alpha)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = np.roll(np.roll(depth, dy, 0), dx, 1)
        line |= alpha & (nb - depth > gap) & np.isfinite(nb)
    grown = line.copy()
    for _ in range(width - 1):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            grown |= np.roll(np.roll(line, dy, 0), dx, 1) & alpha
    out = px.copy()
    out[grown, :3] = LINE
    return out


# ---------------------------------------------------------------- saída

def _palette_rgb():
    return np.stack([np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32) for h in PALETTE])


def reduzir(px, ss=SS):
    """Blocos ss×ss → 1 px sem misturar cores: alfa pela maioria e, entre os pixels opacos do bloco, o
    medoide (o que mais se parece com os outros). Nada de média, para não borrar."""
    h, w = px.shape[0] // ss, px.shape[1] // ss
    blk = px[:h * ss, :w * ss].reshape(h, ss, w, ss, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, ss * ss, 4)
    a = blk[..., 3] >= 0.5
    rgb = blk[..., :3]
    d = np.abs(rgb[..., :, None, :] - rgb[..., None, :, :]).sum(-1)          # h,w,n,n
    d = np.where(a[..., None, :], d, 0.0) + np.where(a[..., None, :], 0.0, 0.0)
    cost = d.sum(-1) + np.where(a, 0.0, 1e6)
    pick = cost.argmin(-1)
    out = np.zeros((h, w, 4), dtype=np.float32)
    chosen = np.take_along_axis(rgb, pick[..., None, None].repeat(3, -1), 2)[..., 0, :]
    opaque = a.sum(-1) * 2 >= ss * ss
    out[opaque, :3] = chosen[opaque]
    out[opaque, 3] = 1.0
    return out


def reduzir_profundidade(depth, ss=SS):
    h, w = depth.shape[0] // ss, depth.shape[1] // ss
    blk = depth[:h * ss, :w * ss].reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
    return blk.min(-1)


def _lab(rgb):
    """sRGB → aproximação de Lab (distância perceptual barata)."""
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], dtype=np.float32)
    xyz = lin @ m.T / np.array([0.9505, 1.0, 1.089], dtype=np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


COLORS = 34       # cores por peça (o antigo usa 24 a 33)
SNAP = 3.0        # ΔE abaixo do qual a cor da peça vira a cor da paleta v7 vizinha


def quinas(px):
    """Clareia a primeira fileira de pixels de cada superfície logo abaixo (ou à direita) de uma linha,
    contorno ou vazio: o brilho de quina do pixel art, com a luz vindo de cima e da esquerda."""
    alpha = px[..., 3] > 0.5
    rgb = px[..., :3]
    line = alpha & (np.abs(rgb - np.array(LINE, dtype=np.float32)).sum(-1) < 0.02)
    surf = alpha & ~line
    edge = ~surf
    up = np.zeros_like(surf)
    up[1:] = edge[:-1]
    left = np.zeros_like(surf)
    left[:, 1:] = edge[:, :-1]
    rim = surf & (up | left)
    # Só onde a superfície continua (evita clarear cordas e hastes de 1 px inteiras).
    down = np.zeros_like(surf)
    down[:-1] = surf[1:]
    right = np.zeros_like(surf)
    right[:, :-1] = surf[:, 1:]
    rim &= down & right
    out = px.copy()
    out[rim, :3] = np.clip(rgb[rim] * RIM + 0.02, 0, 1)
    return out


def paleta(px, colors=COLORS):
    """Quantização adaptativa por peça (k-médias em Lab), presa à paleta v7 quando a cor é quase igual."""
    alpha = px[..., 3] > 0.5
    out = px.copy()
    rgb = px[alpha, :3]
    lab = _lab(rgb)
    rng = np.random.default_rng(3)
    k = min(colors, len(lab))
    # Início: amostras espalhadas pela luminosidade.
    order = np.argsort(lab[:, 0])
    centers = lab[order[np.linspace(0, len(lab) - 1, k).astype(int)]].copy()
    for _ in range(14):
        d = ((lab[:, None, :] - centers[None]) ** 2).sum(-1)
        idx = d.argmin(1)
        for c in range(k):
            sel = idx == c
            if sel.any():
                centers[c] = lab[sel].mean(0)
            else:
                centers[c] = lab[rng.integers(len(lab))]
    d = ((lab[:, None, :] - centers[None]) ** 2).sum(-1)
    idx = d.argmin(1)
    cols = np.stack([rgb[idx == c].mean(0) if (idx == c).any() else np.zeros(3, np.float32) for c in range(k)])
    pal = _palette_rgb()
    pal_lab = _lab(pal)
    clab = _lab(cols)
    near = ((clab[:, None] - pal_lab[None]) ** 2).sum(-1)
    j = near.argmin(1)
    snap = np.sqrt(near[np.arange(k), j]) < SNAP
    cols[snap] = pal[j[snap]]
    # A cor da linha fica exata.
    line = (np.abs(rgb - np.array(LINE, dtype=np.float32)).sum(-1) < 0.02)
    res = cols[idx]
    res[line] = LINE
    out[alpha, :3] = res
    # Pixel solto (cor sem nenhum vizinho igual, cercado por uma só cor) vira a cor dos vizinhos.
    h, w = alpha.shape
    rgb_all = out[..., :3]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not alpha[y, x]:
                continue
            c = rgb_all[y, x]
            nb = [rgb_all[y - 1, x], rgb_all[y + 1, x], rgb_all[y, x - 1], rgb_all[y, x + 1]]
            if all(alpha[yy, xx] for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1))):
                if not any(np.allclose(c, n) for n in nb) and all(np.allclose(nb[0], n) for n in nb[1:]):
                    out[y, x, :3] = nb[0]
    # Contorno externo de 1 px quase preto.
    pad = np.pad(alpha, 1)
    ring = (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]) & ~alpha
    out[ring, :3] = OUTLINE
    out[ring, 3] = 1.0
    return out


def render(name, builder, ppm, out_dir, canvas):
    M.RNG = np.random.default_rng(7)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    M.SOLID.clear()
    extent = builder()
    if not isinstance(extent, tuple):
        extent = (extent, extent)
    offset = (extent[0] / 2, extent[1] / 2)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.location += Vector((offset[0], offset[1], 0))
    bpy.context.view_layer.update()
    feet = M.foundations(ppm, (0, 0))
    toon5()
    size, pivot = canvas
    big = (size[0] * SS, size[1] * SS)
    R.TILE = big
    R._render_settings(scene)
    scene.eevee.taa_render_samples = 1
    M.camera(scene, big, ppm * SS, (pivot[0] * SS + (SS - 1) / 2, pivot[1] * SS + (SS - 1) / 2))
    px = R.render_rgba(scene, M.SCRATCH)
    depth = profundidade(scene)
    px = marcar_linhas(reduzir(px), reduzir_profundidade(depth), width=1)
    px = paleta(quinas(px))
    used = R.used_rect(px)
    out_dir.mkdir(parents=True, exist_ok=True)
    R.save_png(px, out_dir / f"{name}.png")
    bpy.ops.wm.save_as_mainfile(filepath=str(out_dir / f"{name}.blend"), compress=True)
    meta = {"name": name, "canvas": list(size), "pivot": list(pivot), "used": list(used), "base_m": list(extent),
            "foundations": feet, "pixels_per_meter_vertical": round(ppm * math.cos(M.ELEVATION), 2),
            "height_px": used[3], "metodo": "textura_v3"}
    (out_dir / f"{name}.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print("TEXTURA", json.dumps({k: meta[k] for k in ("name", "used", "height_px")}), flush=True)
