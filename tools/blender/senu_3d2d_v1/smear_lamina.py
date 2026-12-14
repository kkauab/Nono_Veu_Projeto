"""Arcos de corte (smear) em pixel art desenhados pela trajetória REAL do Khopesh no Blender.

Para cada golpe e direção, a ponta e o meio da lâmina são projetados pela mesma câmera ortográfica dos
quadros do Senu, em passos finos de `u` (a mesma interpolação de poses dos clipes). A faixa varrida entre
esses pontos vira 4 quadros de smear (ticks 1,2,2,2) a partir do evento "corte":
  0: rastro até o corte; 1: arco completo no contato; 2 e 3: o arco se desfaz da cauda para a ponta.
Cores da paleta do jogo (marfim, ouro, bronze); o desvanecimento usa pontilhado ordenado (sem alfa parcial).
Célula = quadro do Senu (136x136, pivô nos pés 68,96), então o efeito encaixa no mesmo ponto do ator.
"""
import json

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

WHITE = (1.0, 0.992, 0.941)
PALE = (1.0, 0.910, 0.627)
GOLD = (0.910, 0.667, 0.290)
EMBER = (0.769, 0.416, 0.180)
TICKS = [1, 2, 2, 2]
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0 + 1 / 32.0


def _blade_refs(rig):
    """(objeto, índice) da ponta e de um ponto a ~40% da lâmina, medidos a partir da mão direita."""
    hand = rig.matrix_world @ rig.pose.bones["hand_r"].head
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name.startswith("Weapon_Khopesh"):
            ev = obj.evaluated_get(dg)
            mesh = ev.to_mesh()
            for v in mesh.vertices:
                pts.append(((ev.matrix_world @ v.co - hand).length, obj.name, v.index))
            ev.to_mesh_clear()
    pts.sort()
    tip = pts[-1]
    mid = min(pts, key=lambda p: abs(p[0] - tip[0] * 0.40))
    return (tip[1], tip[2]), (mid[1], mid[2])


def _world(ref):
    dg = bpy.context.evaluated_depsgraph_get()
    obj = bpy.data.objects[ref[0]].evaluated_get(dg)
    mesh = obj.to_mesh()
    co = obj.matrix_world @ mesh.vertices[ref[1]].co
    obj.to_mesh_clear()
    return co


def _pixel(scene, co, w, h):
    p = world_to_camera_view(scene, scene.camera, co)
    return np.array([p.x * w, (1.0 - p.y) * h])


def _fill_tri(grid, a, b, c, value):
    """Preenche o triângulo abc com `value` onde o valor atual é maior (mais novo vence)."""
    h, w = grid.shape
    x0, x1 = int(max(0, np.floor(min(a[0], b[0], c[0])))), int(min(w - 1, np.ceil(max(a[0], b[0], c[0]))))
    y0, y1 = int(max(0, np.floor(min(a[1], b[1], c[1])))), int(min(h - 1, np.ceil(max(a[1], b[1], c[1]))))
    if x1 < x0 or y1 < y0:
        return
    ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1]
    px, py = xs + 0.5, ys + 0.5
    def edge(p, q):
        return (q[0] - p[0]) * (py - p[1]) - (q[1] - p[1]) * (px - p[0])
    e0, e1, e2 = edge(a, b), edge(b, c), edge(c, a)
    inside = ((e0 >= 0) & (e1 >= 0) & (e2 >= 0)) | ((e0 <= 0) & (e1 <= 0) & (e2 <= 0))
    sub = grid[y0:y1 + 1, x0:x1 + 1]
    sub[inside] = np.minimum(sub[inside], value)


