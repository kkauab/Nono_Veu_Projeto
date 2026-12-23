"""Exporta o esboço do mapa do Senu (22/12/2026) para assets/ui/caderno_v2/esboco_mapa.json.

O mapa do caderno (scripts/ui/notebook_sketch_map.gd) desenha em tempo de jogo, com tinta lisa,
o que este script prepara uma vez: a costa que segue para além das bordas, o mar, o porto, o rio,
as estradas, as colinas, as marcas de onda e o contorno à mão de cada sala.

Unidades (u, v) do mapa: u = tx - ty, v = (tx + ty) * 0.62, com tx, ty em tiles de
scripts/world/port_layout.gd. No JSON, cada número é a unidade vezes Q (inteiro).
As formas são calculadas em pixels numa escala de referência (REF px por unidade), como no
design aprovado, e convertidas de volta para (u, v).

Uso: python tools/caderno_v2/exportar_esboco.py   (precisa de Pillow; roda da raiz do projeto)
"""
import json, math, random, re, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/ui/caderno_v2/esboco_mapa.json"
SQ = .62
REF = 6.0
Q = 20
U0, V0, U1, V1 = -180, -150, 240, 140
# Água do porto (tiles) e costa voltada para o mar, em (u, v), da borda esquerda à direita:
# o continente fecha por cima, além do que o mapa mostra.
HARBOR = [[(2.6, 2.6), (31, 2.6), (31, 19.4), (2.6, 19.4)],
          [(30, 9.6), (56.5, 9.6), (56.5, 47), (38.6, 47), (38.6, 30), (46, 30), (46, 19.5), (30, 19.5)]]
COAST_UV = [(-300, -28), (-220, -25), (-150, -22), (-110, -17), (-78, -15), (-60, -12), (-46.5, -6.5), (-61, 3), (-52, 12.4),
            (-61, 19), (-40, 32), (-23, 42.8), (-13.6, 37), (2, 46.6), (-5, 51), (20, 68), (45.5, 82.2), (72, 68), (97, 50.2),
            (78, 34), (60, 26), (47, 18), (58, 8), (77, -1.9), (86, -14), (100, -24), (125, -34), (160, -40), (200, -44),
            (260, -48), (340, -52)]
ROADS = [([(30, -24), (26, -34), (31, -44), (24, -56), (20, -80)], "à Alexandria"),
         ([(-38, -8), (-60, -18), (-82, -22), (-104, -30), (-160, -34)], "ao deserto do oeste"),
         ([(66, -8), (80, -20), (96, -30), (112, -44), (140, -56), (200, -66)], "rota das caravanas")]
RIVER = [(260, -170), (230, -150), (200, -120), (176, -96), (160, -90), (150, -72), (132, -62), (120, -52), (108, -40), (98, -30), (92, -22)]
# Nomes do mundo em volta: centro do texto em (u, v) e espaço entre letras (D).
NAMES = [("O GRANDE VERDE", (-81.9, 63.7), "sea", 6), ("golfo", (127.0, 24.5), "sea", 4), ("baía de oeste", (-94.4, 6.6), "sea", 4),
         ("baía", (-4.0, 12.4), "sea", 3), ("à Alexandria", (41.8, -39.8), "road", 0), ("ao deserto do oeste", (-123.7, -37.1), "road", 0),
         ("rota das caravanas", (68.4, -24.6), "road", 0), ("braço do Nilo", (119.3, -35.4), "river", 0)]
BOUNDS = [-150, -62, 170, 122]


def read_layout():
    text = (ROOT / "scripts/world/port_layout.gd").read_text(encoding="utf-8")
    body = text[text.index("const ROOMS"):text.index("const ROOM_LINKS")]
    rooms = []
    for chunk in re.split(r"\n\t\{", body)[1:]:
        room = {"id": re.search(r'"id": "(\w+)"', chunk).group(1),
                "rect": tuple(int(n) for n in re.search(r'"rect": Rect2i\(([-\d, ]+)\)', chunk).group(1).split(","))}
        outline = re.search(r'"outline": \[(.*?)\]', chunk, re.S)
        if outline:
            room["outline"] = [(float(a), float(b)) for a, b in re.findall(r"Vector2\(([-\d.]+), ([-\d.]+)\)", outline.group(1))]
        rooms.append(room)
    links_text = text[text.index("const ROOM_LINKS"):text.index("const CONNECTORS")]
    links = [re.findall(r'"(\w+)"', item) for item in re.findall(r"\[([^\[\]]+)\]", links_text)]
    return rooms, links


def corners(r):
    if r.get("outline"): return list(r["outline"])
    x, y, w, h = r["rect"]
    return [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]


def center(r):
    if r.get("outline"):
        p = r["outline"]
        return (sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p))
    x, y, w, h = r["rect"]
    return (x + w / 2, y + h / 2)


