"""Gera os flipbooks 2D do Senu 3D+2D v1 em pixel art (sem antialiasing).

- smear.png: arcos de corte desenhados por golpe e por direção (4 quadros cada), já em projeção 45 graus.
- poeira_passo.png, poeira_parada.png, faisca.png, alvo.png
- efeitos.json: tamanhos de célula, pivôs, ordem das linhas e tempo de cada quadro (ticks de 1/24 s).

Python puro (zlib), sem dependências: python tools/senu_3d2d_v1/gerar_efeitos.py
"""
import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/sprites/senu_3d2d_v1/efeitos"
K = math.sqrt(0.5)  # projeção a 45 graus: profundidade e altura encolhem igualmente

WHITE = (255, 253, 240, 255)
PALE = (255, 232, 160, 255)
GOLD = (232, 170, 74, 255)
EMBER = (196, 106, 46, 255)
DUST_L = (214, 196, 156, 255)
DUST_D = (160, 140, 108, 255)
CLEAR = (0, 0, 0, 0)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[CLEAR] * w for _ in range(h)]
        self.rank = [[-1] * w for _ in range(h)]

    def put(self, x, y, color, rank=0):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h and rank >= self.rank[y][x]:
            self.px[y][x] = color
            self.rank[y][x] = rank

    def blit(self, other, ox, oy):
        for y in range(other.h):
            for x in range(other.w):
                c = other.px[y][x]
                if c[3]:
                    self.px[oy + y][ox + x] = c

    def save(self, path):
        raw = b"".join(b"\0" + b"".join(bytes(c) for c in row) for row in self.px)

        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(png)


def project(gx, gy, z):
    return gx, gy * K - z * K


# ------------------------------------------------------------------ arcos de corte
SMEAR_CELL = (120, 104)
SMEAR_PIVOT = (60, 70)
# Quadros: (avanço da cabeça do arco, início da cauda, espessura relativa, pontilhado)
SMEAR_FRAMES = [(0.55, 0.0, 0.8, False), (1.0, 0.12, 1.0, False), (1.0, 0.55, 0.75, False), (1.0, 0.82, 0.5, True)]
SMEAR_TICKS = [1, 2, 2, 2]
HITS = {
    # tipo, ângulo inicial/final relativos à frente (graus, + = direita do Senu), raio, altura, espessura
    "golpe_1": ("h", 85, -75, 26, 26, 9),
    "golpe_2": ("h", -70, 90, 25, 30, 9),
    "golpe_3": ("v", -50, 125, 25, 24, 9),
    "pesado": ("h", 135, -165, 32, 22, 11),
}


def arc_point(kind, facing, a, radius, height, radial):
    f = (math.cos(facing), math.sin(facing))
    if kind == "h":
        ang = facing + math.radians(a)
        r = radius + radial
        return project(r * math.cos(ang), r * math.sin(ang), height + (4 if a > 0 else 0) * 0)
    # Vertical: plano da frente + cima, deslocado para o lado da mão da arma.
    side = (math.cos(facing + math.pi / 2), math.sin(facing + math.pi / 2))
    t = math.radians(a)
    r = radius + radial
    fw = r * math.sin(t)
    up = r * math.cos(t)
    gx = f[0] * fw + side[0] * 5
    gy = f[1] * fw + side[1] * 5
    return project(gx, gy, height + up * 0.9)


def draw_smear(kind, a0, a1, radius, height, thick, direction, frame):
    head, tail, thick_k, dither = SMEAR_FRAMES[frame]
    c = Canvas(*SMEAR_CELL)
    facing = math.radians(direction * 45)
    steps = 520
    for i in range(steps + 1):
        u = i / steps
        if u > head or u < tail:
            continue
        span = max(head - tail, 1e-6)
        w = thick * thick_k * ((u - tail) / span) ** 0.8
        a = a0 + (a1 - a0) * u
        rr = -w
        while rr <= 1.0:
            x, y = arc_point(kind, facing, a, radius, height, rr)
            x += SMEAR_PIVOT[0]
            y += SMEAR_PIVOT[1]
            if rr >= 0.0:
                col, rank = WHITE, 3
            elif rr > -w * 0.45:
                col, rank = PALE, 2
            else:
                col, rank = GOLD, 1
            if frame == 2 and col is WHITE:
                col, rank = PALE, 2
            if dither and (int(math.floor(x)) + int(math.floor(y))) % 2:
                rr += 0.35
                continue
            c.put(x, y, col, rank)
            rr += 0.35
    return c


