"""Efeitos 2D do Porteiro e da Chave-Lança (lendária), em pixel art com a paleta da arma.

Gerado no Blender (usa a pose real da Chave-Lança para o rastro e o brilho):
  rastro.png         rastro lendário de cada golpe por direção (linhas "golpe:dir", 4 quadros, ticks 1,2,2,2):
                     faixa varrida pela lâmina entre o "corte" e o fim da continuação; ouro + núcleo do Véu.
  brilho.png         cintilação na cabeça da lança na antecipação (posição por golpe/direção em efeitos.json).
  sino_onda.png      anel do Sino do Esquecimento (115 px em 0,85 s, elipse 0,70).
  nomes_zona.png     círculo de nomes: aviso (0,8 s) e explosão (0,3 s).
  corrente.png       Correntes do Limiar: corrente de bronze que avança 95 px, por direção.
  impacto.png        pedra rachada + poeira (linha 0 normal, linha 1 grande para o Último Nome).
Sem deformação em tempo de jogo: o ator só toca flipbooks.
"""
import json
import math

import numpy as np

GOLD = np.array([0.98, 0.80, 0.36])
GOLD_D = np.array([0.78, 0.52, 0.20])
BRONZE = np.array([0.55, 0.33, 0.12])
BRONZE_D = np.array([0.30, 0.17, 0.07])
VEIL = np.array([0.55, 1.0, 0.88])
WHITE = np.array([1.0, 0.98, 0.90])
STONE = np.array([0.46, 0.42, 0.36])
STONE_D = np.array([0.26, 0.23, 0.20])
DUST = np.array([0.72, 0.64, 0.50])
ISO = 0.70
BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def _bayer(h, w):
    yy, xx = np.mgrid[0:h, 0:w]
    return BAYER4[yy % 4, xx % 4]


def _paint(img, mask, rgb):
    img[mask, :3] = rgb
    img[mask, 3] = 1.0


def _ellipse_ring(h, w, cx, cy, r, width):
    yy, xx = np.mgrid[0:h, 0:w] + 0.5
    d = np.sqrt((xx - cx) ** 2 + ((yy - cy) / ISO) ** 2)
    return np.abs(d - r) <= width / 2, d


def build_ring(R, out):
    w, h = 256, 184
    cx, cy = w / 2, h / 2
    ticks = [2, 2, 2, 3, 3, 3, 3, 2]   # 20 ticks = 0,83 s
    frames, t = [], 0
    dith = _bayer(h, w)
    for i, tk in enumerate(ticks):
        t += tk
        f = t / 20.0
        r = 115 * f
        img = np.zeros((h, w, 4), np.float32)
        fade = f
        band, d = _ellipse_ring(h, w, cx, cy, r, 6)
        inner, _ = _ellipse_ring(h, w, cx, cy, r - 3, 2)
        echo, _ = _ellipse_ring(h, w, cx, cy, r * 0.82, 2)
        _paint(img, band & (dith >= fade * 0.7), GOLD_D if f > 0.6 else GOLD)
        _paint(img, inner & (dith >= fade * 0.85), VEIL)
        _paint(img, echo & (dith >= 0.4 + fade * 0.6), GOLD_D)
        frames.append(img)
    R.save_png(np.concatenate(frames, 1), out / "sino_onda.png")
    return {"arquivo": "sino_onda.png", "celula": [w, h], "pivo": [int(cx), int(cy)], "ticks": ticks}


def build_names(R, out):
    w, h = 48, 40
    cx, cy = 24, 22
    ticks = [4, 4, 4, 4, 3, 2, 2, 2, 2]   # 19 ticks de aviso (~0,8 s) + 0,3 s ativo
    frames = []
    yy, xx = np.mgrid[0:h, 0:w] + 0.5
    d = np.sqrt((xx - cx) ** 2 + ((yy - cy) / ISO) ** 2)
    ang = np.arctan2((yy - cy) / ISO, xx - cx)
    glyph = (np.floor((ang + math.pi) / (2 * math.pi) * 14) % 2 == 0)
    dith = _bayer(h, w)
    for i in range(len(ticks)):
        img = np.zeros((h, w, 4), np.float32)
        if i < 4:   # aviso: anel tracejado acendendo
            k = (i + 1) / 4
            _paint(img, (np.abs(d - 17) <= 0.8) & glyph & (dith < 0.35 + 0.5 * k), GOLD_D)
            _paint(img, (np.abs(d - 12) <= 0.6) & ~glyph & (dith < k * 0.6), VEIL)
        elif i == 4:   # acende
            _paint(img, (np.abs(d - 17) <= 1.2), GOLD)
            _paint(img, (d <= 15) & (dith < 0.5), VEIL)
            _paint(img, d <= 5, WHITE)
        else:   # explosão de luz dos nomes
            k = (i - 4) / 4
            _paint(img, (np.abs(d - (15 + 4 * k)) <= 1.0) & (dith >= k * 0.8), GOLD)
            _paint(img, (d <= 14 - 6 * k) & (dith < 0.6 - 0.5 * k), VEIL)
            col = (np.abs(xx - cx) <= 2 - k) & (yy < cy) & (yy > cy - 20 * (1 - k * 0.5))
            _paint(img, col & (dith < 0.8 - k * 0.6), WHITE)
        frames.append(img)
    R.save_png(np.concatenate(frames, 1), out / "nomes_zona.png")
    return {"arquivo": "nomes_zona.png", "celula": [w, h], "pivo": [cx, cy], "ticks": ticks}


