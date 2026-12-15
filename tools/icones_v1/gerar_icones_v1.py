"""Gera os ícones v1 do inventário, os medalhões da Árvore das Emanações, o HUD e as abas do caderno.

Uso: python gerar_icones_v1.py [pasta_de_saida]
Sem argumento, escreve em ../../assets/ui/icones_v1 (a partir de tools/icones_v1).
Tudo é desenhado por pixel: nada de redimensionar, para manter os pixels nítidos.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402
from px import Canvas, hexc  # noqa: E402
from kit import Img, ell, cyl, poly  # noqa: E402

OUT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "assets", "ui", "icones_v1"))

# ---------------------------------------------------------------- paletas
TER = ['#3a160c', '#5e2814', '#86401f', '#a8582c', '#c7743d', '#e0965a', '#f2bb84']
LAP = ['#0a1a33', '#12305c', '#1d4a86', '#2f6cb4', '#5a95d8']
GOLD = ['#3d2708', '#6e4a10', '#a8761c', '#d6a72e', '#f2d061', '#fff0a8']
WAX = ['#3e0a0a', '#6e1414', '#a2261c', '#cf4a30', '#ee7a52']
ROPE = ['#4a3418', '#7a5a2c', '#a8844a', '#cdb070']
ALAB = ['#5e5040', '#8c7a62', '#b8a688', '#d8caa8', '#eee4c8', '#fffaf0']
FAI = ['#0b3a3e', '#14606a', '#1f8a94', '#3fb8bc', '#8ee6e0']
AMB = ['#3a1606', '#6e2a0a', '#a8480e', '#d87a1c', '#f2b24a', '#ffe08a']
STONE = ['#23262a', '#3a3f44', '#585f63', '#7c8486', '#a4abab', '#cfd2cc']
WOOD = ['#2a170c', '#4a2a16', '#6e4024', '#8e5a34', '#b07a4c']
BRONZE = ['#3b2a17', '#7a5228', '#b47c3a', '#dba55a', '#f2d08c']
IRON = ['#1e1c1c', '#38332f', '#5a524a', '#80766a', '#a89c8c']
CARN = ['#3a0a04', '#6e1a08', '#a8320e', '#d8581e', '#f28a4a', '#ffd0a0']
REED = ['#3e2a12', '#6a4a22', '#94703a', '#bc9858', '#dcc084']
LEATHER = ['#1e0e08', '#3a1c10', '#5e3018', '#844a26']
PAP = ['#5a4426', '#8c7044', '#b89a64', '#d8be88', '#efdcac']
BEN = ['#1a2430', '#2e4050', '#4a6478', '#7090a4', '#a8c4d0', '#e0eef2']
FIRE = ['#5a0c06', '#a2260c', '#d8501a', '#f28a2a', '#ffc45a', '#fff0b0']
OUTLINE = '#140c08'


def seg_dist(x, y, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - (ax + t * dx), y - (ay + t * dy)), t


def tube(ax, ay, bx, by, r):
    """Cilindro deitado entre dois pontos: teste e normal."""
    L = math.hypot(bx - ax, by - ay)
    px_, py_ = -(by - ay) / L, (bx - ax) / L

    def test(x, y):
        return seg_dist(x, y, ax, ay, bx, by)[0] <= r

    def normal(x, y):
        d, t = seg_dist(x, y, ax, ay, bx, by)
        cx, cy = ax + t * (bx - ax), ay + t * (by - ay)
        s = ((x - cx) * px_ + (y - cy) * py_) / r
        s = max(-1.0, min(1.0, s))
        return (px_ * s, py_ * s, math.sqrt(max(0.05, 1 - s * s)))
    return test, normal


def glyph(I, rows, ox, oy, col, shadow='#050403'):
    rows = rows.strip('\n').split('\n')
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#' and I.has(ox + i + 1, oy + j + 1):
                below = j + 1 < len(rows) and i + 1 < len(row) and rows[j + 1][i + 1] == '#'
                if not below:
                    I.put(ox + i + 1, oy + j + 1, shadow)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#':
                I.put(ox + i, oy + j, col)


# ---------------------------------------------------------------- itens 32 px
def balsamo():
    """Jarro de bálsamo: unguentário de alabastro com tampa e faixa de lápis."""
    I = Img(32, 32)
    bt, bn = ell(16, 20, 10, 8.6)
    I.fill(lambda x, y: abs(x - 16) <= 5.2 and 27 <= y <= 29.8, ALAB[:5], cyl(16, 5.4))
    I.fill(lambda x, y: bt(x, y) and y >= 12.5, ALAB, bn)
    I.fill(lambda x, y: abs(x - 16) <= 4.2 and 9.6 <= y <= 13, ALAB[:5], cyl(16, 4.4))
    I.fill(lambda x, y: abs(x - 16) <= 6.4 and 7.6 <= y <= 10, ALAB[1:], cyl(16, 6.6))
    I.fill(lambda x, y: ((x - 16) / 2.4) ** 2 + ((y - 6.6) / 1.8) ** 2 <= 1, GOLD[1:], lambda x, y: ((x - 16) / 2.4, (y - 6.6) / 1.8, .6))
    I.fill(lambda x, y: bt(x, y) and 14.2 <= y <= 15.2, GOLD[1:5], bn)
    I.fill(lambda x, y: bt(x, y) and 17.4 <= y <= 20.2, LAP, bn)
    I.fill(lambda x, y: bt(x, y) and 20.2 <= y <= 21, GOLD[1:5], bn)
    for x in range(8, 25, 3):
        if I.has(x, 18):
            I.put(x, 18, GOLD[4] if x < 16 else GOLD[3])
    # veios do alabastro
    for x in range(7, 26):
        y = int(round(23.6 + 1.3 * math.sin(x * .55)))
        if I.has(x, y) and bt(x + .5, y + .5):
            I.put(x, y, ALAB[2] if x < 17 else ALAB[1])
    for x, y in [(10, 14), (9, 16), (9, 22), (10, 23)]:
        if I.has(x, y):
            I.put(x, y, '#ffffff')
    I.outline(OUTLINE)
    return I.image()


def mirra():
    """Mirra concentrada: lágrimas de resina numa tigela de faiança."""
    I = Img(32, 32)
    for cx, cy, rx, ry in [(11, 19.5, 4.2, 3.4), (20.5, 19, 4.6, 3.8), (15.5, 14.6, 3.6, 3.2)]:
        t, n = ell(cx, cy, rx, ry)
        I.fill(t, AMB, n)
    bowl_t, bowl_n = ell(16, 22.5, 12, 6.2)
    I.fill(lambda x, y: bowl_t(x, y) and y >= 22, FAI, bowl_n)
    I.fill(lambda x, y: abs(x - 16) <= 12 and 21 <= y <= 22.6 and ((x - 16) / 12) ** 2 + ((y - 21.8) / 1.4) ** 2 <= 1, FAI[1:], lambda x, y: (0, -.6, .8))
    I.fill(lambda x, y: abs(x - 16) <= 4.2 and 28 <= y <= 29.6, FAI[:4], cyl(16, 4.4))
    for x in range(7, 26, 2):
        if I.has(x, 25):
            I.put(x, 25, '#0b3a3e')
    for x, y in [(9, 18), (19, 17), (14, 13), (18, 17)]:
        I.put(x, y, '#fff6d0')
    I.outline(OUTLINE)
    im = I.image()
    p = im.load()
    for x, y, a in [(13, 8, 120), (14, 7, 150), (14, 6, 110), (15, 5, 90), (19, 10, 110), (18, 9, 140), (18, 8, 100)]:
        p[x, y] = (238, 228, 210, a)
    return im


def jarro_mirra():
    """Jarro de mirra de Merit: ânfora de terracota selada com lacre."""
    I = Img(32, 32)
    bt, bn = ell(16, 19, 9.6, 10.2)
    I.fill(lambda x, y: abs(x - 16) <= 2.2 and 27 <= y <= 30.6, TER, cyl(16, 2.4))
    I.fill(lambda x, y: 29.4 <= y <= 30.8 and abs(x - 16) <= 3.6, TER[1:5], cyl(16, 3.8))
    for sgn in (-1, 1):
        cx = 16 + sgn * 6.2
        I.fill(lambda x, y, cx=cx, sgn=sgn: 1.0 <= math.hypot(x - cx, (y - 10.2) * .9) <= 2.4 and sgn * (x - cx) >= -.2 and not bt(x, y) and not abs(x - 16) <= 3.3,
               TER[1:6], lambda x, y, cx=cx: ((x - cx) / 2.4, (y - 10.2) / 2.4, .6))
    I.fill(bt, TER, bn)
    I.fill(lambda x, y: abs(x - 16) <= 3.1 and 6.5 <= y <= 10.5, TER, cyl(16, 3.2))
    I.fill(lambda x, y: abs(x - 16) <= 4.4 and 5 <= y <= 6.8, TER[1:], cyl(16, 4.6))
    I.fill(lambda x, y: ((x - 16) / 3.8) ** 2 + ((y - 4.4) / 2.4) ** 2 <= 1 and y <= 5.2, WAX, lambda x, y: ((x - 16) / 4, (y - 4) / 2.5, .8))
    I.fill(lambda x, y: abs(x - 16) <= 3.2 and 8.6 <= y <= 9.6, ROPE, cyl(16, 3.2))
    I.fill(lambda x, y: bt(x, y) and 14.4 <= y <= 17.6, LAP, bn)
    I.fill(lambda x, y: bt(x, y) and 13.5 <= y <= 14.4, GOLD[1:5], bn)
    I.fill(lambda x, y: bt(x, y) and 17.6 <= y <= 18.5, GOLD[1:5], bn)
    for x in range(7, 26):
        yy = 15 + [0, 1, 2, 1][x % 4]
        if I.has(x, yy):
            I.put(x, yy, GOLD[4] if x < 15 else GOLD[3])
    for cx in (9, 12, 15, 18, 21):
        for dx, dy in [(0, 0), (0, 1), (-1, 1), (1, 1), (0, 2)]:
            x, y = cx + dx + (1 if cx > 16 else 0), 20 + dy
            if I.has(x, y):
                I.put(x, y, '#4a1c0c' if dy < 2 else '#6a2a12')
    I.fill(lambda x, y: bt(x, y) and 24.4 <= y <= 25.3, ['#2a1208', '#3e1a0c', '#55250f'], bn)
    for x, y in [(10, 12), (9, 13), (9, 14), (9, 19), (9, 20)]:
        if I.has(x, y):
            I.put(x, y, '#f7d2a6')
    I.outline('#170905')
    return I.image()


def pedra_amolar():
    """Pedra de amolar: laje de arenito com óleo e limalha de bronze."""
    I = Img(32, 32)
    A, B, C, D = (3, 16), (22, 6), (29, 10), (10, 20)
    h = 5
    I.fill(poly([D, C, (C[0], C[1] + h), (D[0], D[1] + h)]), STONE, lambda x, y: (.25, .9, .35))
    I.fill(poly([A, D, (D[0], D[1] + h), (A[0], A[1] + h)]), STONE, lambda x, y: (-.9, .3, .3))
    I.fill(poly([A, B, C, D]), STONE, lambda x, y: (-.1, -.35, .93))
    # brilho de óleo ao longo da face
    for t in range(4, 15):
        x, y = 8 + t, 15 - t * .5
        if I.has(int(x), int(y)):
            I.put(int(x), int(y), STONE[5] if t % 3 else STONE[4])
    for x, y in [(19, 13), (20, 12), (12, 14)]:
        I.put(x, y, STONE[1])
    I.outline(OUTLINE)
    for x, y, c in [(13, 27, GOLD[4]), (16, 28, GOLD[3]), (19, 27, GOLD[4]), (21, 28, GOLD[2]), (10, 26, GOLD[3])]:
        I.put(x, y, c)
    return I.image()


def tempera():
    """Têmpera: martelo de bronze de Nakht com a centelha do golpe."""
    I = Img(32, 32)
    d = (.6, -.8)
    p_ = (.8, .6)
    H = (20.5, 11.5)
    ht, hn = tube(7, 29, H[0] - d[0] * 2, H[1] - d[1] * 2, 1.6)
    I.fill(ht, WOOD, hn)

    def head(x, y):
        u = (x - H[0]) * p_[0] + (y - H[1]) * p_[1]
        v = (x - H[0]) * d[0] + (y - H[1]) * d[1]
        return abs(u) <= 8.2 - (1.2 if abs(v) > 2.4 else 0) and abs(v) <= 3.6

    def head_n(x, y):
        v = ((x - H[0]) * d[0] + (y - H[1]) * d[1]) / 3.6
        v = max(-1, min(1, v))
        return (d[0] * v, d[1] * v, math.sqrt(max(.05, 1 - v * v)))
    I.fill(head, BRONZE, head_n)
    # faixas de couro no cabo
    for t in (0.18, 0.3, 0.42):
        x, y = 7 + (H[0] - 7) * t, 29 + (H[1] - 29) * t
        for k in (-1, 0, 1):
            xx, yy = int(x + p_[0] * k), int(y + p_[1] * k)
            if I.has(xx, yy):
                I.put(xx, yy, LEATHER[2])
    I.outline(OUTLINE)
    im = I.image()
    p = im.load()
    for x, y, c in [(28, 19, FIRE[5]), (29, 18, FIRE[4]), (27, 21, FIRE[3]), (30, 21, FIRE[4]), (26, 18, FIRE[3]), (29, 23, FIRE[2]), (24, 22, FIRE[3])]:
        p[x, y] = hexc(c)
    return im


def tenaz():
    """Tenaz marcada de Nakht: ferro escuro e a espiral no cabo."""
    I = Img(32, 32)
    arms = [[(8, 29), (16, 15), (20.5, 6), (18, 3.5)], [(24, 29), (16, 15), (11.5, 6), (14, 3.5)]]
    for arm in arms:
        for (ax, ay), (bx, by) in zip(arm, arm[1:]):
            t, n = tube(ax, ay, bx, by, 1.45)
            I.fill(t, IRON, n)
    t, n = ell(16, 15, 2.2, 2.2)
    I.fill(t, BRONZE, n)
    # espiral gravada no cabo esquerdo
    for k in range(14):
        a = k * .75
        r = 0.6 + k * .2
        x, y = 8 + math.cos(a) * r, 26 + math.sin(a) * r
        if 0 <= int(x) < 32:
            I.put(int(x), int(y), GOLD[4] if k % 2 else GOLD[3])
    I.outline(OUTLINE)
    return I.image()


def amuleto():
    """Amuleto de cornalina: gota vermelha em moldura de ouro, no cordão."""
    I = Img(32, 32)
    I.fill(lambda x, y: 5.6 <= math.hypot((x - 16) / 1.15, y - 10.5) <= 7.2 and y <= 11.5, ROPE, lambda x, y: ((x - 16) / 8, (y - 10.5) / 7, .6))

    def drop(rx, ry, cy):
        def t(x, y):
            yy = (y - cy) / ry
            w = rx * (1 - min(1.0, max(0, -yy)) * .45)
            return ((x - 16) / w) ** 2 + yy ** 2 <= 1
        return t
    I.fill(drop(7, 9, 20.5), GOLD, lambda x, y: ((x - 16) / 7, (y - 20.5) / 9, .6))
    I.fill(drop(5, 7, 20.8), CARN, lambda x, y: ((x - 16) / 5, (y - 20.8) / 7, .7))
    I.fill(lambda x, y: abs(x - 16) <= 1.6 and 10.5 <= y <= 13, GOLD[1:], cyl(16, 1.8))
    for a in range(0, 360, 36):
        x = int(16 + math.cos(math.radians(a)) * 7.6)
        y = int(21 + math.sin(math.radians(a)) * 9.4)
        if I.has(x, y):
            I.put(x, y, GOLD[5])
    for x, y in [(14, 17), (13, 18), (14, 18)]:
        I.put(x, y, CARN[5])
    I.outline(OUTLINE)
    return I.image()


def sandalias():
    """Sandálias de caravana: palha trançada e tiras de couro."""
    I = Img(32, 32)

    def sole(cx, cy, ang):
        A = math.radians(ang)
        c, s = math.cos(A), math.sin(A)

        def loc(x, y):
            X, Y = x - cx, y - cy
            return c * X + s * Y, -s * X + c * Y

        def t(x, y):
            u, v = loc(x, y)
            w = 4.6 if v < 0 else 3.8 - max(0, v - 6) * .12
            return (u / w) ** 2 + (v / 11.6) ** 2 <= 1
        return t, loc
    for cx, cy, ang in [(10.5, 15, -12), (21.5, 17.5, 10)]:
        t, loc = sole(cx, cy, ang)
        I.fill(t, REED, lambda x, y, loc=loc: (loc(x, y)[0] / 6, -.2, .8))
        for y in range(32):
            for x in range(32):
                if t(x + .5, y + .5):
                    u, v = loc(x + .5, y + .5)
                    if int(v + 20) % 3 == 0:
                        I.put(x, y, REED[1])
        for x in range(32):
            for y in range(32):
                u, v = loc(x + .5, y + .5)
                strap = (abs(u) <= .6 and -11 <= v <= -5) or (abs(v + 1.6 - abs(u) * .9) <= .7 and abs(u) <= 4.4)
                if strap and t(x + .5, y + .5):
                    I.put(x, y, LEATHER[3] if u < 0 else LEATHER[2])
    I.outline(OUTLINE)
    return I.image()


def mapa():
    """Mapa das rotas: papiro aberto entre dois rolos, rota marcada a vermelho."""
    I = Img(32, 32)
    I.fill(lambda x, y: 7 <= x <= 25 and 8.5 <= y <= 25, PAP, lambda x, y: (0, 0, 1))
    for y in range(9, 25):
        if y % 4 == 0:
            for x in range(7, 26):
                if (x + y) % 5:
                    I.put(x, y, PAP[2])
    for cx in (6, 26):
        I.fill(lambda x, y, cx=cx: abs(x - cx) <= 2.4 and 6 <= y <= 27.5, PAP, cyl(cx, 2.6))
        I.fill(lambda x, y, cx=cx: abs(x - cx) <= 1.2 and (5 <= y <= 6.4 or 27.2 <= y <= 28.6), WOOD[1:], cyl(cx, 1.4))
    coast = [(9, 21), (10, 20), (11, 20), (12, 19), (13, 18), (13, 17), (14, 16), (15, 16), (16, 15), (17, 14), (18, 13), (19, 13), (20, 12)]
    for x, y in coast:
        I.put(x, y, '#3a2a18')
    for x, y in [(9, 13), (11, 12), (13, 12), (15, 11), (17, 10)]:
        I.put(x, y, WAX[2])
    for x, y in [(19, 19), (21, 18), (22, 16), (20, 21)]:
        I.put(x, y, WAX[2])
    for x, y in [(17, 10), (16, 9), (18, 9)]:
        I.put(x, y, WAX[3])
    for x, y in [(22, 21), (23, 21), (22, 22)]:
        I.put(x, y, LAP[2])
    I.outline(OUTLINE)
    return I.image()


def pena():
    """Pena do Bennu: garça cinza-azulada com a ponta em brasa."""
    I = Img(32, 32)
    ax, ay, bx, by = 5, 29, 26, 4
    L = math.hypot(bx - ax, by - ay)
    dx, dy = (bx - ax) / L, (by - ay) / L
    px_, py_ = -dy, dx

    def vane(x, y):
        t = ((x - ax) * dx + (y - ay) * dy) / L
        s = (x - ax) * px_ + (y - ay) * py_
        if not .14 <= t <= 1.0:
            return False
        w = 4.6 * math.sin(math.pi * min(1, (t - .14) / .86) ** .7)
        notch = (abs(t - .52) < .025 and s > 0) or (abs(t - .7) < .02 and s < 0)
        return abs(s) <= w and not notch

    def vane_n(x, y):
        s = (x - ax) * px_ + (y - ay) * py_
        return (px_ * s / 6, py_ * s / 6, .8)
    I.fill(lambda x, y: vane(x, y) and ((x - ax) * dx + (y - ay) * dy) / L < .72, BEN, vane_n)
    I.fill(lambda x, y: vane(x, y) and ((x - ax) * dx + (y - ay) * dy) / L >= .72, FIRE, vane_n)
    qt, qn = tube(ax, ay, bx - dx * 2, by - dy * 2, .7)
    I.fill(qt, ['#8a8478', '#c8c0ae', '#f2ecdc'], qn)
    # barbas: linhas diagonais finas
    for k in range(5, 26, 3):
        x0, y0 = ax + dx * k, ay + dy * k
        for m in range(1, 4):
            x, y = int(x0 + px_ * m + dx * m * .6), int(y0 + py_ * m + dy * m * .6)
            if I.has(x, y):
                I.put(x, y, BEN[1] if k < 18 else FIRE[1])
    I.outline(OUTLINE)
    return I.image()


def escala():
    """Escala da guarda: rolo de papiro amarrado com cordão e selo de argila."""
    I = Img(32, 32)
    ax, ay, bx, by = 7, 23, 25, 9
    t, n = tube(ax, ay, bx, by, 5)
    I.fill(t, PAP, n)
    L = math.hypot(bx - ax, by - ay)
    dx, dy = (bx - ax) / L, (by - ay) / L
    # tampa do rolo (espiral visível na ponta de cima)
    et = lambda x, y: (((x - bx) * dx + (y - by) * dy) / 1.8) ** 2 + (((x - bx) * -dy + (y - by) * dx) / 5) ** 2 <= 1
    I.fill(et, PAP[1:], lambda x, y: (dx, dy, .4))
    for r in (1.4, 3.2):
        for a in range(0, 360, 20):
            x = bx + (-dy) * math.cos(math.radians(a)) * r + dx * math.sin(math.radians(a)) * r * .36
            y = by + dx * math.cos(math.radians(a)) * r + dy * math.sin(math.radians(a)) * r * .36
            if I.has(int(x), int(y)):
                I.put(int(x), int(y), PAP[1])
    # cordão vermelho no meio
    mx, my = (ax + bx) / 2, (ay + by) / 2
    for y in range(32):
        for x in range(32):
            if t(x + .5, y + .5) and abs((x + .5 - mx) * dx + (y + .5 - my) * dy) <= .9:
                I.put(x, y, WAX[2] if (x + y) % 2 else WAX[1])
    st, sn = ell(mx + 2.4, my + 4.6, 2.8, 2.4)
    I.fill(st, ['#4a2410', '#7a3c1a', '#a8582a', '#c87a44'], sn)
    I.put(int(mx + 2), int(my + 4), '#4a2410')
    I.outline(OUTLINE)
    return I.image()


def cordao():
    """Cordão dos irmãos: laço de corda com o nó de Sabu."""
    I = Img(32, 32)
    ROPE5 = ['#3a2810', '#5e4420', '#8a6a38', '#b08e54', '#d4b878']
    I.fill(lambda x, y: abs(math.hypot((x - 16) / 1.05, y - 13.5) - 8.4) <= 2.1, ROPE5,
           lambda x, y: ((x - 16) / 10, (y - 13.5) / 10, .5 + .5 * math.cos((math.hypot(x - 16, y - 13.5) - 8.4) / 2.1 * 1.5)))
    for sgn in (-1, 1):
        t, n = tube(16, 23, 16 + sgn * 6, 30, 1.6)
        I.fill(t, ROPE5, n)
    t, n = ell(16, 23, 4.6, 3.8)
    I.fill(t, ROPE5, n)
    for y in range(32):
        for x in range(32):
            if I.has(x, y) and I.c[y][x] in ROPE5 and (x * 2 + y) % 5 == 0:
                I.put(x, y, ROPE5[1])
    for x, y in [(14, 21), (15, 22), (17, 23), (18, 24), (15, 24), (14, 25)]:
        I.put(x, y, ROPE5[0])
    I.outline(OUTLINE)
    return I.image()


def rede():
    """Rede de Hori: malha de corda com dois flutuadores de madeira."""
    I = Img(32, 32)
    env_t, env_n = ell(16, 19, 12.5, 10.5)
    NET = ['#2a1e10', '#4a3418', '#7a5a2c', '#a8844a', '#cdb070']
    I.fill(lambda x, y: env_t(x, y) and y >= 10 and (int(x + y) % 5 == 0 or int(x - y + 40) % 5 == 0), NET, env_n)
    I.fill(lambda x, y: abs(y - 10) <= .9 and 4 <= x <= 28, ROPE, lambda x, y: (0, (y - 10) / 1.2, .8))
    for cx in (8, 24):
        t, n = ell(cx, 8.5, 3.2, 2.4)
        I.fill(t, WOOD, n)
        I.put(cx, 8, WOOD[0])
    I.outline(OUTLINE)
    return I.image()


SEAL_GLYPHS = {
    'voz': """