def build_smears(meta):
    cw, ch = SMEAR_CELL
    rows = [(name, d) for name in HITS for d in range(8)]
    sheet = Canvas(cw * len(SMEAR_FRAMES), ch * len(rows))
    for row, (name, d) in enumerate(rows):
        kind, a0, a1, radius, height, thick = HITS[name]
        for frame in range(len(SMEAR_FRAMES)):
            sheet.blit(draw_smear(kind, a0, a1, radius, height, thick, d, frame), frame * cw, row * ch)
    sheet.save(OUT / "smear.png")
    meta["smear_geometrico"] = {"arquivo": "smear.png", "celula": list(SMEAR_CELL), "pivo": list(SMEAR_PIVOT),
                     "linhas": [f"{n}:{d}" for n, d in rows], "ticks": SMEAR_TICKS}


# ------------------------------------------------------------------ poeira
def blob(c, cx, cy, r, col, rank=1, flat=0.55):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            if ((x + 0.5 - cx) / r) ** 2 + ((y + 0.5 - cy) / (r * flat)) ** 2 <= 1.0:
                c.put(x, y, col, rank)


def dust_frames(width, height, puffs, frames, spread):
    out = []
    for f in range(frames):
        t = f / (frames - 1)
        c = Canvas(width, height)
        for (dx, size, lift) in puffs:
            x = width / 2 + dx * (0.4 + spread * t)
            y = height - 3 - lift * t * 3
            r = size * (0.6 + 0.7 * t) * (1.0 - 0.35 * t * t)
            if r < 0.8:
                continue
            blob(c, x, y + 1, r, DUST_D, 1)
            blob(c, x - 0.6, y, r * 0.8, DUST_L, 2)
        if t > 0.5:  # dissolve em pontilhado nos últimos quadros
            for y in range(height):
                for x in range(width):
                    if (x * 3 + y * 5 + f) % (3 if t > 0.8 else 4) == 0:
                        c.px[y][x] = CLEAR
        out.append(c)
    return out