def build_chain(R, out):
    w, h = 232, 176
    cx, cy = w // 2, h // 2
    ticks = [1, 1, 2, 2, 3, 3, 2, 2]
    reach = [24, 60, 95, 95, 95, 95, 70, 30]
    rows = []
    for d in range(8):
        a = d * math.pi / 4
        ux, uy = math.cos(a), math.sin(a) * ISO
        cells = []
        for i, L in enumerate(reach):
            img = np.zeros((h, w, 4), np.float32)
            n = int(L / 7)
            for j in range(n + 1):
                s = j * 7
                px, py = cx + ux * s, cy - 10 + uy * s
                odd = j % 2
                rx, ry = (3, 2) if not odd else (2, 3)
                yy, xx = np.mgrid[0:h, 0:w] + 0.5
                e = ((xx - px) / rx) ** 2 + ((yy - py) / ry) ** 2
                _paint(img, (e <= 1.4) & (e >= 0.45), BRONZE if not odd else GOLD_D)
            if i in (2, 3):   # gancho de chave na ponta acende
                px, py = cx + ux * L, cy - 10 + uy * L
                yy, xx = np.mgrid[0:h, 0:w] + 0.5
                _paint(img, ((xx - px) ** 2 + (yy - py) ** 2) <= 9, VEIL if i == 2 else GOLD)
            cells.append(img)
        rows.append(np.concatenate(cells, 1))
    R.save_png(np.concatenate(rows, 0), out / "corrente.png")
    return {"arquivo": "corrente.png", "celula": [w, h], "pivo": [cx, cy], "ticks": ticks,
            "linhas": [f"chains:{d}" for d in range(8)]}


def build_impact(R, out):
    w, h = 112, 64
    cx, cy = 56, 40
    ticks = [1, 2, 2, 3, 3, 3]
    rows = []
    rng = np.random.default_rng(4)
    for big in (0, 1):
        scale = 1.0 if not big else 1.7
        cracks = [(rng.uniform(0, 2 * math.pi), rng.uniform(10, 22) * scale) for _ in range(7 + 3 * big)]
        cells = []
        dith = _bayer(h, w)
        for i in range(len(ticks)):
            img = np.zeros((h, w, 4), np.float32)
            k = i / (len(ticks) - 1)
            yy, xx = np.mgrid[0:h, 0:w] + 0.5
            for a, L in cracks:   # rachaduras escuras no chão
                for s in np.linspace(0, L * min(1.0, 0.5 + k), 30):
                    x = int(cx + math.cos(a) * s + math.sin(s * 0.7) * 1.2)
                    y = int(cy + math.sin(a) * s * ISO)
                    if 0 <= x < w and 0 <= y < h and dith[y, x] >= k * 0.7:
                        img[y, x, :3] = STONE_D
                        img[y, x, 3] = 1
            r = (6 + 18 * k) * scale
            d = np.sqrt((xx - cx) ** 2 + ((yy - cy) / ISO) ** 2)
            _paint(img, (np.abs(d - r) <= 1.5 + big) & (dith >= 0.2 + k * 0.75), DUST)
            if i < 2:   # clarão do impacto
                _paint(img, d <= (5 - 2 * i) * scale, WHITE if i == 0 else GOLD)
                _paint(img, (np.abs(d - 7 * scale) <= 1) & (i == 1), VEIL)
            for j in range(6 + 4 * big):   # lascas de pedra subindo
                a = j * 2 * math.pi / (6 + 4 * big) + 0.3
                s = (8 + 20 * k) * scale
                x = int(cx + math.cos(a) * s)
                y = int(cy + math.sin(a) * s * ISO - 14 * math.sin(k * math.pi) * scale)
                if 0 <= x < w - 1 and 0 <= y < h - 1 and k < 0.9:
                    img[y:y + 2, x:x + 2, :3] = STONE
                    img[y:y + 2, x:x + 2, 3] = 1
            cells.append(img)
        rows.append(np.concatenate(cells, 1))
    R.save_png(np.concatenate(rows, 0), out / "impacto.png")
    return {"arquivo": "impacto.png", "celula": [w, h], "pivo": [cx, cy], "ticks": ticks, "linhas": ["normal", "grande"]}


