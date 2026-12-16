"""Totem da torre 3D+2D (fase 2, 15/12/2026): substitui o desenho do "shrine" em interactable.gd.

Obelisco de arenito do kit (blocos, lascas e areia), 89 px (2× Senu), base de 1,25 m, piramídio e
ankh em ouro gasto nas duas faces que a câmera vê, e veios curtos dourados que descem do ankh até o
ponto onde Senu apoia a mão. Escolhido por Kauã em 15/12/2026 entre as variantes de
tmp/fase2_torre/totem_variantes.png (o basalto com veios ciano ficou em
qa/totem_backup_basalto_2026-12-15/). Mesmo processo dos monumentos (monumentos.py): Blender por código,
toon do Senu, paleta do atlas v7 e escala do Senu (44 px em pé). Referências:
tmp/fase2_torre/conceito_totem_nativo.png e previa_totem_perto.png.

Saída (duas camadas com o mesmo pivô, no centro da base):
  totem.png        arenito + sulcos dos veios (paleta v7)
  totem_veios.png  camada dos veios para o pulso: alfa = veio, R = altura (0 embaixo, 1 no alto),
                   G = tronco (1) ou ramo (0,5). O jogo pinta em ouro claro e faz o pulso descer.
  totem.json       tela, pivô, colisão medida (polígono do chão) e altura da mão.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/monumentos_3d2d/totem.py
Depois: python tools/blender/monumentos_3d2d/totem.py --instalar  (copia para assets/world/totem_3d2d_v1/)
"""
import json
import math
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
QA = ROOT / "qa/monumentos_3d2d/totem"
DST = ROOT / "assets/world/totem_3d2d_v1"

if "--instalar" in sys.argv:
    DST.mkdir(parents=True, exist_ok=True)
    for name in ("totem.png", "totem_veios.png", "totem.json"):
        shutil.copyfile(QA / name, DST / name)
    print("TOTEM instalado em", DST)
    sys.exit(0)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

sys.path.insert(0, str(HERE))
import monumentos as M  # noqa: E402

R = M.R
CANVAS = (128, 176)
PIVOT = (64, 152)
# Base de 1,25 m: degrau de arenito escuro e pedestal de blocos; fuste monolítico e piramídio de ouro.
STEP = (1.25, 0.22)
PED = (0.92, 0.45)
Z0 = STEP[1] + PED[1]
SHAFT_BOTTOM, SHAFT_TOP, SHAFT_H = 0.52, 0.34, 2.0
TIP_H = 0.34
HAND_Z = 1.05                       # altura da mão do Senu em pé (glb v12 ~1,8 m)
VEINS = []                          # (objeto, tronco?)


def half_width(z):
    """Meia largura da face do fuste na altura z (o fuste afina para cima)."""
    t = (z - Z0) / SHAFT_H
    return SHAFT_BOTTOM / 2 + (SHAFT_TOP / 2 - SHAFT_BOTTOM / 2) * max(0.0, min(1.0, t))


def on_face(face, u, z, out=0.016):
    """Ponto na face -Y (u = x) ou -X (u = y), levemente para fora da pedra."""
    h = half_width(z) + out
    return Vector((u, -h, z)) if face == "y" else Vector((-h, u, z))


