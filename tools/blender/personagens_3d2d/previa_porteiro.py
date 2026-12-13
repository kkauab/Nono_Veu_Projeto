"""Prévia do Porteiro 3D+2D para aprovação: turnaround antigo × novo, Chave-Lança em destaque e GIF dos golpes.

Saídas em qa/personagens_3d2d/porteiro/:
  turnaround_antigo_x_novo_3x.png   8 direções (cima: v9 do jogo; baixo: novo)
  chave_lanca_lendaria.png          a arma em 2,5x a densidade do sprite, guarda e golpe
  golpes_antigo_x_novo_3x.gif       repouso, andar, Investida da Guarita, Varredura Cerimonial
                                    (antigo baixo-direita | novo baixo-direita | novo costas cima-direita)
"""
import math
import sys

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view

OLD_DIRS = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
SEQ = [("repouso", 1), ("andar", 2), ("investida", 1), ("repouso", 1), ("varredura", 1), ("repouso", 1)]
OLD_CLIP = {"repouso": "idle", "andar": "walk", "investida": "charge", "varredura": "sweep"}
ATTACKS = ("investida", "varredura")
GOLD = np.array([0.98, 0.80, 0.36])
GOLD_DIM = np.array([0.78, 0.52, 0.20])
VEIL = np.array([0.55, 1.0, 0.88])


def _speed(name, u):
    if name == "andar":
        return 0.45
    if name == "investida":
        return 0.75 if 3.8 <= u <= 6.5 else (0.25 if 6.5 < u <= 7.5 else 0.0)
    if name == "varredura":
        return 0.6 if 3.5 <= u <= 6.5 else 0.0
    return 0.0


def _inflate(name, u):
    if name == "investida":
        return 0.35 if 4.0 <= u <= 6.0 else 0.0
    if name == "varredura":
        return 0.3 if 4.0 <= u <= 6.0 else 0.0
    return 0.0


def _tip(M, scene, rig, x):
    import figurino_porteiro as F
    hand = rig.pose.bones["hand_r"]
    rest = rig.data.bones["hand_r"].matrix_local
    w = rig.matrix_world @ (hand.matrix @ rest.inverted() @ F.spear_point(x))
    c = world_to_camera_view(scene, scene.camera, w)
    W, H = scene.render.resolution_x, scene.render.resolution_y
    return np.array([c.x * W, (1 - c.y) * H])


def _quad(img, pts, rgb, alpha_gate=None):
    """Preenche um quadrilátero (convexo ou não) por paridade de cruzamentos; sem AA."""
    pts = np.array(pts)
    x0, y0 = np.floor(pts.min(0)).astype(int)
    x1, y1 = np.ceil(pts.max(0)).astype(int)
    h, w = img.shape[:2]
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
    if x1 < x0 or y1 < y0:
        return
    ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
    inside = np.zeros(xs.shape, bool)
    n = len(pts)
    for i in range(n):
        (ax, ay), (bx, by) = pts[i], pts[(i + 1) % n]
        cond = (ay > ys) != (by > ys)
        xint = (bx - ax) * (ys - ay) / np.where(by - ay == 0, 1e-9, by - ay) + ax
        inside ^= cond & (xs < xint)
    if alpha_gate is not None:
        inside &= alpha_gate[y0:y1 + 1, x0:x1 + 1]
    reg = img[y0:y1 + 1, x0:x1 + 1]
    reg[inside, :3] = rgb
    reg[inside, 3] = 1.0


def _trail(hist, shape):
    """Rastro lendário: faixa varrida pela cabeça da Chave-Lança nos últimos quadros (ouro + núcleo do Véu)."""
    img = np.zeros((*shape, 4), np.float32)
    if len(hist) < 2:
        return img
    bayer = np.array([[0, 2], [3, 1]]) / 4.0
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    dither = bayer[yy % 2, xx % 2]
    n = len(hist)
    for i in range(n - 1):
        (t0, m0), (t1, m1) = hist[i], hist[i + 1]
        age = (n - 2 - i) / max(1, n - 1)       # 0 = mais novo
        keep = dither >= 0.25 + age * 0.6
        _quad(img, [m0, t0, t1, m1], GOLD_DIM if age > 0.4 else GOLD, keep)
        core0, core1 = t0 + (m0 - t0) * 0.22, t1 + (m1 - t1) * 0.22
        _quad(img, [core0, t0, t1, core1], VEIL, dither >= age * 0.5)
    return img


def _comp(px, bg):
    a = px[..., 3:4]
    return px[..., :3] * a + np.array(bg)[None, None, :] * (1 - a)


def _gif_rgb(rgb):
    q = np.clip(np.round(rgb * 255), 0, 255).astype(np.uint8)
    return [[tuple(int(v) for v in p) for p in row] for row in q]