def P(tx, ty): return UV(tx - ty, (tx + ty) * SQ)
def UV(u, v): return ((u - U0) * REF, (v - V0) * REF)
def to_uv(p): return (p[0] / REF + U0, p[1] / REF + V0)


def inset(pts, k):
    cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
    out = []
    for x, y in pts:
        d = math.hypot(x - cx, y - cy) + 1e-9
        out.append((x - (x - cx) / d * k, y - (y - cy) / d * k))
    return out


def pin(pt, poly):
    x, y = pt; n = len(poly); inside = False
    for i in range(n):
        x1, y1 = poly[i]; x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-9) + x1: inside = not inside
    return inside


def chaikin(pts, it=2):
    for _ in range(it):
        out = []; n = len(pts)
        for i in range(n):
            a = pts[i]; b = pts[(i + 1) % n]
            out.append((a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25)); out.append((a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75))
        pts = out
    return pts


def chaikin_open(pts, it=2):
    for _ in range(it):
        out = [pts[0]]
        for i in range(len(pts) - 1):
            a = pts[i]; b = pts[i + 1]
            out.append((a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25)); out.append((a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75))
        out.append(pts[-1]); pts = out
    return pts


def wobble(i, wl, seed):
    return math.sin(i / wl * 2 * math.pi + seed) * .7 + math.sin(i / (wl * 1.7) * 2 * math.pi + seed * 2.3) * .3


def smooth_offset(pts, amp, wl, seed):
    out = []; n = len(pts)
    for i, (x, y) in enumerate(pts):
        a = pts[i - 1]; b = pts[(i + 1) % n]
        tx, ty = b[0] - a[0], b[1] - a[1]; L = math.hypot(tx, ty) + 1e-9
        w = amp * wobble(i, wl, seed)
        out.append((x - ty / L * w, y + tx / L * w))
    return out


def offset_open(pts, amp, wl, seed):
    out = []
    for i, (x, y) in enumerate(pts):
        a = pts[max(0, i - 1)]; b = pts[min(len(pts) - 1, i + 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]; L = math.hypot(tx, ty) + 1e-9
        w = amp * wobble(i, wl, seed)
        out.append((x - ty / L * w, y + tx / L * w))
    return out


def resample(pts, step, closed=True):
    out = []; P_ = list(pts) + ([pts[0]] if closed else [])
    for i in range(len(P_) - 1):
        a, b = P_[i], P_[i + 1]; L = math.dist(a, b); n = max(1, int(L / step))
        for k in range(n): out.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))
    if not closed: out.append(P_[-1])
    return out