def tube(points, radius, trunk, name="veio"):
    """Veio como curva com espessura, meio enterrado na face."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 1
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, co in zip(spline.points, points):
        p.co = (co.x, co.y, co.z, 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    VEINS.append((obj, trunk))
    return obj


def veins_on(face, groove, mirror=1.0):
    """Veios curtos: do pé do ankh até a mão, com um ramo; sulco escuro na cor, luz na camada própria."""
    m = mirror
    top = ANKH_Z - 0.16 * ANKH_S
    span = top - HAND_Z
    trunk = [(0.0, top), (0.02 * m, top - span * .35), (-0.015 * m, top - span * .7), (0.0, HAND_Z)]
    tube([on_face(face, u, z) for u, z in trunk], 0.028, True).data.materials.append(groove)
    mid = top - span * .5
    tube([on_face(face, u * m, z) for u, z in [(0.0, mid), (0.08, mid - 0.18), (0.10, mid - 0.32)]], 0.02, False).data.materials.append(groove)


ANKH_Z = Z0 + SHAFT_H * 0.70
ANKH_S = 1.3 * min(1.0, max(0.75, SHAFT_H / 2.2))


def ankh_on(face, gold):
    """Ankh entalhado e incrustado de ouro gasto; também acende na camada da luz."""
    s = ANKH_S
    parts = [((0.04, 0.22), (0.0, -0.09)), ((0.17, 0.04), (0.0, 0.03)), ((0.10, 0.03), (0.0, 0.16)),
             ((0.03, 0.09), (-0.05, 0.10)), ((0.03, 0.09), (0.05, 0.10))]
    for (w, hh), (u, dz) in parts:
        zz = ANKH_Z + dz * s
        hz = half_width(zz)
        if face == "y":
            obj = M.box((w * s, 0.04, hh * s), (u * s, -hz + 0.01, zz), gold, "ankh")
        else:
            obj = M.box((0.04, w * s, hh * s), (-hz + 0.01, u * s, zz), gold, "ankh")
        VEINS.append((obj, True))


def build():
    stone = M.material("arenito", M.SANDSTONE, (0.9, 0.45))
    mono = M.material("arenito_monolito", M.SANDSTONE, None, weather=1.0)
    trim = M.material("arenito_escuro", M.SANDSTONE_DARK, (1.4, 0.3))
    gold = M.flat("ouro", M.GOLD)
    groove = M.flat("sulco", (0.20, 0.14, 0.08))
    sand = M.flat("areia", M.SAND)
    step = M.solid(M.box((STEP[0], STEP[0], STEP[1]), (0, 0, STEP[1] / 2), trim, "degrau"))
    M.chip(step, 4, (0.1, 0.2), 0.0)
    ped = M.box((PED[0], PED[0], PED[1]), (0, 0, STEP[1] + PED[1] / 2), stone, "pedestal")
    M.chip(ped, 4, (0.08, 0.16), STEP[1])
    shaft = M.frustum(SHAFT_BOTTOM / 2 * math.sqrt(2), SHAFT_TOP / 2 * math.sqrt(2), SHAFT_H, Z0, mono, 4, "fuste")
    M.chip(shaft, 5, (0.06, 0.14), Z0 + 0.3)
    M.frustum(SHAFT_TOP / 2 * math.sqrt(2), 0.0, TIP_H, Z0 + SHAFT_H, gold, 4, "piramidio")
    for face, mirror in (("y", 1.0), ("x", -1.0)):
        ankh_on(face, gold)
        veins_on(face, groove, mirror)
    M.rubble((0, 0), 1.0, 3, trim, (0.06, 0.12))
    M.dune((0.35, -0.75), (0.5, 0.2, 0.12), sand)


def glow_materials():
    """Camada dos veios: tudo vira preto opaco (oclusão) e os veios emitem (altura, tronco, 0)."""
    black = bpy.data.materials.new("oclusao")
    black.use_nodes = True
    nt = black.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (0, 0, 0, 1)
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    for obj in bpy.data.objects:
        if obj.type in ("MESH", "CURVE") and obj.data is not None and hasattr(obj.data, "materials"):
            obj.data.materials.clear()
            obj.data.materials.append(black)
    top = Z0 + SHAFT_H
    for obj, trunk in VEINS:
        mat = bpy.data.materials.new("veio_luz")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        pos = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        rng = nt.nodes.new("ShaderNodeMapRange")
        rng.inputs["From Min"].default_value = 0.3
        rng.inputs["From Max"].default_value = top
        rng.clamp = True
        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        comb.inputs["Y"].default_value = 1.0 if trunk else 0.5
        nt.links.new(pos.outputs["Position"], sep.inputs["Vector"])
        nt.links.new(sep.outputs["Z"], rng.inputs["Value"])
        nt.links.new(rng.outputs["Result"], comb.inputs["X"])
        nt.links.new(comb.outputs["Vector"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
        obj.data.materials.clear()
        obj.data.materials.append(mat)


def main():
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    vertical = ppm * math.cos(M.ELEVATION)
    print(f"CALIBRACAO senu={height:.2f} m vertical={vertical:.2f} px/m")
    M.RNG = np.random.default_rng(11)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    M.SOLID.clear()
    VEINS.clear()
    build()
    bpy.context.view_layer.update()
    feet = M.foundations(ppm, (0, 0))
    R.TONES = M.TONES
    R._toon_materials()
    R.TILE = CANVAS
    R._render_settings(scene)
    M.camera(scene, CANVAS, ppm, PIVOT)
    QA.mkdir(parents=True, exist_ok=True)
    base = M.palette_pass(R.render_rgba(scene, M.SCRATCH))
    used = R.used_rect(base)
    R.save_png(base, QA / "totem.png")
    # Segunda passagem: só a luz dos veios, com a mesma câmera.
    glow_materials()
    raw = R.render_rgba(scene, M.SCRATCH)
    mask = raw[..., 0] > 0.04
    layer = np.zeros_like(raw)
    layer[mask, 0] = np.clip(raw[mask, 0], 0, 1)
    layer[mask, 1] = np.where(raw[mask, 1] > 0.85, 1.0, 0.5)
    layer[mask, 3] = 1.0
    R.save_png(layer, QA / "totem_veios.png")
    # Altura da mão na tela (px acima do pivô) e alcance da face na direção da câmera.
    meta = {"name": "totem", "canvas": list(CANVAS), "pivot": list(PIVOT), "used": list(used),
            "foundations": feet, "pixels_per_meter_vertical": round(vertical, 2), "height_px": used[3],
            "hand_height_px": round(HAND_Z * vertical, 1), "base_m": STEP[0],
            "face_half_m": round(half_width(HAND_Z), 3), "veios_px": int(mask.sum())}
    (QA / "totem.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print("TOTEM", json.dumps(meta))


main()
