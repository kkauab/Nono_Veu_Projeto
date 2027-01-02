"""Casco 3D+2D do barco do Senu (22/12/2026) — substitui as camadas 1 e 4 do boat_v4.pxo.

O Senu remando (senu_3d2d_v1_remo) é desenhado entre duas camadas do casco: "fundo" (o casco inteiro) e "borda"
(só o que tapa quem está dentro: costado virado para a câmera e a ponta da frente). Até 01/01/2027 a borda era o
bordo de perto inteiro, com a parede de dentro junto, e cortava o Senu ao meio subindo e descendo. Este script modela um casco novo nas
MESMAS medidas do casco v4 e o renderiza nessas duas camadas, nas 16 direções, com a projeção exata do
remo_3d2d.py (anchor_world): o assento e os toletes caem nos mesmos pixels, então o atlas do Senu não muda.

Medidas do casco v4 (assets/world/boat_v4_manifest.json e remo_3d2d.py), em px do casco (u proa, v estibordo,
z altura): proa u=+46, popa u=-28, meia-boca 14, assento (3, 0, 7), toletes (-2, ±13, 8,5).

Desenho: barco de tábuas de acácia amarradas, à moda do Nilo — proa e popa curvas em forma de umbela de papiro,
faixa ocre com o olho de Hórus na proa, cordas de amarração, banco e toletes de bronze.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/objetos_3d/casco.py -- [--dirs 0,4]
Saída: qa/objetos_3d/casco/fundo_DD.png, borda_DD.png (128 × 96, pivô 64,64) e casco.json.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "senu_3d2d_v1"))
sys.path.insert(0, str(HERE.parent / "monumentos_3d2d"))
import senu_rig as R  # noqa: E402
import monumentos as M  # noqa: E402
sys.path.insert(0, str(HERE))
import textura as T  # noqa: E402

# --textura: método com textura (textura.py), render 2× reduzido, saída em qa/objetos_3d/casco_v3.
TEXTURA = "--textura" in sys.argv
SS = T.SS if TEXTURA else 1

ROOT = R.ROOT
OUT = ROOT / ("qa/objetos_3d/casco_v3" if "--textura" in sys.argv else "qa/objetos_3d/casco")
SCRATCH = ROOT / "tmp/objetos_3d_casco.png"
DIRS = 16
CELL, PIVOT = (128, 96), (64, 64)
PX_X, PX_DEPTH, PX_Z = 25.5, 36.0, 18.03

BOW, STERN, HALF_BEAM = 46.0, -28.0, 14.0
GUNWALE = 8.5          # altura da borda (toletes)
KEEL = -1.0            # fundo, logo abaixo da linha d'água
SEAT = (3.0, 0.0, 7.0)
LOCKS = ((-2.0, 13.0, 8.5), (-2.0, -13.0, 8.5))


def mats():
    if TEXTURA:
        # Unidades do casco = px (z: 1/18 m), então tábuas de ~2,6 unidades (~0,14 m).
        return {
            "wood": T.madeira("acacia_v3", (0.20, 0.11, 0.05), along="x", across="z", plank=2.6, length=40, gap=0.2,
                              ground=False, grain=False, below=2.5),
            "wood_in": T.madeira("acacia_dentro_v3", (0.10, 0.055, 0.025), along="x", across="z", plank=2.6, length=40,
                                 gap=0.2, ground=False, grain=False),
            "band": T.liso("faixa_ocre_v3", (0.42, 0.27, 0.09), 0.85, 0.05),
            "red": T.liso("faixa_vermelha_v3", (0.28, 0.06, 0.025), 0.85, 0.05),
            "rope": T.corda("corda_casco_v3", (0.40, 0.28, 0.13), period=1.4),
            "bronze": T.bronze("bronze_casco_v3"),
            "white": T.liso("olho_branco_v3", (0.80, 0.74, 0.58), 1.0),
            "black": T.liso("olho_preto_v3", (0.02, 0.015, 0.015), 1.0),
            "floor": T.madeira("estrado_v3", (0.16, 0.09, 0.04), along="y", across="x", plank=2.4, length=40, gap=0.25,
                               ground=False, grain=False),
        }
    return {
        "wood": M.material("acacia", (0.27, 0.16, 0.08), (0.9, 0.09), weather=0.35),
        "wood_in": M.material("acacia_dentro", (0.15, 0.09, 0.05), (0.9, 0.09), weather=0.0),
        "band": M.flat("faixa_ocre", (0.55, 0.38, 0.17)),
        "red": M.flat("faixa_vermelha", (0.42, 0.12, 0.07)),
        "rope": M.flat("corda", (0.45, 0.34, 0.18)),
        "bronze": M.flat("bronze", M.BRONZE),
        "white": M.flat("olho_branco", (0.80, 0.76, 0.66)),
        "black": M.flat("olho_preto", (0.05, 0.04, 0.04)),
        "floor": M.material("estrado", (0.20, 0.12, 0.06), (0.12, 2.0), weather=0.0),
    }


# ------------------------------------------------------------------ forma do casco (em px do casco)

def half_width(u):
    """Meia-boca ao longo do comprimento: cheia no meio, fina nas pontas."""
    t = (u - STERN) / (BOW - STERN)            # 0 popa .. 1 proa
    centre = 0.45
    k = (t - centre) / (1 - centre if t > centre else centre)
    return HALF_BEAM * max(0.0, 1 - abs(k) ** 2.2)


def sheer(u):
    """Borda (z) que sobe nas pontas."""
    t = (u - STERN) / (BOW - STERN)
    return GUNWALE + 5.5 * max(0.0, t - 0.82) / 0.18 * 1.0 + 4.0 * max(0.0, 0.14 - t) / 0.14


def keel(u):
    t = (u - STERN) / (BOW - STERN)
    return KEEL + 6.0 * max(0.0, t - 0.86) / 0.14 + 4.0 * max(0.0, 0.1 - t) / 0.1


def section(u, side, inset=0.0, steps=6):
    """Meia seção em U (do fundo, v=0, até a borda do lado `side`)."""
    w = max(0.0, half_width(u) - inset)
    top, bottom = sheer(u), keel(u) + inset
    pts = []
    for i in range(steps + 1):
        a = i / steps * math.pi / 2           # 0 no fundo .. 90° na borda
        pts.append((u, side * w * math.sin(a), bottom + (top - bottom) * (1 - math.cos(a)) ** 1.15))
    return pts


def shell(name, side, mat_out, mat_in, samples=26):
    """Meio casco (um bordo): pele de fora, pele de dentro e a tábua da borda."""
    bm = bmesh.new()
    us = [STERN + (BOW - STERN) * i / samples for i in range(samples + 1)]
    outer = [[bm.verts.new(p) for p in section(u, side)] for u in us]
    inner = [[bm.verts.new(p) for p in section(u, side, 1.4)] for u in us]
    faces_out, faces_in = [], []
    for a, b in zip(range(samples), range(1, samples + 1)):
        for j in range(len(outer[0]) - 1):
            q = [outer[a][j], outer[b][j], outer[b][j + 1], outer[a][j + 1]]
            faces_out.append(bm.faces.new(q if side > 0 else q[::-1]))
            q = [inner[a][j], inner[a][j + 1], inner[b][j + 1], inner[b][j]]
            faces_in.append(bm.faces.new(q if side > 0 else q[::-1]))
        top = [outer[a][-1], inner[a][-1], inner[b][-1], outer[b][-1]]
        faces_out.append(bm.faces.new(top if side > 0 else top[::-1]))
    for f in faces_in:
        f.material_index = 1
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat_out)
    obj.data.materials.append(mat_in)
    return obj


def tube(name, points, radius, mat, sides=6):
    """Tubo por uma linha de pontos (umbela de papiro, cordas)."""
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(points):
        p = Vector(p)
        d = (Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])).normalized()
        a = d.orthogonal().normalized()
        b = d.cross(a)
        r = radius(i / (len(points) - 1)) if callable(radius) else radius
        rings.append([bm.verts.new(p + (a * math.cos(k * math.tau / sides) + b * math.sin(k * math.tau / sides)) * r)
                      for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new([r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]])
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def block(name, centre, size, mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(centre)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def build():
    m = mats()
    parts = {"fundo": [], "lado+": [], "lado-": [], "proa": [], "popa": []}
    for side, key in ((1, "lado+"), (-1, "lado-")):
        parts[key].append(shell(f"casco_{key}", side, m["wood"], m["wood_in"]))
        # Faixa ocre e friso vermelho logo abaixo da borda, por fora.
        for (z0, mat, h) in ((sheer(0) - 2.6, m["band"], 1.3), (sheer(0) - 1.1, m["red"], 0.6)):
            pts = []
            for i in range(19):
                u = STERN + 4 + (BOW - STERN - 10) * i / 18
                w = half_width(u) + 0.15
                pts.append((u, side * w, z0 + (sheer(u) - sheer(0))))
            parts[key].append(tube(f"faixa_{key}_{z0:.1f}", pts, h * 0.5, mat, 4))
        # Olho de Hórus pintado na proa.
        u = BOW - 9
        w = half_width(u) + 0.3
        parts[key].append(block(f"olho_{key}", (u, side * w, sheer(u) - 2.8), (2.4, 0.3, 1.3), m["white"]))
        parts[key].append(block(f"pupila_{key}", (u + 0.2, side * (w + 0.1), sheer(u) - 2.8), (0.9, 0.3, 1.0), m["black"]))
        # Amarras de corda em volta do casco.
        for u in (-14.0, 22.0):
            w = half_width(u) + 0.25
            parts[key].append(tube(f"amarra_{key}_{u}", [(u, 0, keel(u) - 0.2), (u, side * w * 0.8, keel(u) + 2.5),
                                                         (u, side * w, sheer(u) - 0.3)], 0.45, m["rope"], 4))
    # Estrado no fundo, banco do remador e toletes de bronze.
    parts["fundo"].append(block("estrado", (8, 0, keel(8) + 1.8), (48, 15, 0.6), m["floor"]))
    parts["fundo"].append(block("banco", (SEAT[0], 0, SEAT[2] - 0.5), (4.0, 2 * half_width(SEAT[0]) - 1.6, 1.0), m["wood"]))
    for (u, v, z) in LOCKS:
        side = "lado+" if v > 0 else "lado-"
        parts[side].append(block(f"tolete_{v}", (u, v, z + 0.6), (1.0, 1.0, 2.2), m["bronze"]))
    # Proa: umbela de papiro que se curva para dentro; popa: haste mais baixa curvada para trás.
    bow = [(BOW - 6 + 7 * t, 0, keel(BOW - 6) + 4 + 13 * math.sin(t * math.pi * 0.62)) for t in np.linspace(0, 1, 9)]
    bow += [(BOW + 2.8, 0, bow[-1][2] + 1.8), (BOW + 1.0, 0, bow[-1][2] + 2.6), (BOW - 1.0, 0, bow[-1][2] + 1.6)]
    parts["proa"].append(tube("proa_umbela", bow, lambda t: 2.2 * (1 - t) + 0.9 + 1.6 * max(0.0, t - 0.7) / 0.3, m["wood"], 6))
    parts["proa"].append(tube("proa_corda", [(BOW - 4, 0, sheer(BOW - 4) - 1), (BOW - 1.5, 0, sheer(BOW - 1.5) + 1.5)], 1.6, m["rope"], 6))
    stern = [(STERN + 5 - 6 * t, 0, keel(STERN + 5) + 4 + 9 * math.sin(t * math.pi * 0.55)) for t in np.linspace(0, 1, 8)]
    stern += [(STERN - 3.2, 0, stern[-1][2] + 0.8)]
    parts["popa"].append(tube("popa_haste", stern, lambda t: 2.0 * (1 - t) + 0.9, m["wood"], 6))
    return parts


# ------------------------------------------------------------------ projeção do remo_3d2d.py

def boat_matrix(d):
    th = d * math.tau / DIRS
    c, s = math.cos(th), math.sin(th)
    # (u, v, z) px do casco -> mundo do Blender (mesmo anchor_world do remo_3d2d.py)
    return Matrix(((c / PX_X, -s / PX_X, 0, 0), (-s / PX_DEPTH, -c / PX_DEPTH, 0, 0), (0, 0, 1 / PX_Z, 0), (0, 0, 0, 1)))


def screen_depth(d, u, v):
    th = d * math.tau / DIRS
    return u * math.sin(th) + v * math.cos(th)    # maior = mais perto da câmera


def marcar_frente(d, parts, front):
    """Atributo de face "frente" = 1 no que tapa o interior: pele de fora com a normal virada para a câmera."""
    th = d * math.tau / DIRS
    s, c = math.sin(th), math.cos(th)            # rumo à câmera, em px do casco (u, v)
    for key, objs in parts.items():
        side = {"lado+": 1, "lado-": -1}.get(key)
        for obj in objs:
            mesh = obj.data
            attr = mesh.attributes.get("frente") or mesh.attributes.new("frente", "FLOAT", "FACE")
            for poly in mesh.polygons:
                value = 1.0 if key in front else 0.0
                if side is not None and not (obj.name.startswith("casco_") and poly.material_index == 1):
                    u = poly.center.x
                    slope = (half_width(u + 0.5) - half_width(u - 0.5))
                    normal = Vector((-slope, side)).normalized()
                    value = 1.0 if normal.x * s + normal.y * c > 0.12 else 0.0
                attr.data[poly.index].value = value


def render_frente(scene):
    """Máscara (células do sprite) das faces marcadas que estão à vista no casco inteiro."""
    mat = bpy.data.materials.get("mascara_frente")
    if mat is None:
        mat = bpy.data.materials.new("mascara_frente")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "frente"
        emit = nt.nodes.new("ShaderNodeEmission")
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(attr.outputs["Fac"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    layer = scene.view_layers[0]
    layer.material_override = mat
    px = R.render_rgba(scene, SCRATCH)
    layer.material_override = None
    m = (px[..., 0] > 0.5) & (px[..., 3] >= 0.5)
    h, w = CELL[1], CELL[0]
    return m.reshape(h, SS, w, SS).mean(axis=(1, 3)) >= 0.5


def render_layer(scene, objs):
    names = {o.name for o in objs}
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.hide_render = obj.name not in names
    if TEXTURA:
        px = R.render_rgba(scene, SCRATCH)
        depth = T.profundidade(scene)
        px = T.marcar_linhas(T.reduzir(px), T.reduzir_profundidade(depth), width=1)
        return T.paleta(T.quinas(px), colors=24)
    return M.palette_pass(R.render_rgba(scene, SCRATCH))


def main():
    argv = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if a != "--textura"]
    dirs = [int(v) for v in argv[argv.index("--dirs") + 1].split(",")] if "--dirs" in argv else list(range(DIRS))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    parts = build()
    R.TILE, R.PIVOT = CELL, PIVOT
    R.TONES = M.TONES
    if TEXTURA:
        T.toon5()
        R.TILE = (CELL[0] * SS, CELL[1] * SS)
        R.PIVOT = (PIVOT[0] * SS + (SS - 1) / 2, PIVOT[1] * SS + (SS - 1) / 2)
        R.PIXELS_PER_METER = R.PIXELS_PER_METER * SS
        T.DEPTH_NEAR, T.DEPTH_RANGE = 10.0, 20.0
    else:
        R._toon_materials()
    R._camera(scene)
    R._render_settings(scene)
    OUT.mkdir(parents=True, exist_ok=True)
    seat_depth = SEAT[0]
    meta = {"cell": list(CELL), "pivot": list(PIVOT), "medidas_px": {"proa": BOW, "popa": STERN, "meia_boca": HALF_BEAM,
            "borda": GUNWALE, "assento": SEAT, "toletes": LOCKS}, "direcoes": {}}
    for d in dirs:
        mat = boat_matrix(d)
        for group in parts.values():
            for obj in group:
                obj.matrix_world = mat
        near = "lado+" if screen_depth(d, 0, 1) > 0 else "lado-"
        seat = screen_depth(d, *SEAT[:2])
        front = [k for k, u in (("proa", BOW - 2), ("popa", STERN + 2)) if screen_depth(d, u, 0) > seat + 4]
        fundo = render_layer(scene, sum(parts.values(), []))
        marcar_frente(d, parts, front)
        borda = fundo.copy()
        borda[~render_frente(scene)] = 0.0
        for key, px in (("fundo", fundo), ("borda", borda)):
            R.save_png(px, OUT / f"{key}_{d:02d}.png")
        meta["direcoes"][str(d)] = {"perto": near, "na_frente": front}
        print(f"CASCO dir {d}: borda={near} frente={front}", flush=True)
    (OUT / "casco.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "casco.blend"))


if __name__ == "__main__":
    main()