..#......#..
.#..####..#.
#..#....#..#
#.#......#.#
#..#....#..#
.#..####..#.
..#......#..""",
    'mare': """
.#...#...#..
#.#.#.#.#.#.
...#...#...#
............
.#...#...#..
#.#.#.#.#.#.
...#...#...#""",
    'ceu': """
.....#.....
....###....
###########
.#########.
..#######..
..###.###..
.##.....##.
.#.......#.""",
}
SEAL_COLORS = {
    'voz': (['#3a2a10', '#6e5020', '#a07a34', '#c89e4a', '#e6c470'], ['#2a1c0a', '#3e2c12', '#56401c'], '#fff0a8'),
    'mare': (FAI, ['#06262a', '#0b3a3e', '#14606a'], '#c8fff6'),
    'ceu': (LAP, ['#050d1e', '#0a1a33', '#12305c'], '#f2d061'),
}


def selo(nome):
    """Selo despertado: placa redonda com o glifo da lembrança."""
    ring, disc, ink = SEAL_COLORS[nome]
    I = Img(32, 32)
    t, n = ell(16, 16, 13.2, 13.2)
    I.fill(t, ring, n)
    t2, _ = ell(16, 16, 10.4, 10.4)
    I.fill(t2, disc, lambda x, y: (-(x - 16) / 10.4, -(y - 16) / 10.4, .7))
    rows = SEAL_GLYPHS[nome].strip('\n').split('\n')
    glyph(I, SEAL_GLYPHS[nome], 16 - len(rows[0]) // 2, 16 - len(rows) // 2, ink)
    for a in range(0, 360, 90):
        x = int(16 + math.cos(math.radians(a)) * 11.8)
        y = int(16 + math.sin(math.radians(a)) * 11.8)
        I.put(x, y, ring[-1])
    I.outline(OUTLINE)
    return I.image()


def fragmento():
    """Fragmento de Nous: cristal violeta com o núcleo aceso."""
    I = Img(32, 32)
    V = ['#1e1036', '#36205e', '#553a8e', '#7c5cc2', '#a68ae4', '#d4c4fa', '#ffffff']
    I.fill(poly([(7, 14), (11, 19), (10, 28), (5, 27), (4, 19)]), V[:5], lambda x, y: (-1 if x < 7.5 else .6, -.3, .6))
    I.fill(poly([(25, 12), (28, 19), (26, 28), (21, 27), (21, 18)]), V[:5], lambda x, y: (-.8 if x < 24 else .8, -.3, .6))
    top, l, r, m, bl, br, bm = (16, 2), (10, 12), (22, 11), (16, 15), (11, 29), (21, 29), (16, 30)
    I.fill(poly([top, l, m]), V, lambda x, y: (-.7, -.7, .5))
    I.fill(poly([top, m, r]), V, lambda x, y: (.6, -.6, .5))
    I.fill(poly([l, m, bm, bl]), V, lambda x, y: (-.8, .1, .6))
    I.fill(poly([m, r, br, bm]), V, lambda x, y: (.9, .2, .4))
    for y in range(14, 26):
        for x in range(14, 19):
            dd = math.hypot(x - 16, (y - 20) * .6)
            if I.has(x, y) and dd < 2.2:
                I.put(x, y, V[5] if dd < 1.2 else V[4])
    for k in range(13):
        if I.has(16, 2 + k):
            I.put(16, 2 + k, V[6] if k < 6 else V[5])
    I.fill(lambda x, y: 28 <= y <= 31 and abs(x - 16) <= 8 and ((x - 16) / 8) ** 2 + ((y - 31) / 3.4) ** 2 <= 1,
           ['#1c1612', '#2e241c', '#463628', '#5e4a36'], lambda x, y: ((x - 16) / 10, (y - 31) / 4, .6))
    I.outline('#0e0818')
    return I.image()


# ---------------------------------------------------------------- armas
W = 64


def mkloc(ang, pivot_x, pivot_y, scale=1.0, mirror=False, across=None):
    """Grade local da arma: ly ao longo da lâmina, lx atravessado.

    `across` permite alongar a arma sem engrossar a lâmina."""
    A = math.radians(ang)
    c, s = math.cos(A), math.sin(A)
    sx = scale if across is None else across

    def loc(x, y):
        if mirror:
            x = W - x
        X, Y = x - pivot_x, pivot_y - y
        return (c * X - s * Y) / sx, (s * X + c * Y) / scale
    return loc


def khopesh_shapes():
    loc = mkloc(40, 11, W - 6)
    inC = lambda x, y, cx, cy, r: (x - cx) ** 2 + (y - cy) ** 2 <= r * r
    OC, IC = (-7, 38, 14), (-13, 41.5, 11.5)

    def blade(x, y):
        lx, ly = loc(x, y)
        return inC(lx, ly, *OC) and not inC(lx, ly, *IC) and ly >= 27 and not (ly < 35 and lx < -1.5 + (ly - 27) * .1)

    def edge(x, y):
        lx, ly = loc(x, y)
        return blade(x, y) and not inC(lx, ly, OC[0], OC[1], OC[2] - 1.6)

    def inlay(x, y):
        lx, ly = loc(x, y)
        return blade(x, y) and abs(math.hypot(lx + 9.5, ly - 39.5) - 10.2) < .65 and ly > 31

    shapes = [
        (blade, 'blade'), (edge, 'edge'), (inlay, 'inlay'),
        (lambda x, y: (lambda lx, ly: abs(lx - .2) <= 2.3 - .02 * (ly - 17) and 17 <= ly <= 30)(*loc(x, y)), 'shaft'),
        (lambda x, y: (lambda lx, ly: abs(lx) <= 4.8 - .5 * (ly - 15) and 15 <= ly <= 17.6)(*loc(x, y)), 'guard'),
        (lambda x, y: (lambda lx, ly: abs(lx) <= 1.9 and 2 <= ly <= 15)(*loc(x, y)), 'grip'),
        (lambda x, y: (lambda lx, ly: inC(lx, ly, 0, 1.8, 2.6))(*loc(x, y)), 'pom'),
    ]
    return shapes, loc


KHOPESH_TIERS = [
    dict(blade=['#3a2a1c', '#6b4a2c', '#946a3c', '#b98c52', '#d8b47a'], edge=['#6b4a2c', '#b98c52', '#e3c99a'], inlay=None,
         shaft=['#2e2418', '#5b4128', '#8a6236', '#b08450'], guard=['#3a2a1c', '#7a5a2e', '#b08a44', '#d9b766'],
         grip=['#24160e', '#4a2c1a', '#6e4226'], wrap=['#1a100a', '#33200f', '#4c311a'], pom=['#3a2a1c', '#7a5a2e', '#b08a44', '#d9b766']),
    dict(blade=BRONZE, edge=['#b47c3a', '#f2d08c', '#fff1c9'], inlay=['#0f2a4a', '#1f4f86', '#3d7fc4'],
         shaft=BRONZE[:4], guard=['#0f2a4a', '#1f4f86', '#3d7fc4', '#7fb4e6'],
         grip=['#1c2531', '#2d3b4d', '#45586f'], wrap=['#3b2a17', '#8a6236', '#c99c58'], pom=['#0f2a4a', '#1f4f86', '#3d7fc4', '#7fb4e6']),
    dict(blade=['#4a3210', '#8f6418', '#d1a02c', '#f2cf5a', '#fff0a8'], edge=['#5fd3e6', '#b8f4ff', '#ffffff'], inlay=['#0b3a46', '#13808f', '#3fd0dc'],
         shaft=['#4a3210', '#8f6418', '#d1a02c', '#f2cf5a'], guard=['#0b3a46', '#13808f', '#3fd0dc', '#a8fbff'],
         grip=['#2a1020', '#4a1d33', '#6e2c4a'], wrap=['#4a3210', '#b1801f', '#f2cf5a'], pom=['#0b3a46', '#13808f', '#3fd0dc', '#a8fbff']),
]

DAGGER_TIERS = [
    dict(metal=['#3a2a1c', '#6b4a2c', '#946a3c', '#b98c52', '#d8b47a'], edge=['#6b4a2c', '#b98c52', '#e3c99a'], gem=None,
         fit=['#3a2a1c', '#7a5a2e', '#b08a44', '#d9b766'], grip=['#24160e', '#4a2c1a', '#6e4226'], wrap=['#1a100a', '#33200f', '#4c311a']),
    dict(metal=BRONZE, edge=['#b47c3a', '#f2d08c', '#fff1c9'], gem=['#0f2a4a', '#1f4f86', '#3d7fc4', '#7fb4e6'],
         fit=['#3a2a1c', '#7a5a2e', '#b08a44', '#d9b766'], grip=['#24160e', '#4a2c1a', '#6e4226'], wrap=['#1a100a', '#33200f', '#4c311a']),
    dict(metal=['#4a3210', '#8f6418', '#d1a02c', '#f2cf5a', '#fff0a8'], edge=['#5fd3e6', '#b8f4ff', '#ffffff'], gem=['#0b3a46', '#13808f', '#3fd0dc', '#a8fbff'],
         fit=['#0b3a46', '#13808f', '#3fd0dc', '#a8fbff'], grip=['#2a1020', '#4a1d33', '#6e2c4a'], wrap=['#4a3210', '#b1801f', '#f2cf5a']),
]


def dagger_shapes(loc, tier):
    def blade(x, y):
        lx, ly = loc(x, y)
        if not 10.5 <= ly <= 31:
            return False
        u = (ly - 10.5) / 20.5
        return abs(lx) <= 3.4 * (1 - u ** 1.6) + .3 * (u < .2) * (.2 - u) * 5

    def edge(x, y):
        lx, ly = loc(x, y)
        return blade(x, y) and (lx > 1.2 or ly > 28)

    def ridge(x, y):
        lx, ly = loc(x, y)
        return blade(x, y) and abs(lx + .2) < .45 and ly < 27
    shapes = [(blade, 'metal'), (edge, 'edge')]
    if tier >= 1:
        shapes.append((ridge, 'gem'))
    shapes += [
        (lambda x, y: (lambda lx, ly: abs(lx) <= 5.2 - abs(ly - 9.6) * 1.2 and 8.4 <= ly <= 10.8)(*loc(x, y)), 'fit'),
        (lambda x, y: (lambda lx, ly: abs(lx) <= 1.5 and 2.5 <= ly <= 8.4)(*loc(x, y)), 'grip'),
        (lambda x, y: (lambda lx, ly: lx * lx + (ly - 1.6) ** 2 <= 4.0)(*loc(x, y)), 'gem' if tier >= 1 else 'fit'),
    ]
    return shapes


def paint_weapon(size, layers, wrap_locs, ramps, bevel, sparkle=None):
    """Pinta formas definidas na grade de 64 px numa tela de `size` px."""
    k = W / size
    c = Canvas(size, size)
    # Abaixo de 64 px, um pixel entra na forma se qualquer ponto do seu bloco
    # na grade de 64 px a tocar: a arma pequena fica encorpada, sem virar traço.
    offsets = [(0.0, 0.0)] if k <= 1 else [(a * k * .42, b * k * .42) for a in (-1, 0, 1) for b in (-1, 0, 1)]
    for shapes in layers:
        for fn, mat in shapes:
            c.paint(lambda x, y, fn=fn: any(fn(x * k + a, y * k + b) for a, b in offsets), mat)
    for y in range(size):
        for x in range(size):
            if c.mat[y][x] == 'grip':
                for loc in wrap_locs:
                    lx, ly = loc((x + .5) * k, (y + .5) * k)
                    if abs(lx) <= 2.2 and int(ly * .9 + lx * .6) % 3 == 0:
                        c.mat[y][x] = 'wrap'
                        break
    rs = {m: r for m, r in ramps.items() if r}
    im = c.render(rs, outline='#140d07', bevel=bevel)
    if sparkle:
        p = im.load()
        g = hexc(sparkle)
        for y in range(size):
            for x in range(size):
                if p[x, y][3] == 0 and any(0 <= x + a < size and 0 <= y + b < size and c.mat[y + b][x + a] == 'edge'
                                           for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2)) and (x * 7 + y * 3) % 5 == 0:
                    p[x, y] = g[:3] + (150,)
    return im


