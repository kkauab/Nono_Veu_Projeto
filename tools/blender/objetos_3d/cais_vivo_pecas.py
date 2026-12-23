"""Peças da cena do cais viva (lote 2), SÓ para a prévia em GIF (tools/objetos_3d/cais_vivo.gd).

Tudo no referencial do navio "ne" (navio_ne_enrolada_cheio, escala 2): x = proa, y = bombordo (o lado
do cais nesta vaga), z = altura; o mesmo deslocamento de T.render (+4,3; +1,7) e a mesma câmera e tela
(512×640, pivô 256,600), então cada imagem cai pixel a pixel sobre a arte do navio.

  calibracao                          → calibracao.json (como um ponto do navio vira pixel e profundidade)
  navio_escotilha                     → o navio com escotilha aberta e degrau junto à amurada do cais
                                        (+ navio_escotilha_prof.png: profundidade de 16 bits, R alto e G baixo)
  prancha_0..6                        → a prancha de tábuas com travessas, da posição erguida até o cais;
                                        o navio fica como recorte (some o que o casco cobre)
  carga_anfora, carga_saco            → ânfora grande e saco de grão, pivô no pé

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/cais_vivo_pecas.py -- [nomes] [--chao=Y]
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pecas_tex as P  # noqa: E402

M, T = P.M, P.T
OUT = M.ROOT / "qa/objetos_3d/cais_v2"
CANVAS = P.HUGE
OFFSET = (4.3, 1.7)
SMALL = ((96, 96), (48, 84))
# Escotilha (centro e lado) e degrau, em metros do navio na escala 2.
HATCH = (0.0, -0.56, 0.62)
STEP = (1.8, 1.12)
# Prancha: dobradiça no alto da amurada do lado do cais (x da passagem, y e z do verdugo).
HINGE = (1.8, 1.45, 2.12)
PLANK_W = 0.62
ARGS = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])]
CHAO_Y = next((float(a.split("=")[1]) for a in ARGS if a.startswith("--chao=")), 3.25)
# Altura do piso do cais no referencial do navio (o pivô do jogo fica 5,8 px abaixo do centro do casco).
CHAO_Z = next((float(a.split("=")[1]) for a in ARGS if a.startswith("--chao_z=")), -0.2345)
# Ponta da prancha no cais: 1,3 m para dentro da borda.
LAND_Y = CHAO_Y + 1.3


def _ship_objects():
    return [o for o in bpy.data.objects if o.type == "MESH"]


def navio_escotilha():
    extent = P.escalar(lambda: P.navio("enrolada", True), 2.0, 2.0, 2.0)()
    m = P.mats()
    hx, hy, side = HATCH
    deck = next(o for o in bpy.data.objects if o.name.startswith("conves"))
    cutter = P.box((side, side, 0.6), (hx, hy, 1.24), m["hole"], "corte")
    mod = deck.modifiers.new("escotilha", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    bpy.context.view_layer.objects.active = deck
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    # Poço escuro do porão: fundo e paredes até o convés.
    P.box((side, side, 0.04), (hx, hy, 0.2), m["hole"], "porao")
    for dx, dy, sx, sy in ((side / 2, 0, 0.03, side), (-side / 2, 0, 0.03, side), (0, side / 2, side, 0.03), (0, -side / 2, side, 0.03)):
        P.box((sx, sy, 1.05), (hx + dx, hy + dy, 0.72), m["hole"], "poco")
    # Braçola de vigas em volta e a tampa de tábuas deitada ao lado.
    for dx, dy, sx, sy in ((side / 2 + 0.05, 0, 0.1, side + 0.2), (-side / 2 - 0.05, 0, 0.1, side + 0.2),
                           (0, side / 2 + 0.05, side, 0.1), (0, -side / 2 - 0.05, side, 0.1)):
        P.box((sx, sy, 0.1), (hx + dx, hy + dy, 1.34), m["beam"], "bracola")
    P.box((side + 0.06, side + 0.06, 0.06), (hx - 0.78, hy - 0.12, 1.33), m["lid"], "tampa", (0, 0, 0.12))
    # Escada de mão saindo da escotilha.
    for dy in (-0.16, 0.16):
        P.box((0.05, 0.05, 1.3), (hx + side / 2 - 0.08, hy + dy, 0.95), m["post"], "escada")
    for k in range(4):
        P.box((0.04, 0.34, 0.04), (hx + side / 2 - 0.08, hy, 0.45 + k * 0.28), m["post"], "degrau_escada")
    # Degrau de caixote junto à amurada do cais, para subir à prancha.
    P.box((0.5, 0.42, 0.42), (STEP[0], STEP[1], 1.48), m["wood"], "degrau")
    return extent


def prancha(angle):
    """Prancha de tábuas com travessas; `angle` = graus abaixo da horizontal (negativo = erguida)."""
    m = P.mats()
    a = math.radians(angle)
    hx, hy, hz = HINGE
    length = math.hypot(LAND_Y - hy, hz - CHAO_Z)
    parts = []
    # Tábua: o eixo local +y vai da dobradiça para fora; começa 0,3 m para dentro do navio.
    parts.append(P.box((PLANK_W, length + 0.3, 0.07), (0, (length + 0.3) / 2 - 0.3, 0), m["deck"], "prancha"))
    for k in range(int(length / 0.32)):
        parts.append(P.box((PLANK_W - 0.04, 0.06, 0.05), (0, 0.15 + k * 0.32, 0.06), m["beam"], "travessa"))
    for sx in (-1, 1):
        parts.append(P.box((0.05, length + 0.3, 0.05), (sx * (PLANK_W / 2 - 0.025), (length + 0.3) / 2 - 0.3, 0.05), m["post"], "longarina"))
    R = Matrix.Translation(Vector(HINGE)) @ Matrix.Rotation(-a, 4, "X")
    for obj in parts:
        obj.data.transform(R @ obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
    return parts


def com_prancha(angle):
    def build():
        extent = navio_escotilha()
        for obj in _ship_objects():
            obj.is_holdout = True
        prancha(angle)
        return extent
    return build


def anfora():
    m = P.mats()
    h = 0.78
    M.cylinder(0.2, h * 0.45, 0.1, m["clay"], 14, at=(0, 0), name="anfora")
    M.frustum(0.2, 0.07, h * 0.28, 0.1 + h * 0.45, m["clay"], 14, "ombro", at=(0, 0))
    M.cylinder(0.065, h * 0.14, 0.1 + h * 0.73, m["clay"], 10, at=(0, 0), name="gargalo")
    M.frustum(0.04, 0.2, 0.1, 0.0, m["clay"], 10, "pe", at=(0, 0))
    for s in (-1, 1):
        P.tube("alca", [(0, s * 0.07, 0.1 + h * 0.82), (0, s * 0.16, 0.1 + h * 0.78), (0, s * 0.17, 0.1 + h * 0.62)], 0.025, m["clay"], 5)
    return (0.0, 0.0)


def saco():
    m = P.mats()
    M.cylinder(0.22, 0.38, 0.0, m["sack"], 12, at=(0, 0), name="saco")
    M.frustum(0.22, 0.07, 0.16, 0.38, m["sack"], 12, "boca", at=(0, 0))
    M.cylinder(0.075, 0.03, 0.5, m["rope"], 8, at=(0, 0), name="amarra")
    M.frustum(0.07, 0.11, 0.08, 0.53, m["sack"], 8, "ponta", at=(0, 0))
    return (0.0, 0.0)


def _camera(size, pivot, ppm):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    M.camera(scene, size, ppm, pivot)
    bpy.context.view_layer.update()
    return scene


def calibracao(ppm):
    """Pixel (tela 1x da arte) e profundidade (Z da câmera, m) de um ponto do navio, já com o deslocamento."""
    size, pivot = CANVAS
    scene = _camera(size, pivot, ppm)
    cam = scene.camera
    inv = cam.matrix_world.inverted()

    def px(p):
        w = Vector((p[0] + OFFSET[0], p[1] + OFFSET[1], p[2]))
        v = world_to_camera_view(scene, cam, w)
        return [v.x * size[0], (1 - v.y) * size[1], -(inv @ w).z]

    o = px((0, 0, 0))
    data = {"origem": o, "x": [a - b for a, b in zip(px((1, 0, 0)), o)], "y": [a - b for a, b in zip(px((0, 1, 0)), o)],
            "z": [a - b for a, b in zip(px((0, 0, 1)), o)], "canvas": list(size), "pivot": list(pivot),
            "escotilha": list(HATCH), "degrau": list(STEP), "dobradica": list(HINGE), "prancha_largura": PLANK_W,
            "chao_y": CHAO_Y, "chao_z": CHAO_Z, "ponta_y": LAND_Y, "prof_perto": T.DEPTH_NEAR, "prof_faixa": T.DEPTH_RANGE}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "calibracao.json").write_text(json.dumps(data, indent=1), encoding="utf-8")
    print("CALIBRACAO", json.dumps(data), flush=True)


def _save_depth(scene, name):
    d = T.reduzir_profundidade(T.profundidade(scene))
    h, w = d.shape
    v = np.clip((d - T.DEPTH_NEAR) / T.DEPTH_RANGE, 0, 1)
    code = np.where(np.isfinite(d), np.round(v * 65535), 0).astype(np.uint32)
    px = np.zeros((h, w, 4), np.float32)
    px[..., 0] = (code >> 8) / 255.0
    px[..., 1] = (code & 255) / 255.0
    px[..., 3] = np.isfinite(d).astype(np.float32)
    P.T.R.save_png(px, OUT / f"{name}_prof.png")


def main():
    names = [n for n in ARGS if not n.startswith("--")] or ["calibracao", "navio_escotilha", "carga_anfora", "carga_saco"] + [f"prancha_{k}" for k in range(7)]
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    hz = HINGE[2] - CHAO_Z
    rest = math.degrees(math.atan2(hz, LAND_Y - HINGE[1]))
    angles = [-72 + (rest + 72) * (k / 6) ** 1.3 for k in range(7)]
    for name in names:
        if name == "calibracao":
            calibracao(ppm)
            continue
        if name == "navio_escotilha":
            T.render(name, navio_escotilha, ppm, OUT, CANVAS)
            _save_depth(bpy.context.scene, name)
        elif name.startswith("prancha_"):
            k = int(name.split("_")[1])
            T.render(name, com_prancha(angles[k]), ppm, OUT, CANVAS)
        elif name == "carga_anfora":
            T.render(name, anfora, ppm, OUT, SMALL)
        elif name == "carga_saco":
            T.render(name, saco, ppm, OUT, SMALL)
        print("PECA_OK", name, flush=True)
    print("ANGULOS", [round(a, 1) for a in angles], "repouso", round(rest, 1), flush=True)
    meta = OUT / "prancha.json"
    meta.write_text(json.dumps({"angulos": angles, "repouso": rest, "dobradica": list(HINGE), "ponta_y": LAND_Y, "chao_z": CHAO_Z}, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