def build_glint(R, out):
    w = h = 24
    c = 12
    ticks = [1, 1, 2, 2, 2, 3]
    sizes = [2, 5, 9, 7, 4, 2]
    frames = []
    for i, s in enumerate(sizes):
        img = np.zeros((h, w, 4), np.float32)
        yy, xx = np.mgrid[0:h, 0:w]
        cross = ((np.abs(xx - c) <= 0) & (np.abs(yy - c) <= s)) | ((np.abs(yy - c) <= 0) & (np.abs(xx - c) <= s))
        diag = (np.abs(np.abs(xx - c) - np.abs(yy - c)) == 0) & (np.abs(xx - c) <= s // 2)
        _paint(img, cross, VEIL if i > 3 else WHITE)
        _paint(img, diag, GOLD)
        _paint(img, (np.abs(xx - c) <= 1) & (np.abs(yy - c) <= 1) & (i < 4), WHITE)
        frames.append(img)
    R.save_png(np.concatenate(frames, 1), out / "brilho.png")
    return {"arquivo": "brilho.png", "celula": [w, h], "pivo": [c, c], "ticks": ticks}


def _quad(img, pts, rgb, gate):
    pts = np.array(pts)
    x0, y0 = np.floor(pts.min(0)).astype(int)
    x1, y1 = np.ceil(pts.max(0)).astype(int)
    hh, ww = img.shape[:2]
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, ww - 1), min(y1, hh - 1)
    if x1 < x0 or y1 < y0:
        return
    ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
    inside = np.zeros(xs.shape, bool)
    for i in range(len(pts)):
        (ax, ay), (bx, by) = pts[i], pts[(i + 1) % len(pts)]
        cond = (ay > ys) != (by > ys)
        xint = (bx - ax) * (ys - ay) / np.where(by - ay == 0, 1e-9, by - ay) + ax
        inside ^= cond & (xs < xint)
    inside &= gate[y0:y1 + 1, x0:x1 + 1]
    reg = img[y0:y1 + 1, x0:x1 + 1]
    reg[inside, :3] = rgb
    reg[inside, 3] = 1.0


def build_trails(M, out):
    """Rastro lendário pela trajetória real da Chave-Lança (pose do clipe a cada u=0,05)."""
    from bpy_extras.object_utils import world_to_camera_view
    R, F, C = M.R, M.F, M.C
    scene, rig = M.setup()
    w, h = R.TILE
    dith = _bayer(h, w)
    rows, cells, glints = [], [], {}

    def proj(x):
        hand = rig.pose.bones["hand_r"]
        rest = rig.data.bones["hand_r"].matrix_local
        p = rig.matrix_world @ (hand.matrix @ rest.inverted() @ F.spear_point(x))
        c = world_to_camera_view(scene, scene.camera, p)
        return np.array([c.x * w, (1 - c.y) * h])

    for name in C.ATTACKS:
        clip = C.CLIPS[name]
        us = np.arange(3.0, 7.01, 0.05)
        for d in range(8):
            R.face(rig, d)
            samples = []
            for u in us:
                M.pose_clip(scene, rig, clip, float(u), None)
                samples.append((float(u), proj(F.TIP_X), proj(F.TIP_X - 0.55)))
                if abs(u - 3.0) < 1e-6:
                    glints[f"{name}:{d}"] = [int(round(v)) for v in (proj(F.HEAD_X + 0.31) - np.array(R.PIVOT))]
            frames = []
            for lo, hi, age0 in ((3.9, 4.6, 0.0), (4.0, 5.1, 0.0), (4.4, 5.8, 0.25), (5.0, 6.4, 0.55)):
                img = np.zeros((h, w, 4), np.float32)
                win = [s for s in samples if lo <= s[0] <= hi]
                for (u0, t0, m0), (u1, t1, m1) in zip(win, win[1:]):
                    age = age0 + (1 - age0) * (hi - u1) / max(1e-6, hi - lo)
                    gate = dith >= 0.15 + age * 0.75
                    _quad(img, [m0, t0, t1, m1], GOLD_D if age > 0.45 else GOLD, gate)
                    c0, c1 = t0 + (m0 - t0) * 0.22, t1 + (m1 - t1) * 0.22
                    _quad(img, [c0, t0, t1, c1], VEIL, dith >= age * 0.55)
                frames.append(img)
            rows.append(f"{name}:{d}")
            cells.append(np.concatenate(frames, 1))
        print("RASTRO", name, flush=True)
    # Faixas de até 32 linhas lado a lado: a textura não passa de 8192 px de altura (limite do GL é 16384).
    band = 32
    bands = [np.concatenate(cells[i:i + band], 0) for i in range(0, len(cells), band)]
    bands = [np.pad(b, ((0, band * h - b.shape[0]), (0, 0), (0, 0))) for b in bands]
    R.save_png(np.concatenate(bands, 1), out / "rastro.png")
    return ({"arquivo": "rastro.png", "celula": [w, h], "pivo": list(R.PIVOT), "ticks": [1, 2, 2, 2], "linhas": rows,
             "faixa": band,
             "nota": "trajetória real da ponta da Chave-Lança; desenhar sobre o Porteiro nas vistas de costas e sob ele nas outras"},
            glints)