# Na casa de 32 px o bronze gasto do estágio inicial precisa de mais contraste.
SMALL_TIER0 = dict(blade=['#2a1c10', '#5a3c22', '#8a6036', '#b88a50', '#e6c88e'], edge=['#8a6036', '#dcb87c', '#f8e8c0'],
                   metal=['#2a1c10', '#5a3c22', '#8a6036', '#b88a50', '#e6c88e'])


def small_ramps(ramps, tier, size):
    if size >= 64 or tier != 0:
        return ramps
    out = dict(ramps)
    out.update({m: r for m, r in SMALL_TIER0.items() if m in ramps})
    return out


def khopesh(tier, size):
    shapes, loc = khopesh_shapes()
    if not KHOPESH_TIERS[tier]['inlay']:
        shapes = [s for s in shapes if s[1] != 'inlay']
    return paint_weapon(size, [shapes], [loc], small_ramps(KHOPESH_TIERS[tier], tier, size), 3.5 if size == 64 else 2.0,
                        '#5fd3e6' if tier == 2 and size == 64 else None)


def adagas(tier, size):
    """Par de adagas cruzadas, como as Adagas do Reverso aparecem no inventário."""
    back = mkloc(45, 9, 57, 1.9, mirror=True, across=1.2)
    front = mkloc(45, 9, 57, 1.9, across=1.2)
    ramps = small_ramps(dict(DAGGER_TIERS[tier]), tier, size)
    return paint_weapon(size, [dagger_shapes(back, tier), dagger_shapes(front, tier)], [back, front], ramps,
                        3 if size == 64 else 1.8, '#5fd3e6' if tier == 2 and size == 64 else None)