def run(M):
    R, F, C = M.R, M.F, M.C
    sys.path.insert(0, str(M.ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    from sprite_antigo import Antigo
    import figurino_capa as FA
    import figurino_capa2 as F2
    FA._speed = _speed
    F2._inflate = _inflate
    out = M.QA
    out.mkdir(parents=True, exist_ok=True)
    old = Antigo("assets/sprites/porteiro_live_v9_manifest.json", "assets/sprites/porteiro_live_v9.png")
    scene, rig = M.setup()
    crop = (slice(44, 184), slice(26, 166))

    def twist_of(name, u):
        _, _, _, off = M.keyed(C.CLIPS[name], u)
        return off.get("twist", 0.0) + off.get("yaw", 0.0)

    # 1) turnaround 8 direções: antigo × novo (repouso)
    rest_state = F2.simular([("repouso", f[0], f[1]) for f in C.CLIPS["repouso"]["frames"]] * 2, twist_of)[-1]
    row_old = [old.frame("idle", OLD_DIRS[d], 0, R.TILE, R.PIVOT)[crop] for d in range(8)]
    row_new = [M.render_cel(scene, rig, C.CLIPS["repouso"], 0.0, d, rest_state)[crop] for d in range(8)]
    sheet = np.concatenate([np.concatenate(row_old, 1), np.concatenate(row_new, 1)], 0)
    rgb = _comp(sheet, M.STONE).repeat(3, 0).repeat(3, 1)
    R.save_png(np.dstack([rgb, np.ones(rgb.shape[:2])]), out / "turnaround_antigo_x_novo_3x.png")
    print("TURNAROUND_OK")

    # 2) Chave-Lança em destaque: 2,5x a densidade do sprite
    big = 2.5
    scene.render.resolution_x = int(R.TILE[0] * big)
    scene.render.resolution_y = int(R.TILE[1] * big)
    shots = []
    for clip, u, d in (("repouso", 0.0, 0), ("investida", 3.0, 1), ("investida", 5.0, 0), ("varredura", 5.0, 2)):
        R.face(rig, d)
        M.pose_clip(scene, rig, C.CLIPS[clip], u, rest_state)
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.hide_render = not obj.name.startswith("Chave_Lanca")
        px = R.pixel_pass(R.render_rgba(scene, M.SCRATCH))
        x, y, w, h = R.used_rect(px)
        cell = np.zeros((300, 300, 4), np.float32)
        cx, cy = x + w // 2, y + h // 2
        src = px[max(0, cy - 150):cy + 150, max(0, cx - 150):cx + 150]
        cell[:src.shape[0], :src.shape[1]] = src
        shots.append(cell)
    F.set_layer("tudo")
    scene.render.resolution_x, scene.render.resolution_y = R.TILE
    rgb = _comp(np.concatenate(shots, 1), (0.16, 0.13, 0.12)).repeat(2, 0).repeat(2, 1)
    R.save_png(np.dstack([rgb, np.ones(rgb.shape[:2])]), out / "chave_lanca_lendaria.png")
    print("CHAVE_OK")

    # 3) GIF: antigo d1 | novo d1 | novo d7 (costas), sequência contínua (capa herda o balanço)
    seq = []
    for name, reps in SEQ:
        seq += [(name, f[0], f[1]) for f in C.CLIPS[name]["frames"] if f[1] > 0] * reps
    states = F2.simular(seq, twist_of)
    panels = {1: [], 7: []}
    for d in (1, 7):
        hist = []
        prev = None
        for (name, u, ticks), st in zip(seq, states):
            img = M.render_cel(scene, rig, C.CLIPS[name], u, d, st)
            if name in ATTACKS and 3.9 <= u <= 6.1:
                if prev is not name:
                    hist = []
                hist.append((_tip(M, scene, rig, F.TIP_X), _tip(M, scene, rig, F.TIP_X - 0.55)))
                hist = hist[-3:]
            else:
                hist = hist[1:] if hist else []
            prev = name if name in ATTACKS and 3.9 <= u <= 6.1 else None
            trail = _trail(hist, img.shape[:2])
            if d in F.CAPE_IN_FRONT:
                comp = np.where(trail[..., 3:4] > 0, trail, img)       # de costas: lâmina à frente do corpo
            else:
                comp = np.where(img[..., 3:4] > 0, img, trail)
            panels[d].append(comp[crop])
        print("PAINEL", d, len(panels[d]))
    old_cells = []
    walk_dist = 0.0
    for name, u, ticks in seq:
        clip = OLD_CLIP[name]
        n = old.count(clip, "down_right")
        if name == "andar":
            idx = int(u * 2) % n * (n // 8)
        elif name == "repouso":
            idx = int(u * 2) % n
        else:
            idx = min(8, int(round(u)) if u < 8 else 8)
        old_cells.append(old.frame(clip, "down_right", idx, R.TILE, R.PIVOT)[crop])
    frames, delays = [], []
    for i, (name, u, ticks) in enumerate(seq):
        row = np.concatenate([old_cells[i], panels[1][i], panels[7][i]], 1)
        frames.append(_gif_rgb(_comp(row, M.STONE).repeat(3, 0).repeat(3, 1)))
        delays.append(max(2, round(ticks * 100 / 24)))
    G.write_gif(frames, out / "golpes_antigo_x_novo_3x.gif", delays)
    # folha dos quadros-chave dos golpes (conferência)
    keys = [i for i, (n, u, _) in enumerate(seq) if n in ATTACKS and abs(u - round(u)) < 1e-6 and u <= 8]
    strip = np.concatenate([np.concatenate([panels[1][i] for i in keys], 1),
                            np.concatenate([panels[7][i] for i in keys], 1)], 0)
    rgb = _comp(strip, M.STONE).repeat(2, 0).repeat(2, 1)
    R.save_png(np.dstack([rgb, np.ones(rgb.shape[:2])]), out / "golpes_quadros_chave.png")
    print("GIF_OK", len(frames))