def run(M):
    out = M.ROOT / "assets/sprites/porteiro_3d2d_v1/efeitos"
    out.mkdir(parents=True, exist_ok=True)
    R = M.R
    meta = {"versao": "porteiro_3d2d_v1"}
    meta["rastro"], glints = build_trails(M, out)
    meta["brilho"] = build_glint(R, out)
    meta["brilho"]["posicoes"] = glints
    meta["sino_onda"] = build_ring(R, out)
    meta["nomes_zona"] = build_names(R, out)
    meta["corrente"] = build_chain(R, out)
    meta["impacto"] = build_impact(R, out)
    (out / "efeitos.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print("EFEITOS_OK", list(meta))


def build_senu_trails(M, scene, rig):
    """Rastro lendário do Senu com a Chave-Lança (efeitos/smear_lanca.png, linhas "golpe:dir" como o smear)."""
    from bpy_extras.object_utils import world_to_camera_view
    import figurino_porteiro as F
    R, C = M.R, M.C
    w, h = R.TILE
    dith = _bayer(h, w)
    out = M.OUT_DIR / "efeitos"

    def proj(x):
        hand = rig.pose.bones["hand_r"]
        rest = rig.data.bones["hand_r"].matrix_local
        p = rig.matrix_world @ (hand.matrix @ rest.inverted() @ F.spear_point(x))
        c = world_to_camera_view(scene, scene.camera, p)
        return np.array([c.x * w, (1 - c.y) * h])

    rows, cells = [], []
    for name, (a, c, k, e) in C.SMEAR_U.items():
        clip = C.CLIPS[name]
        for d in range(8):
            R.face(rig, d)
            samples = []
            for u in np.arange(a, e + 1e-6, 0.025):
                M.pose_clip(scene, rig, clip, float(u))
                samples.append((float(u), proj(F.TIP_X), proj(F.TIP_X - 0.5)))
            frames = []
            for lo, hi, age0 in ((a, c, 0.0), (a, k, 0.0), (a + 0.45 * (k - a), (k + e) / 2, 0.25), (k - 0.2 * (k - a), e, 0.55)):
                img = np.zeros((h, w, 4), np.float32)
                win = [s for s in samples if lo - 1e-6 <= s[0] <= hi + 1e-6]
                for (u0, t0, m0), (u1, t1, m1) in zip(win, win[1:]):
                    age = age0 + (1 - age0) * (hi - u1) / max(1e-6, hi - lo)
                    _quad(img, [m0, t0, t1, m1], GOLD_D if age > 0.45 else GOLD, dith >= 0.15 + age * 0.75)
                    c0, c1 = t0 + (m0 - t0) * 0.25, t1 + (m1 - t1) * 0.25
                    _quad(img, [c0, t0, t1, c1], VEIL, dith >= age * 0.55)
                frames.append(img)
            rows.append(f"{name}:{d}")
            cells.append(np.concatenate(frames, 1))
    R.save_png(np.concatenate(cells, 0), out / "smear_lanca.png")
    path = out / "efeitos.json"
    meta = json.loads(path.read_text(encoding="utf-8"))
    meta["smear_lanca"] = {"arquivo": "smear_lanca.png", "celula": [w, h], "pivo": list(R.PIVOT), "ticks": [1, 2, 2, 2],
                           "linhas": rows, "fonte": "lamina",
                           "nota": "rastro lendário da Chave-Lança na mão do Senu (tools/blender/personagens_3d2d/efeitos_porteiro.py)"}
    path.write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print("SMEAR_LANCA_OK", len(rows))