# ---------------------------------------------------------------- medalhões da árvore
MEDAL_GLYPHS = {
    'vontade': """
.....#......
.....##.....
....###.....
....####....
...#####....
...##.###...
..###.####..
..##...###..
..##...###..
..###.####..
...#######..
....#####...""",
    'materia': """
..########..
...######...
..########..
...######...
..########..
...######...
....####....
....####....
....####....
....####....
...######...
..########..""",
    'intelecto': """
....######....
..##......##..
.#...####...#.
#...##..##...#
.#...####...#.
..##......##..
....######....
.......#......
......#.#.##..
.....#...#....""",
    'hibrido': """
..###...###..
.#...#.#...#.
#.....#.....#
#....#.#....#
#....#.#....#
#.....#.....#
.#...#.#...#.
..###...###..""",
    'convergencia': """
.#...#...#..
..#.###.#...
...#####....
##.#####.##.
...#####....
..#.###.#...
.#...#...#..""",
}
MEDAL_STATES = {
    'aprendida': dict(ring=['#4a3210', '#8f6418', '#d1a02c', '#f2cf5a', '#fff0a8'], disc=['#0c2240', '#163a66', '#1f4f86'], glyph='#f6e3a1', glow='#f2cf5a'),
    'disponivel': dict(ring=['#3a2a1c', '#7a5a2e', '#b08a44', '#d9b766'], disc=['#2a2118', '#3a2f22', '#4a3c2b'], glyph='#e8cf94', glow=None),
    'bloqueada': dict(ring=['#24201b', '#3b352d', '#575047'], disc=['#1a1714', '#24201c', '#2e2924'], glyph='#5d554b', glow=None),
}