def offset(pts, d):
    o = []
    for i, (x, y) in enumerate(pts):
        a = pts[max(0, i - 1)]; b = pts[min(len(pts) - 1, i + 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]; l = math.hypot(tx, ty) + 1e-9
        o.append((x - ty / l * d, y + tx / l * d))
    return o


def room_shape(r):
    raw = [P(*p) for p in corners(r)]
    if r.get("outline"): return chaikin(resample(raw, 6), 2)
    xs = [p[0] for p in raw]; ys = [p[1] for p in raw]
    k = min(13.0, .17 * min(max(xs) - min(xs), (max(ys) - min(ys)) * 1.6))
    pts = resample(chaikin(inset(raw, k), 3), 3)
    return smooth_offset(pts, 2.2, len(pts) / 2.3, sum(map(ord, r["id"])))


def simplify(pts, eps, closed=False):
    """Douglas-Peucker em px; um anel é cortado no ponto mais longe do início."""
    if closed:
        k = max(range(len(pts)), key=lambda i: math.dist(pts[0], pts[i]))
        return simplify(pts[:k + 1], eps)[:-1] + simplify(pts[k:] + [pts[0]], eps)[:-1]
    def rec(a, b):
        if b <= a + 1: return [a]
        (x0, y0), (x1, y1) = pts[a], pts[b]; L = math.hypot(x1 - x0, y1 - y0) + 1e-9
        best, bi = -1, a
        for i in range(a + 1, b):
            d = abs((x1 - x0) * (y0 - pts[i][1]) - (x0 - pts[i][0]) * (y1 - y0)) / L
            if d > best: best, bi = d, i
        return rec(a, bi) + rec(bi, b) if best > eps else [a]
    return [pts[i] for i in rec(0, len(pts) - 1) + [len(pts) - 1]]


def enc(pts, eps=.35, closed=False):
    flat = []
    for p in simplify(list(pts), eps, closed):
        u, v = to_uv(p); flat += [round(u * Q), round(v * Q)]
    return flat


def main():
    rooms, links = read_layout()
    R = {r["id"]: r for r in rooms}
    W, H = int((U1 - U0) * REF), int((V1 - V0) * REF)
    data = {"Q": Q, "SQ": SQ, "note": "Esboço do Senu (22/12/2026): unidades (u, v) × Q; u = tx - ty, v = (tx + ty) × SQ."}
    coast = chaikin_open(offset_open(resample([UV(*p) for p in COAST_UV], 10, closed=False), 2.6, 11, 3), 2)
    data["coast"] = enc(coast)
    river = chaikin_open(resample([UV(*p) for p in RIVER], 8, closed=False), 3)
    data["river"] = {"wash": enc(river), "banks": [enc(offset(river, 4.5)), enc(offset(river, -4.5))]}
    data["harbor"] = [enc(chaikin(smooth_offset(chaikin(resample([P(*p) for p in hw], 10), 3), 1.3, 16, 1), 2), closed=True) for hw in HARBOR]
    roads = []; road_px = []
    for pts, label in ROADS:
        ext = list(pts) + [(pts[-1][0] + (pts[-1][0] - pts[-2][0]) * 3, pts[-1][1] + (pts[-1][1] - pts[-2][1]) * 3)]
        p = chaikin_open(offset_open(resample([UV(*q) for q in ext], 8, closed=False), 2.0, 9, len(label)), 3)
        road_px.append(p)
        roads.append({"name": label, "lines": [enc(offset(p, 2.2)), enc(offset(p, -2.2))]})
    data["roads"] = roads
    shapes = {r["id"]: room_shape(r) for r in rooms}
    data["rooms"] = {}
    for r in rooms:
        cx, cy = center(r)
        data["rooms"][r["id"]] = {"shape": enc(shapes[r["id"]], .3, closed=True), "center": [round(cx - cy, 2), round((cx + cy) * SQ, 2)]}
    data["links"] = []
    for link in links:
        a, b = link[0], link[1]; kind = link[2] if len(link) > 2 else ""
        pa = P(*center(R[a])); pb = P(*center(R[b]))
        def clip(p, q, poly):
            lo, hi = 0.0, 1.0
            for _ in range(24):
                mid = (lo + hi) / 2
                if pin((p[0] + (q[0] - p[0]) * mid, p[1] + (q[1] - p[1]) * mid), poly): lo = mid
                else: hi = mid
            return (p[0] + (q[0] - p[0]) * hi, p[1] + (q[1] - p[1]) * hi)
        s = to_uv(clip(pa, pb, shapes[a])); e = to_uv(clip(pb, pa, shapes[b]))
        data["links"].append({"a": a, "b": b, "kind": kind, "from": [round(s[0], 2), round(s[1], 2)], "to": [round(e[0], 2), round(e[1], 2)]})
    # Colinas e ondas: as mesmas regras do design, no mundo inteiro.
    rnd = random.Random(4)
    land = Image.new("L", (W, H), 0); D = ImageDraw.Draw(land)
    D.polygon(coast + [(coast[-1][0], -99999), (coast[0][0], -99999)], fill=255)
    for r in rooms:
        if r.get("outline"): D.polygon(shapes[r["id"]], fill=255)
    near = Image.new("L", (W, H), 0); ND = ImageDraw.Draw(near)
    for r in rooms: ND.polygon([P(*p) for p in corners(r)] if not r.get("outline") else shapes[r["id"]], fill=255)
    for hw in HARBOR: ND.polygon([P(*p) for p in hw], fill=255)
    for p in road_px: ND.line(p, fill=255, width=24)
    ND.line(river, fill=255, width=30)
    near = near.filter(ImageFilter.MaxFilter(31)).load()
    coast_near = ImageChops.subtract(land.filter(ImageFilter.MaxFilter(3)), land.filter(ImageFilter.MinFilter(41))).load()
    lm = land.load(); hills = []; step = 46
    for gy in range(10, H, int(step * .6)):
        for gx in range(10 + (gy // int(step * .6)) % 2 * step // 2, W, step):
            x = gx + rnd.randint(-10, 10); y = gy + rnd.randint(-6, 6)
            if not (0 <= x < W and 0 <= y < H) or not lm[x, y] or near[x, y] or coast_near[x, y]: continue
            if rnd.random() < .25: continue
            w = rnd.randint(24, 34); u, v = to_uv((x, y))
            hills += [round(u * Q), round(v * Q), round(w / REF * Q)]
    data["hills"] = hills
    far = land.filter(ImageFilter.MaxFilter(51)).load(); waves = []
    for _ in range(int(W * H / 9000)):
        x = rnd.randint(20, W - 40); y = rnd.randint(20, H - 20)
        if far[x, y] or far[min(W - 1, x + 20), y]: continue
        u, v = to_uv((x, y)); waves += [round(u * Q), round(v * Q)]
    data["waves"] = waves
    data["names"] = [{"text": t, "at": list(at), "kind": k, "spacing": s} for t, at, k, s in NAMES]
    data["bounds"] = BOUNDS
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)}: {OUT.stat().st_size} bytes, {len(hills) // 3} colinas, {len(waves) // 2} ondas")


if __name__ == "__main__":
    sys.exit(main())