def build_dust(meta):
    step = dust_frames(20, 10, [(-3, 2.6, 0.6), (3, 2.2, 0.9), (0, 3.0, 1.2)], 4, 1.2)
    stop = dust_frames(40, 14, [(-12, 3.0, 0.4), (-6, 3.6, 0.8), (0, 4.2, 1.2), (6, 3.6, 0.8), (12, 3.0, 0.4), (16, 2.2, 0.3), (-16, 2.2, 0.3)], 6, 1.6)
    for name, frames, ticks in (("poeira_passo", step, [1, 2, 2, 3]), ("poeira_parada", stop, [1, 2, 2, 2, 3, 3])):
        sheet = Canvas(frames[0].w * len(frames), frames[0].h)
        for i, fr in enumerate(frames):
            sheet.blit(fr, i * fr.w, 0)
        sheet.save(OUT / (name + ".png"))
        meta[name] = {"arquivo": name + ".png", "celula": [frames[0].w, frames[0].h],
                      "pivo": [frames[0].w // 2, frames[0].h - 2], "ticks": ticks}


# ------------------------------------------------------------------ faíscas
def build_sparks(meta):
    size, cx, cy = 28, 14, 14
    frames = []
    rays = [(0, 1.0), (45, 0.6), (90, 1.0), (135, 0.6), (180, 1.0), (225, 0.6), (270, 1.0), (315, 0.6), (20, 0.8), (200, 0.8)]
    for f in range(5):
        c = Canvas(size, size)
        if f == 0:
            blob(c, cx, cy, 3.2, WHITE, 3, 1.0)
            for ang, ln in rays[:8]:
                for s in range(2, int(5 + 3 * ln)):
                    c.put(cx + math.cos(math.radians(ang)) * s, cy + math.sin(math.radians(ang)) * s, WHITE if s < 5 else PALE, 2)
        elif f == 1:
            blob(c, cx, cy, 1.6, PALE, 2, 1.0)
            for ang, ln in rays:
                for s in range(int(4 * ln) + 2, int(11 * ln) + 2):
                    c.put(cx + math.cos(math.radians(ang)) * s, cy + math.sin(math.radians(ang)) * s, PALE if s < 8 else GOLD, 2)
        else:
            for k, (ang, ln) in enumerate(rays):
                if f == 4 and k % 3:
                    continue
                dist = (8 + f * 2.5) * ln + 1
                x = cx + math.cos(math.radians(ang)) * dist
                y = cy + math.sin(math.radians(ang)) * dist + (f - 2) * 1.5
                c.put(x, y, GOLD if f < 4 else EMBER, 2)
                if f == 2:
                    c.put(x - math.cos(math.radians(ang)), y - math.sin(math.radians(ang)), PALE, 2)
        frames.append(c)
    sheet = Canvas(size * len(frames), size)
    for i, fr in enumerate(frames):
        sheet.blit(fr, i * size, 0)
    sheet.save(OUT / "faisca.png")
    meta["faisca"] = {"arquivo": "faisca.png", "celula": [size, size], "pivo": [cx, cy], "ticks": [1, 1, 2, 2, 2]}


# ------------------------------------------------------------------ boneco-alvo
def build_dummy(meta):
    w, h = 32, 50
    frames = []
    wood_d, wood, wood_l = (88, 62, 40, 255), (128, 92, 56, 255), (164, 122, 76, 255)
    straw_d, straw, straw_l = (150, 120, 64, 255), (196, 162, 92, 255), (226, 200, 130, 255)
    linen, rope, ink = (214, 200, 168, 255), (120, 54, 48, 255), (34, 26, 24, 255)
    for lean in (0, 3, 1):  # repouso, atingido (tomba), volta
        c = Canvas(w, h)
        base_y = h - 4
        for x in range(6, 26):
            c.put(x, base_y, wood_d, 1)
            c.put(x, base_y + 1, ink, 1)
        for y in range(10, base_y):
            k = (base_y - y) / (base_y - 10)
            x = 15 + lean * k
            c.put(x, y, wood_l, 1)
            c.put(x + 1, y, wood, 1)
            c.put(x + 2, y, wood_d, 1)
        cx_body = 16 + lean * 0.7
        blob(c, cx_body, 24, 7.5, straw_d, 2, 1.25)
        blob(c, cx_body - 0.8, 23.5, 6.3, straw, 3, 1.25)
        for y in range(17, 31, 2):
            c.put(cx_body - 3 + (y % 4) * 0.5, y, straw_l, 4)
        for x in range(int(cx_body - 6), int(cx_body + 7)):
            c.put(x, 21, rope, 5)
            c.put(x, 27, linen, 5)
        for x in range(int(cx_body - 12), int(cx_body + 13)):
            c.put(x, 18 + (lean > 1) * ((x - cx_body) * 0.15), wood, 2)
        hx = 16 + lean
        blob(c, hx, 11, 4.6, straw_d, 6, 1.0)
        blob(c, hx - 0.6, 10.5, 3.8, linen, 7, 1.0)
        c.put(hx - 1, 10, ink, 8)
        c.put(hx + 1, 10, ink, 8)
        frames.append(c)
    # Contorno de 1 px.
    for c in frames:
        solid = [[c.px[y][x][3] > 0 for x in range(w)] for y in range(h)]
        for y in range(h):
            for x in range(w):
                if not solid[y][x] and any(0 <= y + dy < h and 0 <= x + dx < w and solid[y + dy][x + dx]
                                           for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    c.px[y][x] = ink
    sheet = Canvas(w * len(frames), h)
    for i, fr in enumerate(frames):
        sheet.blit(fr, i * w, 0)
    sheet.save(OUT / "alvo.png")
    meta["alvo"] = {"arquivo": "alvo.png", "celula": [w, h], "pivo": [16, h - 4], "quadros": ["repouso", "atingido", "volta"]}


# ------------------------------------------------------------------ poder (tecla Q)
CYAN_L = (196, 246, 236, 255)   # brilho do Khopesh carregado (petróleo claro da capa)
CYAN = (92, 196, 184, 255)
TEAL_D = (30, 110, 104, 255)


def build_power(meta):
    """carga: centelhas que convergem para o Senu; onda: anel de choque no chão (elipse 45 graus) + estilhaços."""
    w, h, cx, cy = 48, 56, 24, 50
    frames = []
    seeds = [(a * 37 % 360, 14 + (a * 7) % 9) for a in range(12)]
    for f in range(6):
        c = Canvas(w, h)
        k = 1.0 - f / 6.0
        for i, (ang, r0) in enumerate(seeds):
            if (i + f) % 3 == 0 and f > 3:
                continue
            r = r0 * k + 2
            x = cx + math.cos(math.radians(ang)) * r
            y = cy - 18 + math.sin(math.radians(ang)) * r * 0.8 - f * 1.2
            col = CYAN_L if f >= 3 else CYAN
            c.put(x, y, col, 2)
            if f < 4:
                c.put(x + math.cos(math.radians(ang)), y + math.sin(math.radians(ang)) * 0.8, TEAL_D, 1)
        if f >= 4:
            blob(c, cx, cy - 18, 2.4 + (f - 4), CYAN_L, 3, 1.0)
        frames.append(c)
    sheet = Canvas(w * len(frames), h)
    for i, fr in enumerate(frames):
        sheet.blit(fr, i * w, 0)
    sheet.save(OUT / "poder_carga.png")
    meta["poder_carga"] = {"arquivo": "poder_carga.png", "celula": [w, h], "pivo": [cx, cy], "ticks": [2, 2, 2, 2, 1, 1]}

    w, h, cx, cy = 112, 52, 56, 30
    frames = []
    for f in range(7):
        c = Canvas(w, h)
        r = 8 + f * 7.5
        thick = max(1.0, 3.2 - f * 0.4)
        steps = int(r * 7)
        for s_ in range(steps):
            a = 2 * math.pi * s_ / steps
            for t in range(int(math.ceil(thick))):
                rr = r - t
                x = cx + math.cos(a) * rr
                y = cy + math.sin(a) * rr * K * 0.62
                if f >= 5 and (s_ // 3) % 2:
                    continue
                col = WHITE if (f < 2 and t == 0) else CYAN_L if f < 3 else CYAN if f < 5 else TEAL_D
                c.put(x, y, col, 2 if t == 0 else 1)
        if f < 3:
            blob(c, cx, cy, 6 - f * 1.5, WHITE if f == 0 else PALE, 3, 0.5)
        for i in range(10):  # estilhaços de pedra
            ang = math.radians(i * 36 + 11)
            dist = 6 + f * 6.5
            x = cx + math.cos(ang) * dist
            y = cy + math.sin(ang) * dist * K * 0.62 - (f * 3 - f * f * 0.45) * (1 + i % 3 * 0.4)
            if f < 6:
                c.put(x, y, DUST_L if f < 4 else DUST_D, 2)
        frames.append(c)
    sheet = Canvas(w * len(frames), h)
    for i, fr in enumerate(frames):
        sheet.blit(fr, i * w, 0)
    sheet.save(OUT / "poder_onda.png")
    meta["poder_onda"] = {"arquivo": "poder_onda.png", "celula": [w, h], "pivo": [cx, cy], "ticks": [1, 2, 2, 2, 2, 3, 3]}


def main():
    meta = {"versao": "senu_3d2d_v1", "fps": 24}
    build_smears(meta)
    build_dust(meta)
    build_sparks(meta)
    build_dummy(meta)
    build_power(meta)
    # O smear em uso é o desenhado pela trajetória real da lâmina (Blender), se existir; senão, o geométrico.
    old = OUT / "efeitos.json"
    previous = json.loads(old.read_text(encoding="utf-8")) if old.exists() else {}
    if previous.get("smear", {}).get("fonte") == "lamina":
        meta["smear"] = previous["smear"]
    else:
        meta["smear"] = meta["smear_geometrico"]
    (OUT / "efeitos.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print("EFEITOS_OK", ", ".join(sorted(meta)))


main()