def medalha(nome, estado, size=32, ring_w=3):
    c = Canvas(size, size)
    r = size / 2 - 1.5
    cx = cy = size / 2
    c.paint(lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= r * r, 'ring')
    c.paint(lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= (r - ring_w) ** 2, 'disc')
    st = MEDAL_STATES[estado]
    im = c.render({'ring': st['ring'], 'disc': st['disc'][::-1]}, outline='#0d0906', bevel=2)
    p = im.load()
    rows = MEDAL_GLYPHS[nome].strip('\n').split('\n')
    gh, gw = len(rows), len(rows[0])
    ox, oy = int(cx - gw / 2), int(cy - gh / 2)
    gc, sh = hexc(st['glyph']), hexc('#050403')
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#' and p[ox + i + 1, oy + j + 1][3] and (j + 1 >= gh or i + 1 >= gw or rows[j + 1][i + 1] != '#'):
                p[ox + i + 1, oy + j + 1] = sh
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#':
                p[ox + i, oy + j] = gc
    for a in range(0, 360, 90):
        x = int(cx + math.cos(math.radians(a)) * (r - 1.4))
        y = int(cy + math.sin(math.radians(a)) * (r - 1.4))
        p[x, y] = hexc(st['ring'][-1])
    out = Image.new('RGBA', (size + 8, size + 8), (0, 0, 0, 0))
    if st['glow']:
        g = hexc(st['glow'])
        q = out.load()
        for y in range(size + 8):
            for x in range(size + 8):
                d = math.hypot(x - 4 - cx + .5, y - 4 - cy + .5)
                if r + .5 < d < r + 3.5 and (x + y) % 2 == 0:
                    q[x, y] = g[:3] + (110,)
    out.alpha_composite(im, (4, 4))
    return out


