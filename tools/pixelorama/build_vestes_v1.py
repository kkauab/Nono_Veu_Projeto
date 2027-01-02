"""Quadros da página Vestes: Senu em pé, de corpo inteiro, um desenho por veste.

  python tools/pixelorama/build_vestes_v1.py <pasta das figuras> [pasta de saída]
As figuras vêm de tools/blender/senu_3d2d_v1/figura_vestes.py. Grava <id>_pintura.png (liberada),
<id>_traco.png (bloqueada, em sépia) e <id>.png (rosto do aviso).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

FIGURAS = Path(sys.argv[1])
SAI = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("assets/ui/vestes")
W, H = 172, 192

# ------------------------------------------------------------ fundos calmos, um motivo por veste
Y, X = np.mgrid[0:H, 0:W].astype(float)


def brilho(cores, cx, cy, r, n=12):
    c = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in cores.split()], float)
    v = np.clip(1 - np.hypot(X - cx, (Y - cy) * 1.1) / r, 0, .999)
    v = np.floor(v * n) / (n - 1)
    return np.stack([np.interp(v * (len(c) - 1), range(len(c)), c[:, k]) for k in range(3)], -1)


def mistura(f, m, cor, a):
    c = np.array([int(cor[i:i + 2], 16) for i in (0, 2, 4)], float)
    m = (m * a)[..., None]
    return f * (1 - m) + c * m


def fundo(quem):
    d = np.hypot
    if quem == "base":
        f = brilho("a98a5c c8a870 e2c68c f3dfae", 92, 62, 130)
        return mistura(f, d(X - 92, Y - 62) < 50, "fbeec6", .55)
    if quem == "eco":
        f = brilho("17142a 251f42 3a2f60 544480", 98, 56, 120)
        f = mistura(f, np.abs(d(X - 76, Y - 56) - 50) < 1.6, "d9a641", .75)
        return mistura(f, np.abs(d(X - 110, Y - 56) - 50) < 1.6, "a673d6", .8)
    if quem == "escriba":
        f = brilho("5b3b27 7e5435 a67447 c99a62", 100, 50, 125)
        for x in range(8, W, 14):
            g = np.random.default_rng(x)
            for y in range(6, H, 11):
                k = g.integers(0, 4)
                u, v = X - x, Y - y
                m = [(np.abs(d(u, v) - 2.6) < .8), (np.abs(v) < .8) & (np.abs(u) < 4), (np.abs(np.abs(v) - 2) < .8) & (np.abs(u) < 4), (np.abs(v - np.abs(u) + 1) < .9) & (np.abs(u) < 4)][k]
                f = mistura(f, m, "4a2c1b", .38)
        return f
    if quem == "porteiro":
        f = brilho("3a1712 662619 9c4220 d67c34", 100, 60, 120)
        for x in range(6, W, 20):
            f = mistura(f, (np.abs(X - x) < 2.5), "2a100c", .42)
            f = mistura(f, (np.abs(X - x + 1) < .6), "f0a850", .30)
        for y in (20, 104):
            f = mistura(f, np.abs(Y - y) < 2.5, "2a100c", .42)
        return f
    if quem == "mare":
        f = brilho("2f8ba0 57abb5 93cbc4 d6e6c4", 104, 40, 130)
        m = Y > 92
        f = mistura(f, m, "17607c", 1)
        for k in range(5):
            f = mistura(f, np.abs(Y - 96 - k * 8 - 1.6 * np.sin(X / 6 + k * 1.7)) < .8, "7cc3c6", .65 - k * .08)
        return f
    f = brilho("0b1026 131b3c 1f2b58 33457e", 108, 50, 125)
    g = np.random.default_rng(2)
    for _ in range(46):
        x, y = g.integers(0, W), g.integers(0, H)
        f[y, x] = (200, 212, 240) if g.random() < .5 else (110, 128, 180)
    f = mistura(f, d(X - 112, Y - 50) < 45, "efe7c6", 1)
    for x, y, r in ((136, 30, 6), (141, 66, 8), (96, 24, 5), (120, 82, 5), (88, 62, 7)):
        f = mistura(f, (d(X - x, Y - y) < r) & (d(X - 112, Y - 50) < 44), "d5caa2", .8)
    return f


CHAO = 184                                  # linha dos pés no quadro
TAMANHO = {"chacal": .195, "escriba": .205, "mare": .212}      # o resto usa .215
SEPIA = np.array([[58, 41, 28], [110, 84, 58], [160, 130, 92], [196, 170, 126], [216, 196, 152]], float)


def finaliza(rgb, n=72):
    return np.array(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").quantize(n, dither=0).convert("RGB")).astype(float)


def figura(quem):
    """Mais luz e mais cor que no mapa: aqui o boneco aparece parado e de perto."""
    im = Image.open(FIGURAS / f"{quem}.png").convert("RGBA")
    a = np.array(im.crop(im.getbbox())).astype(float)
    c = 255 * (a[..., :3] / 255) ** .80
    l = (c @ np.array([.3, .59, .11]))[..., None]
    a[..., :3] = np.clip(l + (c - l) * 1.22, 0, 255)
    return a


def reduz(a, k, w, h, x, y):
    """Reduz pela média da área e põe na tela w x h, com o canto em (x, y). Volta cor e máscara do corpo."""
    pre = a.copy()
    pre[..., :3] *= pre[..., 3:] / 255
    nw, nh = round(a.shape[1] * k), round(a.shape[0] * k)
    r = np.stack([np.array(Image.fromarray(pre[..., i].astype(np.float32)).resize((nw, nh), Image.LANCZOS)) for i in range(4)], -1)
    tela = np.zeros((h, w, 4))
    x0, y0 = max(0, x), max(0, y)
    p = r[y0 - y:y0 - y + h - y0, x0 - x:x0 - x + w - x0]
    tela[y0:y0 + p.shape[0], x0:x0 + p.shape[1]] = p
    alfa = tela[..., 3] / 255
    cor = np.where(alfa[..., None] > .02, tela[..., :3] / np.maximum(alfa[..., None], .02), 0)
    nitido = Image.fromarray(np.clip(cor, 0, 255).astype(np.uint8), "RGB").filter(ImageFilter.UnsharpMask(1.2, 70, 2))
    return np.array(nitido).astype(float), alfa > .5


def volta(m):
    return np.array(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0


SAI.mkdir(parents=True, exist_ok=True)
for quem in ("base", "eco", "escriba", "porteiro", "mare", "chacal"):
    a = figura(quem)
    k = TAMANHO.get(quem, .215)
    pes = np.nonzero(a[-60:, :, 3].max(0) > 127)[0]
    meio = (pes[0] + pes[-1]) / 2                # centraliza pelos pés: pena e lenço não empurram o corpo
    fig, corpo = reduz(a, k, W, H, round(W / 2 - meio * k), round(CHAO - a.shape[0] * k))
    perto = volta(corpo)
    f = fundo(quem)
    f[np.hypot((X - W / 2) / 40, (Y - CHAO + 1) / 5) < 1] *= .62
    linha = (16, 10, 12) if quem != "chacal" else (120, 140, 196)
    out = np.where(corpo[..., None], fig, f)
    out[perto & ~corpo] = linha
    out = np.where(perto[..., None], finaliza(np.where(perto[..., None], out, 14), 128), finaliza(out, 40))
    Image.fromarray(out.astype(np.uint8), "RGB").save(SAI / f"{quem}_pintura.png")
    # bloqueada: estudo em sépia no papel, sem cor e sem cenário
    l = np.clip((finaliza(fig, 14) @ np.array([.3, .59, .11])) / 200, 0, 1) ** .7
    sep = np.stack([np.interp(l * 4, range(5), SEPIA[:, i]) for i in range(3)], -1)
    sep[perto & ~corpo] = SEPIA[0]
    Image.fromarray(np.dstack([sep, np.where(corpo, 242, np.where(perto, 230, 0))]).astype(np.uint8), "RGBA").save(SAI / f"{quem}_traco.png")
    # aviso: só a cabeça e os ombros
    k = {"chacal": .17, "escriba": .18}.get(quem, .22)
    rosto, m = reduz(a, k, 80, 60, round(40 - meio * k), 1)
    v = volta(m)
    Image.fromarray(np.dstack([finaliza(np.where(m[..., None], rosto, 14), 64), np.where(v, 255, 0)]).astype(np.uint8), "RGBA").save(SAI / f"{quem}.png")
print("VESTES_OK")