def _frame(samples, lo, hi, band_from, fade, size, behind=None):
    """samples: [(u, mid_px, tip_px, atras)]. Desenha a faixa varrida entre u=lo e u=hi.

    behind=None desenha tudo; True/False desenha só os trechos em que a lâmina está atrás/na frente do tronco.
    """
    h, w = size
    outer = np.full((h, w), 9.0, np.float32)
    inner = np.full((h, w), 9.0, np.float32)
    win = [s for s in samples if lo - 1e-6 <= s[0] <= hi + 1e-6]
    span = max(1e-4, hi - lo)
    for (u0, m0, t0, b0), (u1, m1, t1, b1) in zip(win, win[1:]):
        seg_behind = b0 and b1
        if behind is not None and seg_behind != behind:
            continue
        age = (hi - (u0 + u1) / 2) / span     # 0 = mais novo (perto da lâmina), 1 = cauda
        a0, a1 = m0 + (t0 - m0) * band_from, m1 + (t1 - m1) * band_from
        h0, h1 = (a0 + t0) / 2, (a1 + t1) / 2
        _fill_tri(outer, h0, t0, t1, age)
        _fill_tri(outer, h0, t1, h1, age)
        _fill_tri(inner, a0, h0, h1, age)
        _fill_tri(inner, a0, h1, a1, age)
    img = np.zeros((h, w, 4), np.float32)
    bay = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    for grid, is_outer in ((inner, False), (outer, True)):
        on = grid < 9.0
        keep = on & (bay < fade * (1.18 - grid))
        if is_outer:
            col = np.where((grid < 0.3)[..., None], WHITE, np.where((grid < 0.65)[..., None], PALE, GOLD))
        else:
            col = np.where((grid < 0.45)[..., None], GOLD, EMBER)
        img[keep, :3] = col[keep]
        img[keep, 3] = 1.0
    return img


def build(R, C, pose_clip, out_dir, log=print):
    """R = senu_rig, C = clips, pose_clip = função do render. Escreve smear_lamina.png e atualiza efeitos.json."""
    scene = bpy.context.scene
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    w, h = R.TILE
    tip_ref = mid_ref = None
    rows, cells, cells_back, paths = [], [], [], {}
    for name, (a, c, k, e) in C.SMEAR_U.items():
        clip = C.CLIPS[name]
        us = list(np.arange(a, e + 1e-6, 0.025))
        per_dir = {d: [] for d in range(8)}
        for u in us:
            R.face(rig, 2)
            pose_clip(scene, rig, clip, float(u))
            if tip_ref is None:
                tip_ref, mid_ref = _blade_refs(rig)
            for d in range(8):
                R.face(rig, d)
                bpy.context.view_layer.update()
                tip_w = _world(tip_ref)
                ref_w = rig.matrix_world @ rig.pose.bones["spine_03"].head
                depth_tip = world_to_camera_view(scene, scene.camera, tip_w).z
                depth_ref = world_to_camera_view(scene, scene.camera, ref_w).z
                per_dir[d].append((float(u), _pixel(scene, _world(mid_ref), w, h), _pixel(scene, tip_w, w, h),
                                   depth_tip > depth_ref + 0.06))
        for d in range(8):
            s = per_dir[d]
            specs = [(a, c, 0.0, 1.0), (a, k, 0.0, 1.0), (a + 0.45 * (k - a), (k + e) / 2, 0.25, 0.75),
                     (k - 0.2 * (k - a), e, 0.55, 0.45)]
            # frente: trechos com a lâmina na frente do tronco; atrás: trechos atrás (desenhados sob o Senu)
            front = [_frame(s, lo, hi, bf, fd, (h, w), False) for lo, hi, bf, fd in specs]
            back = [_frame(s, lo, hi, bf, fd, (h, w), True) for lo, hi, bf, fd in specs]
            rows.append(f"{name}:{d}")
            cells.append(np.concatenate(front, axis=1))
            cells_back.append(np.concatenate(back, axis=1))
            paths[f"{name}:{d}"] = [[round(float(x), 1) for x in p[2]] + [bool(p[3])] for p in s[:: max(1, len(s) // 12)]]
        log(f"SMEAR {name}: {len(us)} amostras x 8 direções")
    sheet = np.concatenate(cells, axis=0)
    R.save_png(sheet, out_dir / "smear_lamina.png")
    R.save_png(np.concatenate(cells_back, axis=0), out_dir / "smear_lamina_atras.png")
    meta_path = out_dir / "efeitos.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    meta["smear"] = {"arquivo": "smear_lamina.png", "celula": [w, h], "pivo": list(R.PIVOT), "linhas": rows,
                     "ticks": TICKS, "fonte": "lamina",
                     "nota": "trajetória real da ponta do Khopesh projetada pela câmera dos quadros (tools/blender/senu_3d2d_v1/smear_lamina.py)"}
    meta["smear_atras"] = dict(meta["smear"], arquivo="smear_lamina_atras.png",
                               nota="trechos do arco com a lâmina atrás do tronco: desenhar sob o Senu")
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    (R.ROOT / "qa/senu_3d2d_v1/smear_trajetorias.json").write_text(json.dumps(paths), encoding="utf-8")
    log(f"SMEAR_OK {len(rows)} linhas, folha {sheet.shape[1]}x{sheet.shape[0]}")