# ---------------------------------------------------------------- HUD e caderno (15/12/2026)
INK_FILL = (9, 24, 30)
INK_DETAIL = '#5a3e1e'
CREAM = ['#1d150c', '#a4824c', '#d8bf8a', '#f0e0b8', '#fff6dc']


def ascii_mask(rows):
    rows = rows.strip('\n').split('\n')
    return [r for r in rows]


def bevel_glyph(rows, size, ramp=CREAM, outline=None, offset=None):
    """Glifo à mão (# cheio, + sombra) com contorno e luz de cima à esquerda."""
    rows = ascii_mask(rows)
    h, w = len(rows), max(len(r) for r in rows)
    ox, oy = offset if offset else ((size - w) // 2, (size - h) // 2)
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    p = im.load()

    def cell(i, j):
        return 0 <= j < h and 0 <= i < len(rows[j]) and rows[j][i] in '#+*'
    for j in range(h):
        for i in range(len(rows[j])):
            ch = rows[j][i]
            if ch not in '#+*':
                continue
            if ch == '*':
                col = INK_DETAIL
            elif ch == '+':
                col = ramp[1]
            elif not cell(i - 1, j) or not cell(i, j - 1):
                col = ramp[4]
            elif not cell(i + 1, j) or not cell(i, j + 1):
                col = ramp[2]
            else:
                col = ramp[3]
            p[ox + i, oy + j] = hexc(col)
    o = hexc(outline or ramp[0])
    out = im.copy()
    q = out.load()
    for y in range(size):
        for x in range(size):
            if p[x, y][3] == 0 and any(0 <= x + a < size and 0 <= y + b < size and p[x + a, y + b][3]
                                       for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1))):
                q[x, y] = o
    return out


# Abas do caderno: glifos de linho claro sobre as fitas.
TAB_GLYPHS = {
    'senu': """
......####......
.....######.....
....###..###....
....##....##....
....##....##....
....##....##....
.....##..##.....
......####......
.##############.
.##############.
.......##.......
.......##.......
.......##.......
.......##.......
.......##.......
......####......
.....######.....""",
    'missoes': """
.++############.
+##############+
+#+############.
.++.............
...#..........#.
...#.########.#.
...#..........#.
...#.######...#.
...#..........#.
...#.########.#.
...#..........#.
...#.#####....#.
...#..........#.
.++############.
+##############+
.++############.""",
    'mapa': """
#####.....#####...
#+++###.###+++####
#+.++######.++.++#
#+++.++##++.++++##
#+.+++.##+.++#+.+#
#++.+++##++.+++.##
#+++.++##++++#++.#
#+.++++##+++.++#+#
#++.+.+##++#.+#+.#
#+++++.##+.++++#+#
#++++++##++++++.+#
####+++##+++######
...#####.#####....""",
    'emanacoes': """
......####......
.....##..##.....
.....##..##.....
......####......
.......##.......
......#..#......
.....#....#.....
....#......#....
.####.....####..
##..##...##..##.
##..##...##..##.
.####.....####..""",
    'inventario': """
....##....##....
.....##..##.....
......####......
.....##**##.....
.....######.....
....########....
...##########...
..############..
.##############.
.#####****#####.
.####*####*####.
.####*####*####.
.#####****#####.
.##############.
..############..
...##########...""",
    'configuracoes': """
.......##.......
...##..##..##...
...##########...
....########....
.#####....#####.
.####......####.
...##......##...
...##......##...
.####......####.
.#####....#####.
....########....
...##########...
...##..##..##...
.......##.......""",
    'sair': """
############......
.##########.......
.##++++++##.......
.##++++++##..#....
.##++++++##..##...
.##++++++##..###..
.##+#############.
.##+##############
.##+#############.
.##++++++##..###..
.##++++++##..##...
.##++++++##..#....
.##++++++##.......
.##++++++##.......
############......""",
}
TAB_FILES = {'pause': 'senu', 'journal': 'missoes', 'map': 'mapa', 'tree': 'emanacoes',
             'inventory': 'inventario', 'settings': 'configuracoes', 'exit': 'sair'}


def _grid(w, h):
    return [['.'] * w for _ in range(h)]


def _line(G, a, b, ch='#'):
    (x0, y0), (x1, y1) = a, b
    n = max(abs(x1 - x0), abs(y1 - y0))
    for k in range(n + 1):
        x = round(x0 + (x1 - x0) * k / n)
        y = round(y0 + (y1 - y0) * k / n)
        G[y][x] = ch


def _disc(G, cx, cy, r, ch='#', core=None):
    for y in range(len(G)):
        for x in range(len(G[0])):
            d = (x - cx) ** 2 + (y - cy) ** 2
            if d <= r * r:
                G[y][x] = ch
            if core is not None and d <= core * core:
                G[y][x] = '*'


def _rows(G):
    return '\n'.join(''.join(r) for r in G)


def _mapa_rows():
    G = _grid(18, 16)
    for x in range(18):
        panel = x // 6
        top, bottom = (1, 15) if panel == 1 else (0, 14)
        for y in range(top, bottom + 1):
            G[y][x] = '+' if panel == 1 else '#'
    for k, (x, y) in enumerate([(2, 12), (3, 11), (4, 11), (5, 10), (6, 9), (7, 9), (8, 8), (9, 8), (10, 7), (11, 6), (12, 6)]):
        if k % 2 == 0:
            G[y][x] = '*'
    for d in range(-1, 2):
        G[4 + d][14 + d] = '*'
        G[4 + d][14 - d] = '*'
    return _rows(G)


def _emanacoes_rows():
    G = _grid(19, 19)
    pts = {'top': (9, 3), 'l': (3, 15), 'r': (15, 15)}
    _line(G, (9, 3), (9, 9), '#')
    _line(G, (9, 9), (3, 15), '#')
    _line(G, (9, 9), (15, 15), '#')
    for x, y in pts.values():
        _disc(G, x, y, 2.7, '#', 1.0)
    return _rows(G)


TAB_GLYPHS['mapa'] = _mapa_rows()
TAB_GLYPHS['emanacoes'] = _emanacoes_rows()


def aba(nome):
    return bevel_glyph(TAB_GLYPHS[nome], 24)


# Sol do nível: raios de ouro, centro de lápis para o número e o trilho do XP.
SUN = 64
SUN_C = SUN / 2
XP_RING = (27.0, 31.0)
SAGE = ['#2e4438', '#4e6e5a', '#7c9c80', '#b9c7a9', '#e2ecd0']


def _ring_mask(c, r0, r1):
    return lambda x, y: r0 <= math.hypot(x - c, y - c) <= r1


def sol():
    c = Canvas(SUN, SUN)
    cx = SUN_C
    c.paint(_ring_mask(cx, *XP_RING), 'track')
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        tip = 25.0 if k % 2 == 0 else 21.0
        ux, uy = math.cos(a), math.sin(a)

        def ray(x, y, ux=ux, uy=uy, tip=tip):
            dx, dy = x - cx, y - cx
            along = dx * ux + dy * uy
            across = abs(-dx * uy + dy * ux)
            return 12.5 <= along <= tip and across <= 3.0 * (tip - along) / (tip - 12.5)
        c.paint(ray, 'ray')
    c.paint(lambda x, y: math.hypot(x - cx, y - cx) <= 14.2, 'rim')
    c.paint(lambda x, y: math.hypot(x - cx, y - cx) <= 11.6, 'core')
    im = c.render({'track': ['#17120f', '#211b16', '#2b231c', '#352b22'], 'ray': GOLD[:5], 'rim': GOLD[1:5],
                   'core': ['#0a1622', '#0e1e2c', '#132838', '#183246'][::-1]}, outline='#0d0906', bevel=2.2)
    p = im.load()
    # Marcas de ouro no trilho, uma a cada oitavo do círculo.
    for k in range(8):
        a = math.radians(k * 45 - 90)
        p[int(cx + math.cos(a) * 29.2), int(cx + math.sin(a) * 29.2)] = hexc(GOLD[3])
    # Fundo escuro translúcido sob os raios, como a sombra antiga do HUD.
    under = Image.new('RGBA', (SUN, SUN), (0, 0, 0, 0))
    q = under.load()
    for y in range(SUN):
        for x in range(SUN):
            if math.hypot(x + .5 - cx, y + .5 - cx) <= 26.5:
                q[x, y] = INK_FILL + (140,)
    under.alpha_composite(im)
    return under


def sol_xp():
    c = Canvas(SUN, SUN)
    c.paint(_ring_mask(SUN_C, *XP_RING), 'xp')
    im = c.render({'xp': SAGE}, outline='#0d0906', bevel=2)
    # Só o anel: o contorno já vem do trilho desenhado por baixo.
    p = im.load()
    for y in range(SUN):
        for x in range(SUN):
            if c.mat[y][x] is None:
                p[x, y] = (0, 0, 0, 0)
    return im


def obolo():
    """Óbolo: moeda de bronze dourado com o losango cunhado."""
    I = Img(14, 14)
    t, n = ell(7, 7, 6.2, 6.2)
    I.fill(t, ['#5a3414', '#8a5a26', '#b47c3a', '#d9a35c', '#f2cc88', '#fff0c0'], n)
    for x, y in [(7, 4), (6, 5), (5, 6), (4, 7), (5, 8), (6, 9), (7, 10)]:
        I.put(x, y, '#8a5a26')
    for x, y in [(8, 5), (9, 6), (10, 7), (9, 8), (8, 9)]:
        I.put(x, y, '#fff0c0')
    I.put(7, 7, '#8a5a26')
    I.outline(OUTLINE)
    return I.image()


def nous():
    I = Img(12, 16)
    V = ['#1e1036', '#36205e', '#553a8e', '#7c5cc2', '#a68ae4', '#d4c4fa', '#ffffff']
    top, l, r, m, b = (6, 1), (1.5, 7), (10.5, 7), (6, 8.5), (6, 15)
    I.fill(poly([top, l, m]), V, lambda x, y: (-.7, -.7, .5))
    I.fill(poly([top, m, r]), V, lambda x, y: (.6, -.6, .5))
    I.fill(poly([l, m, b]), V, lambda x, y: (-.8, .1, .6))
    I.fill(poly([m, r, b]), V, lambda x, y: (.9, .2, .4))
    for k in range(2, 6):
        if I.has(6, k):
            I.put(6, k, V[6] if k < 4 else V[5])
    I.outline('#0e0818')
    return I.image()


def balsamo_hud(cheio):
    """Carga de bálsamo: o mesmo jarro do inventário, pequeno; vazio fica em pedra escura."""
    I = Img(14, 18)
    if cheio:
        body, band, lid = ALAB, LAP, GOLD[1:]
    else:
        body = ['#141c1c', '#1c2828', '#243434', '#2b3a38', '#34463f', '#3e5048']
        band, lid = body[:4], body[1:5]
    bt, bn = ell(7, 11, 5.6, 5.2)
    I.fill(lambda x, y: bt(x, y) and y >= 7, body, bn)
    I.fill(lambda x, y: abs(x - 7) <= 2.3 and 4.6 <= y <= 7.6, body[:5], cyl(7, 2.5))
    I.fill(lambda x, y: abs(x - 7) <= 3.5 and 3 <= y <= 5, body[1:], cyl(7, 3.7))
    I.fill(lambda x, y: abs(x - 7) <= 1.5 and 1.2 <= y <= 3, lid, cyl(7, 1.7))
    I.fill(lambda x, y: bt(x, y) and 10 <= y <= 12, band, bn)
    I.fill(lambda x, y: abs(x - 7) <= 3.4 and 15.6 <= y <= 17, body[:5], cyl(7, 3.6))
    if cheio:
        I.put(4, 9, '#ffffff')
        I.put(4, 13, ALAB[4])
    I.outline(OUTLINE)
    return I.image()


MERCURY = """
.#.....#.
..#...#..
...###...
..#...#..
.#.....#.
.#.....#.
.#.....#.
..#...#..
...###...
....#....
..#####..
....#....
....#...."""


def selo_mercurio():
    """Selo de Mercúrio do HUD: medalha de lápis do ramo do Intelecto, sem brilho."""
    size = 32
    c = Canvas(size, size)
    r = size / 2 - 1.5
    cx = size / 2
    c.paint(lambda x, y: (x - cx) ** 2 + (y - cx) ** 2 <= r * r, 'ring')
    c.paint(lambda x, y: (x - cx) ** 2 + (y - cx) ** 2 <= (r - 3) ** 2, 'disc')
    st = MEDAL_STATES['aprendida']
    im = c.render({'ring': st['ring'], 'disc': st['disc'][::-1]}, outline='#0d0906', bevel=2)
    p = im.load()
    rows = MERCURY.strip('\n').split('\n')
    gh, gw = len(rows), len(rows[0])
    ox, oy = int(cx - gw / 2), int(cx - gh / 2)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#' and (j + 1 >= gh or i + 1 >= gw or rows[j + 1][i + 1] != '#'):
                p[ox + i + 1, oy + j + 1] = hexc('#050403')
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == '#':
                p[ox + i, oy + j] = hexc(st['glyph'])
    for a in range(0, 360, 90):
        x = int(cx + math.cos(math.radians(a)) * (r - 1.4))
        y = int(cx + math.sin(math.radians(a)) * (r - 1.4))
        p[x, y] = hexc(st['ring'][-1])
    return im


def moldura(size, band=3, stud=True, fill_alpha=205):
    """Moldura de bronze chanfrada das casas do HUD, com fundo de tinta translúcido."""
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    p = im.load()
    ch = band + 2
    BR = BRONZE

    def inside(x, y, inset):
        lo, hi = inset, size - 1 - inset
        if not (lo <= x <= hi and lo <= y <= hi):
            return False
        cut = max(0, ch - inset)
        return min(x - lo, hi - x) + min(y - lo, hi - y) >= cut
    for y in range(size):
        for x in range(size):
            if not inside(x, y, 0):
                continue
            if not inside(x, y, 1):
                p[x, y] = hexc(OUTLINE)
            elif not inside(x, y, 1 + band):
                lo = 1
                d = min(x - lo, y - lo)
                e = min(size - 2 - x, size - 2 - y)
                if d < e:
                    col = BR[4] if d == 0 else BR[3]
                else:
                    col = BR[1] if e == 0 else BR[2]
                p[x, y] = hexc(col)
            elif not inside(x, y, 2 + band):
                p[x, y] = hexc('#0a0705')
            else:
                p[x, y] = INK_FILL + (fill_alpha,)
    if stud:
        for sx, sy in [(band + 1, band + 1), (size - band - 2, band + 1), (band + 1, size - band - 2), (size - band - 2, size - band - 2)]:
            for a, b in [(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)]:
                p[sx + a, sy + b] = hexc(GOLD[4] if (a, b) in ((0, -1), (-1, 0)) else GOLD[3] if (a, b) == (0, 0) else GOLD[2])
    return im


def tecla():
    return moldura(20, band=1, stud=False, fill_alpha=242)


# Chave-lança do Porteiro: haste escura, cabeça de chave em bronze e três sinos.
SHAFT = ['#120d0c', '#221a18', '#362a25', '#4e3e34', '#6c5846']


def chave_lanca(size):
    pivot = (5, 59)
    loc = mkloc(45, *pivot)
    inC = lambda lx, ly, cx, cy, r: (lx - cx) ** 2 + (ly - cy) ** 2 <= r * r
    s2 = math.sqrt(.5)
    top = 63.5

    def on_shaft(ly):
        return pivot[0] + ly * s2, pivot[1] - ly * s2

    shapes = [
        (lambda x, y: (lambda lx, ly: abs(lx) <= 1.9 and 1 <= ly <= top - 5)(*loc(x, y)), 'shaft'),
        (lambda x, y: (lambda lx, ly: inC(lx, ly, 0, 1.5, 2.8))(*loc(x, y)), 'bronze'),
        (lambda x, y: (lambda lx, ly: abs(lx) <= 2.7 and any(abs(ly - b) <= .9 for b in (12, 28, 44)))(*loc(x, y)), 'bronze'),
        # palhetão da chave: haste curta e dois dentes do lado de cima
        (lambda x, y: (lambda lx, ly: -10 <= lx <= -1 and (top - 16 <= ly <= top - 13.5 or top - 11 <= ly <= top - 8.5)
                       or (-4.5 <= lx <= -1 and top - 16 <= ly <= top - 8.5))(*loc(x, y)), 'bronze'),
        # argola da chave na ponta, com o furo
        (lambda x, y: (lambda lx, ly: inC(lx, ly, 0, top, 6.6) and not inC(lx, ly, 0, top, 3.3))(*loc(x, y)), 'bronze'),
        (lambda x, y: (lambda lx, ly: inC(lx, ly, 0, top, 3.3) and not inC(lx, ly, 0, top, 2.0))(*loc(x, y)), 'lapis'),
    ]
    # Na casa pequena, dois sinos em vez de três para não embolar.
    bells = [(20, 6), (32, 8), (44, 5)] if size >= 42 else [(22, 6), (40, 6)]
    for ly, drop in bells:
        hx_, hy = on_shaft(ly)
        hx_ += 1.6
        hy += 1.6
        by = hy + drop
        shapes.append((lambda x, y, hx_=hx_, hy=hy, by=by: abs(x - hx_) <= .7 and hy <= y <= by, 'cord'))
        shapes.append((lambda x, y, hx_=hx_, by=by: by <= y <= by + 5 and abs(x - hx_) <= 1.4 + (y - by) * .45, 'bell'))
    return paint_weapon(size, [shapes], [], {'shaft': SHAFT, 'bronze': BRONZE, 'lapis': LAP[1:4], 'cord': ROPE[:3], 'bell': GOLD[:5]},
                        3 if size == 64 else 1.8)


def centrado(im, size):
    """Recorta a arte pelo contorno e a centra numa tela quadrada: a diagonal das armas
    não fica puxada para um canto da casa."""
    art = im.crop(im.getbbox())
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.alpha_composite(art, ((size - art.width) // 2, (size - art.height) // 2))
    return out


def tempera_arma(tipo):
    """Têmpera de uma arma: o martelo de Nakht sobre a lâmina ainda em brasa."""
    hot = {'blade': FIRE[:5], 'edge': FIRE[3:], 'metal': FIRE[:5], 'inlay': None, 'gem': None}
    if tipo == 'khopesh':
        shapes, loc = khopesh_shapes()
        shapes = [s for s in shapes if s[1] != 'inlay']
        ramps = dict(KHOPESH_TIERS[0])
        ramps.update({k: v for k, v in hot.items() if k in ramps})
        blade = paint_weapon(24, [shapes], [loc], ramps, 1.6)
    else:
        loc = mkloc(45, 9, 57, 1.9, across=1.2)
        ramps = dict(DAGGER_TIERS[0])
        ramps.update({k: v for k, v in hot.items() if k in ramps})
        blade = paint_weapon(24, [dagger_shapes(loc, 0)], [loc], ramps, 1.6)
    blade = centrado(blade, 20)
    hammer = tempera().crop((4, 4, 32, 32))
    out = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
    out.alpha_composite(blade, (12, 12))
    out.alpha_composite(hammer, (0, 0))
    return out


HUD_ARMAS = {'khopesh_discipulo_48': lambda: centrado(khopesh(0, 60), 48), 'adagas_discipulo_48': lambda: centrado(adagas(0, 58), 48),
             'chave_lanca_48': lambda: centrado(chave_lanca(53), 48), 'chave_lanca_32': lambda: chave_lanca(32), 'chave_lanca': lambda: chave_lanca(64)}
HUD = {'sol': sol, 'sol_xp': sol_xp, 'obolo': obolo, 'nous': nous, 'balsamo_cheio': lambda: balsamo_hud(True),
       'balsamo_vazio': lambda: balsamo_hud(False), 'selo_mercurio': selo_mercurio, 'moldura_arma': lambda: moldura(62),
       'moldura_selo': lambda: moldura(46, band=2), 'tecla': tecla}


# ---------------------------------------------------------------- saída
ITENS = {
    'balsamo': balsamo, 'mirra': mirra, 'jarro_mirra': jarro_mirra, 'pedra_amolar': pedra_amolar,
    'tempera': tempera, 'tenaz': tenaz, 'amuleto': amuleto, 'sandalias': sandalias, 'mapa': mapa,
    'pena': pena, 'escala': escala, 'cordao': cordao, 'rede': rede, 'fragmento': fragmento,
    'selo_voz': lambda: selo('voz'), 'selo_mare': lambda: selo('mare'), 'selo_ceu': lambda: selo('ceu'),
    'tempera_khopesh': lambda: tempera_arma('khopesh'), 'tempera_adagas': lambda: tempera_arma('adagas'),
}
TIER_NAMES = {'khopesh': ['discipulo', 'bronze', 'lendaria'], 'adagas': ['discipulo', 'lapis', 'nono_veu']}


def main():
    for sub in ('itens', 'armas', 'arvore', 'hud', 'caderno'):
        os.makedirs(os.path.join(OUT, sub), exist_ok=True)
    for nome, fn in ITENS.items():
        fn().save(os.path.join(OUT, 'itens', nome + '.png'))
    for t, nome in enumerate(TIER_NAMES['khopesh']):
        khopesh(t, 64).save(os.path.join(OUT, 'armas', 'khopesh_%s.png' % nome))
    for t, nome in enumerate(TIER_NAMES['adagas']):
        adagas(t, 64).save(os.path.join(OUT, 'armas', 'adagas_%s.png' % nome))
    khopesh(0, 32).save(os.path.join(OUT, 'armas', 'khopesh_discipulo_32.png'))
    adagas(0, 32).save(os.path.join(OUT, 'armas', 'adagas_discipulo_32.png'))
    for ramo in MEDAL_GLYPHS:
        for estado in MEDAL_STATES:
            medalha(ramo, estado).save(os.path.join(OUT, 'arvore', 'medalha_%s_%s.png' % (ramo, estado)))
    for nome, fn in HUD_ARMAS.items():
        fn().save(os.path.join(OUT, 'armas', nome + '.png'))
    for nome, fn in HUD.items():
        fn().save(os.path.join(OUT, 'hud', nome + '.png'))
    for nome in TAB_GLYPHS:
        aba(nome).save(os.path.join(OUT, 'caderno', 'aba_%s.png' % nome))
    print('ícones gravados em', OUT)


if __name__ == '__main__':
    main()
