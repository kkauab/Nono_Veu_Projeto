"""Peças 3D dos bairros (docs/BAIRROS_3D.md): Mercado das Cinzas e Fornos do Bronze, primeiro lote.

Cada peça troca uma peça de cena do jogo e cabe na MESMA base de colisão dela, medida no jogo por
tools/objetos_3d/bases_bairro.gd (qa/objetos_3d/bairros_v1/bases.json). Coordenadas em metros a partir do
pivô do jogo (o canto da frente da base): +x sobe para a direita na tela, +y sobe para a esquerda, z é altura.
Os builders devolvem (0, 0): T.render não desloca nada e o pivô da imagem é o pivô da peça.

Mesma pedra, madeira e luz do porto (textura.py, textura_v3). Cores dos bairros pela ficha de cada um em
docs/PORTO_NATURAL.md §8: Mercado claro (cinza quente, ocre, azul gasto, barro); Fornos escuro (fuligem,
ferrugem, limalha de bronze, brasa).

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/bairros.py -- [nomes]
Saída: qa/objetos_3d/bairros_v1/<nome>.png e .json
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pecas_tex as P  # noqa: E402

M, T = P.M, P.T
box, tube, caixa, barril, anfora = P.box, P.tube, P.caixa, P.barril, P.anfora_pequena
OUT = M.ROOT / "qa/objetos_3d/bairros_v1"
SMALL = ((192, 192), (96, 160))
MID = ((256, 256), (128, 220))
LARGE = ((320, 320), (160, 270))
WIDE = ((480, 320), (400, 280))
HOUSE = ((440, 440), (220, 380))
PORTAL = ((440, 360), (220, 300))
SAIL = ((320, 300), (110, 250))
OCRE, AZUL, BARRO = (0.69, 0.54, 0.31), (0.37, 0.50, 0.53), (0.63, 0.38, 0.25)


def cores():
    """Materiais de bairro, além dos de pecas_tex.mats()."""
    return {
        "reboco_claro": T.reboco("reboco_mercado_b2", (0.44, 0.31, 0.16), (0.24, 0.11, 0.05)),
        "reboco_ocre": T.reboco("reboco_ocre_b2", (0.48, 0.32, 0.14), (0.22, 0.10, 0.04)),
        "pedra_clara": T.blocos("pedra_mercado_b2", (0.40, 0.29, 0.16), block=(0.5, 0.26), mortar=0.05),
        "laje_rua": T.blocos("laje_rua_b3", (0.17, 0.155, 0.13), block=(0.7, 0.5), mortar=0.03),
        "cinza": T.liso("cinza_b2", (0.10, 0.085, 0.075), 0.7, 4.0),
        "lenha": T.madeira("lenha_b2", (0.25, 0.15, 0.08), along="y", across="x", plank=0.3, length=1.2, gap=0.0, ground=False),
        "tapete": T.tecido("tapete_b2", (0.30, 0.05, 0.02), stripe=(0.55, 0.36, 0.10), along="x", period=0.3, stripe_width=0.25, folds=0.05),
        "tapete_azul": T.tecido("tapete_azul_b2", (0.018, 0.075, 0.09), stripe=(0.55, 0.42, 0.22), along="y", period=0.34, stripe_width=0.22, folds=0.05),
        "pano_verde": T.tecido("pano_verde_b2", (0.03, 0.15, 0.09), stripe=None, along="z", folds=0.3),
        "lentilha": T.liso("lentilha_b2", (0.55, 0.30, 0.14), 0.8, 10.0),
        "fava": T.liso("fava_b2", (0.42, 0.36, 0.20), 0.8, 10.0),
        "toldo_ocre": T.tecido("toldo_ocre_b2", (0.40, 0.20, 0.04), stripe=(0.55, 0.42, 0.22), along="x", period=0.36, stripe_width=0.45, folds=0.1),
        "toldo_azul": T.tecido("toldo_azul_b2", (0.018, 0.075, 0.09), stripe=(0.55, 0.42, 0.22), along="y", period=0.32, stripe_width=0.4, folds=0.1),
        "toldo_barro": T.tecido("toldo_barro_b2", (0.30, 0.06, 0.02), stripe=(0.55, 0.42, 0.22), along="y", period=0.3, stripe_width=0.35, folds=0.1),
        "pano_indigo": T.tecido("pano_indigo_b2", (0.02, 0.03, 0.14), stripe=(0.55, 0.42, 0.22), along="z", period=0.5, stripe_width=0.15, folds=0.3),
        "pano_ocre": T.tecido("pano_ocre_b2", (0.55, 0.30, 0.03), stripe=None, along="z", folds=0.3),
        "pano_barro": T.tecido("pano_barro_b2", (0.35, 0.06, 0.02), stripe=(0.55, 0.40, 0.18), along="z", period=0.4, stripe_width=0.2, folds=0.3),
        "pano_creme": T.tecido("pano_creme_b2", (0.55, 0.42, 0.22), stripe=None, along="z", folds=0.3),
        "peixe": T.liso("peixe_b1", (0.62, 0.64, 0.60), 0.85, 6.0),
        "tamara": T.liso("tamara_b1", (0.36, 0.14, 0.07), 0.8, 8.0),
        "esp_ocre": T.liso("especiaria_ocre_b1", (0.78, 0.52, 0.16), 0.85, 9.0),
        "esp_vermelha": T.liso("especiaria_vermelha_b1", (0.62, 0.20, 0.10), 0.85, 9.0),
        "esp_verde": T.liso("especiaria_verde_b1", (0.42, 0.45, 0.20), 0.85, 9.0),
        "sal": T.liso("sal_b1", (0.62, 0.58, 0.50), 0.9, 8.0),
        "palha": T.liso("palha_b1", (0.68, 0.58, 0.32), 0.8, 6.0),
        "cedro": T.madeira("cedro_b1", (0.40, 0.25, 0.13), along="z", across="xy", plank=0.5, length=3.0, gap=0.0, ground=False),
        "tijolo_fuligem": T.blocos("tijolo_fuligem_b2", (0.26, 0.15, 0.085), block=(0.34, 0.17), mortar=0.05, joint=0.3),
        "tijolo_forno": T.blocos("tijolo_forno_b1", (0.38, 0.25, 0.17), block=(0.32, 0.16), mortar=0.06, joint=0.3),
        "pedra_queimada": T.blocos("pedra_queimada_b1", (0.27, 0.23, 0.20), block=(0.45, 0.25), mortar=0.05),
        "fuligem": T.liso("fuligem_b1", (0.08, 0.07, 0.065), 0.85, 3.0),
        "brasa": T.liso("brasa_b1", (1.0, 0.50, 0.12), 0.92, 5.0),
        "brasa_clara": T.liso("brasa_clara_b1", (1.0, 0.82, 0.38), 0.95, 5.0),
        "escoria": T.liso("escoria_b1", (0.16, 0.10, 0.08), 0.7, 7.0),
        "ferrugem": T.liso("ferrugem_b1", (0.54, 0.35, 0.22), 0.8, 6.0),
        "limalha": T.liso("limalha_b1", (0.75, 0.58, 0.30), 0.75, 9.0),
        "cobre_verde": T.liso("cobre_verde_b1", (0.37, 0.52, 0.45), 0.8, 5.0),
        "couro": T.liso("couro_b1", (0.36, 0.22, 0.12), 0.8, 4.0),
        "carvao": T.liso("carvao_b1", (0.10, 0.09, 0.085), 0.7, 9.0),
        "agua": T.liso("agua_b1", (0.18, 0.32, 0.34), 0.95, 2.0),
    }


def mats():
    m = P.mats()
    m.update(cores())
    # Juta com trama e dobras (a leva lisa e bege destoava das peças novas).
    m["sack"] = T.tecido("saco_b3", (0.33, 0.22, 0.10), stripe=(0.19, 0.115, 0.045), along="xy", period=0.16, stripe_width=0.38, folds=0.3)
    return m


def post(x, y, z0, h, m, mat="post", r=0.05, name="vara"):
    return M.cylinder(r, h, z0, m[mat], 6, at=(x, y), name=name)


def rope(points, m, r=0.018):
    tube("corda", points, r, m["rope_dark"], 4)


def sacks(points, m, h=0.5):
    for (x, y, z) in points:
        M.cylinder(0.2, h * 0.7, z, m["sack"], 9, at=(x, y), name="saco")
        M.frustum(0.2, 0.07, h * 0.3, z + h * 0.7, m["sack"], 9, "boca_saco", at=(x, y))
        M.cylinder(0.065, 0.05, z + h * 0.97, m["rope"], 6, at=(x, y), name="amarra")


def lying_sack(x, y, z, m, ang=0.0, L=0.62):
    s = M.cylinder(0.17, L, 0.0, m["sack"], 9, name="saco_deitado")
    s.rotation_euler = (math.pi / 2, 0, ang)
    s.location = (x, y, z + 0.13)
    s.scale = (1.08, 0.72, 1.0)   # achatado como saco cheio, não tora
    # Amarras de corda perto das pontas.
    # O eixo do cilindro deitado vai de (x, y) na direção (sen a, -cos a).
    for t in (0.14, 0.8):
        b = M.cylinder(0.178, 0.05, 0.0, m["rope_dark"], 9, name="amarra_saco")
        b.rotation_euler = (math.pi / 2, 0, ang)
        b.scale = (1.08, 0.72, 1.0)
        b.location = (x + math.sin(ang) * t * L, y - math.cos(ang) * t * L, z + 0.13)
    return s


def doorway(face_x, y, w, h, m, double=True, ajar=True, lintel="stone"):
    """Vão de porta na face x = face_x (face -X, à vista, embaixo à esquerda), centro em y."""
    box((0.3, w, h), (face_x + 0.1, y, 0.1 + h / 2), m["hole"], "vao_porta")
    if double:
        box((0.05, w / 2 - 0.02, h - 0.05), (face_x - 0.01, y - w / 4, 0.1 + h / 2), m["wood"], "folha")
        if ajar:
            box((w / 2 - 0.04, 0.05, h - 0.05), (face_x - w / 4 + 0.02, y + w / 2 - 0.03, 0.1 + h / 2), m["wood"], "folha_aberta")
        else:
            box((0.05, w / 2 - 0.02, h - 0.05), (face_x - 0.01, y + w / 4, 0.1 + h / 2), m["wood"], "folha")
    for k in (-1, 1):
        box((0.16, 0.14, h + 0.08), (face_x - 0.03, y + k * (w / 2 + 0.07), 0.1 + h / 2), m[lintel], "ombreira")
    box((0.2, w + 0.42, 0.18), (face_x - 0.04, y, 0.1 + h + 0.1), m[lintel], "verga")
    box((0.4, w + 0.3, 0.08), (face_x - 0.12, y, 0.04), m[lintel], "soleira")


def window_x(face_x, y, z, m, w=0.3, h=0.42):
    box((0.14, w, h), (face_x + 0.03, y, z), m["hole"], "janela")
    for k in (-1, 1):
        box((0.05, 0.04, h), (face_x - 0.02, y + k * w * 0.22, z), m["post"], "grade")
    box((0.14, w + 0.12, 0.06), (face_x - 0.05, y, z - h / 2 - 0.03), m["stone"], "peitoril")


def window_y(face_y, x, z, m, w=0.3, h=0.42):
    box((w, 0.14, h), (x, face_y + 0.03, z), m["hole"], "janela")
    for k in (-1, 1):
        box((0.04, 0.05, h), (x + k * w * 0.22, face_y - 0.02, z), m["post"], "grade")
    box((w + 0.12, 0.14, 0.06), (x, face_y - 0.05, z - h / 2 - 0.03), m["stone"], "peitoril")


def beams_x(face_x, y0, y1, z, m, n):
    for k in range(n):
        y = y0 + (y1 - y0) * (k + 0.5) / n
        c = M.cylinder(0.055, 0.2, 0, m["beam"], 6, name="viga")
        c.rotation_euler = (0, math.pi / 2, 0)
        c.location = (face_x - 0.07, y, z)


def beams_y(face_y, x0, x1, z, m, n):
    for k in range(n):
        x = x0 + (x1 - x0) * (k + 0.5) / n
        c = M.cylinder(0.055, 0.2, 0, m["beam"], 6, name="viga")
        c.rotation_euler = (math.pi / 2, 0, 0)
        c.location = (x, face_y - 0.07, z)


def awning(x0, x1, y0, y1, z_back, z_front, mat, m, axis="x"):
    """Toldo plano inclinado: a borda de trás em z_back, a da frente em z_front (frente = lado de x0 ou y0)."""
    if axis == "x":   # a frente é x0 (face -X)
        L = math.hypot(x1 - x0, z_back - z_front)
        ang = math.atan2(z_back - z_front, x1 - x0)
        box((L, y1 - y0, 0.04), ((x0 + x1) / 2, (y0 + y1) / 2, (z_back + z_front) / 2), m[mat], "toldo", (0, -ang, 0))
        box((0.03, y1 - y0, 0.12), (x0, (y0 + y1) / 2, z_front - 0.05), m[mat], "franja")
    else:             # a frente é y0 (face -Y)
        L = math.hypot(y1 - y0, z_back - z_front)
        ang = math.atan2(z_back - z_front, y1 - y0)
        box((x1 - x0, L, 0.04), ((x0 + x1) / 2, (y0 + y1) / 2, (z_back + z_front) / 2), m[mat], "toldo", (ang, 0, 0))
        box((x1 - x0, 0.03, 0.12), ((x0 + x1) / 2, y0, z_front - 0.05), m[mat], "franja")


def escala(fn, s, sz=None):
    """Peça maior em volta do pivô (o canto da frente da base): s na base e sz na altura (sz = s se omitido).
    Feito por um vazio pai nos eixos do mundo, para peças giradas não se deformarem."""
    def build():
        extent = fn()
        roots = [o for o in bpy.data.objects if o.type == "MESH" and o.parent is None]
        pivot = bpy.data.objects.new("escala", None)
        bpy.context.scene.collection.objects.link(pivot)
        for obj in roots:
            obj.parent = pivot
        pivot.scale = (s, s, sz if sz is not None else s)
        bpy.context.view_layer.update()
        for obj in roots:
            mw = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = mw
        bpy.data.objects.remove(pivot)
        bpy.context.view_layer.update()
        return extent
    return build


def roof_clutter(m, kind, area, H):
    """Vida no telhado plano, numa área livre (x0, x1, y0, y1): alçapão, esteiras, jarros, roupa secando."""
    x0, x1, y0, y1 = area
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    if "alcapao" in kind:
        box((0.5, 0.5, 0.03), (x0 + 0.35, y1 - 0.35, H + 0.01), m["hole"], "alcapao")
        box((0.5, 0.05, 0.5), (x0 + 0.35, y1 - 0.08, H + 0.26), m["lid"], "tampa_alcapao", (0.25, 0, 0))
    if "esteiras" in kind:
        for k in range(2):
            box((0.7, 0.45, 0.025), (cx - 0.1 + k * 0.15, y0 + 0.35 + k * 0.5, H + 0.02), m["reed"], "esteira_secando", (0, 0, 0.2 * k))
        roll = M.cylinder(0.08, 0.7, 0.0, m["reed"], 8, name="esteira_enrolada")
        roll.rotation_euler = (0, math.pi / 2, 0.3)
        roll.location = (cx - 0.35, y1 - 0.25, H + 0.08)
    if "jarros" in kind:
        for k, (dx, dy, h) in enumerate(((0.2, 0.2, 0.55), (0.5, 0.15, 0.45), (0.3, 0.5, 0.5))):
            anfora((x0 + dx, y0 + dy), H, m, h)
    if "roupa" in kind:
        for y in (y0 + 0.1, y1 - 0.1):
            post(x0 + 0.25, y, H, 1.1, m, r=0.03)
        rope([(x0 + 0.25, y0 + 0.1, H + 1.05), (x0 + 0.25, y1 - 0.1, H + 1.05)], m, 0.012)
        mats_ = ("pano_creme", "pano_indigo", "pano_barro", "pano_ocre", "pano_verde")
        n = max(2, int((y1 - y0 - 0.2) / 0.32))
        for k in range(n):
            y = y0 + 0.25 + k * (y1 - y0 - 0.4) / max(1, n - 1)
            box((0.03, 0.26, 0.5 + 0.12 * (k % 2)), (x0 + 0.25, y, H + 0.78 - 0.06 * (k % 2)), m[mats_[k % 5]], "roupa")


def stains(m, W, D, H, seed=1):
    """Manchas de cinza e fuligem leve nas duas faces à vista (-X e -Y): escorridos sob a cornija e respingos."""
    import random
    rnd = random.Random(seed)
    for k in range(7):
        y = rnd.uniform(0.15, D - 0.15)
        h = rnd.uniform(0.25, 0.7)
        box((0.02, rnd.uniform(0.06, 0.16), h), (-0.035, y, H - 0.2 - h / 2), m["cinza"], "escorrido")
    for k in range(7):
        x = rnd.uniform(0.15, W - 0.15)
        h = rnd.uniform(0.25, 0.7)
        box((rnd.uniform(0.06, 0.16), 0.02, h), (x, -0.035, H - 0.2 - h / 2), m["cinza"], "escorrido")
    for k in range(4):
        box((0.02, rnd.uniform(0.3, 0.6), rnd.uniform(0.12, 0.25)), (-0.033, rnd.uniform(0.2, D - 0.2), rnd.uniform(0.3, 0.55)), m["cinza"], "respingo")
        box((rnd.uniform(0.3, 0.6), 0.02, rnd.uniform(0.12, 0.25)), (rnd.uniform(0.2, W - 0.2), -0.033, rnd.uniform(0.3, 0.55)), m["cinza"], "respingo")


def balance(x, y, z, m, s=1.0, pans=True):
    """Balança de pratos de bronze: travessão e dois pratos nas cordas."""
    tube("travessao", [(x, y - 0.32 * s, z), (x, y + 0.32 * s, z)], 0.025 * s, m["bronze"], 5)
    box((0.05 * s, 0.05 * s, 0.08 * s), (x, y, z + 0.05 * s), m["bronze"], "fiel")
    if pans:
        for k in (-1, 1):
            py = y + k * 0.3 * s
            for d in (-1, 1):
                rope([(x, py, z), (x + d * 0.08 * s, py, z - 0.3 * s)], m, 0.01)
            M.frustum(0.06 * s, 0.12 * s, 0.04 * s, z - 0.34 * s, m["bronze"], 10, "prato", at=(x, py))


# ------------------------------------------------------------------ Mercado das Cinzas

def merc_deposito():
    """Depósito das Cargas: armazém baixo e largo de reboco claro, porta dupla entreaberta na face -X
    (onde fica a porta do jogo), viga de guincho com corda e saco sobre a porta, terraço com pilha de
    sacos sob uma esteira em varas, faixa ocre, sacos e caixotes encostados na face -Y."""
    m = mats()
    W, D, H = 2.4, 2.3, 2.05
    body = M.battered((W, D, H), 0.0, m["reboco_claro"], 0.05, at=(W / 2, D / 2), name="corpo")
    box((W + 0.08, D + 0.08, 0.36), (W / 2, D / 2, 0.18), m["pedra_clara"], "soco")
    box((W + 0.03, D + 0.03, 0.12), (W / 2, D / 2, H - 0.3), m["esp_ocre"], "faixa_ocre")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["pedra_clara"], "cornija")
    for (sx, sy, x, y) in ((W + 0.1, 0.1, W / 2, 0.0), (0.1, D + 0.1, 0.0, D / 2), (W + 0.1, 0.1, W / 2, D), (0.1, D + 0.1, W, D / 2)):
        box((sx, sy, 0.26), (x, y, H + 0.2), m["reboco_claro"], "parapeito")
    beams_y(0.0, 0.1, W - 0.1, H - 0.12, m, 5)
    beams_x(0.0, 0.1, D - 0.1, H - 0.12, m, 5)
    stains(m, W, D, H, 3)
    doorway(0.0, 0.96, 1.05, 1.45, m)
    # Pintura de saco e balança sobre a verga, já gasta.
    box((0.02, 0.5, 0.26), (-0.06, 0.96, 1.95), m["pano_creme"], "placa")
    box((0.02, 0.18, 0.18), (-0.075, 0.9, 1.95), m["sack"], "placa_saco")
    window_y(0.0, 1.55, 1.35, m, 0.28, 0.22)
    window_y(0.0, 0.6, 1.35, m, 0.28, 0.22)
    # Viga de guincho saindo do terraço sobre a porta, com roldana, corda e saco suspenso.
    tube("guincho", [(0.6, 0.96, H + 0.3), (-0.75, 0.96, H + 0.42)], 0.06, m["beam"], 6)
    M.cylinder(0.09, 0.05, H + 0.25, m["bronze"], 10, at=(-0.62, 0.96), name="roldana")
    rope([(-0.62, 0.96, H + 0.3), (-0.62, 0.96, 1.2)], m)
    sacks([(-0.62, 0.96, 0.75)], m, 0.48)
    # Terraço: esteira em quatro varas, sacos empilhados e um fardo.
    for (x, y) in ((0.35, 0.35), (1.4, 0.35), (0.35, 1.5), (1.4, 1.5)):
        post(x, y, H, 1.0, m)
    box((1.3, 1.4, 0.04), (0.88, 0.93, H + 1.0), m["reed"], "esteira", (0.06, 0, 0))
    for k, (x, y) in enumerate(((0.6, 0.6), (1.05, 0.6), (0.6, 1.1), (1.05, 1.15), (0.82, 0.85))):
        lying_sack(x, y, H + 0.1 + (0.3 if k == 4 else 0), m, ang=0.3 * k)
    sacks([(1.85, 1.75, H + 0.1)], m, 0.5)
    anfora((1.9, 0.5), H + 0.1, m, 0.5)
    roof_clutter(m, ("alcapao",), (1.6, 2.3, 1.4, 2.2), H)
    # Pé da face -Y: pilha de sacos e caixote com cinta.
    for (x, z, a) in ((0.4, 0.0, 0.1), (0.95, 0.0, -0.1), (0.68, 0.3, 0.05)):
        lying_sack(x, -0.32, z, m, ang=a)
    caixa((1.8, -0.35), 0.0, 0.55, m)
    sacks([(2.25, -0.3, 0.0)], m, 0.5)
    M.solid(body)
    return (0.0, 0.0)


def merc_pesagem():
    """Casa de Pesagem: dois pisos e torre de vento (malqaf) no alto, balança grande pendurada num braço
    de madeira ao lado da porta, alpendre de esteira em mão-francesa (sem postes no caminho), friso azul."""
    m = mats()
    W, D, H = 2.4, 2.3, 2.1
    body = M.battered((W, D, H), 0.0, m["reboco_ocre"], 0.05, at=(W / 2, D / 2), name="corpo")
    up = M.battered((1.45, 1.4, 1.45), H, m["reboco_ocre"], 0.04, at=(1.62, 1.55), name="andar")
    box((W + 0.08, D + 0.08, 0.36), (W / 2, D / 2, 0.18), m["pedra_clara"], "soco")
    box((W + 0.02, D + 0.02, 0.14), (W / 2, D / 2, H - 0.28), m["blue"], "friso")
    for k in range(9):
        box((0.06, 0.02, 0.08), (0.15 + k * 0.26, -0.02, H - 0.28), m["gold"], "conta")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["pedra_clara"], "cornija")
    box((1.57, 1.52, 0.12), (1.62, 1.55, H + 1.47), m["pedra_clara"], "cornija_andar")
    for (sx, sy, x, y) in ((W + 0.1, 0.1, W / 2, 0.0), (0.1, D + 0.1, 0.0, D / 2)):
        box((sx, sy, 0.24), (x, y, H + 0.18), m["reboco_ocre"], "parapeito")
    beams_y(0.0, 0.1, W - 0.1, H - 0.1, m, 5)
    stains(m, W, D, H, 5)
    beams_y(0.85, 0.95, 2.3, H + 1.32, m, 3)
    beams_x(0.9, 0.9, 2.2, H + 1.32, m, 3)
    doorway(0.0, 0.96, 0.8, 1.5, m, double=False)
    box((0.05, 0.36, 1.42), (-0.01, 0.78, 0.85), m["wood"], "folha")
    window_x(0.0, 1.85, 1.25, m)
    window_y(0.0, 1.2, 1.25, m)
    window_y(0.85, 1.6, H + 0.75, m, 0.26, 0.36)
    window_x(0.9, 1.7, H + 0.75, m, 0.26, 0.36)
    # Torre de vento: caixa alta com boca virada para o norte e teto inclinado.
    tw = M.battered((0.55, 0.55, 0.95), H + 1.5, m["reboco_ocre"], 0.02, at=(1.95, 1.95), name="torre_vento")
    box((0.42, 0.06, 0.45), (1.95, 1.66, H + 2.12), m["hole"], "boca_vento")
    box((0.7, 0.7, 0.06), (1.95, 1.95, H + 2.47), m["beam"], "teto_vento", (0.18, 0, 0))
    # Alpendre de esteira sobre a porta, em mãos-francesas cravadas na parede.
    awning(-0.85, 0.0, 0.35, 1.6, 1.95, 1.75, "reed", m)
    for y in (0.4, 1.55):
        tube("mao_francesa", [(0.0, y, 1.45), (-0.7, y, 1.8)], 0.035, m["post"], 5)
    # Braço com a balança grande (o sinal da casa) ao lado da porta, na face -X.
    tube("braco", [(0.0, 1.75, 1.95), (-0.65, 1.75, 1.95)], 0.045, m["beam"], 6)
    rope([(-0.55, 1.75, 1.95), (-0.55, 1.75, 1.7)], m)
    balance(-0.55, 1.75, 1.68, m, 1.0)
    # Pesos de pedra e um saco à espera, no pé da face -Y.
    for k, (x, s) in enumerate(((0.35, 0.16), (0.6, 0.12), (0.8, 0.09))):
        M.frustum(s, s * 0.7, s * 1.1, 0.0, m["stone_dark"], 8, "peso", at=(x, -0.3))
    sacks([(1.5, -0.3, 0.0), (1.95, -0.32, 0.0)], m, 0.52)
    roof_clutter(m, ("roupa",), (0.15, 0.8, 0.9, 2.2), H)
    roof_clutter(m, ("jarros", "esteiras"), (0.15, 2.2, 0.1, 0.75), H)
    M.solid(body, up, tw)
    return (0.0, 0.0)


def _stall(roof, goods, m):
    """Banca na base da antiga (x 0..1,3; y -0,27..1,52): balcão de tábuas, 4 varas e toldo listrado,
    e mercadoria no chão do lado de fora (tapete com cestos e jarros)."""
    x0, x1, y0, y1 = 0.08, 1.25, -0.2, 1.45
    box((0.55, y1 - y0, 0.8), (x0 + 0.3, (y0 + y1) / 2, 0.4), m["wood"], "balcao")
    box((0.65, y1 - y0 + 0.08, 0.06), (x0 + 0.3, (y0 + y1) / 2, 0.83), m["lid"], "tampo")
    box((0.5, y1 - y0, 0.5), (x1 - 0.3, (y0 + y1) / 2, 0.25), m["wood"], "fundo_banca")
    for (x, y) in ((x0, y0), (x0, y1), (x1, y0), (x1, y1)):
        post(x, y, 0.0, 2.0 if x == x0 else 2.25, m, r=0.05)
    awning(x0 - 0.3, x1 + 0.08, y0 - 0.12, y1 + 0.12, 2.3, 1.92, roof, m)
    # Tapete no chão, à direita da banca (face -Y), com cestos, jarros e um rolo de pano.
    box((1.1, 0.8, 0.02), (0.62, -0.75, 0.01), m["tapete"], "tapete")
    for (x, y, mat) in ((0.3, -0.6, "esp_ocre"), (0.75, -0.55, "lentilha"), (0.45, -0.95, "fava")):
        M.frustum(0.15, 0.18, 0.18, 0.02, m["palha"], 12, "cesto", at=(x, y))
        M.frustum(0.16, 0.03, 0.14, 0.2, m[mat], 12, "monte", at=(x, y))
    anfora((0.95, -0.95), 0.02, m, 0.5)
    anfora((1.1, -0.65), 0.02, m, 0.42)
    roll = M.cylinder(0.08, 0.6, 0.0, m["pano_indigo"], 8, name="rolo")
    roll.rotation_euler = (0, math.pi / 2, 0.2)
    roll.location = (0.4, -1.05, 0.1)
    goods(x0, x1, y0, y1)


def merc_banca_peixe():
    m = mats()

    def goods(x0, x1, y0, y1):
        # Peixes secos num varal sob o toldo e cestos de peixe com sal no balcão.
        rope([(x0, y0, 1.8), (x0, y1, 1.8)], m, 0.012)
        for k in range(6):
            y = y0 + 0.18 + k * 0.25
            f = M.cylinder(0.05, 0.36, 1.42, m["peixe"], 6, at=(x0 + 0.02, y), name="peixe")
            M.frustum(0.05, 0.0, 0.1, 1.32, m["peixe"], 6, "rabo", at=(x0 + 0.02, y))
        for y in (0.1, 0.6, 1.1):
            M.frustum(0.16, 0.2, 0.14, 0.86, m["palha"], 12, "cesto", at=(x0 + 0.3, y))
            for d in (-0.07, 0.0, 0.07):
                f = M.cylinder(0.035, 0.3, 0.0, m["peixe"], 6, name="peixe")
                f.rotation_euler = (0, math.pi / 2, 0.4 + d * 4)
                f.location = (x0 + 0.3 + d, y + d, 1.02)
        M.frustum(0.12, 0.08, 0.1, 0.86, m["sal"], 10, "sal", at=(x0 + 0.42, 1.35))
        M.frustum(0.2, 0.24, 0.32, 0.0, m["palha"], 12, "cesto_chao", at=(x0 - 0.05, y0 - 0.0))
        anfora((x1 - 0.2, y1 + 0.05), 0.0, m, 0.6)
    _stall("toldo_azul", goods, m)
    return (0.0, 0.0)


def merc_banca_tamaras():
    m = mats()

    def goods(x0, x1, y0, y1):
        for y in (0.05, 0.5, 0.95, 1.3):
            M.frustum(0.17, 0.2, 0.12, 0.86, m["palha"], 12, "cesto", at=(x0 + 0.3, y))
            M.frustum(0.17, 0.04, 0.16, 0.98, m["tamara"], 12, "tamaras", at=(x0 + 0.3, y))
        # Cacho de tâmaras e ramos de palmeira pendurados.
        for y in (0.25, 1.05):
            rope([(x0, y, 1.95), (x0, y, 1.65)], m, 0.012)
            M.frustum(0.05, 0.14, 0.32, 1.33, m["tamara"], 8, "cacho", at=(x0, y))
        tube("ramo", [(x0, y0 + 0.1, 1.9), (x0 - 0.1, y0 + 0.6, 1.55), (x0 - 0.05, y0 + 0.9, 1.3)], lambda t: 0.06 - 0.04 * t, m["esp_verde"], 4)
        box((0.7, 0.9, 0.02), (x0 - 0.35, 0.6, 0.01), m["reed"], "esteira")
        for (x, y) in ((x0 - 0.35, 0.35), (x0 - 0.3, 0.85)):
            M.frustum(0.2, 0.24, 0.26, 0.0, m["palha"], 12, "cesto_chao", at=(x, y))
            M.frustum(0.2, 0.05, 0.12, 0.26, m["tamara"], 12, "tamaras", at=(x, y))
        anfora((x1 - 0.15, y0 + 0.05), 0.0, m, 0.55)
    _stall("toldo_barro", goods, m)
    return (0.0, 0.0)


def merc_mastro():
    """Mastro da festa (marco): poste de cedro num pé de pedra sobre o muro, coroa de palma seca no alto,
    fitas e a guirlanda de bandeirolas grandes em cores fortes por cima da passagem (+y, até o outro muro)."""
    m = mats()
    base = box((0.55, 0.5, 0.55), (0.3, 0.28, 0.27), m["pedra_clara"], "pe")
    box((0.62, 0.57, 0.1), (0.3, 0.28, 0.58), m["stone"], "capa")
    M.cylinder(0.11, 4.0, 0.6, m["cedro"], 8, at=(0.3, 0.28), name="mastro")
    M.cylinder(0.14, 0.25, 1.1, m["rope"], 8, at=(0.3, 0.28), name="amarra")
    M.cylinder(0.13, 0.18, 4.45, m["bronze"], 8, at=(0.3, 0.28), name="anel")
    top = (0.3, 0.28, 4.62)
    for k in range(9):
        a = k * 2 * math.pi / 9
        tube("palma", [top, (0.3 + math.cos(a) * 0.35, 0.28 + math.sin(a) * 0.35, 4.85), (0.3 + math.cos(a) * 0.75, 0.28 + math.sin(a) * 0.75, 4.5)],
             lambda t: 0.07 - 0.05 * t, m["palha"], 4)
    for k, mat in enumerate(("pano_barro", "pano_indigo", "pano_ocre", "pano_verde")):
        a = -0.5 + k * 0.6
        box((0.1, 0.02, 1.3), (0.3 + math.cos(a) * 0.15, 0.28 + math.sin(a) * 0.15, 3.8), m[mat], "fita", (0.12 * math.sin(a), -0.12 * math.cos(a), a))
    span = 9.0
    def z_at(t):
        return 3.6 - 0.8 * math.sin(math.pi * t) - 0.5 * t
    rope([(0.3, 0.28 + span * i / 12, z_at(i / 12)) for i in range(13)], m, 0.025)
    flags = ("pano_barro", "pano_indigo", "pano_ocre", "pano_verde")
    for i in range(1, 18):
        t = i / 18
        M.frustum(0.2, 0.0, 0.5, z_at(t) - 0.51, m[flags[i % 4]], 3, "bandeirola", at=(0.3, 0.28 + span * t))
    box((0.45, 0.45, 0.45), (0.3, 0.28 + span, 0.22), m["pedra_clara"], "pe_ponta")
    box((0.52, 0.52, 0.08), (0.3, 0.28 + span, 0.48), m["stone"], "capa_ponta")
    post(0.3, 0.28 + span, 0.5, 2.7, m, "cedro", 0.07)
    tube("escora", [(0.3, 0.28 + span - 0.05, 2.2), (0.3, 0.28 + span + 0.7, 0.45)], 0.04, m["cedro"], 5)
    M.solid(base)
    return (0.0, 0.0)


def merc_balanca():
    """Balança de pratos de pé (no lugar do caixote): cavalete grosso de cedro, travessão de bronze, sacos ao lado."""
    m = mats()
    cx, cy = 0.35, 0.25
    for k in (-1, 1):
        tube("perna", [(cx - 0.35, cy + k * 0.32, 0.0), (cx, cy + k * 0.08, 1.5)], 0.075, m["cedro"], 6)
        tube("perna", [(cx + 0.35, cy + k * 0.32, 0.0), (cx, cy + k * 0.08, 1.5)], 0.075, m["cedro"], 6)
    box((0.12, 0.5, 0.1), (cx, cy, 0.55), m["beam"], "travessa")
    box((0.22, 0.3, 0.2), (cx, cy, 1.55), m["beam"], "cabeca")
    balance(cx, cy, 1.45, m, 1.4)
    sacks([(0.8, 0.6, 0.0)], m, 0.6)
    lying_sack(-0.05, 0.65, 0.0, m, 0.6)
    M.frustum(0.17, 0.21, 0.25, 0.0, m["palha"], 12, "cesto", at=(0.8, -0.2))
    M.frustum(0.18, 0.05, 0.14, 0.25, m["esp_ocre"], 12, "graos", at=(0.8, -0.2))
    for k, s in enumerate((0.11, 0.08, 0.06)):
        M.frustum(s, s * 0.7, s * 1.1, 0.0, m["stone_dark"], 8, "peso", at=(0.0 + k * 0.17, -0.25))
    return (0.0, 0.0)


def merc_jarros():
    """Jarros de água num cavalete de madeira (no lugar do barril), com concha."""
    m = mats()
    for (x, y) in ((0.0, 0.0), (0.55, 0.0)):
        for k in (-1, 1):
            box((0.05, 0.05, 0.5), (x + 0.27 * 0, y + k * 0.24, 0.25), m["post"], "pe_cavalete")
    box((0.95, 0.12, 0.06), (0.27, -0.24, 0.5), m["beam"], "travessa")
    box((0.95, 0.12, 0.06), (0.27, 0.24, 0.5), m["beam"], "travessa")
    for x in (0.02, 0.5):
        M.cylinder(0.2, 0.42, 0.42, m["clay"], 12, at=(x, 0.0), name="jarro")
        M.frustum(0.2, 0.08, 0.18, 0.84, m["clay"], 12, "ombro", at=(x, 0.0))
        M.cylinder(0.09, 0.06, 1.02, m["clay"], 10, at=(x, 0.0), name="boca")
        M.frustum(0.03, 0.2, 0.42, 0.0, m["clay"], 10, "pe_jarro", at=(x, 0.0))
    tube("concha", [(0.5, 0.0, 1.08), (0.62, 0.2, 0.9)], 0.02, m["wood"], 4)
    M.frustum(0.12, 0.16, 0.1, 0.0, m["clay"], 10, "bacia", at=(0.3, 0.42))
    return (0.0, 0.0)


def merc_cestos():
    """Cestos de especiarias em cone (no lugar do kit_cestos): ocre, vermelho, verde e sal."""
    m = mats()
    for (x, y, mat) in ((0.4, 0.3, "esp_ocre"), (0.85, 0.3, "esp_vermelha"), (0.45, 0.75, "esp_verde"), (0.95, 0.75, "sal")):
        M.frustum(0.19, 0.22, 0.22, 0.0, m["palha"], 12, "cesto", at=(x, y))
        M.frustum(0.2, 0.02, 0.3, 0.22, m[mat], 12, "cone", at=(x, y))
    tube("pa", [(0.62, 0.1, 0.05), (0.7, 0.5, 0.35)], 0.02, m["wood"], 4)
    box((0.12, 0.08, 0.03), (0.6, 0.06, 0.03), m["bronze"], "concha")
    box((1.2, 0.95, 0.02), (0.68, 0.52, 0.01), m["reed"], "esteira")
    return (0.0, 0.0)


def merc_tocha():
    """Lanterna da feira (no lugar do braseiro): poste com braço, tigela de bronze com chama e fitas."""
    m = mats()
    cx, cy = 0.5, 0.5
    box((0.36, 0.36, 0.2), (cx, cy, 0.1), m["pedra_clara"], "pe")
    M.cylinder(0.06, 2.3, 0.2, m["cedro"], 8, at=(cx, cy), name="poste")
    M.frustum(0.08, 0.2, 0.16, 2.5, m["bronze"], 10, "tigela", at=(cx, cy))
    M.frustum(0.12, 0.0, 0.3, 2.62, m["brasa"], 8, "chama", at=(cx, cy))
    M.frustum(0.06, 0.0, 0.18, 2.66, m["brasa_clara"], 8, "chama_miolo", at=(cx, cy))
    for k, mat in enumerate(("pano_ocre", "pano_indigo")):
        box((0.06, 0.02, 0.7), (cx - 0.06 + k * 0.12, cy - 0.07, 2.1), m[mat], "fita", (0.1, 0, 0.3 * k))
    box((0.5, 0.06, 0.05), (cx, cy, 2.2), m["beam"], "braco")
    return (0.0, 0.0)


def merc_tecidos():
    """Poste de tecidos (no lugar da coluna): trave com panos tingidos secando e uma vela de pano esticada no
    alto, do poste até a parede do depósito (Blender -y), com barriga para baixo, ondulada na largura e
    presa por cordas visíveis nas quatro pontas."""
    m = mats()
    cx, cy = 0.4, 0.4
    box((0.45, 0.45, 0.25), (cx, cy, 0.12), m["pedra_clara"], "pe")
    M.cylinder(0.08, 3.1, 0.25, m["cedro"], 8, at=(cx, cy), name="poste")
    tube("trave", [(cx - 0.75, cy, 3.0), (cx + 0.75, cy, 3.0)], 0.05, m["beam"], 6)
    for k, mat in enumerate(("pano_indigo", "pano_ocre", "pano_barro")):
        x = cx - 0.5 + k * 0.5
        box((0.42, 0.03, 1.2), (x, cy, 2.35), m[mat], "pano", (0.08 * (k - 1), 0.0, 0))
    L, W = 3.4, 1.6
    y_start, y_end = cy - 0.35, cy - 0.35 - L
    z_post, z_wall = 2.85, 3.05
    NX, NY = 4, 8
    def zf(u, v):  # u: ao longo (0..1), v: na largura (0..1)
        return z_post + (z_wall - z_post) * u - 0.45 * math.sin(math.pi * u) - 0.12 * math.sin(math.pi * v)
    xs = [cx - W / 2 + W * i / NX for i in range(NX + 1)]
    # Uma malha só (sem emendas que viram riscos no contorno): grade curva com espessura pequena.
    NX, NY = 8, 16
    verts, faces = [], []
    for side, dz in enumerate((0.0, -0.03)):
        for j in range(NY + 1):
            for i in range(NX + 1):
                u, v = j / NY, i / NX
                verts.append((cx - W / 2 + W * v, y_start + (y_end - y_start) * u, zf(u, v) + dz))
    def vid(side, i, j):
        return side * (NX + 1) * (NY + 1) + j * (NX + 1) + i
    for j in range(NY):
        for i in range(NX):
            faces.append((vid(0, i, j), vid(0, i + 1, j), vid(0, i + 1, j + 1), vid(0, i, j + 1)))
            faces.append((vid(1, i, j + 1), vid(1, i + 1, j + 1), vid(1, i + 1, j), vid(1, i, j)))
    mesh = bpy.data.meshes.new("vela")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(m["toldo_barro"])
    sail = bpy.data.objects.new("vela", mesh)
    bpy.context.scene.collection.objects.link(sail)
    # Bainha e cordas: das pontas do lado do poste até o alto do poste; do lado da parede até as argolas.
    for xe in (xs[0], xs[-1]):
        rope([(xe, y_start, zf(0, 0) + 0.02), (cx, cy, 3.25)], m, 0.022)
        rope([(xe, y_end, zf(1, 0) + 0.02), (xe, y_end - 0.35, z_wall + 0.25)], m, 0.022)
        box((0.06, 0.06, 0.06), (xe, y_end - 0.35, z_wall + 0.25), m["bronze"], "argola")
    tube("bainha", [(xs[0], y_start, zf(0, 0)), (xs[-1], y_start, zf(0, 0))], 0.03, m["rope"], 5)
    tube("bainha", [(xs[0], y_end, zf(1, 0)), (xs[-1], y_end, zf(1, 0))], 0.03, m["rope"], 5)
    M.frustum(0.2, 0.24, 0.28, 0.0, m["palha"], 12, "cesto_tinta", at=(cx + 0.35, cy - 0.45))
    M.frustum(0.2, 0.05, 0.04, 0.25, m["pano_indigo"], 12, "tinta", at=(cx + 0.35, cy - 0.45))
    sacks([(cx - 0.2, cy - 0.7, 0.0)], m, 0.5)
    return (0.0, 0.0)


def merc_portal():
    """Portal do Mercado (no lugar do arco): pilones grossos de arenito nas beiras da rua, lintel com cornija
    em gola, soleira gasta, restos de muro dos dois lados e o emblema grande do bairro (cesto e balança
    sobre disco azul-petróleo) no alto. A rua passa entre os pés (eixo x do modelo)."""
    m = mats()
    x = 0.67
    ya, yb = -2.05, 3.45          # pés nas beiras da rua (vão de ~4,6 m)
    PE = 1.0
    objs = []
    for y in (ya, yb):
        objs.append(M.battered((PE, PE, 3.1), 0.3, m["pedra_clara"], 0.06, at=(x, y), name="pilone"))
        box((PE + 0.25, PE + 0.25, 0.3), (x, y, 0.15), m["stone_dark"], "base")
        box((PE + 0.12, PE + 0.12, 0.16), (x, y, 3.42), m["stone"], "imposta")
        box((0.02, PE - 0.3, 0.16), (x - PE / 2 - 0.01, y, 2.6), m["blue"], "faixa")
        box((0.02, PE - 0.3, 0.06), (x - PE / 2 - 0.012, y, 2.76), m["gold"], "filete")
        box((0.02, PE - 0.2, 0.3), (x - PE / 2 - 0.01, y, 0.55), m["cinza"], "fuligem_pe")
    yc = (ya + yb) / 2
    span = (yb - ya) + PE
    LW = 0.55   # lintel fino: a laje de cima cobre pouco da rua
    box((LW, span, 0.42), (x, yc, 3.71), m["pedra_clara"], "lintel")
    box((LW + 0.02, span - 0.6, 0.12), (x - 0.01, yc, 3.66), m["blue"], "friso")
    for k in range(int(span / 0.35)):
        box((0.04, 0.12, 0.07), (x - LW / 2 - 0.02, ya - PE / 2 + 0.3 + k * 0.35, 3.66), m["gold"], "conta")
    for k, grow in enumerate((0.1, 0.2)):
        box((LW + grow, span + grow, 0.1), (x, yc, 3.97 + k * 0.1), m["stone"], "gola")
    box((LW + 0.3, span + 0.3, 0.07), (x, yc, 4.18), m["pedra_clara"], "capa")
    # Emblema: disco grande de pé sobre a capa, de frente para a rua (-X), com cesto e balança em relevo.
    disc = M.cylinder(0.62, 0.12, 0, m["blue"], 24, name="emblema")
    disc.rotation_euler = (0, math.pi / 2, 0)
    disc.location = (x, yc, 4.82)
    ring = M.cylinder(0.68, 0.08, 0, m["gold"], 24, name="aro")
    ring.rotation_euler = (0, math.pi / 2, 0)
    ring.location = (x + 0.03, yc, 4.82)
    box((0.06, 0.5, 0.36), (x - 0.08, yc, 4.59), m["palha"], "emblema_cesto")
    box((0.07, 0.58, 0.06), (x - 0.09, yc, 4.77), m["esp_ocre"], "borda_cesto")
    tube("emblema_travessao", [(x - 0.1, yc - 0.42, 5.12), (x - 0.1, yc + 0.42, 5.12)], 0.035, m["gold"], 5)
    box((0.06, 0.06, 0.3), (x - 0.1, yc, 5.02), m["gold"], "fiel")
    for k in (-1, 1):
        M.frustum(0.03, 0.14, 0.06, 4.87, m["gold"], 10, "prato", at=(x - 0.12, yc + k * 0.4))
    # Soleira gasta de lado a lado e restos de muro além dos pés.
    # Sem soleira: a rua do mapa passa por baixo do portal (a laje lisa destoava da rua).
    for (y0, y1, tops) in ((ya - PE / 2, ya - PE / 2 - 0.9, (1.6, 1.1)),  # encurtado: mantém a folga ao sul (sessão do mapa)
                           (yb + PE / 2, yb + PE / 2 + 1.8, (1.4, 1.5, 0.8, 0.5))):
        n = len(tops)
        for k, h in enumerate(tops):
            yy = y0 + (y1 - y0) * (k + 0.5) / n
            objs.append(box((0.62, abs(y1 - y0) / n + 0.02, h), (x, yy, h / 2), m["pedra_clara"], "toco"))
    for (yy, s_, rz) in ((ya - 1.75, 0.24, 1.2), (yb + 2.8, 0.3, 0.3), (yb + 1.3, 0.22, 0.8)):
        box((s_ * 1.6, s_, s_ * 0.8), (x - 0.55, yy, s_ * 0.4), m["pedra_clara"], "caido", (0.1, 0.18, rz))
    for y in (ya, yb):
        tube("fita", [(x - 0.52, y, 3.4), (x - 0.56, y + 0.08, 2.4)], 0.05, m["pano_barro"], 4)
    M.solid(*objs)
    return (0.0, 0.0)


def merc_casa(variant=0):
    """Casa de mercador do Mercado (as outras casas do bairro): sobrado de arenito com loja no térreo
    (vão largo com toldo de ocre queimado e mercadoria na porta), terraço com esteira e jarros."""
    m = mats()
    W, D, H = 2.4, 2.3, 2.0
    body = M.battered((W, D, H), 0.0, m["reboco_claro"], 0.05, at=(W / 2, D / 2), name="corpo")
    up = M.battered((1.3, 1.5, 1.2), H, m["reboco_ocre"], 0.04, at=(1.7, 1.5), name="andar")
    box((W + 0.08, D + 0.08, 0.34), (W / 2, D / 2, 0.17), m["pedra_clara"], "soco")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["pedra_clara"], "cornija")
    box((1.42, 1.62, 0.1), (1.7, 1.5, H + 1.22), m["pedra_clara"], "cornija_andar")
    beams_y(0.0, 0.1, W - 0.1, H - 0.1, m, 5)
    stains(m, W, D, H, 7)
    doorway(0.0, 0.96, 1.2, 1.4, m, double=False)
    awning(-0.8, 0.0, 0.2, 1.75, 1.85, 1.55, ("toldo_ocre", "toldo_azul")[variant], m)
    if variant == 1:
        # Panos tingidos pendurados do parapeito na face -Y.
        for k, mat in enumerate(("pano_barro", "pano_indigo", "pano_ocre", "pano_verde")):
            box((0.34, 0.03, 0.9), (0.35 + k * 0.5, -0.06, H - 0.45), m[mat], "pano_pendurado")
    for y in (0.25, 1.7):
        tube("mao_francesa", [(0.0, y, 1.35), (-0.7, y, 1.62)], 0.035, m["post"], 5)
    window_y(0.0, 1.6, 1.25, m)
    window_y(0.9, 1.4, H + 0.6, m, 0.26, 0.34)
    window_x(1.05, 1.3, H + 0.6, m, 0.26, 0.34)
    # Mercadoria na porta: cestos, um jarro grande e panos dobrados num banco.
    box((0.4, 0.9, 0.4), (-0.35, 1.9, 0.2), m["wood"], "banco")
    for k, mat in enumerate(("pano_indigo", "pano_barro", "pano_ocre")):
        box((0.36, 0.5, 0.07), (-0.35, 1.9, 0.44 + k * 0.07), m[mat], "pano_dobrado", (0, 0, 0.1 * k))
    for (x, y, mat) in ((-0.45, 0.15, "lentilha"), (-0.7, 0.5, "esp_vermelha")):
        M.frustum(0.16, 0.2, 0.2, 0.0, m["palha"], 12, "cesto", at=(x, y))
        M.frustum(0.18, 0.03, 0.15, 0.2, m[mat], 12, "monte", at=(x, y))
    anfora((0.4, -0.3), 0.0, m, 0.8)
    sacks([(1.0, -0.3, 0.0)], m, 0.5)
    # Terraço: esteira em varas e jarros.
    if variant == 0:
        for (x, y) in ((0.3, 0.3), (0.95, 0.3), (0.3, 0.75), (0.95, 0.75)):
            post(x, y, H, 0.9, m)
        box((0.85, 0.65, 0.04), (0.62, 0.52, H + 0.9), m["reed"], "esteira")
        anfora((0.5, 0.5), H + 0.05, m, 0.5)
        roof_clutter(m, ("alcapao", "jarros"), (0.1, 1.0, 1.0, 2.2), H)
    else:
        roof_clutter(m, ("roupa",), (0.1, 0.95, 0.15, 2.2), H)
        roof_clutter(m, ("esteiras",), (0.1, 2.3, 0.1, 0.7), H)
    M.solid(body, up)
    return (0.0, 0.0)


def merc_tapete():
    """Tapete de vendedor no chão: tapete vermelho listrado com cestos de grãos, jarros, panos dobrados e
    uma esteira de sombra em duas varas."""
    m = mats()
    box((1.7, 1.2, 0.02), (0.85, 0.6, 0.01), m["tapete"], "tapete")
    box((0.9, 1.0, 0.02), (1.95, 0.6, 0.01), m["tapete_azul"], "tapete2")
    for (x, y, mat) in ((0.35, 0.35, "lentilha"), (0.75, 0.3, "fava"), (0.4, 0.8, "esp_ocre"), (0.85, 0.85, "sal")):
        M.frustum(0.17, 0.21, 0.2, 0.02, m["palha"], 12, "cesto", at=(x, y))
        M.frustum(0.18, 0.03, 0.16, 0.22, m[mat], 12, "monte", at=(x, y))
    for (x, y, h) in ((1.4, 0.3, 0.7), (1.55, 0.75, 0.55), (2.1, 0.4, 0.6)):
        anfora((x, y), 0.02, m, h)
    for k, mat in enumerate(("pano_indigo", "pano_verde", "pano_barro", "pano_ocre")):
        box((0.42, 0.5, 0.08), (2.05, 0.85, 0.06 + k * 0.08), m[mat], "pano_dobrado", (0, 0, 0.12 * k))
    for y in (0.1, 1.1):
        post(1.75, y, 0.0, 1.7, m, r=0.04)
    awning(1.2, 2.3, 0.05, 1.15, 1.75, 1.6, "toldo_azul", m)
    return (0.0, 0.0)


def merc_sacos():
    """Sacos abertos de grãos e especiarias com a boca enrolada, pá de madeira e balancinha de mão."""
    m = mats()
    for (x, y, mat, h) in ((0.3, 0.3, "lentilha", 0.55), (0.75, 0.25, "fava", 0.5), (0.35, 0.8, "esp_vermelha", 0.45), (0.85, 0.75, "esp_ocre", 0.5), (1.25, 0.45, "sal", 0.45)):
        M.cylinder(0.21, h, 0.0, m["sack"], 10, at=(x, y), name="saco")
        M.cylinder(0.23, 0.08, h - 0.06, m["sack"], 10, at=(x, y), name="boca_enrolada")
        M.frustum(0.2, 0.04, 0.14, h, m[mat], 10, "monte", at=(x, y))
    tube("pa", [(0.55, 0.55, 0.62), (0.7, 0.4, 0.2)], 0.025, m["wood"], 4)
    balance(1.2, 0.95, 0.75, m, 0.5)
    tube("cabo_balanca", [(1.2, 0.95, 0.75), (1.2, 0.95, 0.95)], 0.012, m["rope_dark"], 4)
    return (0.0, 0.0)


def merc_jarros_chao():
    """Grupo de jarros grandes de barro no chão, dois deitados num aro de palha, com tampas de pano."""
    m = mats()
    for (x, y, h) in ((0.3, 0.3, 0.95), (0.8, 0.25, 0.8), (0.4, 0.8, 0.75), (0.95, 0.75, 0.9)):
        anfora((x, y), 0.0, m, h)
        M.cylinder(0.09, 0.04, h, m["pano_creme"], 8, at=(x, y), name="tampa")
    for k, y in enumerate((1.25, 1.55)):
        M.cylinder(0.18, 0.06, 0.0, m["palha"], 10, at=(0.55, y), name="aro")
        j = M.cylinder(0.17, 0.55, 0.0, m["clay"], 12, name="jarro_deitado")
        j.rotation_euler = (math.pi / 2, 0, 0.3)
        j.location = (0.55, y, 0.2)
    return (0.0, 0.0)


def totem_v3():
    """A torre de gravar (totem de arenito) com a textura nova, só para testar na imagem: a mesma forma de
    tools/blender/monumentos_3d2d/totem.py, com o arenito, o ouro e os sulcos trocados pelos materiais v3."""
    import totem
    totem.VEINS.clear()
    totem.build()
    m = mats()
    swap = {"arenito_escuro": m["stone_dark"], "arenito_monolito": T.blocos("monolito_v3", (0.42, 0.31, 0.17), block=(0.9, 0.5), mortar=0.02),
            "arenito": m["stone"], "ouro": m["gold"], "sulco": m["hole"], "areia": m["sack"]}
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        for slot in obj.material_slots:
            if slot.material is None:
                continue
            for key, mat in swap.items():
                if slot.material.name.startswith(key):
                    slot.material = mat
                    break
    return (0.0, 0.0)


# ------------------------------------------------------------------ Fornos do Bronze

def forn_forja():
    """Forja de Nakht: oficina de tijolo enegrecido, porta larga com brasa ao fundo na face -X, chaminé
    alta com fuligem, telheiro de tábuas sobre a bigorna de fora, placa de martelo sobre lingote."""
    m = mats()
    W, D, H = 2.4, 2.3, 2.0
    body = M.battered((W, D, H), 0.0, m["tijolo_fuligem"], 0.06, at=(W / 2, D / 2), name="corpo")
    box((W + 0.08, D + 0.08, 0.32), (W / 2, D / 2, 0.16), m["pedra_queimada"], "soco")
    box((W + 0.16, D + 0.16, 0.1), (W / 2, D / 2, H + 0.02), m["pedra_queimada"], "cornija")
    # Vão largo com o fogo da forja ao fundo.
    box((0.3, 1.1, 1.5), (0.2, 0.96, 0.85), m["hole"], "vao_porta")
    box((0.04, 0.8, 0.42), (0.03, 0.96, 0.3), m["brasa"], "fogo_forja")
    box((0.04, 0.44, 0.2), (0.02, 0.96, 0.24), m["brasa_clara"], "miolo")
    box((0.04, 1.0, 0.08), (0.02, 0.96, 0.08), m["carvao"], "soleira_carvao")
    for k in (-1, 1):
        box((0.18, 0.16, 1.62), (-0.03, 0.96 + k * 0.62, 0.81), m["pedra_queimada"], "ombreira")
    box((0.22, 1.5, 0.2), (-0.04, 0.96, 1.7), m["bronze"], "verga_bronze")
    box((0.02, 1.2, 0.5), (0.0, 0.96, 1.25), m["fuligem"], "fuligem_porta")
    # Placa: martelo cruzado sobre lingote, de bronze.
    box((0.04, 0.4, 0.14), (-0.08, 0.96, 2.0), m["limalha"], "placa_lingote")
    tube("placa_martelo", [(-0.1, 0.8, 1.88), (-0.1, 1.1, 2.18)], 0.03, m["wood"], 4)
    box((0.06, 0.16, 0.08), (-0.1, 1.12, 2.2), m["bronze"], "cabeca_martelo")
    window_y(0.0, 1.6, 1.3, m, 0.3, 0.28)
    box((0.4, 0.02, 0.7), (1.6, -0.01, 1.75), m["fuligem"], "fuligem_janela")
    # Chaminé de tijolo no canto de trás, alta, com fuligem no topo.
    ch = M.battered((0.7, 0.7, 2.9), H, m["tijolo_forno"], 0.08, at=(1.9, 1.8), name="chamine")
    box((0.56, 0.56, 0.5), (1.9, 1.8, H + 2.7), m["fuligem"], "topo_fuligem")
    box((0.44, 0.44, 0.06), (1.9, 1.8, H + 2.96), m["hole"], "boca_chamine")
    # Telhado: tábuas e pedras, foles de couro encostados.
    box((1.6, 1.4, 0.06), (0.95, 0.85, H + 0.08), m["lid"], "telhado", (0.05, 0, 0))
    for (x, y) in ((0.5, 0.4), (1.3, 1.2), (0.6, 1.3)):
        M.frustum(0.12, 0.08, 0.1, H + 0.12, m["stone_dark"], 6, "pedra", at=(x, y))
    # Na face -Y: tina de têmpera e barras de bronze encostadas.
    box((0.8, 0.4, 0.35), (1.1, -0.28, 0.17), m["pedra_queimada"], "tina")
    box((0.68, 0.3, 0.02), (1.1, -0.28, 0.34), m["agua"], "agua")
    for k in range(4):
        box((0.05, 0.05, 0.9), (1.75 + k * 0.1, -0.08, 0.45), m["limalha"] if k % 2 else m["bronze"], "barra", (0.25, 0, 0))
    M.solid(body, ch)
    return (0.0, 0.0)


def forn_casa():
    """Casa do fundidor (as outras casas dos Fornos): tijolo enegrecido, telheiro de tábuas sobre a porta,
    chaminé curta, sinal de lingote de bronze e lenha encostada. Base igual, cresce em altura (andar)."""
    m = mats()
    W, D, H = 2.4, 2.3, 2.3
    body = M.battered((W, D, H), 0.0, m["tijolo_fuligem"], 0.06, at=(W / 2, D / 2), name="corpo")
    up = M.battered((1.2, 1.3, 1.1), H, m["tijolo_fuligem"], 0.05, at=(1.75, 1.6), name="andar")
    box((W + 0.08, D + 0.08, 0.3), (W / 2, D / 2, 0.15), m["pedra_queimada"], "soco")
    box((W + 0.16, D + 0.16, 0.1), (W / 2, D / 2, H + 0.02), m["pedra_queimada"], "cornija")
    doorway(0.0, 0.96, 0.85, 1.5, m, double=False, lintel="stone_dark")
    box((0.05, 0.4, 1.42), (-0.01, 0.76, 0.85), m["wood"], "folha")
    awning(-0.7, 0.0, 0.35, 1.6, 1.95, 1.75, "lid", m)
    box((0.04, 0.4, 0.14), (-0.06, 1.9, 1.9), m["limalha"], "sinal_lingote")
    window_y(0.0, 1.5, 1.4, m, 0.3, 0.3)
    box((0.4, 0.02, 0.7), (1.5, -0.01, 1.95), m["fuligem"], "fuligem_janela")
    ch = M.battered((0.5, 0.5, 1.4), H + 1.1, m["tijolo_forno"], 0.06, at=(1.95, 1.95), name="chamine")
    box((0.42, 0.42, 0.35), (1.95, 1.95, H + 2.35), m["fuligem"], "topo_fuligem")
    for k in range(3):
        log = M.cylinder(0.1, 0.9, 0.0, m["lenha"], 7, name="tora")
        log.rotation_euler = (0, math.pi / 2, 0)
        log.location = (1.0 + k * 0.0, -0.18, 0.1 + k * 0.18)
    M.solid(body, up, ch)
    return (0.0, 0.0)


def _kiln(cx, cy, r, h, m, chimney=0.0, glow=True):
    """Forno em sino de tijolo, fuligem no alto, boca em arco para a frente (-X -Y) com brasa."""
    objs = []
    objs.append(M.frustum(r, r * 0.5, h, 0.0, m["tijolo_forno"], 16, "forno", at=(cx, cy)))
    M.frustum(r * 0.52, r * 0.32, h * 0.22, h * 0.9, m["fuligem"], 16, "fuligem", at=(cx, cy))
    M.cylinder(r * 1.05, 0.22, 0.0, m["pedra_queimada"], 16, at=(cx, cy), name="soco")
    a = math.radians(225)
    mx, my = cx + math.cos(a) * r * 0.92, cy + math.sin(a) * r * 0.92
    ox, oy = math.cos(a), math.sin(a)
    mouth = box((0.3, 0.55, 0.55), (mx, my, 0.52), m["hole"], "boca", (0, 0, a))
    box((0.06, 0.44, 0.26), (mx + ox * 0.13, my + oy * 0.13, 0.4), m["brasa"] if glow else m["carvao"], "brasa", (0, 0, a))
    if glow:
        box((0.05, 0.24, 0.12), (mx + ox * 0.16, my + oy * 0.16, 0.36), m["brasa_clara"], "miolo", (0, 0, a))
    box((0.16, 0.75, 0.12), (mx - 0.03, my - 0.03, 0.82), m["bronze"], "verga_boca", (0, 0, a))
    for k in (-1, 1):
        b = a + k * 0.38
        box((0.16, 0.14, 0.7), (cx + math.cos(b) * r * 0.96, cy + math.sin(b) * r * 0.96, 0.4), m["bronze"], "moldura", (0, 0, b))
    if chimney:
        objs.append(M.cylinder(r * 0.28, chimney, h, m["tijolo_forno"], 10, at=(cx, cy), name="chamine"))
        M.cylinder(r * 0.3, 0.35, h + chimney - 0.3, m["fuligem"], 10, at=(cx, cy), name="topo_fuligem")
    return objs


def forn_grande():
    """Grande forno de Nakht (marco): forno em sino alto com chaminé, boca de bronze em brasa, concha de
    fundir pendurada num braço, lingotes esfriando no peitoril, foles de couro ao lado."""
    m = mats()
    cx, cy, r = 1.1, 1.1, 0.95
    objs = _kiln(cx, cy, r, 2.7, m, chimney=1.55)
    for k in range(5):
        box((0.09, 0.03, 0.4), (cx + 0.2 - k * 0.12, cy - 0.35, 2.3 - k * 0.12), m["fuligem"], "escorrido")
    # Braço com a concha de fundir.
    tube("braco", [(cx - 0.45, cy + 0.45, 2.4), (cx - 1.2, cy - 0.3, 2.4)], 0.04, m["beam"], 5)
    rope([(cx - 1.15, cy - 0.25, 2.4), (cx - 1.15, cy - 0.25, 1.8)], m)
    M.frustum(0.14, 0.18, 0.16, 1.62, m["ferrugem"], 10, "concha", at=(cx - 1.15, cy - 0.25))
    tube("cabo_concha", [(cx - 1.15, cy - 0.25, 1.75), (cx - 1.5, cy - 0.5, 1.95)], 0.025, m["iron"], 4)
    # Peitoril de pedra com lingotes de couro-de-boi esfriando.
    box((0.4, 1.0, 0.55), (cx + 0.75, cy - 0.65, 0.27), m["pedra_queimada"], "peitoril", (0, 0, 0.5))
    for k in range(3):
        box((0.32, 0.22, 0.05), (cx + 0.62 + k * 0.12, cy - 0.9 + k * 0.22, 0.58 + k * 0.01), m["limalha"] if k != 1 else m["brasa"], "lingote", (0, 0, 0.5))
    # Foles de couro no chão, do lado esquerdo.
    for k in range(2):
        M.frustum(0.22, 0.14, 0.18, 0.0, m["couro"], 10, "fole", at=(cx - 0.9 + k * 0.15, cy + 0.65 + k * 0.32))
        tube("bico", [(cx - 0.9 + k * 0.15, cy + 0.65 + k * 0.32, 0.12), (cx - 0.55, cy + 0.5, 0.25)], 0.03, m["bronze"], 4)
    M.solid(*objs)
    return (0.0, 0.0)


def forn_menor():
    """Forno de fundição menor: sino baixo com cadinho em cima e potes de molde."""
    m = mats()
    cx, cy, r = 1.05, 1.05, 0.82
    objs = _kiln(cx, cy, r, 2.0, m, chimney=0.0)
    M.frustum(0.22, 0.28, 0.26, 2.0, m["ferrugem"], 10, "cadinho", at=(cx, cy))
    M.cylinder(0.2, 0.04, 2.24, m["brasa"], 10, at=(cx, cy), name="metal")
    for (x, y) in ((cx + 0.75, cy - 0.4), (cx + 0.55, cy - 0.75)):
        M.frustum(0.12, 0.15, 0.16, 0.0, m["clay"], 10, "molde", at=(x, y))
    M.solid(*objs)
    return (0.0, 0.0)


def forn_menor_b():
    """Forno de cozer moldes: sino mais largo, boca apagada com carvão, prateleira de moldes de pedra."""
    m = mats()
    cx, cy, r = 1.05, 1.05, 0.9
    objs = _kiln(cx, cy, r, 1.7, m, chimney=0.9, glow=False)
    box((0.3, 0.9, 0.5), (cx + 0.8, cy - 0.55, 0.25), m["pedra_queimada"], "prateleira", (0, 0, 0.5))
    for k in range(3):
        box((0.22, 0.16, 0.08), (cx + 0.7 + k * 0.1, cy - 0.85 + k * 0.2, 0.54), m["stone"], "molde", (0, 0, 0.5))
        box((0.12, 0.05, 0.02), (cx + 0.7 + k * 0.1, cy - 0.85 + k * 0.2, 0.59), m["hole"], "sulco", (0, 0, 0.5))
    M.solid(*objs)
    return (0.0, 0.0)


def forn_bigorna():
    """Bigorna grande de bronze num toco largo (forma clássica: cintura, mesa e chifre), martelo deitado e um
    lingote em brasa em cima; cavalete de ferramentas e balde de têmpera (base do kit_bigorna)."""
    m = mats()
    cx, cy = 0.45, 1.0
    M.cylinder(0.34, 0.5, 0.0, m["wood"], 12, at=(cx, cy), name="toco")
    M.cylinder(0.36, 0.05, 0.45, m["hoop"], 12, at=(cx, cy), name="aro")
    M.cylinder(0.5, 0.01, 0.0, m["limalha"], 14, at=(cx, cy), name="limalha")
    box((0.42, 0.34, 0.1), (cx, cy, 0.55), m["bronze"], "pe_bigorna")
    box((0.22, 0.2, 0.18), (cx, cy, 0.69), m["bronze"], "cintura")
    box((0.3, 0.75, 0.14), (cx, cy, 0.85), m["bronze"], "mesa")
    box((0.3, 0.75, 0.02), (cx, cy, 0.93), m["limalha"], "mesa_gasta")
    horn = M.frustum(0.1, 0.0, 0.36, 0.0, m["bronze"], 8, "chifre")
    horn.rotation_euler = (math.pi / 2, 0, 0)
    horn.location = (cx, cy - 0.37, 0.86)
    box((0.18, 0.3, 0.06), (cx, cy + 0.05, 0.97), m["brasa"], "lingote_brasa")
    box((0.1, 0.16, 0.03), (cx, cy + 0.05, 1.0), m["brasa_clara"], "miolo")
    tube("cabo_martelo", [(cx + 0.05, cy + 0.25, 0.95), (cx + 0.35, cy + 0.55, 0.62)], 0.03, m["wood"], 4)
    box((0.12, 0.2, 0.1), (cx + 0.03, cy + 0.22, 0.98), m["iron"], "cabeca_martelo")
    for y in (1.6, 2.15):
        box((0.07, 0.07, 1.0), (0.35, y, 0.5), m["post"], "pe")
    box((0.09, 0.7, 0.07), (0.35, 1.88, 0.98), m["beam"], "trave")
    for k in range(3):
        y = 1.65 + k * 0.2
        tube("cabo", [(0.31, y, 0.98), (0.25, y, 0.4)], 0.025, m["wood"], 4)
        box((0.07, 0.12, 0.09), (0.25, y, 0.38), m["iron"], "cabeca")
    M.cylinder(0.17, 0.32, 0.0, m["stave"], 10, at=(0.35, 0.45), name="balde")
    M.cylinder(0.15, 0.02, 0.32, m["carvao"], 10, at=(0.35, 0.45), name="agua")
    return (0.0, 0.0)


def forn_agua():
    """Talha e ânforas de água para têmpera numa bancada (no lugar do kit_anforas)."""
    m = mats()
    for x in (0.2, 1.5):
        for y in (0.3, 0.85):
            box((0.06, 0.06, 0.55), (x, y, 0.27), m["post"], "pe_estante")
    for y in (0.3, 0.85):
        box((1.4, 0.06, 0.06), (0.85, y, 0.5), m["beam"], "travessa")
    for k, x in enumerate((0.42, 0.85, 1.28)):
        anfora((x, 0.58), 0.0, m, 0.78 if k != 1 else 0.68)
    box((0.9, 0.35, 0.22), (0.7, 0.05, 0.11), m["pedra_queimada"], "cocho")
    box((0.78, 0.25, 0.02), (0.7, 0.05, 0.22), m["carvao"], "agua_escura")
    return (0.0, 0.0)


def forn_lenha():
    """Pilha grande de lenha escura e monte de carvão com cesto (no lugar do kit_lenha)."""
    m = mats()
    for row in range(4):
        for k in range(5 - row):
            log = M.cylinder(0.12, 1.15, 0.0, m["lenha"], 8, name="tora")
            log.rotation_euler = (math.pi / 2, 0, 0.0)
            log.location = (0.2 + k * 0.23 + row * 0.115, 1.15, 0.12 + row * 0.2)
    for x in (0.05, 1.3):
        box((0.07, 0.07, 0.95), (x, 0.55, 0.47), m["post"], "estaca")
    M.frustum(0.4, 0.05, 0.42, 0.0, m["carvao"], 10, "carvao", at=(1.3, -0.35))
    M.frustum(0.17, 0.21, 0.26, 0.0, m["palha"], 10, "cesto", at=(0.75, -0.4))
    M.frustum(0.18, 0.05, 0.12, 0.26, m["carvao"], 10, "carvao_cesto", at=(0.75, -0.4))
    M.cylinder(0.5, 0.01, 0.0, m["carvao"], 10, at=(1.1, -0.2), name="po_carvao")
    return (0.0, 0.0)


def forn_muro():
    """Muro de tijolo queimado partido (no lugar do muro; base x 0,09..0,86; y -0,56..1,53): fiadas de
    blocos com o topo desdentado, um rombo no meio, blocos soltos saindo das fiadas e tijolos caídos no pé."""
    import random
    m = mats()
    rnd = random.Random(11)
    objs = [box((0.62, 2.1, 0.22), (0.48, 0.48, 0.11), m["pedra_queimada"], "soco")]
    ys = [-0.5 + k * 0.42 for k in range(5)]
    tops = (1.35, 1.05, 0.55, 0.85, 1.2)
    for k, (y, top) in enumerate(zip(ys, tops)):
        z = 0.22
        course = 0
        while z < top:
            h = 0.2
            w = 0.42 + (0.04 if course % 2 else -0.04)
            out = 0.03 if rnd.random() < 0.2 else 0.0
            objs.append(box((0.5 + out, w - 0.02, h - 0.015), (0.48 - out / 2, y + 0.21 + (0.05 if course % 2 else 0), z + h / 2), m["tijolo_forno"], "bloco"))
            z += h
            course += 1
        # Bloco do topo meio solto, torto.
        box((0.46, 0.36, 0.18), (0.5, y + 0.2, top + 0.09), m["tijolo_forno"], "bloco_solto", (rnd.uniform(-0.15, 0.15), rnd.uniform(-0.1, 0.1), rnd.uniform(-0.2, 0.2)))
    for k in range(3):
        box((0.04, 0.08, rnd.uniform(0.3, 0.6)), (0.21, rnd.uniform(-0.3, 1.3), 0.9), m["fuligem"], "escorrido")
    # Tijolos e blocos caídos no pé, do lado à vista (-X), sob o rombo.
    for k, (x, y, s_, rz) in enumerate(((-0.15, 0.6, 0.24, 0.5), (-0.3, 0.95, 0.2, 1.1), (-0.05, 1.2, 0.18, 0.2), (-0.35, 0.4, 0.16, 0.9), (-0.2, 0.75, 0.15, 1.6))):
        box((s_ * 1.8, s_, s_ * 0.9), (x, y, s_ * 0.45 + (0.12 if k == 4 else 0)), m["tijolo_forno"], "caido", (0.15, 0.2 * (k % 2), rz))
    M.solid(*objs)
    return (0.0, 0.0)


def forn_braseiro():
    """Braseiro de forja num tripé de bronze, com brasas (no lugar do braseiro antigo)."""
    m = mats()
    cx, cy = 0.5, 0.5
    for a in (0.5, 2.6, 4.7):
        tube("perna", [(cx + math.cos(a) * 0.3, cy + math.sin(a) * 0.3, 0.0), (cx, cy, 0.85)], 0.035, m["bronze"], 5)
    M.frustum(0.14, 0.32, 0.22, 0.8, m["bronze"], 12, "tigela", at=(cx, cy))
    M.frustum(0.28, 0.1, 0.12, 1.0, m["carvao"], 12, "carvao", at=(cx, cy))
    M.frustum(0.22, 0.0, 0.34, 1.02, m["brasa"], 8, "chama", at=(cx, cy))
    M.frustum(0.11, 0.0, 0.22, 1.05, m["brasa_clara"], 8, "miolo", at=(cx, cy))
    M.cylinder(0.35, 0.01, 0.0, m["fuligem"], 12, at=(cx, cy), name="cinza")
    return (0.0, 0.0)


def forn_torre():
    """Torre de fumaça de tijolo nos cantos do pátio (no lugar das colunas): fuligem no alto e um gancho."""
    m = mats()
    t = M.battered((0.62, 0.62, 3.1), 0.0, m["tijolo_forno"], 0.08, at=(0.4, 0.4), name="torre")
    box((0.5, 0.5, 0.7), (0.4, 0.4, 2.8), m["fuligem"], "fuligem")
    box((0.4, 0.4, 0.06), (0.4, 0.4, 3.12), m["hole"], "boca")
    box((0.7, 0.7, 0.25), (0.4, 0.4, 0.12), m["pedra_queimada"], "soco")
    tube("gancho", [(0.08, 0.3, 1.8), (-0.12, 0.3, 1.8), (-0.12, 0.3, 1.6)], 0.025, m["iron"], 4)
    M.solid(t)
    return (0.0, 0.0)


def forn_caixa():
    """Caixote aberto com lingotes de bronze em couro-de-boi (no lugar do caixote)."""
    m = mats()
    box((0.9, 0.7, 0.45), (0.38, 0.25, 0.22), m["crate"], "caixote")
    for (sx, sy, x, y) in ((0.94, 0.06, 0.38, -0.1), (0.94, 0.06, 0.38, 0.6), (0.06, 0.74, -0.07, 0.25), (0.06, 0.74, 0.83, 0.25)):
        box((sx, sy, 0.08), (x, y, 0.45), m["frame"], "borda")
    for k in range(4):
        box((0.36, 0.24, 0.05), (0.2 + (k % 2) * 0.38, 0.1 + (k // 2) * 0.3, 0.47 + k * 0.02), m["limalha"] if k % 3 else m["bronze"], "lingote", (0, 0, 0.2 * k))
    box((0.4, 0.3, 0.05), (0.75, 0.85, 0.02), m["cobre_verde"], "lingote_chao", (0, 0, 0.4))
    return (0.0, 0.0)


def forn_escoria():
    """Monte de escória: torrões escuros vitrificados, ferrugem e pontos de bronze (no lugar dos escombros)."""
    m = mats()
    import random
    rnd = random.Random(5)
    for k in range(11):
        x, y = rnd.uniform(-0.15, 0.5), rnd.uniform(-0.2, 0.55)
        s = rnd.uniform(0.1, 0.2)
        mat = m["escoria"] if k % 3 else m["ferrugem"]
        M.frustum(s, s * 0.5, s * 0.8, 0.0 if k < 7 else 0.12, mat, 6, "escoria", at=(x, y))
    M.cylinder(0.45, 0.01, 0.0, m["carvao"], 10, at=(0.18, 0.18), name="po")
    box((0.12, 0.08, 0.04), (0.45, 0.0, 0.03), m["limalha"], "gota_bronze")
    return (0.0, 0.0)


def forn_tina():
    """Tina de pedra de têmpera (no lugar do barril)."""
    m = mats()
    M.cylinder(0.32, 0.45, 0.0, m["stave"], 12, at=(0.27, 0.17), name="tina")
    for z in (0.1, 0.36):
        M.cylinder(0.33, 0.05, z, m["hoop"], 12, at=(0.27, 0.17), name="aro")
    M.cylinder(0.28, 0.02, 0.42, m["carvao"], 12, at=(0.27, 0.17), name="agua_escura")
    tube("tenaz", [(0.1, 0.1, 0.46), (-0.15, -0.05, 0.1)], 0.02, m["iron"], 4)
    return (0.0, 0.0)



def forn_lenha_b():
    """Variação: monte de carvão coberto em parte por couro, duas fiadas curtas de toras e pá."""
    m = mats()
    M.frustum(0.75, 0.12, 0.6, 0.0, m["carvao"], 12, "monte_carvao", at=(0.8, 0.8))
    cov = box((0.9, 0.7, 0.03), (0.95, 1.0, 0.42), m["couro"], "couro", (0.55, 0.0, 0.4))
    for row in range(2):
        for k in range(3 - row):
            log = M.cylinder(0.11, 0.9, 0.0, m["lenha"], 8, name="tora")
            log.rotation_euler = (0, math.pi / 2, 0.0)
            log.location = (0.05, -0.1 + k * 0.22 + row * 0.11, 0.11 + row * 0.19)
    tube("pa", [(1.5, 0.2, 0.0), (1.35, 0.45, 0.9)], 0.025, m["wood"], 4)
    box((0.22, 0.04, 0.26), (1.52, 0.18, 0.12), m["iron"], "lamina_pa", (0.3, 0, 0.5))
    M.cylinder(0.6, 0.01, 0.0, m["carvao"], 12, at=(0.9, 0.5), name="po_carvao")
    return (0.0, 0.0)


def forn_lenha_c():
    """Variação: toras em pé encostadas (cone de secar), sacos de carvão amarrados e cesto."""
    m = mats()
    import random
    rnd = random.Random(5)
    cx, cy = 0.8, 0.9
    for k in range(9):
        a = k * 2 * math.pi / 9
        tube("tora_em_pe", [(cx + math.cos(a) * 0.5, cy + math.sin(a) * 0.5, 0.0), (cx + math.cos(a) * 0.08, cy + math.sin(a) * 0.08, 1.45 + rnd.uniform(-0.1, 0.1))], 0.07, m["lenha"], 6)
    rope([(cx - 0.2, cy - 0.2, 1.0), (cx + 0.2, cy - 0.2, 1.0)], m)
    for (x, y) in ((0.1, 0.0), (0.45, -0.15)):
        M.cylinder(0.2, 0.42, 0.0, m["sack"], 9, at=(x, y), name="saco_carvao")
        M.frustum(0.2, 0.05, 0.12, 0.42, m["carvao"], 9, "boca", at=(x, y))
    M.frustum(0.17, 0.21, 0.26, 0.0, m["palha"], 10, "cesto", at=(1.5, 0.1))
    return (0.0, 0.0)


def forn_agua_b():
    """Variação: estante de moldes de pedra (blocos com sulcos de lâmina e lingote) e uma ânfora."""
    m = mats()
    for x in (0.2, 1.5):
        for y in (0.3, 0.85):
            box((0.06, 0.06, 0.9), (x, y, 0.45), m["post"], "pe_estante")
    for z in (0.35, 0.8):
        box((1.4, 0.62, 0.05), (0.85, 0.58, z), m["beam"], "prateleira")
        for k, x in enumerate((0.45, 0.85, 1.25)):
            box((0.34, 0.5, 0.14), (x, 0.58, z + 0.095), m["pedra_queimada"], "molde")
            box((0.06, 0.36, 0.02), (x - 0.05 + 0.05 * (k % 2), 0.58, z + 0.17), m["carvao"], "sulco")
    anfora((1.85, 0.25), 0.0, m, 0.7)
    box((0.3, 0.12, 0.08), (0.6, 0.05, 0.04), m["bronze"], "lingote")
    return (0.0, 0.0)


def forn_agua_c():
    """Variação: tina grande de têmpera com aro, duas ânforas deitadas e a concha."""
    m = mats()
    M.cylinder(0.5, 0.6, 0.0, m["stave"], 14, at=(0.7, 0.7), name="tina")
    for z in (0.12, 0.48):
        M.cylinder(0.52, 0.05, z, m["hoop"], 14, at=(0.7, 0.7), name="aro")
    M.cylinder(0.46, 0.02, 0.57, m["carvao"], 14, at=(0.7, 0.7), name="agua")
    tube("concha", [(0.4, 0.5, 0.58), (0.2, 0.3, 0.95)], 0.02, m["wood"], 4)
    for (x, y, a) in ((1.45, 0.3, 0.4), (1.55, 0.85, -0.2)):
        j = M.cylinder(0.16, 0.55, 0.0, m["clay"], 12, name="anfora_deitada")
        j.rotation_euler = (math.pi / 2, 0, a)
        j.location = (x, y, 0.16)
    return (0.0, 0.0)


def forn_bigorna_b():
    """Variação: bigorna fria num toco baixo, martelo e tenaz no chão e um fole de couro ao lado."""
    m = mats()
    cx, cy = 0.5, 0.8
    M.cylinder(0.32, 0.38, 0.0, m["wood"], 12, at=(cx, cy), name="toco")
    M.cylinder(0.5, 0.01, 0.0, m["limalha"], 14, at=(cx, cy), name="limalha")
    box((0.4, 0.32, 0.1), (cx, cy, 0.43), m["bronze"], "pe_bigorna")
    box((0.2, 0.2, 0.16), (cx, cy, 0.56), m["bronze"], "cintura")
    box((0.3, 0.7, 0.13), (cx, cy, 0.7), m["bronze"], "mesa")
    horn = M.frustum(0.09, 0.0, 0.32, 0.0, m["bronze"], 8, "chifre")
    horn.rotation_euler = (math.pi / 2, 0, 0)
    horn.location = (cx, cy - 0.35, 0.71)
    tube("cabo_martelo", [(cx - 0.45, cy - 0.3, 0.04), (cx - 0.1, cy - 0.55, 0.04)], 0.03, m["wood"], 4)
    box((0.12, 0.18, 0.1), (cx - 0.47, cy - 0.28, 0.05), m["iron"], "cabeca_martelo")
    tube("tenaz", [(cx + 0.35, cy - 0.5, 0.03), (cx + 0.05, cy - 0.75, 0.03)], 0.015, m["iron"], 4)
    # Fole: duas tábuas e o couro sanfonado, bico de bronze para o forno.
    fx, fy = 1.35, 1.0
    box((0.5, 0.75, 0.04), (fx, fy, 0.08), m["wood"], "tabua")
    box((0.46, 0.7, 0.18), (fx, fy, 0.2), m["couro"], "couro_fole")
    box((0.5, 0.75, 0.04), (fx, fy, 0.32), m["wood"], "tabua")
    tube("bico", [(fx, fy - 0.4, 0.2), (fx, fy - 0.7, 0.18)], 0.04, m["bronze"], 6)
    tube("cabo_fole", [(fx, fy + 0.38, 0.34), (fx, fy + 0.6, 0.5)], 0.025, m["wood"], 4)
    return (0.0, 0.0)


# ---------------------------------------------------------------- Jardim Inundado (ficha 8.3: verde-oliva)

def jard_mats():
    m = mats()
    m.update({
        "laje_verde": T.blocos("laje_verde_b1", (0.26, 0.27, 0.13), block=(0.42, 0.3), mortar=0.06, joint=0.3),
        "pedra_musgo": T.blocos("pedra_musgo_b1", (0.34, 0.30, 0.17), block=(0.36, 0.22), mortar=0.05, joint=0.3),
        "folha": T.liso("folha_b1", (0.075, 0.11, 0.03), 0.7, 4.0),
        "folha_clara": T.liso("folha_clara_b1", (0.15, 0.20, 0.06), 0.75, 4.0),
        "papiro_umbela": T.liso("umbela_b1", (0.20, 0.25, 0.07), 0.8, 6.0),
        "caule": T.liso("caule_b1", (0.11, 0.16, 0.05), 0.85, 3.0),
        "lotus": T.liso("lotus_b1", (0.62, 0.22, 0.25), 0.85, 3.0),
        "lotus_azul": T.liso("lotus_azul_b1", (0.07, 0.14, 0.38), 0.85, 3.0),
        "flor_ocre": T.liso("flor_ocre_b1", (0.62, 0.40, 0.06), 0.85, 3.0),
        "uva": T.liso("uva_b1", (0.10, 0.03, 0.12), 0.8, 5.0),
        "lama": T.liso("lama_b1", (0.07, 0.065, 0.03), 0.8, 2.0),
        "terra": T.liso("terra_b1", (0.12, 0.08, 0.04), 0.8, 3.0),
        "agua_v": T.liso("agua_jardim_b1", (0.04, 0.12, 0.11), 0.9, 2.0),
        "espuma": T.liso("espuma_b1", (0.30, 0.42, 0.38), 0.9, 2.0),
    })
    return m


def tufo(cx, cy, cz, r, n, m, seed, mats=("folha", "folha_clara"), flat=0.6):
    """Folhagem: um monte de folhas pequenas giradas (lê como copa de pixel, não como bola lisa)."""
    import random
    rnd = random.Random(seed)
    for k in range(n):
        a, d = rnd.uniform(0, 2 * math.pi), r * math.sqrt(rnd.random())
        z = cz + rnd.uniform(-r, r) * flat
        s = rnd.uniform(0.09, 0.16)
        box((s * 1.6, s, 0.03), (cx + math.cos(a) * d, cy + math.sin(a) * d, z), m[rnd.choice(mats)], "folha",
            (rnd.uniform(-0.7, 0.7), rnd.uniform(-0.7, 0.7), rnd.uniform(0, math.pi)))


def papiro(x, y, z, h, m, seed, n=6):
    """Touceira de papiro: hastes finas e umbelas abertas em cone."""
    import random
    rnd = random.Random(seed)
    for k in range(n):
        a, d = rnd.uniform(0, 2 * math.pi), rnd.uniform(0.0, 0.09)
        hh = h * rnd.uniform(0.75, 1.05)
        tx, ty = x + math.cos(a) * (d + hh * 0.18), y + math.sin(a) * (d + hh * 0.18)
        tube("haste", [(x + math.cos(a) * d, y + math.sin(a) * d, z), (tx, ty, z + hh)], 0.014, m["caule"], 4)
        M.frustum(0.02, 0.15, 0.12, z + hh - 0.02, m["papiro_umbela"], 7, "umbela", at=(tx, ty))


def lotus(x, y, z, m, mat="lotus", s=1.0):
    M.cylinder(0.13 * s, 0.015, z, m["folha_clara"], 9, at=(x + 0.12 * s, y - 0.05 * s), name="folha_lotus")
    M.frustum(0.03 * s, 0.08 * s, 0.07 * s, z + 0.01, m[mat], 6, "lotus", at=(x, y))


def jard_fonte():
    """Marco do Jardim: fonte de duas bocas com lótus. Tanque quadrado de pedra com musgo, água turva com
    lótus, coluna com capitel de lótus e duas bocas de bronze despejando nos dois lados; jarra de rega no pé."""
    m = jard_mats()
    cx, cy, S = 1.15, 1.05, 1.55
    # Tanque: paredes baixas de pedra (o fundo é água).
    for (sx, sy, x, y) in ((S, 0.18, cx, cy - S / 2 + 0.09), (S, 0.18, cx, cy + S / 2 - 0.09),
                           (0.18, S, cx - S / 2 + 0.09, cy), (0.18, S, cx + S / 2 - 0.09, cy)):
        box((sx, sy, 0.42), (x, y, 0.21), m["pedra_musgo"], "borda")
        box((sx + 0.04, sy + 0.04, 0.06), (x, y, 0.45), m["laje_verde"], "beiral")
    box((S - 0.3, S - 0.3, 0.02), (cx, cy, 0.32), m["agua_v"], "agua")
    for (x, y, mat) in ((cx - 0.45, cy - 0.35, "lotus"), (cx + 0.4, cy - 0.45, "lotus_azul"), (cx - 0.35, cy + 0.42, "lotus"), (cx + 0.45, cy + 0.3, "lotus")):
        lotus(x, y, 0.33, m, mat)
    # Coluna central com capitel de lótus aberto.
    box((0.42, 0.42, 0.25), (cx, cy, 0.45), m["pedra_musgo"], "pe_coluna")
    M.cylinder(0.15, 1.45, 0.55, m["stone"], 10, at=(cx, cy), name="coluna")
    for k in range(8):
        a = k * math.pi / 4
        box((0.09, 0.2, 0.32), (cx + math.cos(a) * 0.17, cy + math.sin(a) * 0.17, 2.12), m["pedra_clara"], "petala", (0.35 * math.sin(a), -0.35 * math.cos(a), a))
    M.cylinder(0.24, 0.08, 2.28, m["stone"], 10, at=(cx, cy), name="abaco")
    lotus(cx, cy, 2.36, m, "lotus", 1.6)
    # Duas bocas de bronze, para -X e -Y (os lados que se veem), com o fio de água caindo.
    for (dx, dy) in ((-1, 0), (0, -1)):
        bx, by = cx + dx * 0.16, cy + dy * 0.16
        tube("boca", [(bx, by, 1.55), (bx + dx * 0.32, by + dy * 0.32, 1.5), (bx + dx * 0.4, by + dy * 0.4, 1.42)], 0.05, m["bronze"], 6)
        M.cylinder(0.07, 0.08, 1.48, m["gold"], 8, at=(bx + dx * 0.05, by + dy * 0.05), name="argola")
        tube("fio_agua", [(bx + dx * 0.42, by + dy * 0.42, 1.4), (bx + dx * 0.5, by + dy * 0.5, 0.9), (bx + dx * 0.53, by + dy * 0.53, 0.34)], 0.035, m["espuma"], 5)
        M.cylinder(0.12, 0.012, 0.335, m["espuma"], 8, at=(bx + dx * 0.53, by + dy * 0.53), name="respingo")
    # Musgo e papiro no canto de trás; jarra de rega no pé.
    papiro(cx + S / 2 - 0.15, cy + S / 2 - 0.15, 0.4, 0.9, m, 3, 5)
    anfora((cx - S / 2 - 0.25, cy - 0.3), 0.0, m, 0.55)
    return (0.0, 0.0)


def jard_shaduf():
    """Shaduf do jardineiro, parado: dois esteios de cedro com travessa, a vara comprida com o contrapeso de
    barro amarrado e o balde de couro pendurado sobre uma bacia de pedra com lama."""
    m = jard_mats()
    px, py = 1.5, 0.45
    for (dx, dy) in ((-0.18, 0.42), (0.18, -0.42)):
        box((0.16, 0.16, 2.1), (px + dx, py + dy, 1.05), m["cedro"], "esteio")
        box((0.3, 0.3, 0.14), (px + dx, py + dy, 0.07), m["pedra_musgo"], "sapata")
    tube("travessa", [(px - 0.18, py + 0.42, 2.0), (px + 0.18, py - 0.42, 2.0)], 0.06, m["cedro"], 6)
    # Vara em repouso: o contrapeso de barro desce atrás, a ponta do balde sobe na frente.
    back, front = (px + 1.75, py + 0.1, 1.05), (px - 1.65, py - 0.35, 3.05)
    tube("vara", [back, (px, py, 2.07), front], 0.045, m["wood"], 6)
    M.cylinder(0.26, 0.4, back[2] - 0.42, m["clay"], 10, at=(back[0], back[1]), name="contrapeso")
    rope([back, (back[0], back[1], back[2] - 0.05)], m)
    rope([front, (front[0], front[1], 0.75)], m)
    M.frustum(0.12, 0.16, 0.24, 0.52, m["couro"], 8, "balde", at=(front[0], front[1]))
    # Bacia de pedra com lama e água turva embaixo do balde.
    box((0.95, 0.95, 0.3), (front[0], front[1], 0.15), m["pedra_musgo"], "bacia")
    box((0.75, 0.75, 0.02), (front[0], front[1], 0.29), m["lama"], "lama")
    box((0.5, 0.5, 0.02), (front[0] + 0.05, front[1] + 0.05, 0.3), m["agua_v"], "agua")
    papiro(front[0] + 0.55, front[1] - 0.35, 0.0, 0.75, m, 11, 5)
    anfora((px + 0.6, py - 0.6), 0.0, m, 0.6)
    return (0.0, 0.0)


def jard_pergola():
    """Pérgula de vinha no lugar do arco: dois pilares de pedra com musgo (nos pés do arco antigo), vigas de
    cedro por cima, ripas atravessadas e a vinha caindo com cachos; passagem livre por baixo."""
    m = jard_mats()
    piers = ((0.6, 1.49), (0.7, 0.0))
    H = 2.35
    for (x, y) in piers:
        box((0.46, 0.46, 0.22), (x, y, 0.11), m["pedra_musgo"], "base_pilar")
        box((0.36, 0.36, H - 0.2), (x, y, 0.22 + (H - 0.2) / 2), m["pedra_musgo"], "pilar")
        box((0.46, 0.46, 0.1), (x, y, H + 0.05), m["laje_verde"], "capitel")
    # Duas vigas compridas ao longo da passagem e ripas por cima.
    for dx in (-0.12, 0.12):
        tube("viga", [(piers[0][0] + dx, piers[0][1] + 0.55, H + 0.16), (piers[1][0] + dx, piers[1][1] - 0.55, H + 0.16)], 0.07, m["cedro"], 6)
    for k in range(8):
        t = k / 7
        x = piers[0][0] + (piers[1][0] - piers[0][0]) * t
        y = piers[0][1] + 0.45 + (piers[1][1] - piers[0][1] - 0.9) * t
        box((1.25, 0.07, 0.06), (x, y, H + 0.27), m["wood"], "ripa")
    # Vinha: copa sobre as ripas e ramos caindo pelos lados e pelos pilares; cachos roxos.
    import random
    rnd = random.Random(7)
    for k in range(9):
        t = k / 8
        x = piers[0][0] + (piers[1][0] - piers[0][0]) * t
        y = piers[0][1] + 0.4 + (piers[1][1] - piers[0][1] - 0.8) * t
        tufo(x, y, H + 0.38, 0.45, 22, m, 100 + k, flat=0.25)
        if k % 2 == 0:
            for side in (-1, 1):
                tufo(x + side * 0.62, y, H - 0.1, 0.18, 8, m, 200 + k * 2 + side, flat=1.6)
        if rnd.random() < 0.6:
            sx = x + rnd.choice((-0.55, 0.55))
            for j in range(5):
                M.cylinder(0.045, 0.05, H - 0.28 - j * 0.06, m["uva"], 6, at=(sx + rnd.uniform(-0.04, 0.04), y + rnd.uniform(-0.04, 0.04)), name="uva")
    for (x, y) in piers:
        tube("ramo", [(x - 0.2, y - 0.2, 0.2), (x - 0.21, y - 0.15, 1.2), (x - 0.2, y - 0.2, H)], 0.03, m["caule"], 4)
        for z in (0.7, 1.3, 1.9):
            tufo(x - 0.22, y - 0.2, z, 0.14, 6, m, int(z * 10 + x * 100), flat=1.0)
    lotus_pot(piers[0][0] - 0.55, piers[0][1] + 0.2, m, 21)
    return (0.0, 0.0)


def lotus_pot(x, y, m, seed, h=0.5):
    """Vaso de barro com papiro."""
    M.frustum(0.2, 0.27, h, 0.0, m["clay"], 12, "vaso", at=(x, y))
    M.cylinder(0.28, 0.05, h, m["clay"], 12, at=(x, y), name="boca_vaso")
    M.cylinder(0.24, 0.02, h - 0.02, m["terra"], 12, at=(x, y), name="terra_vaso")
    papiro(x, y, h, 0.85, m, seed, 7)


def jard_lampiao():
    """Lamparina do jardim (no lugar do braseiro): marco de pedra com musgo e taça de bronze em lótus,
    com a chama baixa."""
    m = jard_mats()
    c = (0.5, 0.5)
    box((0.8, 0.8, 0.2), (c[0], c[1], 0.1), m["laje_verde"], "base")
    M.frustum(0.24, 0.17, 1.1, 0.2, m["pedra_musgo"], 4, "marco", at=c)
    box((0.42, 0.42, 0.1), (c[0], c[1], 1.35), m["pedra_clara"], "capitel")
    for k in range(6):
        a = k * math.pi / 3
        box((0.07, 0.13, 0.12), (c[0] + math.cos(a) * 0.15, c[1] + math.sin(a) * 0.15, 1.47), m["gold"], "petala", (0.5 * math.sin(a), -0.5 * math.cos(a), a))
    M.cylinder(0.13, 0.08, 1.4, m["gold"], 10, at=c, name="taca")
    M.frustum(0.11, 0.0, 0.4, 1.48, m["brasa"], 6, "chama", at=c)
    M.frustum(0.06, 0.0, 0.24, 1.49, m["brasa_clara"], 6, "chama_miolo", at=c)
    tufo(c[0] + 0.35, c[1] - 0.3, 0.25, 0.2, 10, m, 31, flat=0.8)
    return (0.0, 0.0)


def jard_estatua():
    """Íbis de Thoth sobre pedestal com musgo (a estátua do jardim), com lótus no pé."""
    m = jard_mats()
    c = (0.4, 0.4)
    box((0.75, 0.75, 0.18), (c[0], c[1], 0.09), m["laje_verde"], "base")
    box((0.56, 0.56, 0.75), (c[0], c[1], 0.555), m["pedra_musgo"], "pedestal")
    box((0.64, 0.64, 0.08), (c[0], c[1], 0.97), m["pedra_clara"], "tampo")
    # Corpo em gota, pescoço curvo e bico comprido para -X (para o jogador).
    b = M.cylinder(0.17, 0.42, 1.18, m["stone_dark"], 10, at=c, name="corpo")
    b.rotation_euler = (0, math.pi / 2 - 0.35, -0.35)
    b.location = (c[0] + 0.16, c[1] + 0.1, 1.3)
    b.scale = (1.0, 0.85, 1.0)
    tube("pescoco", [(c[0] - 0.05, c[1] - 0.03, 1.38), (c[0] - 0.12, c[1] - 0.06, 1.62), (c[0] - 0.05, c[1] - 0.03, 1.78)], 0.05, m["stone_dark"], 6)
    M.cylinder(0.075, 0.1, 1.75, m["stone_dark"], 8, at=(c[0] - 0.05, c[1] - 0.03), name="cabeca")
    tube("bico", [(c[0] - 0.1, c[1] - 0.05, 1.8), (c[0] - 0.32, c[1] - 0.16, 1.7), (c[0] - 0.42, c[1] - 0.22, 1.52)], 0.022, m["gold"], 4)
    for dy in (-0.07, 0.07):
        tube("perna", [(c[0] + 0.05, c[1] + dy, 1.01), (c[0] + 0.05, c[1] + dy, 1.2)], 0.022, m["stone_dark"], 4)
    for (x, y, mat) in ((c[0] - 0.38, c[1] - 0.25, "lotus"), (c[0] - 0.3, c[1] + 0.25, "lotus_azul"), (c[0] + 0.25, c[1] - 0.38, "flor_ocre")):
        tufo(x, y, 0.22, 0.12, 6, m, int(x * 100), flat=0.6)
        M.frustum(0.02, 0.07, 0.07, 0.3, m[mat], 6, "flor", at=(x, y))
    return (0.0, 0.0)


def jard_vasos():
    """Três vasos de barro com papiro, de alturas diferentes."""
    m = jard_mats()
    lotus_pot(0.35, 0.35, m, 41, 0.55)
    lotus_pot(0.85, 0.3, m, 42, 0.4)
    lotus_pot(0.45, 0.85, m, 43, 0.48)
    return (0.0, 0.0)


def jard_banco():
    """Banco de pedra com pés de leão gastos e musgo, com uma jarra de rega ao lado."""
    m = jard_mats()
    for y in (0.2, 1.3):
        box((0.38, 0.22, 0.42), (0.35, y, 0.21), m["pedra_musgo"], "pe_banco")
    box((0.5, 1.45, 0.12), (0.35, 0.75, 0.48), m["pedra_clara"], "tampo")
    tufo(0.12, 0.75, 0.05, 0.25, 10, m, 51, flat=0.3)
    anfora((0.9, 0.3), 0.0, m, 0.5)
    return (0.0, 0.0)


def jard_canteiro():
    """Canteiro comprido de pedra com terra, flores de lótus azul, ocre e capim (raso, sem colisão)."""
    m = jard_mats()
    L, W = 2.2, 0.7
    for (sx, sy, x, y) in ((L, 0.12, L / 2, 0.06), (L, 0.12, L / 2, W - 0.06), (0.12, W, 0.06, W / 2), (0.12, W, L - 0.06, W / 2)):
        box((sx, sy, 0.22), (x, y, 0.11), m["pedra_musgo"], "borda")
    box((L - 0.2, W - 0.2, 0.18), (L / 2, W / 2, 0.09), m["terra"], "terra")
    import random
    rnd = random.Random(61)
    for k in range(9):
        x = 0.2 + (L - 0.4) * (k + 0.5) / 9
        y = W / 2 + rnd.uniform(-0.12, 0.12)
        tufo(x, y, 0.3, 0.13, 7, m, 600 + k, flat=0.8)
        M.frustum(0.02, 0.06, 0.06, 0.38, m[rnd.choice(("lotus_azul", "flor_ocre", "lotus"))], 6, "flor", at=(x, y))
    return (0.0, 0.0)


def jard_jarras():
    """Jarras de rega: três ânforas, uma deitada, e um balde de couro."""
    m = jard_mats()
    for (x, y, h) in ((0.3, 0.3, 0.75), (0.75, 0.3, 0.6), (0.35, 0.75, 0.55)):
        anfora((x, y), 0.0, m, h)
    j = M.cylinder(0.15, 0.5, 0.0, m["clay"], 12, name="jarra_deitada")
    j.rotation_euler = (math.pi / 2, 0, 0.6)
    j.location = (0.85, 0.8, 0.15)
    M.frustum(0.11, 0.14, 0.22, 0.0, m["couro"], 8, "balde", at=(1.05, 0.35))
    box((0.5, 0.35, 0.02), (0.7, 0.55, 0.01), m["lama"], "molhado")
    return (0.0, 0.0)


def _touceira(m, seed, n, hmin, hmax, spread, mud=True):
    """Touceira de papiro: hastes finas verde-oliva, curvas para fora, umbelas verdes abertas em leque."""
    import random
    rnd = random.Random(seed)
    if mud:
        M.cylinder(0.42, 0.015, 0.0, m["lama"], 12, at=(0.5, 0.5), name="lama")
    for k in range(n):
        a = rnd.uniform(0, 2 * math.pi)
        d0 = rnd.uniform(0.0, 0.12)
        h = rnd.uniform(hmin, hmax)
        lean = spread * rnd.uniform(0.4, 1.0) * (h / hmax)
        x0, y0 = 0.5 + math.cos(a) * d0, 0.5 + math.sin(a) * d0
        xm, ym = x0 + math.cos(a) * lean * 0.35, y0 + math.sin(a) * lean * 0.35
        xt, yt = x0 + math.cos(a) * lean, y0 + math.sin(a) * lean
        tube("haste", [(x0, y0, 0.0), (xm, ym, h * 0.6), (xt, yt, h)], 0.016, m["caule"], 4)
        # Umbela: raios curtos em leque e um tufo claro no meio.
        for j in range(6):
            b = j * math.pi / 3 + rnd.uniform(-0.2, 0.2)
            tube("raio", [(xt, yt, h), (xt + math.cos(b) * 0.13, yt + math.sin(b) * 0.13, h + 0.06)], 0.012, m["papiro_umbela"], 3)
        M.frustum(0.03, 0.09, 0.07, h - 0.01, m["folha_clara"], 6, "umbela", at=(xt, yt))
    # Folhas baixas na base.
    tufo(0.5, 0.5, 0.12, 0.28, 14, m, seed + 1, flat=0.4)


def jard_papiro_a():
    """Touceira alta e aberta (9 hastes)."""
    _touceira(jard_mats(), 81, 9, 1.0, 1.7, 0.55)
    return (0.0, 0.0)


def jard_papiro_b():
    """Touceira baixa e cheia (11 hastes curtas)."""
    _touceira(jard_mats(), 82, 11, 0.55, 1.05, 0.45)
    return (0.0, 0.0)


def jard_papiro_c():
    """Touceira rala e torta, com junco cortado no pé."""
    m = jard_mats()
    _touceira(m, 83, 6, 0.8, 1.45, 0.75)
    for k in range(5):
        box((0.6, 0.03, 0.03), (0.75, 0.2 + k * 0.05, 0.03 + k * 0.012), m["papiro_umbela"], "junco_cortado", (0, 0, 0.2 + k * 0.08))
    return (0.0, 0.0)


def jard_lenha():
    """Lenha do jardim: toras empilhadas com casca e cerne (madeira com veio), estacas e duas jarras."""
    m = jard_mats()
    for row in range(3):
        for k in range(4 - row):
            log = M.cylinder(0.11, 1.0, 0.0, m["wood"], 8, name="tora")
            log.rotation_euler = (math.pi / 2, 0, 0.0)
            log.location = (0.2 + k * 0.22 + row * 0.11, 1.05, 0.11 + row * 0.19)
            M.cylinder(0.07, 0.012, 0.0, m["sack"], 8, at=(0.2 + k * 0.22 + row * 0.11, 0.05), name="cerne").rotation_euler = (math.pi / 2, 0, 0)
    for x in (0.03, 1.08):
        box((0.06, 0.06, 0.8), (x, 0.55, 0.4), m["post"], "estaca")
    anfora((1.45, 0.3), 0.0, m, 0.7)
    anfora((1.5, 0.8), 0.0, m, 0.55)
    tufo(1.3, -0.05, 0.05, 0.22, 8, m, 91, flat=0.4)
    return (0.0, 0.0)


# ---------------------------------------------------------------- Casas de fileira (lotes de 1 tile em volta dos bairros)
FILEIRA_TEMAS = {
    # corpo, andar, soco/cornija, cor do toldo ou telheiro por variação
    "merc": ("reboco_claro", "reboco_ocre", "pedra_clara", ("toldo_ocre", "toldo_barro", "pano_verde")),
    "forn": ("tijolo_fuligem", "tijolo_forno", "pedra_queimada", ("lid", "couro", "lid")),
    "jard": ("reboco_claro", "pedra_musgo", "pedra_musgo", ("folha", "toldo_ocre", "folha")),
    # Leva geral (casas de toldo azul do resto do mapa), com a paleta da região mais próxima.
    "sal": ("tijolo_sal", "reboco_sal", "pedra_clara", ("pano_creme", "toldo_barro", "pano_creme")),
    "carav": ("reboco_ocre", "reboco_claro", "pedra_clara", ("toldo_barro", "pano_indigo", "toldo_ocre")),
    "pedra": ("pedra_azul", "reboco_azul", "stone_dark", ("pano_indigo", "pano_creme", "pinta_azul_f")),
    "cais": ("reboco_claro", "madeira_cais", "stone", ("toldo_azul", "pano_creme", "toldo_azul")),
}


def fileira_mats(m):
    m.update({
        "tijolo_sal": T.blocos("tijolo_sal_b1", (0.62, 0.58, 0.50), block=(0.3, 0.14), mortar=0.05, joint=0.4),
        "reboco_sal": T.liso("reboco_sal_b1", (0.66, 0.63, 0.56), 0.85, 3.0),
        "pedra_azul": T.blocos("pedra_azul_b1", (0.30, 0.33, 0.34), block=(0.45, 0.26), mortar=0.04, joint=0.3),
        "reboco_azul": T.liso("reboco_azul_b1", (0.38, 0.41, 0.42), 0.85, 3.0),
        "pinta_azul_f": T.liso("pinta_azul_f_b1", (0.06, 0.17, 0.25), 0.8, 5.0),
        "madeira_cais": T.madeira("madeira_cais_b1", (0.30, 0.21, 0.13), along="x", across="z"),
        "rede": T.liso("rede_b1", (0.42, 0.36, 0.25), 0.6, 8.0),
        "sal_monte": T.liso("sal_b2", (0.80, 0.78, 0.72), 0.9, 3.0),
    })
    return m


def casa_fileira(tema, v):
    """Casa estreita de fileira (base de ~1 tile, como a casa antiga de toldo azul): porta na altura do Senu
    na face -X, telhado plano com vida, e três variações por bairro (telhado, cor e carga)."""
    m = fileira_mats(mats() if tema != "jard" else jard_mats())
    corpo, andar_mat, pedra, toldos = FILEIRA_TEMAS[tema]
    if tema == "merc" and v == 1:
        corpo, andar_mat = andar_mat, corpo
    W, D = 1.7, 1.7
    H = (2.3, 2.25, 2.35)[v]
    body = M.battered((W, D, H), 0.0, m[corpo], 0.04, at=(W / 2, D / 2), name="corpo")
    solids = [body]
    box((W + 0.06, D + 0.06, 0.3), (W / 2, D / 2, 0.15), m[pedra], "soco")
    box((W + 0.12, D + 0.12, 0.1), (W / 2, D / 2, H + 0.02), m[pedra], "cornija")
    stains(m, W, D, H, 11 + v)
    door_y = (1.05, 0.65, 1.0)[v]
    doorway(0.0, door_y, 0.62, 1.72, m, double=False, lintel="stone_dark" if tema == "forn" else "stone")
    box((0.05, 0.3, 1.64), (-0.01, door_y - 0.15, 0.92), m["wood"], "folha")
    window_y(0.0, 0.85 if v != 1 else 1.2, 1.55, m, 0.26, 0.3)
    window_x(0.0, 0.35 if v != 1 else 1.35, 1.95, m, 0.2, 0.26)
    # Telhado: parapeito baixo nas quatro bordas.
    for (sx, sy, x, y) in ((W, 0.08, W / 2, 0.04), (W, 0.08, W / 2, D - 0.04), (0.08, D, 0.04, D / 2), (0.08, D, W - 0.04, D / 2)):
        box((sx, sy, 0.22), (x, y, H + 0.18), m[pedra], "parapeito")
    if v == 0:
        # Malqaf: torre de vento com a boca para o norte e jarros.
        mq = M.battered((0.55, 0.5, 0.9), H, m[andar_mat], 0.03, at=(1.25, 1.3), name="malqaf")
        solids.append(mq)
        box((0.4, 0.06, 0.4), (1.25, 1.56, H + 0.62), m["hole"], "boca_vento")
        box((0.65, 0.6, 0.07), (1.25, 1.3, H + 0.94), m[pedra], "tampa_malqaf", (0.3, 0, 0))
        roof_clutter(m, ("jarros",), (0.15, 0.9, 0.15, 0.9), H)
    elif v == 1:
        # Segundo andar inteiro mais estreito, com telheiro em varas e roupa secando.
        up = M.battered((W - 0.25, D - 0.2, 1.15), H, m[andar_mat], 0.03, at=(W / 2 + 0.12, D / 2 + 0.1), name="andar")
        solids.append(up)
        H2 = H + 1.15
        box((W - 0.15, D - 0.1, 0.08), (W / 2 + 0.12, D / 2 + 0.1, H2 + 0.02), m[pedra], "cornija_andar")
        window_y(0.2, 0.75, H + 0.6, m, 0.24, 0.3)
        window_x(0.25, 0.95, H + 0.6, m, 0.24, 0.3)
        for (x, y) in ((0.4, 0.35), (1.5, 0.35)):
            post(x, y, H2, 0.85, m, r=0.035)
        awning(0.3, 1.6, 0.2, 1.1, H2 + 0.85, H2 + 0.75, toldos[1] if tema != "forn" else "reed", m, axis="y")
        roof_clutter(m, ("roupa",), (0.3, 1.0, 0.4, 1.6), H2)
    else:
        # Quartinho recuado no fundo do terraço e telheiro sobre a porta.
        up = M.battered((0.8, 0.9, 0.9), H, m[andar_mat], 0.03, at=(1.2, 1.15), name="quartinho")
        solids.append(up)
        box((0.9, 1.0, 0.07), (1.2, 1.15, H + 0.93), m[pedra], "cornija_quarto")
        window_x(0.8, 1.15, H + 0.5, m, 0.2, 0.26)
        awning(-0.55, 0.0, door_y - 0.5, door_y + 0.5, 2.15, 1.95, toldos[2], m)
        for y in (door_y - 0.45, door_y + 0.45):
            tube("mao_francesa", [(0.0, y, 1.75), (-0.5, y, 1.95)], 0.03, m["post"], 5)
        roof_clutter(m, ("esteiras",), (0.1, 0.75, 0.1, 1.55), H)
    if v == 0:
        awning(-0.5, 0.0, door_y - 0.45, door_y + 0.45, 2.15, 1.98, toldos[0], m)
    # Carga na porta, própria de cada bairro e diferente em cada variação.
    if tema == "merc":
        if v == 0:
            sacks([(-0.3, 0.25, 0.0)], m, 0.45)
            M.frustum(0.15, 0.19, 0.2, 0.0, m["palha"], 12, "cesto", at=(-0.35, 1.6))
            M.frustum(0.16, 0.03, 0.14, 0.2, m["lentilha"], 12, "monte", at=(-0.35, 1.6))
        elif v == 1:
            box((0.36, 0.7, 0.36), (-0.3, 1.3, 0.18), m["wood"], "banco")
            for k, mat in enumerate(("pano_indigo", "pano_ocre")):
                box((0.32, 0.45, 0.07), (-0.3, 1.3, 0.4 + k * 0.07), m[mat], "pano_dobrado", (0, 0, 0.15 * k))
            anfora((-0.25, 0.2), 0.0, m, 0.7)
        else:
            for (x, y, mat) in ((-0.3, 0.2, "esp_vermelha"), (-0.35, 0.55, "tamara")):
                M.frustum(0.15, 0.19, 0.2, 0.0, m["palha"], 12, "cesto", at=(x, y))
                M.frustum(0.16, 0.03, 0.14, 0.2, m[mat], 12, "monte", at=(x, y))
    elif tema == "forn":
        if v == 0:
            for k in range(3):
                log = M.cylinder(0.09, 0.8, 0.0, m["lenha"], 7, name="tora")
                log.rotation_euler = (math.pi / 2, 0, 0)
                log.location = (-0.15, 0.3 + k * 0.0, 0.09 + k * 0.16)
            box((0.04, 0.34, 0.12), (-0.06, door_y, 2.0), m["limalha"], "sinal_lingote")
        elif v == 1:
            for (x, y) in ((-0.25, 1.25), (-0.3, 1.6)):
                M.cylinder(0.17, 0.38, 0.0, m["sack"], 9, at=(x, y), name="saco_carvao")
                M.frustum(0.17, 0.04, 0.1, 0.38, m["carvao"], 9, "boca", at=(x, y))
            box((0.4, 0.04, 0.5), (0.9, -0.01, 2.0), m["fuligem"], "fuligem_janela")
        else:
            M.cylinder(0.2, 0.3, 0.0, m["stave"], 10, at=(-0.3, 0.3), name="balde")
            M.cylinder(0.18, 0.02, 0.3, m["carvao"], 10, at=(-0.3, 0.3), name="agua")
            box((0.25, 0.12, 0.07), (-0.3, 1.6, 0.04), m["bronze"], "lingote")
            box((0.25, 0.12, 0.07), (-0.28, 1.62, 0.11), m["bronze"], "lingote")
    elif tema == "sal":
        if v == 0:
            M.frustum(0.35, 0.05, 0.35, 0.0, m["sal_monte"], 10, "monte_sal", at=(-0.35, 0.35))
            tube("pa", [(-0.6, 0.6, 0.0), (-0.45, 0.4, 0.7)], 0.02, m["wood"], 4)
        elif v == 1:
            sacks([(-0.3, 1.3, 0.0), (-0.32, 1.62, 0.0)], m, 0.45)
        else:
            M.frustum(0.15, 0.19, 0.22, 0.0, m["palha"], 12, "cesto", at=(-0.3, 0.3))
            M.frustum(0.16, 0.04, 0.12, 0.22, m["sal_monte"], 12, "sal_cesto", at=(-0.3, 0.3))
    elif tema == "carav":
        if v == 0:
            for k in range(2):
                box((0.5, 0.35, 0.3), (-0.3, 0.3 + k * 0.05, 0.15 + k * 0.3), m["sack"], "fardo", (0, 0, 0.2 * k))
                rope([(-0.55, 0.3, 0.3 + k * 0.3), (-0.05, 0.3, 0.3 + k * 0.3)], m)
        elif v == 1:
            M.cylinder(0.2, 0.5, 0.0, m["clay"], 10, at=(-0.3, 1.4), name="bebedouro")
            box((0.08, 0.08, 1.0), (-0.45, 0.3, 0.5), m["post"], "estaca_burro")
        else:
            anfora((-0.3, 0.25), 0.0, m, 0.7)
            box((0.5, 0.4, 0.3), (-0.3, 0.75, 0.15), m["sack"], "fardo")
    elif tema == "pedra":
        if v == 0:
            box((0.5, 0.3, 0.45), (-0.3, 0.3, 0.22), m["wood"], "arca")
            box((0.52, 0.32, 0.05), (-0.3, 0.3, 0.47), m["bronze"], "tampa_arca")
        elif v == 1:
            box((0.25, 0.1, 0.7), (-0.15, 1.45, 0.35), m["stone"], "estela_pequena")
            M.cylinder(0.06, 0.08, 0.0, m["clay"], 8, at=(-0.3, 1.2), name="lamparina")
        else:
            M.frustum(0.15, 0.19, 0.22, 0.0, m["palha"], 12, "cesto_rolos", at=(-0.3, 0.3))
            for k in range(3):
                r = M.cylinder(0.035, 0.4, 0.0, m["papyrus"], 8, name="rolo")
                r.rotation_euler = (0.3 * (k - 1), 0.2, 0)
                r.location = (-0.3 + 0.05 * (k - 1), 0.3, 0.2)
    elif tema == "cais":
        if v == 0:
            for k in range(3):
                tube("remo", [(-0.05, 0.2 + k * 0.15, 0.0), (-0.12, 0.25 + k * 0.15, 1.6)], 0.022, m["wood"], 4)
        elif v == 1:
            box((0.03, 1.2, 0.8), (-0.06, 0.9, 1.4), m["rede"], "rede_secando")
            box((0.45, 0.35, 0.3), (-0.3, 0.3, 0.15), m["crate"], "caixa_peixe")
        else:
            roll = M.cylinder(0.12, 0.08, 0.0, m["rope"], 12, at=(-0.3, 0.35), name="rolo_corda")
            M.cylinder(0.12, 0.08, 0.08, m["rope"], 12, at=(-0.3, 0.35), name="rolo_corda")
            anfora((-0.3, 0.8), 0.0, m, 0.6)
    else:
        # Jardim: parreira subindo na parede, vasos e jarras de rega.
        for (y, h) in (((0.3, 1.9), (1.45, 1.6)) if v != 1 else ((0.25, 2.6),)):
            tube("tronco_vinha", [(-0.04, y, 0.0), (-0.05, y + 0.1, h * 0.6), (-0.05, y - 0.05, h)], 0.03, m["wood"], 4)
            for k in range(5):
                M.cylinder(0.13, 0.05, 0.0, m["folha" if k % 2 else "folha_clara"], 6, at=(-0.07, y + (k - 2) * 0.12), name="folha_parede").location.z = h * (0.45 + 0.12 * k)
        if v == 0:
            lotus_pot(-0.3, 0.2, m, 131)
        elif v == 1:
            anfora((-0.25, 1.35), 0.0, m, 0.65)
            anfora((-0.35, 1.65), 0.0, m, 0.5)
        else:
            tufo(-0.3, 0.3, 0.1, 0.35, 10, m, 121 + v, flat=0.4)
    M.solid(*solids)
    return (0.0, 0.0)


def _fileira(tema, v):
    # Base 1,22× (≈2,1 m, a largura da casa antiga no desenho) e altura 1×: a porta segue na altura do Senu.
    return escala(lambda: casa_fileira(tema, v), 1.22, 1.0)


# ---------------------------------------------------------------- Três Sinos, Escribas e Arquivo (bairros do norte)
def norte_mats():
    m = mats()
    m.update({
        "calcario": T.blocos("calcario_b2", (0.35, 0.31, 0.24), block=(0.5, 0.32), mortar=0.03, joint=0.25),
        "calcario_liso": T.liso("calcario_liso_b2", (0.37, 0.33, 0.25), 0.85, 3.0),
        "granito": T.liso("granito_b1", (0.17, 0.16, 0.16), 0.7, 6.0),
        "pedra_arquivo": T.blocos("pedra_arquivo_b1", (0.19, 0.21, 0.20), block=(0.42, 0.26), mortar=0.05, joint=0.35),
        "pinta_azul": T.liso("pinta_azul_b1", (0.05, 0.17, 0.26), 0.8, 5.0),
        "pinta_vermelha": T.liso("pinta_vermelha_b1", (0.42, 0.12, 0.05), 0.8, 5.0),
        "pinta_ocre": T.liso("pinta_ocre_b1", (0.58, 0.40, 0.10), 0.8, 5.0),
        "tinta": T.liso("tinta_b1", (0.03, 0.03, 0.03), 0.9, 2.0),
        "almofada": T.tecido("almofada_b1", (0.40, 0.14, 0.07), stripe=(0.55, 0.45, 0.25), period=0.12, folds=0.2),
        "veu": T.tecido("veu_b1", (0.48, 0.45, 0.38), folds=0.7),
        "pao": T.liso("pao_b1", (0.50, 0.30, 0.11), 0.8, 3.0),
    })
    return m


def glifos(face, x0, x1, z0, z1, m, cols=3, seed=1, mat="tinta", axis="y"):
    """Colunas de hieróglifos curtos (traços e quadrinhos) entalhados numa face plana."""
    import random
    rnd = random.Random(seed)
    for c in range(cols):
        u = x0 + (x1 - x0) * (c + 0.5) / cols
        z = z1 - 0.05
        while z > z0 + 0.05:
            h = rnd.choice((0.04, 0.06, 0.08))
            w = rnd.choice((0.05, 0.08, 0.1)) * (x1 - x0) / max(0.6, x1 - x0)
            if axis == "y":
                box((w, 0.015, h), (u, face - 0.008, z - h / 2), m[mat], "glifo")
            else:
                box((0.015, w, h), (face - 0.008, u, z - h / 2), m[mat], "glifo")
            z -= h + 0.035


def norte_estela(m, pedra, h=1.6, pintada=True, seed=3, w=0.7):
    """Estela de topo arredondado num soco, com registro pintado no alto e colunas de texto (face -Y)."""
    box((w + 0.3, 0.5, 0.18), (0.5, 0.5, 0.09), m[pedra], "soco")
    box((w, 0.22, h - 0.25), (0.5, 0.5, 0.18 + (h - 0.25) / 2), m["calcario_liso" if pedra != "pedra_arquivo" else "granito"], "estela")
    top = M.cylinder(w / 2, 0.22, 0.0, m["calcario_liso" if pedra != "pedra_arquivo" else "granito"], 14, name="topo")
    top.rotation_euler = (math.pi / 2, 0, 0)
    top.location = (0.5, 0.61, 0.18 + h - 0.25)
    if pintada:
        box((w - 0.1, 0.02, 0.16), (0.5, 0.385, h - 0.25), m["pinta_azul"], "registro")
        box((0.12, 0.02, 0.1), (0.5, 0.375, h - 0.25), m["pinta_ocre"], "disco_solar")
    glifos(0.39, 0.5 - w / 2 + 0.06, 0.5 + w / 2 - 0.06, 0.3, h - 0.38, m, 3, seed)


def sinos_esfinge(v=0):
    """Esfinge deitada: corpo de leão (garupa redonda, patas da frente estendidas, traseiras dobradas, cauda
    enrolada no flanco), nemes listrado com abas sobre o peito e rosto que se lê a 1x. Olha para -Y.
    v0: nariz gasto; v1: rachadura do lombo ao flanco. Pedestal de 0,85 × 1,8 m (escala 1,2 no registro)."""
    m = norte_mats()
    pedra = m["calcario_liso"]
    box((0.85, 1.8, 0.4), (0.45, 0.9, 0.2), m["calcario"], "pedestal")
    box((0.87, 1.82, 0.06), (0.45, 0.9, 0.33), m["pinta_azul"], "friso")
    elipse((0.5, 1.15, 0.48), (0.45, 1.05, 0.68), pedra, "corpo")
    elipse((0.56, 0.55, 0.52), (0.45, 1.48, 0.68), pedra, "garupa")
    elipse((0.5, 0.5, 0.62), (0.45, 0.62, 0.78), pedra, "peito")
    for x in (0.27, 0.63):
        # Traseira dobrada junto ao flanco e pata dianteira estendida para a frente.
        elipse((0.16, 0.5, 0.26), (x, 1.4, 0.55), pedra, "coxa")
        box((0.14, 0.55, 0.12), (x + (0.03 if x < 0.45 else -0.03), 0.3, 0.48), pedra, "pata")
        elipse((0.15, 0.14, 0.12), (x + (0.03 if x < 0.45 else -0.03), 0.04, 0.48), pedra, "garra")
    tube("cauda", [(0.72, 1.75, 0.5), (0.72, 1.45, 0.47), (0.71, 1.15, 0.5), (0.7, 1.02, 0.56)], 0.03, pedra, 5)
    # Nemes: pano sobre a cabeça e as duas abas caindo no peito, com listras pintadas.
    M.frustum(0.24, 0.17, 0.44, 1.06, m["pinta_azul"], 4, "nemes", at=(0.45, 0.68))
    for k in range(5):
        box((0.36, 0.3, 0.025), (0.45, 0.7, 1.1 + k * 0.075), m["pinta_ocre"], "listra_nemes")
    for x in (0.27, 0.63):
        box((0.09, 0.1, 0.38), (x, 0.42, 1.02), m["pinta_azul"], "aba")
        for k in range(3):
            box((0.095, 0.105, 0.025), (x, 0.42, 0.92 + k * 0.09), m["pinta_ocre"], "listra_aba")
    elipse((0.28, 0.22, 0.32), (0.45, 0.36, 1.25), pedra, "rosto")
    box((0.22, 0.02, 0.04), (0.45, 0.245, 1.3), m["tinta"], "olhos")
    box((0.12, 0.02, 0.025), (0.45, 0.25, 1.17), m["tinta"], "boca")
    box((0.07, 0.06, 0.16), (0.45, 0.28, 1.03), pedra, "barba")
    box((0.06, 0.04, 0.08), (0.45, 0.36, 1.48), m["pinta_ocre"], "ureu")
    if v == 0:
        box((0.07, 0.03, 0.07), (0.45, 0.25, 1.23), m["granito"], "nariz_gasto")
    else:
        box((0.06, 0.05, 0.08), (0.45, 0.24, 1.23), pedra, "nariz")
        box((0.02, 0.8, 0.22), (0.21, 1.2, 0.72), m["granito"], "rachadura")
        box((0.3, 0.02, 0.02), (0.35, 0.82, 0.92), m["granito"], "rachadura")
    return (0.0, 0.0)


def sinos_estela():
    m = norte_mats()
    norte_estela(m, "calcario", 1.8, True, 7)
    # Sininho de bronze pendurado num gancho (o sino é o emblema da praça).
    tube("gancho", [(0.5, 0.36, 1.32), (0.5, 0.25, 1.32), (0.5, 0.25, 1.22)], 0.012, m["bronze"], 4)
    M.frustum(0.05, 0.025, 0.08, 1.12, m["bronze"], 10, "sininho", at=(0.5, 0.25))
    for (x, y) in ((0.1, 0.2), (0.9, 0.25)):
        lotus_flor = M.frustum(0.05, 0.08, 0.06, 0.0, m["pinta_vermelha"], 6, "flor_oferta", at=(x, y))
    return (0.0, 0.0)


def sinos_oferenda(v=0):
    """Mesa de oferendas: v0 altar com pães, lótus e jarros; v1 braseiro de incenso com potes e esteira."""
    m = norte_mats()
    if v == 0:
        box((1.1, 0.7, 0.55), (0.6, 0.5, 0.275), m["calcario"], "altar")
        box((1.2, 0.8, 0.08), (0.6, 0.5, 0.59), m["calcario_liso"], "tampo")
        box((0.3, 0.12, 0.04), (0.6, 0.12, 0.6), m["calcario_liso"], "bica")
        for k, (x, y) in enumerate(((0.3, 0.4), (0.5, 0.6), (0.75, 0.35))):
            M.frustum(0.1, 0.06, 0.12, 0.63, m["pao"], 8, "pao", at=(x, y))
        anfora((0.95, 0.65), 0.63, m, 0.35)
        for (x, y) in ((0.2, 0.7), (0.4, 0.25)):
            M.frustum(0.03, 0.08, 0.1, 0.63, m["lotus"] if "lotus" in m else m["pinta_vermelha"], 6, "lotus", at=(x, y))
        box((0.06, 0.4, 0.02), (0.08, 0.5, 0.42), m["pinta_azul"], "faixa")
    else:
        box((1.3, 0.9, 0.02), (0.65, 0.5, 0.01), m["reed"], "esteira")
        M.cylinder(0.12, 0.45, 0.0, m["bronze"], 10, at=(0.5, 0.5), name="haste")
        M.frustum(0.12, 0.3, 0.18, 0.45, m["bronze"], 12, "bacia", at=(0.5, 0.5))
        M.frustum(0.26, 0.1, 0.06, 0.6, m["brasa"], 12, "brasa_incenso", at=(0.5, 0.5))
        for (x, y, h) in ((1.0, 0.3, 0.3), (1.1, 0.7, 0.25), (0.15, 0.8, 0.28)):
            anfora((x, y), 0.02, m, h)
    return (0.0, 0.0)


def sinos_braseiro():
    """Braseiro de bronze num tripé, com brasa e carvão (base pequena das tochas antigas)."""
    m = norte_mats()
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.4
        tube("perna", [(0.3 + math.cos(a) * 0.22, 0.3 + math.sin(a) * 0.22, 0.0), (0.3, 0.3, 0.75)], 0.025, m["bronze"], 4)
    M.frustum(0.12, 0.28, 0.18, 0.7, m["bronze"], 12, "bacia", at=(0.3, 0.3))
    M.frustum(0.26, 0.08, 0.08, 0.86, m["brasa"], 12, "brasa", at=(0.3, 0.3))
    M.frustum(0.1, 0.0, 0.08, 0.92, m["brasa_clara"], 8, "chama", at=(0.3, 0.3))
    # A laje redonda de antes saía escura e lia como sombra deslocada para a direita e para baixo (24/12): cada
    # perna termina numa sapata de bronze, e o contato fica no pé.
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.4
        M.cylinder(0.045, 0.03, 0.0, m["bronze"], 8, at=(0.3 + math.cos(a) * 0.22, 0.3 + math.sin(a) * 0.22), name="sapata")
    return (0.0, 0.0)


def sinos_braseiro_b():
    """Braseiro de bronze numa base quadrada de pedra com friso pintado (variação do tripé)."""
    m = norte_mats()
    box((0.42, 0.42, 0.5), (0.3, 0.3, 0.25), m["calcario"], "base")
    box((0.46, 0.46, 0.06), (0.3, 0.3, 0.42), m["pinta_azul"], "friso")
    box((0.5, 0.5, 0.08), (0.3, 0.3, 0.54), m["calcario_liso"], "tampo")
    M.frustum(0.14, 0.27, 0.2, 0.58, m["bronze"], 12, "bacia", at=(0.3, 0.3))
    M.frustum(0.25, 0.08, 0.08, 0.78, m["brasa"], 12, "brasa", at=(0.3, 0.3))
    M.frustum(0.1, 0.0, 0.1, 0.84, m["brasa_clara"], 8, "chama", at=(0.3, 0.3))
    return (0.0, 0.0)


def escr_escriba(v=0):
    """Estátua do escriba sentado de pernas cruzadas com o papiro aberto no colo, num pedestal com texto.
    v1: peruca listrada e saiote pintado, papiro enrolado na mão."""
    m = norte_mats()
    box((0.62, 0.62, 0.35), (0.3, 0.3, 0.175), m["calcario"], "pedestal")
    glifos(-0.012, 0.1, 0.5, 0.06, 0.3, m, 3, 13 + v, mat="tinta", axis="y")
    pele = m["pinta_ocre"]
    box((0.5, 0.42, 0.14), (0.3, 0.33, 0.42), m["calcario_liso"], "pernas")
    box((0.3, 0.24, 0.34), (0.3, 0.36, 0.66), pele, "tronco")
    box((0.5, 0.2, 0.08), (0.3, 0.26, 0.5), m["calcario_liso"], "saiote")
    if v:
        box((0.5, 0.2, 0.03), (0.3, 0.255, 0.55), m["pinta_azul"], "faixa_saiote")
    for x in (0.14, 0.46):
        box((0.07, 0.2, 0.07), (x, 0.28, 0.6), pele, "braco")
    if v == 0:
        box((0.3, 0.16, 0.012), (0.3, 0.22, 0.56), m["papiro"] if "papiro" in m else m["calcario_liso"], "papiro_aberto")
    else:
        M.cylinder(0.035, 0.3, 0.0, m["calcario_liso"], 8, name="papiro_rolo")
        rolo = bpy.context.object
        rolo.rotation_euler = (0, math.pi / 2, 0)
        rolo.location = (0.15, 0.22, 0.58)
    box((0.18, 0.18, 0.2), (0.3, 0.37, 0.93), pele, "cabeca")
    box((0.22, 0.22, 0.14), (0.3, 0.39, 0.99), m["pinta_azul" if v else "tinta"], "peruca")
    box((0.12, 0.015, 0.025), (0.3, 0.275, 0.94), m["tinta"], "olhos")
    return (0.0, 0.0)


NOTAS = {"lua": (0.25, 1.85), "sol": (0.3, 2.0), "estrela": (0.35, 2.15)}
POSTES = (-0.55, 1.25)


def lathe(profile, at, mat, name, seg=18):
    """Sólido de revolução: perfil [(raio, z)] de cima para baixo, girado em volta do eixo z em `at`."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        ring = []
        for k in range(seg):
            a_ = 2 * math.pi * k / seg
            ring.append(bm.verts.new((at[0] + math.cos(a_) * r, at[1] + math.sin(a_) * r, z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def sinos_trave(nota):
    """Trave do sino do puzzle: dois pés de cedro em sapatas de pedra, bem afastados para o sino balançar
    com folga, e a verga com friso. A colisão continua a do objeto (só desenho aqui)."""
    m = norte_mats()
    r, H = NOTAS[nota]
    for y in POSTES:
        box((0.26, 0.26, 0.2), (0.32, y, 0.1), m["calcario"], "sapata")
        post(0.32, y, 0.2, H - 0.2, m, r=0.06)
        tube("mao_francesa", [(0.32, y, H - 0.4), (0.32, y + (0.25 if y < 0 else -0.25), H - 0.08)], 0.03, m["wood"], 4)
    L = POSTES[1] - POSTES[0] + 0.3
    box((0.14, L, 0.14), (0.32, 0.35, H), m["beam"], "verga")
    box((0.15, L - 0.16, 0.05), (0.32, 0.35, H + 0.09), m["pinta_azul"], "friso")
    for y in (POSTES[0] - 0.12, POSTES[1] + 0.12):
        box((0.16, 0.08, 0.2), (0.32, y, H + 0.06), m["pinta_ocre"], "ponta")
    tube("argola", [(0.32, 0.35, H - 0.07), (0.32, 0.35, H - 0.17)], 0.02, m["iron"], 4)
    return (0.0, 0.0)


def sinos_sino(nota):
    """Sino de bronze (só ele, para o jogo girar em volta da argola): alça presa à trave, ombro arredondado e
    estreito, corpo que abre para baixo e lábio alargado na boca; brilho vertical e pátina verde nas dobras."""
    m = norte_mats()
    bronze = T.bronze("bronze_sino_v2", (0.52, 0.32, 0.11), (0.18, 0.40, 0.31))
    claro = T.liso("bronze_brilho_v1", (0.86, 0.66, 0.34), 0.6, 3.0)
    r, H = NOTAS[nota]
    top = H - 0.2
    h = 2.3 * r
    x0, y0 = 0.32, 0.35
    prof = [(0.0, top), (0.38, top), (0.52, top - 0.025), (0.6, top - 0.08), (0.63, top - 0.18), (0.63, top - 0.35),
            (0.66, top - 0.55), (0.74, top - 0.72), (0.88, top - 0.86), (1.02, top - 0.95), (1.08, top - 1.0), (0.9, top - 1.0)]
    lathe([(rr * r, top - (top - z) * h) for (rr, z) in prof], (x0, y0), bronze, "corpo_sino")
    # Alça (coroa) em arco preso à argola da trave.
    tube("alca", [(x0, y0 - 0.07, top), (x0, y0 - 0.06, top + 0.06), (x0, y0, top + 0.09), (x0, y0 + 0.06, top + 0.06), (x0, y0 + 0.07, top)], 0.022, bronze, 5)
    # Interior escuro na boca e o badalo aparecendo embaixo.
    M.cylinder(r * 0.86, 0.01, top - h + 0.005, m["hole"], 16, at=(x0, y0), name="boca")
    tube("badalo", [(x0, y0, top - h * 0.4), (x0, y0, top - h - 0.1)], 0.02, m["iron"], 4)
    elipse((0.08, 0.08, 0.1), (x0, y0, top - h - 0.1), m["iron"], "bola_badalo", seg=8)
    # Cintas na boca e no ombro; brilho vertical do lado da câmera.
    lathe([(r * 1.09, top - h * 0.97), (r * 1.1, top - h * 0.9), (r * 0.98, top - h * 0.9)], (x0, y0), claro, "cinta_boca")
    lathe([(r * 0.64, top - h * 0.24), (r * 0.65, top - h * 0.2), (r * 0.62, top - h * 0.2)], (x0, y0), claro, "cinta_ombro")
    a_ = math.radians(225)
    for (t0, t1, rr) in ((0.12, 0.5, 0.66), (0.5, 0.85, 0.72)):
        tube("brilho", [(x0 + math.cos(a_) * rr * r, y0 + math.sin(a_) * rr * r, top - h * t0),
                        (x0 + math.cos(a_) * (rr + 0.2) * r, y0 + math.sin(a_) * (rr + 0.2) * r, top - h * t1)], 0.012, claro, 4)
    return (0.0, 0.0)


def sinos_estandarte():
    """Estandarte: mastro de cedro com pano azul e vermelho e o sino gravado em ouro, num soco de pedra."""
    m = norte_mats()
    box((0.5, 0.5, 0.3), (0.3, 0.3, 0.15), m["calcario"], "soco")
    box((0.54, 0.54, 0.05), (0.3, 0.3, 0.32), m["pinta_azul"], "friso")
    post(0.3, 0.3, 0.3, 3.2, m, mat="cedro" if "cedro" in m else "post", r=0.05)
    M.frustum(0.08, 0.0, 0.25, 3.5, m["bronze"], 6, "ponta", at=(0.3, 0.3))
    tube("verga", [(0.3, 0.3, 3.2), (0.3, -0.45, 3.2)], 0.025, m["wood"], 4)
    box((0.03, 0.7, 1.3), (0.32, -0.08, 2.5), m["pinta_azul"], "pano")
    box((0.035, 0.7, 0.18), (0.33, -0.08, 1.9), m["pinta_vermelha"], "barra")
    M.frustum(0.12, 0.06, 0.2, 2.45, m["pinta_ocre"], 8, "sino_bordado", at=(0.35, -0.08))
    return (0.0, 0.0)


def sinos_estatua():
    """Estátua-cubo de sacerdote sentado com os joelhos no peito, texto na frente, num pedestal."""
    m = norte_mats()
    box((0.6, 0.6, 0.35), (0.3, 0.3, 0.175), m["calcario"], "pedestal")
    box((0.45, 0.42, 0.6), (0.3, 0.32, 0.65), m["calcario_liso"], "cubo")
    glifos(0.1, 0.12, 0.48, 0.4, 0.9, m, 2, 71)
    box((0.22, 0.22, 0.22), (0.3, 0.38, 1.06), m["calcario_liso"], "cabeca")
    box((0.26, 0.26, 0.08), (0.3, 0.4, 1.2), m["pinta_azul"], "peruca")
    for (x, y) in ((0.05, 0.05), (0.58, 0.05)):
        M.frustum(0.04, 0.07, 0.08, 0.35, m["pinta_vermelha"], 6, "flor_oferta", at=(x, y))
    return (0.0, 0.0)


def sinos_portico():
    """Marco da Praça dos Três Sinos: pórtico de dois pilares sobre o muro norte, com lintel pintado,
    três sinos de bronze pendurados (só enfeite; os sinos do jogo são outros) e estandartes nas pontas."""
    m = norte_mats()
    for y in (0.0, 2.6):
        box((0.55, 0.55, 3.0), (0.3, y + 0.27, 1.5), m["calcario"], "pilar")
        box((0.65, 0.65, 0.18), (0.3, y + 0.27, 3.05), m["calcario_liso"], "capitel")
        box((0.57, 0.57, 0.12), (0.3, y + 0.27, 0.06), m["granito"], "base")
    box((0.6, 3.4, 0.4), (0.3, 1.57, 3.35), m["calcario_liso"], "lintel")
    box((0.62, 3.2, 0.12), (0.3, 1.57, 3.3), m["pinta_azul"], "friso")
    box((0.63, 0.5, 0.25), (0.3, 1.57, 3.35), m["pinta_ocre"], "disco_alado")
    for k, y in enumerate((0.95, 1.57, 2.2)):
        tube("corrente", [(0.3, y, 3.15), (0.3, y, 2.6 - 0.1 * (k % 2))], 0.012, m["iron"], 3)
        M.frustum(0.12, 0.06, 0.28, 2.32 - 0.1 * (k % 2), m["bronze"], 12, "sino", at=(0.3, y))
        M.cylinder(0.13, 0.03, 2.3 - 0.1 * (k % 2), m["bronze"], 12, at=(0.3, y), name="boca_sino")
    for y in (-0.2, 3.35):
        post(0.3, y, 0.0, 3.9, m, r=0.04)
        box((0.03, 0.45, 1.0), (0.32, y + (0.25 if y < 0 else -0.25), 3.25), m["pinta_vermelha"], "estandarte")
    return (0.0, 0.0)


# ------------------------------------------------------------------ Marcos grandes
# A mesma forma, base, porta e colisão dos monumentos de tools/blender/monumentos_3d2d (o jogo mantém as
# bases antigas), com a textura aprovada no lugar das cores chapadas, sem areia pintada no pé, e os
# tampos azul-esverdeados que pareciam buracos trocados por cornija de pedra com friso pintado.

def _trocar_mats(m, extra=None):
    # Blocos maiores e tom mais quente que o das casas: na escala do monumento o bloco miúdo virava ruído.
    pedra = T.blocos("arenito_marco_v1", (0.48, 0.35, 0.19), block=(0.9, 0.45), mortar=0.03, joint=0.2)
    pedra_esc = T.blocos("arenito_marco_esc_v1", (0.40, 0.29, 0.16), block=(1.1, 0.3), mortar=0.03)
    m["granito_marco"] = T.liso("granito_marco_v1", (0.34, 0.22, 0.18), 0.85, 6.0)
    m["cornija_marco"] = T.liso("cornija_marco_v1", (0.52, 0.40, 0.24), 0.85, 5.0)
    troca = {"arenito_escuro": pedra_esc, "arenito": pedra, "vao": m["hole"], "ouro": m["gold"],
             "madeira": m["wood"], "bronze": m["bronze"], "fogo": m["brasa_clara"], "granito": m["granito_marco"],
             "pano": m["pinta_vermelha"], "pintura": m["cornija_marco"]}
    troca.update(extra or {})
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        if obj.name.startswith("duna"):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        for slot in obj.material_slots:
            if slot.material is None:
                continue
            for key, mat in troca.items():
                if slot.material.name.startswith(key):
                    slot.material = mat
                    break


def marco_templo():
    """Templo do Arquivo: pilones com cornija de pedra e friso, terraços de verdade no alto (parapeito,
    escada de acesso, braseiro e jarros) e o salão com teto em terraço."""
    m = norte_mats()
    ext = M.templo()
    _trocar_mats(m)
    D, W = ext
    x0 = -D / 2 + 1.5
    for side in (-1, 1):
        y = side * ((W - 2 * 3.1) / 2 + 3.1 / 2)
        # Friso pintado logo abaixo da cornija (a cor fica numa faixa, não no tampo inteiro).
        box((2.16, 3.1 - 0.42, 0.22), (x0, y, 8.35), m["pinta_azul"], "friso")
        box((2.18, 3.1 - 0.4, 0.06), (x0, y, 8.22), m["pinta_ocre"], "filete")
        # Terraço: parapeito em volta do tampo, com o piso de lajes.
        top = 9.05
        box((1.9, 2.4, 0.06), (x0, y, top), m["stone_dark"], "piso_terraco")
        for dx in (-0.92, 0.92):
            box((0.12, 2.5, 0.35), (x0 + dx, y, top + 0.17), m["cornija_marco"], "parapeito")
        for dy in (-1.2, 1.2):
            box((1.95, 0.12, 0.35), (x0, y + dy, top + 0.17), m["cornija_marco"], "parapeito")
        box((0.5, 0.5, 0.45), (x0 + 0.4, y - side * 0.6, top + 0.25), m["cornija_marco"], "guarita")
        M.cylinder(0.16, 0.4, top, m["clay"] if "clay" in m else m["stone_dark"], 10, at=(x0 + 0.4, y + side * 0.6), name="jarro")
    # Teto do salão em terraço: parapeito, claraboia e braseiro.
    hx = -D / 2 + 2.7 + (D - 2.7) / 2
    top = 6.1
    for dy in (-(W - 0.6) / 2, (W - 0.6) / 2):
        box((D - 2.5, 0.14, 0.3), (hx, dy, top + 0.15), m["cornija_marco"], "parapeito_salao")
    box((0.14, W - 0.6, 0.3), (-D / 2 + 2.7 + (D - 2.5) - 0.07, 0, top + 0.15), m["cornija_marco"], "parapeito_salao")
    box((1.2, 1.6, 0.25), (hx + 0.3, 0.0, top + 0.12), m["stone_dark"], "claraboia")
    box((1.0, 1.4, 0.05), (hx + 0.3, 0.0, top + 0.26), m["hole"], "vao_claraboia")
    M.cylinder(0.3, 0.3, top, m["bronze"], 10, at=(hx + 0.2, -2.4), name="braseiro")
    M.frustum(0.26, 0.05, 0.3, top + 0.3, m["brasa"], 8, "brasa", at=(hx + 0.2, -2.4))
    return ext


def marco_farol():
    """Farol Partido com a textura nova: a mesma silhueta de longe (corpo quadrado, fuste octogonal,
    lanterna aberta com o fogo), cornijas com friso e o fogo em brasa (o brilho é do jogo)."""
    m = norte_mats()
    ext = M.farol()
    _trocar_mats(m, {"fogo": m["brasa_clara"]})
    # O corpo é um tronco de 4 faces em diagonal: numa delas X+Y é constante e só sobravam as fiadas.
    diag = T.blocos("arenito_marco_diag_v1", (0.48, 0.35, 0.19), block=(0.65, 0.45), mortar=0.03, joint=0.2, along="x")
    for obj in bpy.data.objects:
        if obj.name.startswith(("corpo_quadrado", "corpo_octogonal")):
            obj.material_slots[0].material = diag
    box((4.96, 4.96, 0.12), (0, 0, 5.66), m["pinta_azul"], "friso")
    box((3.66, 3.66, 0.1), (0, 0, 9.56), m["pinta_ocre"], "friso")
    M.frustum(0.62, 0.3, 0.35, 10.3, m["brasa"], 8, "brasa", at=(0, 0))
    M.frustum(0.4, 0.1, 0.7, 10.45, m["brasa_clara"], 8, "chama", at=(0, 0))
    return ext


def sinais(face_axis, half_at, z0, z1, mat, moldura, seed, taper=None):
    """Coluna de sinais em baixo-relevo (olho, ave, água, sol, junco) numa face, com filete de moldura.
    face_axis "y": face -Y (direita); "x": face -X (esquerda). half_at(z) dá a meia-largura da face na altura z."""
    import random
    rnd = random.Random(seed)
    kinds = ["olho", "ave", "agua", "sol", "junco"]
    rnd.shuffle(kinds)

    def put(size, u, z, name, rot=0.0):
        h = half_at(z)
        if face_axis == "y":
            return box((size[0], 0.07, size[1]), (u, -h - 0.005, z), mat, name, (0, rot, 0))
        return box((0.07, size[0], size[1]), (-h - 0.005, u, z), mat, name, (rot, 0, 0))

    z = z1
    k = 0
    while z > z0 + 0.25:
        w = half_at(z) * 2
        # Filete da moldura de cada lado da coluna.
        put((0.03, 0.42), -w * 0.36, z - 0.21, "moldura") if face_axis == "y" else None
        put((0.03, 0.42), w * 0.36, z - 0.21, "moldura")
        if face_axis == "x":
            put((0.03, 0.42), -w * 0.36, z - 0.21, "moldura")
        kind = kinds[k % len(kinds)]
        if kind == "olho":
            put((0.26, 0.07), 0.0, z - 0.18, "sinal_olho")
            put((0.06, 0.12), 0.06, z - 0.27, "sinal_olho_traco")
        elif kind == "ave":
            put((0.1, 0.24), -0.03, z - 0.2, "sinal_ave_corpo")
            put((0.12, 0.05), 0.07, z - 0.31, "sinal_ave_cauda", 0.4)
            put((0.06, 0.06), -0.05, z - 0.07, "sinal_ave_cabeca")
        elif kind == "agua":
            for j in range(3):
                put((0.28, 0.035), 0.0, z - 0.1 - j * 0.1, "sinal_agua", 0.15 * (-1) ** j)
        elif kind == "sol":
            M.cylinder(0.1, 0.04, 0.0, mat, 10, name="sinal_sol")
            sol = bpy.context.object
            if face_axis == "y":
                sol.rotation_euler = (math.pi / 2, 0, 0)
                sol.location = (0.0, -half_at(z - 0.2) + 0.02, z - 0.2)
            else:
                sol.rotation_euler = (0, math.pi / 2, 0)
                sol.location = (-half_at(z - 0.2) + 0.02, 0.0, z - 0.2)
        else:
            put((0.05, 0.32), -0.04, z - 0.2, "sinal_junco")
            put((0.09, 0.08), 0.0, z - 0.06, "sinal_junco_folha", 0.5)
        z -= 0.48
        k += 1


def marco_obelisco(sal=False):
    """Obelisco de granito com coluna de sinais em baixo-relevo e piramídio de bronze gasto, no pedestal
    de arenito. sal=True: o da Estrada do Sal, com crosta de sal na base, uma aresta lascada e outra ordem."""
    m = norte_mats()
    ext = M.obelisco()
    _trocar_mats(m, {"ouro": m["bronze"]})
    for obj in list(bpy.data.objects):
        if obj.name.startswith("glifo"):
            bpy.data.objects.remove(obj, do_unlink=True)
    relevo = T.liso("granito_relevo_v2", (0.21, 0.12, 0.10), 0.9, 6.0)
    half = lambda z: 0.62 - (z - 1.25) / 5.6 * 0.20
    seed = 23 if sal else 5
    sinais("y", half, 1.6, 6.3, relevo, None, seed)
    sinais("x", half, 1.6, 6.1, relevo, None, seed + 11)
    for k, z in enumerate((1.05, 1.15)):
        box((1.5 - k * 0.02, 1.5 - k * 0.02, 0.06), (0, 0, z + 0.2), m["pinta_azul" if k == 0 else "pinta_ocre"], "friso_pedestal")
    if sal:
        for (x, y, sx, sy) in ((-0.55, -0.75, 0.7, 0.3), (-0.8, -0.2, 0.3, 0.7), (0.4, -0.8, 0.45, 0.25), (-0.85, 0.6, 0.25, 0.4)):
            M.frustum(max(sx, sy), max(sx, sy) * 0.6, 0.22, 0.32, m["sal"], 10, "crosta_sal", at=(x, y))
        box((1.0, 1.0, 0.08), (0, 0, 0.36), m["sal"], "sal_degrau")
        # Lascado na aresta da frente, a meia altura.
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.55, -0.55, 3.6), rotation=(0.4, 0.3, 0.8))
        cutter = bpy.context.object
        cutter.scale = (0.35, 0.35, 0.6)
        bpy.ops.object.transform_apply(scale=True)
        shaft = bpy.data.objects.get("fuste")
        if shaft is not None:
            M.cut(shaft, cutter)
        else:
            bpy.data.objects.remove(cutter, do_unlink=True)
    return ext


def marco_arco():
    """Portal das Caravanas: pilares com capitel de pedra e friso (o tampo azul parecia um buraco),
    verga com disco alado e o canto desabado."""
    m = norte_mats()
    ext = M.arco()
    _trocar_mats(m)
    relevo = T.liso("arenito_relevo_v1", (0.40, 0.29, 0.16), 0.9, 6.0)
    for obj in list(bpy.data.objects):
        if obj.name.startswith("glifo"):
            bpy.data.objects.remove(obj, do_unlink=True)
    P, gap = 1.15, 2.4
    for side in (-1, 1):
        y = side * (gap / 2 + P / 2)
        box((P + 0.27, P + 0.27, 0.08), (P / 2, y, 4.32), m["pinta_azul"], "friso_capitel")
    box((P + 0.52, 3.2, 0.1), (P / 2, -0.6, 5.3), m["pinta_azul"], "friso_cornija")
    # Painel em relevo na face de cada pilar: moldura e o deus de perfil (só volume, sem buraco).
    for side in (-1, 1):
        y = side * (gap / 2 + P / 2)
        box((0.04, 0.6, 2.4), (-0.02 + 0.35 * 0.08 * 0.5, y, 2.3), relevo, "painel")
        box((0.05, 0.5, 0.06), (-0.03 + 0.03, y, 3.45), m["pinta_ocre"], "filete_painel")
        box((0.06, 0.14, 0.9), (-0.04 + 0.03, y, 2.0), m["stone_dark"], "figura_corpo")
        box((0.06, 0.12, 0.14), (-0.04 + 0.03, y, 2.55), m["stone_dark"], "figura_cabeca")
        box((0.06, 0.3, 0.05), (-0.04 + 0.03, y + 0.08, 2.25), m["stone_dark"], "figura_braco")
    box((P + 0.53, 3.0, 0.04), (P / 2, -0.6, 5.22), m["pinta_ocre"], "filete")
    return ext


# ------------------------------------------------------------------ Terra firme ao norte (cenário, sem colisão)

def elipse(size, at, mat, name, rot=(0.0, 0.0, 0.0), seg=14):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=at, segments=seg, ring_count=max(6, seg // 2))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    obj.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def terra_mats():
    m = norte_mats()
    m["pelo"] = T.tecido("pelo_camelo_b1", (0.52, 0.36, 0.18), stripe=(0.44, 0.30, 0.14), along="z", period=0.09, stripe_width=0.4, folds=0.35)
    m["pelo_esc"] = T.liso("pelo_camelo_esc_b1", (0.34, 0.22, 0.11), 0.9, 6.0)
    m["pelo_med"] = T.tecido("pelo_camelo_med_b1", (0.38, 0.25, 0.12), stripe=(0.32, 0.20, 0.09), along="z", period=0.09, stripe_width=0.4, folds=0.35)
    m["manta"] = T.tecido("manta_caravana_b1", (0.40, 0.08, 0.05), stripe=(0.62, 0.45, 0.16), along="x", period=0.18, stripe_width=0.25, folds=0.3)
    m["manta_b"] = T.tecido("manta_caravana_b2", (0.05, 0.16, 0.20), stripe=(0.60, 0.50, 0.30), along="y", period=0.2, stripe_width=0.2, folds=0.3)
    m["linho"] = T.tecido("linho_cru_b1", (0.50, 0.41, 0.27), stripe=(0.38, 0.30, 0.18), along="xy", period=0.16, stripe_width=0.35, folds=0.3)
    m["pedra_t"] = T.blocos("arenito_marco_v1", (0.48, 0.35, 0.19), block=(0.9, 0.45), mortar=0.03, joint=0.2)
    m["pedra_t_esc"] = T.blocos("arenito_marco_esc_v1", (0.40, 0.29, 0.16), block=(1.1, 0.3), mortar=0.03)
    m["cornija_t"] = T.liso("cornija_marco_v1", (0.52, 0.40, 0.24), 0.85, 5.0)
    return m


def terra_portao():
    """Portão de cidade fechado: duas torres baixas em talude com ameias, folhas de madeira com tranca e
    cravos de bronze, verga com friso, num trecho de muro que desce para a direita (ao longo de +Y).
    Face para baixo e à esquerda (-X). Base 6,2 × 1,7 m, vão de 3,35 m."""
    m = terra_mats()
    L, D = 6.2, 1.7
    gap = 3.35
    tw = (L - gap) / 2
    for y0 in (0.0, tw + gap):
        t = M.battered((D, tw, 3.0), 0.0, m["pedra_t"], 0.1, at=(D / 2, y0 + tw / 2), name="torre")
        box((D + 0.12, tw + 0.12, 0.14), (D / 2, y0 + tw / 2, 3.07), m["cornija_t"], "cornija")
        box((D + 0.14, tw + 0.14, 0.1), (D / 2, y0 + tw / 2, 2.9), m["pinta_azul"], "friso")
        for k in range(3):
            box((0.3, 0.3, 0.3), (0.16, y0 + 0.2 + k * (tw - 0.4) / 2, 3.29), m["pedra_t"], "ameia")
        box((0.3, 0.3, 0.3), (D - 0.16, y0 + tw / 2, 3.29), m["pedra_t"], "ameia")
        box((0.2, 0.22, 0.5), (-0.02, y0 + tw / 2, 2.0), m["hole"], "seteira")
        box((D + 0.2, tw + 0.2, 0.3), (D / 2, y0 + tw / 2, 0.15), m["pedra_t_esc"], "soco")
    # Verga sobre o vão, com disco alado.
    box((D - 0.2, gap + 0.2, 0.55), (D / 2, tw + gap / 2, 2.6), m["pedra_t"], "verga")
    box((D - 0.1, gap + 0.3, 0.12), (D / 2, tw + gap / 2, 2.92), m["cornija_t"], "cornija_verga")
    box((0.06, 1.0, 0.22), (0.38, tw + gap / 2, 2.62), m["gold"], "disco_alado")
    box((0.05, gap + 0.2, 0.07), (0.39, tw + gap / 2, 2.38), m["pinta_azul"], "friso_verga")
    # Folhas fechadas, com tábuas, cravos e a tranca atravessada.
    for k in (0, 1):
        y = tw + gap / 4 + k * gap / 2
        box((0.12, gap / 2 - 0.04, 2.2), (0.55, y, 1.15), m["wood"], "folha")
        for zz in (0.45, 1.2, 1.95):
            box((0.04, gap / 2 - 0.1, 0.1), (0.48, y, zz), m["bronze"], "ferragem")
            for j in range(4):
                box((0.04, 0.05, 0.05), (0.47, y - gap / 4 + 0.25 + j * (gap / 2 - 0.5) / 3, zz + 0.12), m["bronze"], "cravo")
    box((0.12, gap + 0.4, 0.18), (0.44, tw + gap / 2, 1.05), m["beam"], "tranca")
    for y in (tw - 0.05, tw + gap + 0.05):
        box((0.16, 0.14, 0.32), (0.42, y, 1.05), m["iron"], "suporte_tranca")
    box((D, gap, 0.12), (D / 2, tw + gap / 2, 0.06), m["pedra_t_esc"], "soleira")
    return (0.0, 0.0)


def _camelo(deitado, frente_x, manta="manta"):
    """Camelo de carga. Eixo comprido u, lateral v; a cabeça vai para u pequeno (para a câmera).
    frente_x=True: a cabeça olha para -X (baixo à esquerda); False: para -Y (baixo à direita).
    Corpo em volumes que se fundem (peito fundo, barriga, garupa, corcova), pescoço em S por esferas."""
    m = terra_mats()
    P = (lambda u, v, z: (u, v, z)) if frente_x else (lambda u, v, z: (v, u, z))
    S = (lambda a, b, c: (a, b, c)) if frente_x else (lambda a, b, c: (b, a, c))
    U0, V0 = 1.45, 0.45
    p = lambda u, v, z: P(u + U0, v + V0, z)
    pelo, esc, med = m["pelo"], m["pelo_esc"], m["pelo_med"]
    if deitado:
        zb = 0.48
        elipse(S(1.4, 0.72, 0.62), p(0.0, 0.0, zb), pelo, "corpo")
        elipse(S(1.1, 0.74, 0.3), p(0.0, 0.0, zb - 0.2), med, "ventre")
        elipse(S(0.6, 0.55, 0.5), p(0.05, 0.0, zb + 0.38), pelo, "corcova")
        elipse(S(0.55, 0.6, 0.6), p(-0.5, 0.0, zb + 0.02), pelo, "peito")
        for v in (-0.24, 0.24):
            elipse(S(0.62, 0.22, 0.22), p(-0.5, v, 0.11), med, "perna_dobrada")
            elipse(S(0.2, 0.2, 0.18), p(-0.82, v, 0.1), esc, "joelho")
            elipse(S(0.62, 0.32, 0.42), p(0.42, v * 1.05, 0.28), pelo, "anca")
            elipse(S(0.24, 0.16, 0.12), p(0.76, v, 0.06), esc, "pata_tras")
        curva = [(-0.6, 0.62, 0.2), (-0.8, 0.7, 0.17), (-0.95, 0.88, 0.15), (-0.98, 1.08, 0.13), (-0.95, 1.25, 0.12), (-1.0, 1.36, 0.11)]
    else:
        zb = 1.5
        elipse(S(1.35, 0.64, 0.72), p(0.0, 0.0, zb), pelo, "corpo")
        elipse(S(1.0, 0.56, 0.4), p(0.0, 0.0, zb - 0.22), med, "ventre")
        elipse(S(0.6, 0.52, 0.55), p(0.05, 0.0, zb + 0.42), pelo, "corcova")
        elipse(S(0.55, 0.58, 0.85), p(-0.45, 0.0, zb - 0.12), pelo, "peito")
        elipse(S(0.6, 0.6, 0.75), p(0.45, 0.0, zb - 0.08), pelo, "garupa")
        for v in (-0.17, 0.17):
            # Dianteira: antebraço reto, joelho calejado, canela fina, pata larga.
            tube("antebraco", [p(-0.45, v, zb - 0.45), p(-0.45, v, 0.72)], 0.085, med, 6)
            elipse(S(0.15, 0.13, 0.15), p(-0.45, v, 0.72), esc, "joelho")
            tube("canela", [p(-0.45, v, 0.72), p(-0.47, v, 0.1)], 0.055, med, 6)
            elipse(S(0.24, 0.16, 0.09), p(-0.5, v, 0.05), esc, "pata")
            # Traseira: coxa larga, jarrete para trás.
            elipse(S(0.45, 0.24, 0.62), p(0.45, v * 1.1, zb - 0.45), pelo, "coxa")
            tube("perna_tras", [p(0.5, v, zb - 0.7), p(0.58, v, 0.6), p(0.5, v, 0.1)], 0.065, med, 6)
            elipse(S(0.24, 0.16, 0.09), p(0.47, v, 0.05), esc, "pata")
        curva = [(-0.62, 1.68, 0.22), (-0.82, 1.6, 0.19), (-1.0, 1.66, 0.17), (-1.1, 1.85, 0.15), (-1.1, 2.05, 0.13), (-1.14, 2.2, 0.12)]
    # Pescoço em S: esferas encadeadas, grossas na base.
    for i in range(len(curva) - 1):
        u0, z0, r0 = curva[i]
        u1, z1, r1 = curva[i + 1]
        for t in (0.0, 0.5):
            u, z, r = u0 + (u1 - u0) * t, z0 + (z1 - z0) * t, r0 + (r1 - r0) * t
            elipse(S(2 * r, 2 * r * 0.85, 2 * r), p(u, 0.0, z), pelo, "pescoco", seg=10)
            # Crina escura no alto do pescoço.
            elipse(S(r * 0.9, r * 0.7, r * 0.9), p(u + r * 0.55, 0.0, z + r * 0.45), m["pelo_esc"], "crina", seg=8)
    hu, hz = curva[-1][0] - 0.16, curva[-1][1] + 0.05
    elipse(S(0.48, 0.22, 0.24), p(hu, 0.0, hz), pelo, "cabeca")
    elipse(S(0.2, 0.18, 0.17), p(hu - 0.24, 0.0, hz - 0.05), esc, "focinho")
    for v in (-0.08, 0.08):
        elipse(S(0.05, 0.04, 0.1), p(hu + 0.14, v, hz + 0.14), esc, "orelha", seg=6)
        box(S(0.03, 0.02, 0.03), p(hu - 0.06, v * 1.3, hz + 0.05), m["tinta"], "olho")
    tube("cauda", [p(0.7, 0.0, zb + 0.05), p(0.8, 0.0, zb - 0.35)], 0.035, esc, 4)
    tube("cabresto", [p(hu - 0.2, 0.11, hz - 0.02), p(hu + 0.08, 0.11, hz + 0.02), p(curva[-3][0], 0.15, curva[-3][1])], 0.018, m["rope_dark"], 3)
    # Carga: manta listrada sobre a corcova e dois fardos de linho amarrados dos lados.
    zt = zb + (0.55 if deitado else 0.6)
    box(S(0.6, 0.8, 0.04), p(0.05, 0.0, zt - 0.08), m[manta], "manta")
    for v in (-0.4, 0.4):
        box(S(0.4, 0.2, 0.34), p(0.05, v, zt - 0.32), m["linho"], "fardo")
        tube("corda", [p(-0.15, v * 1.05, zt - 0.22), p(0.25, v * 1.05, zt - 0.22)], 0.022, m["rope_dark"], 3)
    return (0.0, 0.0)


def escr_mesa(v=0):
    """Mesa baixa de escriba: papiro aberto, paleta com dois potes, almofada; v1 com banquinho e cesto de rolos."""
    m = norte_mats()
    for (x, y) in ((0.1, 0.1), (1.0, 0.1), (0.1, 0.6), (1.0, 0.6)):
        box((0.06, 0.06, 0.4), (x, y, 0.2), m["post"], "pe_mesa")
    box((1.15, 0.75, 0.05), (0.55, 0.35, 0.42), m["wood"], "tampo")
    box((0.55, 0.38, 0.01), (0.45, 0.35, 0.45), m["papyrus"], "papiro_aberto")
    for k in range(3):
        box((0.02, 0.28, 0.005), (0.3 + k * 0.12, 0.35, 0.458), m["tinta"], "linha")
    for k in (0, 1):
        roll = M.cylinder(0.035, 0.38, 0.0, m["papyrus"], 8, name="rolo_ponta")
        roll.rotation_euler = (math.pi / 2, 0, 0)
        roll.location = (0.15 + k * 0.6, 0.54, 0.48)
    box((0.12, 0.32, 0.03), (0.95, 0.3, 0.46), m["wood"], "paleta")
    for (y, mat) in ((0.2, "tinta"), (0.32, "pinta_vermelha")):
        M.cylinder(0.035, 0.03, 0.46, m[mat], 8, at=(0.95, y), name="pote_tinta")
    tube("calamo", [(0.9, 0.45, 0.48), (0.98, 0.6, 0.49)], 0.008, m["reed"], 3)
    box((0.5, 0.45, 0.12), (0.55, -0.35, 0.06), m["almofada"], "almofada")
    if v == 1:
        box((0.4, 0.35, 0.3), (-0.35, 0.4, 0.15), m["wood"], "banquinho")
        M.frustum(0.2, 0.24, 0.35, 0.0, m["palha"], 12, "cesto_rolos", at=(1.45, 0.5))
        for k in range(5):
            r = M.cylinder(0.035, 0.45, 0.0, m["papyrus"], 8, name="rolo")
            r.rotation_euler = (0.25 * (k - 2), 0.2 * ((k % 3) - 1), 0)
            r.location = (1.45 + 0.06 * (k % 3 - 1), 0.5 + 0.06 * (k - 2), 0.2)
    return (0.0, 0.0)


def escr_estante(v=0, pedra=False):
    """Estante de rolos em nichos (madeira no Pátio dos Escribas; nichos de pedra escura no Arquivo).
    v0 cheia, v1 meio vazia com caixa no pé, v2 com jarros de rolos selados em cima."""
    m = norte_mats()
    mat = m["pedra_arquivo"] if pedra else m["wood"]
    W, D, H = 1.5, 0.45, 1.7
    for x in (0.03, W / 2, W - 0.03):
        box((0.06, D, H), (x, D / 2, H / 2), mat, "montante")
    for z in (0.05, 0.6, 1.15, H - 0.03):
        box((W, D, 0.06), (W / 2, D / 2, z), mat, "prateleira")
    box((W, 0.04, H), (W / 2, D - 0.02, H / 2), m["hole"] if not pedra else m["granito"], "fundo")
    import random
    rnd = random.Random(31 + v + (10 if pedra else 0))
    for z in (0.08, 0.63, 1.18):
        for half in (0, 1):
            fill = 1.0 if v == 0 else (0.45 if v == 1 else 0.8)
            for k in range(6):
                if rnd.random() > fill:
                    continue
                for j in range(2):
                    r = M.cylinder(0.045, D - 0.08, 0.0, m["papyrus"], 8, name="rolo")
                    r.rotation_euler = (math.pi / 2, 0, 0)
                    r.location = (0.1 + half * (W / 2) + k * 0.1, D / 2, z + 0.07 + j * 0.09)
                    if rnd.random() < 0.25:
                        box((0.02, 0.06, 0.06), (0.1 + half * (W / 2) + k * 0.1, 0.02, z + 0.07 + j * 0.09), m["pinta_vermelha"], "selo")
    if v == 1:
        caixa((W + 0.3, 0.1), 0.0, 0.55, m)
    if v == 2:
        for k in range(3):
            anfora((0.25 + k * 0.5, D / 2), H, m, 0.35)
    return (0.0, 0.0)


def escr_toldo():
    """Sala de cópia ao ar livre: quatro varas com esteira de junco por cima, mesa comprida e almofadas."""
    m = norte_mats()
    for (x, y) in ((0.0, 0.0), (2.0, 0.0), (0.0, 1.5), (2.0, 1.5)):
        post(x, y, 0.0, 2.1, m, r=0.05)
    esteira = T.tecido("esteira_junco_b1", (0.46, 0.35, 0.17), stripe=(0.30, 0.21, 0.09), along="x", period=0.12, stripe_width=0.4, folds=0.2)
    box((2.3, 1.8, 0.05), (1.0, 0.75, 2.1), esteira, "esteira_teto")
    for k in range(5):
        tube("ripa", [(-0.1, 0.0 + k * 0.38, 2.15), (2.1, 0.0 + k * 0.38, 2.15)], 0.025, m["post"], 4)
    box((0.8, 0.9, 0.03), (1.6, 0.9, 2.15), m["pinta_vermelha"], "pano_remendo")
    box((2.3, 0.04, 0.3), (1.0, -0.15, 1.95), m["pinta_azul"], "franja")
    box((1.6, 0.5, 0.05), (1.0, 0.95, 0.42), m["wood"], "mesa_comprida")
    for x in (0.3, 1.7):
        box((0.06, 0.4, 0.4), (x, 0.95, 0.2), m["post"], "pe")
    for x in (0.55, 1.45):
        box((0.45, 0.4, 0.1), (x, 0.4, 0.05), m["almofada"], "almofada")
        box((0.42, 0.3, 0.01), (x, 0.95, 0.45), m["papyrus"], "papiro")
    for (y, mat) in ((0.85, "tinta"), (1.0, "pinta_vermelha")):
        M.cylinder(0.035, 0.03, 0.45, m[mat], 8, at=(1.0, y), name="pote_tinta")
    return (0.0, 0.0)


def escr_estela(v=0):
    m = norte_mats()
    norte_estela(m, "calcario", 1.5 + 0.2 * v, v != 1, 11 + v, 0.62 + 0.08 * v)
    return (0.0, 0.0)


def arq_sarcofago(v=0):
    """Sarcófago de pedra escura com tampa antropoide (v0 fechado, v1 tampa deslizada e quebrada)."""
    m = norte_mats()
    box((0.75, 2.0, 0.65), (0.5, 1.0, 0.325), m["granito"], "caixa")
    glifos(0.0, 0.2, 1.8, 0.15, 0.6, m, 4, 41 + v, "pinta_ocre", axis="x")
    if v == 0:
        lid = box((0.72, 1.95, 0.16), (0.5, 1.0, 0.73), m["granito"], "tampa")
        box((0.4, 0.4, 0.12), (0.5, 0.3, 0.86), m["granito"], "rosto")
        box((0.3, 0.06, 0.04), (0.5, 0.1, 0.84), m["pinta_ocre"], "colar")
    else:
        box((0.72, 1.2, 0.16), (0.85, 1.4, 0.75), m["granito"], "tampa", (0, 0.12, 0.35))
        box((0.6, 0.6, 0.14), (1.2, 0.35, 0.07), m["granito"], "tampa_partida", (0, 0, 0.6))
        box((0.65, 1.9, 0.02), (0.5, 1.0, 0.63), m["hole"], "vazio")
    return (0.0, 0.0)


def arq_estela():
    """Estela velada: pedra escura com um véu de linho caído por cima (os Nomes Velados)."""
    m = norte_mats()
    norte_estela(m, "pedra_arquivo", 1.7, False, 51)
    box((0.78, 0.3, 0.9), (0.5, 0.5, 1.35), m["veu"], "veu")
    box((0.86, 0.04, 0.5), (0.5, 0.34, 1.05), m["veu"], "veu_frente", (0.08, 0, 0))
    M.cylinder(0.05, 0.1, 0.18, m["clay"], 8, at=(0.2, 0.2), name="lamparina_fria")
    return (0.0, 0.0)


# ---------------------------------------------------------------- Leva geral: peças lisas do kit antigo (mesma base)
def girar(fn, graus, desloc):
    """Gira a peça inteira em volta do pivô (eixo z) e desloca, por um vazio pai, para caber na base antiga."""
    def build():
        extent = fn()
        roots = [o for o in bpy.data.objects if o.type == "MESH" and o.parent is None]
        pivot = bpy.data.objects.new("giro", None)
        bpy.context.scene.collection.objects.link(pivot)
        for obj in roots:
            obj.parent = pivot
        pivot.rotation_euler = (0, 0, math.radians(graus))
        pivot.location = (desloc[0], desloc[1], 0)
        bpy.context.view_layer.update()
        for obj in roots:
            mw = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = mw
        bpy.data.objects.remove(pivot)
        bpy.context.view_layer.update()
        return extent
    return build


def geral_mats():
    m = fileira_mats(norte_mats())
    m["boia"] = T.liso("boia_b1", (0.62, 0.48, 0.28), 0.8, 4.0)
    m["lona"] = T.tecido("lona_b1", (0.55, 0.47, 0.34), stripe=(0.38, 0.14, 0.07), period=0.35, stripe_width=0.25, folds=0.35)
    m["lona_b"] = T.tecido("lona_b2", (0.50, 0.45, 0.36), stripe=(0.08, 0.17, 0.25), period=0.3, stripe_width=0.2, folds=0.35)
    # Píer: juta clara e fria e lonas de cor forte, para não sumirem nas tábuas.
    m["juta"] = T.tecido("linho_cru_b1", (0.50, 0.41, 0.27), stripe=(0.38, 0.30, 0.18), along="xy", period=0.16, stripe_width=0.35, folds=0.3)
    m["lona_petroleo"] = T.tecido("lona_petroleo_b1", (0.05, 0.20, 0.22), folds=0.45)
    m["lona_ocre"] = T.tecido("lona_ocre_b1", (0.55, 0.36, 0.08), folds=0.45)
    m["lona_vermelha"] = T.tecido("lona_vermelha_b1", (0.38, 0.10, 0.05), folds=0.45)
    m["boia"] = T.liso("boia_b2", (0.72, 0.55, 0.30), 0.8, 4.0)
    return m


def sombra_contato(m, x0, y0, x1, y1):
    """Sombra firme de contato sob a peça (as peças do píer sumiam nas tábuas)."""
    box((x1 - x0 + 0.1, y1 - y0 + 0.1, 0.006), ((x0 + x1) / 2, (y0 + y1) / 2, 0.003), m["shadow"], "sombra_contato")


def geral_rede(v=0):
    """Rede de pesca secando no cavalete (base 0,6 × 2,0): malha escura de verdade, boias de cortiça; v1 com
    peixes no varal e cesto."""
    m = geral_mats()
    for y in (0.1, 1.9):
        post(0.3, y, 0.0, 1.55, m, r=0.05)
    bar = M.cylinder(0.04, 1.9, 0.0, m["wood"], 6, name="travessa")
    bar.rotation_euler = (math.pi / 2, 0, 0)
    bar.location = (0.3, 1.0, 1.5)
    # Malha aberta com caimento, em tom de corda: fios pendendo da travessa e fios de través em barriga.
    for k in range(7):
        y = 0.25 + k * 0.25
        tube("fio", [(0.31, y, 1.48), (0.34, y + 0.04, 1.0), (0.32, y - 0.02, 0.55)], 0.007, m["rope"], 3)
    for z in (0.7, 1.0, 1.28):
        sag = 0.18 if z < 1.2 else 0.1
        tube("fio", [(0.32, 0.2, z), (0.35, 0.6, z - sag * 0.7), (0.36, 1.0, z - sag), (0.35, 1.4, z - sag * 0.7), (0.32, 1.8, z)], 0.007, m["rope"], 3)
    tube("barra_rede", [(0.32, 0.2, 0.52), (0.36, 1.0, 0.4), (0.32, 1.8, 0.52)], 0.012, m["rope_dark"], 3)
    for k in range(5):
        y = 0.35 + k * 0.32
        box((0.09, 0.15, 0.09), (0.37, y, 0.45 - 0.08 * math.sin(math.pi * (y - 0.2) / 1.6)), m["boia"], "boia")
    if v == 0:
        M.cylinder(0.22, 0.3, 0.0, m["palha"], 10, at=(0.05, 0.55), name="cesto")
        M.frustum(0.21, 0.05, 0.1, 0.3, m["peixe"], 10, "peixes", at=(0.05, 0.55))
    else:
        for k in range(5):
            box((0.03, 0.08, 0.28), (0.36, 0.3 + k * 0.32, 1.28), m["peixe"], "peixe_secando")
        roll = M.cylinder(0.14, 0.12, 0.0, m["rope"], 12, at=(0.1, 1.5), name="rolo_corda")
    return (0.0, 0.0)


def geral_fardos(v=0):
    """Fardos de juta amarrados num estrado (base 1,4 × 1,0); v1 sacos de boca enrolada; v2 caixa e fardo com lona."""
    m = geral_mats()
    sombra_contato(m, 0.0, 0.0, 1.4, 1.0)
    box((1.4, 1.0, 0.1), (0.7, 0.5, 0.05), m["beam"], "estrado")
    if v == 0:
        for i in range(3):
            for j in range(2):
                b = box((0.4, 0.42, 0.3), (0.25 + i * 0.45, 0.27 + j * 0.46, 0.25), m["juta"], "fardo", (0, 0, 0.08 * (i - j)))
                rope([(0.05 + i * 0.45, 0.27 + j * 0.46, 0.41), (0.45 + i * 0.45, 0.27 + j * 0.46, 0.41)], m, 0.032)
        box((0.4, 0.42, 0.3), (0.5, 0.5, 0.55), m["juta"], "fardo", (0, 0, 0.3))
        box((0.9, 0.5, 0.03), (0.95, 0.5, 0.42), m["lona_vermelha"], "lona", (0.15, 0, 0))
        rope([(0.5, 0.29, 0.71), (0.5, 0.71, 0.71)], m, 0.032)
    elif v == 1:
        for (x, y, h) in ((0.3, 0.3, 0.55), (0.75, 0.28, 0.5), (1.15, 0.35, 0.55), (0.45, 0.72, 0.5), (0.95, 0.72, 0.55)):
            M.cylinder(0.2, h, 0.1, m["juta"], 10, at=(x, y), name="saco")
            M.cylinder(0.22, 0.07, h + 0.04, m["juta"], 10, at=(x, y), name="boca_enrolada")
            rope([(x - 0.2, y, h - 0.02), (x + 0.2, y, h - 0.02)], m, 0.032)
        box((0.5, 0.45, 0.03), (1.1, 0.75, 0.66), m["lona_ocre"], "pano_ocre", (0, 0.2, 0.3))
    else:
        caixa((0.1, 0.1), 0.1, 0.8, m)
        box((0.55, 0.8, 0.45), (1.05, 0.5, 0.32), m["juta"], "fardo_grande")
        box((0.6, 0.85, 0.03), (1.05, 0.5, 0.56), m["lona_petroleo"], "lona", (0, 0.1, 0))
        rope([(0.8, 0.2, 0.55), (1.3, 0.2, 0.55)], m, 0.032)
        rope([(0.8, 0.8, 0.55), (1.3, 0.8, 0.55)], m, 0.032)
    return (0.0, 0.0)


def geral_jarros(v=0):
    """Jarros (base 1,6 × 1,0): v0 ânforas num suporte de madeira com palha; v1 jarros deitados e de pé com tampas."""
    m = geral_mats()
    if v == 0:
        for x in (0.1, 1.5):
            box((0.06, 0.9, 0.06), (x, 0.5, 0.35), m["beam"], "trave")
            for y in (0.1, 0.9):
                box((0.06, 0.06, 0.4), (x, y, 0.2), m["post"], "pe")
        for k in range(4):
            anfora((0.3 + k * 0.35, 0.5), 0.0, m, 0.75 if k % 2 else 0.62)
        tufo(1.3, 0.15, 0.0, 0.18, 8, m, 201, mats=("palha", "sack"), flat=0.3) if "tufo" in globals() else None
    else:
        for (x, y, a) in ((0.4, 0.3, 0.3), (0.85, 0.25, -0.2)):
            j = M.cylinder(0.16, 0.6, 0.0, m["clay"], 12, name="jarro_deitado")
            j.rotation_euler = (math.pi / 2, 0, a)
            j.location = (x, y + 0.3, 0.16)
        for (x, y, h) in ((1.3, 0.3, 0.6), (1.35, 0.7, 0.5), (0.4, 0.75, 0.55)):
            anfora((x, y), 0.0, m, h)
            M.cylinder(0.08, 0.04, h - 0.02, m["wood"], 8, at=(x, y), name="tampa")
    return (0.0, 0.0)


def geral_corda(v=0):
    """Rolo de corda grossa num cabeço curto (base 0,9 × 0,9); v1 dois rolos e um balde de piche."""
    m = geral_mats()
    M.cylinder(0.12, 0.6 if v == 0 else 0.4, 0.0, m["wood"], 8, at=(0.45, 0.45), name="cabeco")
    for k in range(4):
        M.cylinder(0.34 - k * 0.02, 0.06, 0.01 + k * 0.06, m["rope" if k % 2 else "rope_dark"], 14, at=(0.45, 0.45), name="volta")
    if v == 1:
        for k in range(3):
            M.cylinder(0.2, 0.06, k * 0.06, m["rope"], 12, at=(0.15, 0.75), name="volta2")
        M.cylinder(0.12, 0.22, 0.0, m["stave"], 8, at=(0.75, 0.15), name="balde_piche")
        M.cylinder(0.1, 0.02, 0.22, m["tinta"], 8, at=(0.75, 0.15), name="piche")
    return (0.0, 0.0)


def geral_carroca(v=0):
    """Carroça de duas rodas raiadas (base 1,0 × 1,8), leito de tábuas; v0 fardos amarrados, v1 jarros e lona."""
    m = geral_mats()
    sombra_contato(m, 0.0, 0.1, 1.0, 1.7)
    box((0.95, 1.5, 0.08), (0.5, 0.9, 0.6), m["wood"], "leito")
    for x in (0.05, 0.95):
        box((0.05, 1.5, 0.2), (x, 0.9, 0.74), m["beam"], "guarda")
    for x in (0.0, 1.0):
        w = M.cylinder(0.4, 0.06, 0.0, m["wood"], 14, name="roda")
        w.rotation_euler = (0, math.pi / 2, 0)
        w.location = (x, 0.9, 0.4)
        for k in range(3):
            box((0.03, 0.75, 0.04), (x, 0.9, 0.4), m["beam"], "raio", (k * math.pi / 3, 0, 0))
    tube("varal", [(0.35, 0.1, 0.6), (0.4, -0.5, 0.25)], 0.035, m["wood"], 5)
    tube("varal", [(0.65, 0.1, 0.6), (0.6, -0.5, 0.25)], 0.035, m["wood"], 5)
    if v == 0:
        for k in range(3):
            box((0.42, 0.42, 0.32), (0.5 + 0.08 * (k % 2), 0.4 + k * 0.45, 0.8), m["juta"], "fardo")
            rope([(0.28, 0.4 + k * 0.45, 0.96), (0.72, 0.4 + k * 0.45, 0.96)], m)
        box((0.6, 0.7, 0.03), (0.5, 1.15, 1.0), m["lona_ocre"], "lona", (0.1, 0.1, 0))
    else:
        for k in range(3):
            anfora((0.5, 0.45 + k * 0.45), 0.64, m, 0.45)
        box((0.9, 0.6, 0.03), (0.5, 1.4, 0.95), m["lona_petroleo"], "lona", (0.2, 0, 0))
    return (0.0, 0.0)


def geral_tenda(v=0):
    """Tenda de caravana (base 2,4 × 2,8): lona listrada de verdade, varas, tapete de lã; v1 aberta com cortina."""
    m = geral_mats()
    lona = m["lona"] if v == 0 else m["lona_b"]
    for (x, y) in ((0.1, 0.1), (2.3, 0.1), (0.1, 2.7), (2.3, 2.7)):
        post(x, y, 0.0, 1.75, m, r=0.05)
    for (x0, x1) in ((0.0, 1.2), (1.2, 2.4)):
        L = math.hypot(1.2, 0.5)
        ang = math.atan2(0.5, 1.2) * (1 if x0 == 0 else -1)
        box((L, 2.9, 0.04), ((x0 + x1) / 2, 1.4, 1.95), lona, "teto", (0, -ang, 0))
    box((0.04, 2.7, 1.3), (2.32, 1.4, 1.1), lona, "parede_fundo")
    box((1.6, 1.6, 0.02), (1.0, 1.4, 0.01), m["tapete"], "tapete")
    if v == 0:
        for k in range(2):
            box((0.5, 0.5, 0.4), (1.9, 0.7 + k * 0.7, 0.2), m["sack"], "fardo")
        anfora((1.9, 2.2), 0.0, m, 0.6)
    else:
        box((0.04, 1.0, 1.3), (0.12, 2.1, 1.0), lona, "cortina")
        box((0.5, 0.4, 0.12), (1.2, 1.0, 0.06), m["almofada"], "almofada")
        M.cylinder(0.12, 0.25, 0.0, m["bronze"], 10, at=(0.7, 1.8), name="bule")
    return (0.0, 0.0)


def geral_estela_c():
    """Estela partida ao meio: a base gravada de pé e o topo caído ao lado."""
    m = geral_mats()
    box((0.8, 0.45, 0.16), (0.4, 0.5, 0.08), m["calcario"], "soco")
    box((0.55, 0.2, 0.75), (0.4, 0.5, 0.53), m["calcario_liso"], "estela_base", (0, 0.06, 0))
    glifos(0.39, 0.18, 0.62, 0.2, 0.85, m, 3, 61)
    top = box((0.55, 0.2, 0.55), (0.5, 0.0, 0.1), m["calcario_liso"], "topo_caido", (math.pi / 2, 0, 0.5))
    return (0.0, 0.0)


def geral_poco(v=0):
    """Poço (base 1,6 × 1,6): parapeito de blocos, roldana, balde e cocho; v1 com cobertura de esteira e jarros;
    v2 (Caravanas, 23/12) como o v1, em arenito quente."""
    m = geral_mats()
    if v == 2:
        m = dict(m)
        m["calcario"] = T.blocos("arenito_poco_v1", (0.5, 0.36, 0.19), block=(0.5, 0.3), mortar=0.03, joint=0.2)
    ring = M.cylinder(0.6, 0.6, 0.0, m["calcario"], 14, at=(0.7, 0.8), name="parapeito")
    M.cylinder(0.48, 0.05, 0.57, m["hole"], 14, at=(0.7, 0.8), name="boca")
    M.cylinder(0.44, 0.02, 0.4, m["agua"], 14, at=(0.7, 0.8), name="agua_fundo")
    for y in (0.25, 1.35):
        box((0.08, 0.08, 1.25), (0.7, y, 1.1), m["post"], "esteio")
    axle = M.cylinder(0.05, 1.2, 0.0, m["wood"], 6, name="eixo")
    axle.rotation_euler = (math.pi / 2, 0, 0)
    axle.location = (0.7, 1.4, 1.68)
    tube("corda", [(0.7, 0.8, 1.66), (0.7, 0.8, 1.0)], 0.012, m["rope"], 4)
    M.cylinder(0.12, 0.18, 0.85, m["stave"], 8, at=(0.7, 0.8), name="balde")
    box((0.45, 1.2, 0.32), (1.45, 0.8, 0.16), m["calcario"], "cocho")
    box((0.35, 1.05, 0.02), (1.45, 0.8, 0.31), m["agua"], "agua")
    if v >= 1:
        box((1.1, 1.4, 0.04), (0.7, 0.8, 1.78), m["reed"], "esteira_cobertura")
        anfora((0.1, 0.15), 0.0, m, 0.55)
        anfora((0.25, 1.5), 0.0, m, 0.5)
    return (0.0, 0.0)


def geral_armas(v=0):
    """Cavalete de armas (base 0,8 × 1,7): lanças de bronze, escudos de couro; v1 com khopesh e arco."""
    m = geral_mats()
    for y in (0.1, 1.6):
        box((0.08, 0.08, 1.1), (0.4, y, 0.55), m["post"], "pe")
    box((0.1, 1.6, 0.08), (0.4, 0.85, 1.05), m["beam"], "trave")
    box((0.1, 1.6, 0.08), (0.4, 0.85, 0.3), m["beam"], "trave_baixa")
    for k in range(4 if v == 0 else 2):
        y = 0.3 + k * 0.35
        tube("lanca", [(0.45, y, 0.0), (0.38, y, 1.9)], 0.018, m["wood"], 4)
        M.frustum(0.04, 0.0, 0.16, 1.9, m["bronze"], 4, "ponta", at=(0.38, y))
    for k, y in enumerate((0.45, 1.15)):
        s = M.cylinder(0.26, 0.05, 0.0, m["couro"], 12, name="escudo")
        s.rotation_euler = (0, math.pi / 2 - 0.2, 0)
        s.location = (0.28, y, 0.55)
        M.cylinder(0.06, 0.06, 0.0, m["bronze"], 8, name="umbo").location = (0.25, y, 0.55)
    if v == 1:
        tube("khopesh", [(0.33, 1.3, 1.0), (0.33, 1.32, 0.7), (0.33, 1.45, 0.5)], 0.025, m["bronze"], 4)
        tube("arco", [(0.33, 0.9, 1.0), (0.3, 1.05, 0.65), (0.33, 0.95, 0.3)], 0.02, m["wood"], 4)
    return (0.0, 0.0)


def geral_cestos():
    """Cestos de vime com grãos, tâmaras e peixe seco, e uma esteira (base 1,3 × 1,0)."""
    m = geral_mats()
    box((1.3, 1.0, 0.02), (0.65, 0.5, 0.01), m["reed"], "esteira")
    for (x, y, mat, r) in ((0.3, 0.3, "tamara", 0.2), (0.75, 0.25, "fava", 0.18), (0.4, 0.75, "peixe", 0.18), (1.0, 0.7, "lentilha", 0.2)):
        M.frustum(r, r + 0.04, 0.28, 0.02, m["palha"], 12, "cesto", at=(x, y))
        M.frustum(r + 0.02, 0.04, 0.12, 0.3, m[mat], 12, "monte", at=(x, y))
    return (0.0, 0.0)

BUILDERS = {
    "jard_papiro_a": (jard_papiro_a, SMALL), "jard_papiro_b": (jard_papiro_b, SMALL), "jard_papiro_c": (jard_papiro_c, SMALL),
    "jard_lenha": (jard_lenha, MID),
    "forn_lenha_b": (forn_lenha_b, MID), "forn_lenha_c": (forn_lenha_c, MID), "forn_agua_b": (forn_agua_b, MID),
    "forn_agua_c": (forn_agua_c, MID), "forn_bigorna_b": (forn_bigorna_b, MID),
    "jard_fonte": (jard_fonte, MID), "jard_shaduf": (jard_shaduf, LARGE), "jard_pergola": (jard_pergola, PORTAL),
    "jard_lampiao": (jard_lampiao, SMALL), "jard_estatua": (jard_estatua, SMALL), "jard_vasos": (jard_vasos, SMALL),
    "jard_banco": (jard_banco, SMALL), "jard_canteiro": (jard_canteiro, MID), "jard_jarras": (jard_jarras, SMALL),
    "merc_deposito": (escala(merc_deposito, 1.5), HOUSE), "merc_pesagem": (escala(merc_pesagem, 1.5), HOUSE),
    "merc_casa": (escala(merc_casa, 1.5), HOUSE), "merc_casa_b": (escala(lambda: merc_casa(1), 1.5), HOUSE),
    "totem_v3": (totem_v3, ((128, 176), (64, 152))),
    "merc_banca_peixe": (merc_banca_peixe, MID), "merc_banca_tamaras": (merc_banca_tamaras, MID),
    "merc_mastro": (merc_mastro, WIDE), "merc_balanca": (merc_balanca, SMALL), "merc_jarros": (merc_jarros, SMALL),
    "merc_cestos": (merc_cestos, SMALL), "merc_tocha": (merc_tocha, SMALL), "merc_tecidos": (merc_tecidos, SAIL),
    "merc_portal": (merc_portal, PORTAL), "merc_tapete": (merc_tapete, MID), "merc_sacos": (merc_sacos, SMALL),
    "merc_jarros_chao": (merc_jarros_chao, SMALL),
    "forn_forja": (escala(forn_forja, 1.0, 1.5), HOUSE), "forn_casa": (escala(forn_casa, 1.1), HOUSE),
    "forn_grande": (forn_grande, LARGE), "forn_menor": (forn_menor, MID),
    "forn_menor_b": (forn_menor_b, MID), "forn_bigorna": (forn_bigorna, MID), "forn_agua": (forn_agua, SMALL),
    "forn_lenha": (forn_lenha, MID), "forn_muro": (forn_muro, MID), "forn_braseiro": (forn_braseiro, SMALL),
    "forn_torre": (forn_torre, MID), "forn_caixa": (forn_caixa, SMALL), "forn_escoria": (forn_escoria, SMALL),
    "forn_tina": (forn_tina, SMALL),
}

for _t in ("merc", "forn", "jard", "sal", "carav", "pedra", "cais"):
    for _v in range(3):
        BUILDERS["%s_fileira_%s" % (_t, "abc"[_v])] = (_fileira(_t, _v), MID)

for _name, _fn, _cv in (
        ("sinos_esfinge", escala(lambda: sinos_esfinge(0), 1.2), MID), ("sinos_esfinge_b", escala(lambda: sinos_esfinge(1), 1.2), MID),
        ("sinos_estela", sinos_estela, MID),
        ("sinos_trave_lua", lambda: sinos_trave("lua"), MID), ("sinos_trave_sol", lambda: sinos_trave("sol"), MID),
        ("sinos_trave_estrela", lambda: sinos_trave("estrela"), MID), ("sinos_sino_lua", lambda: sinos_sino("lua"), MID),
        ("sinos_sino_sol", lambda: sinos_sino("sol"), MID), ("sinos_sino_estrela", lambda: sinos_sino("estrela"), MID), ("sinos_braseiro", sinos_braseiro, SMALL), ("sinos_braseiro_b", sinos_braseiro_b, SMALL),
        ("sinos_estandarte", sinos_estandarte, MID), ("sinos_estatua", sinos_estatua, SMALL), ("sinos_portico", sinos_portico, LARGE), ("sinos_oferenda", lambda: sinos_oferenda(0), SMALL),
        ("sinos_oferenda_b", lambda: sinos_oferenda(1), SMALL),
        ("escr_mesa", lambda: escr_mesa(0), SMALL), ("escr_mesa_b", lambda: escr_mesa(1), MID),
        ("escr_estante", lambda: escr_estante(0), MID), ("escr_estante_b", lambda: escr_estante(1), MID),
        ("escr_estante_c", lambda: escr_estante(2), MID), ("escr_toldo", escr_toldo, MID), ("escr_escriba", lambda: escr_escriba(0), SMALL), ("escr_escriba_b", lambda: escr_escriba(1), SMALL),
        ("escr_estela", lambda: escr_estela(0), MID), ("escr_estela_b", lambda: escr_estela(1), MID),
        ("arq_estante", lambda: escr_estante(0, True), MID), ("arq_estante_b", lambda: escr_estante(1, True), MID),
        ("arq_estante_c", lambda: escr_estante(2, True), MID), ("arq_sarcofago", lambda: arq_sarcofago(0), MID),
        ("arq_sarcofago_b", lambda: arq_sarcofago(1), MID), ("arq_estela", arq_estela, MID)):
    BUILDERS[_name] = (_fn, _cv)

for _name, _fn, _cv in (
        ("geral_rede_a", lambda: geral_rede(0), MID), ("geral_rede_b", lambda: geral_rede(1), MID),
        ("geral_fardos_a", lambda: geral_fardos(0), SMALL), ("geral_fardos_b", lambda: geral_fardos(1), SMALL),
        ("geral_fardos_c", lambda: geral_fardos(2), SMALL), ("geral_jarros_a", lambda: geral_jarros(0), SMALL),
        ("geral_jarros_b", lambda: geral_jarros(1), SMALL), ("geral_corda_a", lambda: geral_corda(0), SMALL),
        ("geral_corda_b", lambda: geral_corda(1), SMALL), ("geral_carroca_a", lambda: geral_carroca(0), MID),
        ("geral_carroca_b", lambda: geral_carroca(1), MID), ("geral_tenda_a", lambda: geral_tenda(0), LARGE),
        ("geral_tenda_b", lambda: geral_tenda(1), LARGE), ("geral_estela_c", geral_estela_c, SMALL),
        ("geral_poco_a", lambda: geral_poco(0), MID), ("geral_poco_b", lambda: geral_poco(1), MID), ("carav_poco", lambda: geral_poco(2), MID),
        ("geral_armas_a", lambda: geral_armas(0), MID), ("geral_armas_b", lambda: geral_armas(1), MID),
        ("geral_cestos", geral_cestos, SMALL),
        ("geral_estante_a", girar(lambda: escr_estante(0), -90, (0.0, 1.5)), MID),
        ("geral_estante_b", girar(lambda: escr_estante(1), -90, (0.0, 1.5)), MID),
        ("geral_estante_c", girar(lambda: escr_estante(2), -90, (0.0, 1.5)), MID)):
    BUILDERS[_name] = (_fn, _cv)

MONUMENTO = ((448, 512), (224, 470))
for _name, _fn in (("marco_templo", marco_templo), ("marco_farol", marco_farol), ("marco_obelisco", marco_obelisco),
                    ("marco_obelisco_sal", lambda: marco_obelisco(True)), ("marco_arco", marco_arco)):
    BUILDERS[_name] = (_fn, MONUMENTO)

for _name, _fn, _cv in (
        ("terra_portao", terra_portao, LARGE),
        ("terra_camelo_deitado_a", escala(lambda: _camelo(True, True), 0.82), SMALL),
        ("terra_camelo_deitado_b", escala(lambda: _camelo(True, False, "manta_b"), 0.82), SMALL),
        ("terra_camelo_pe_a", escala(lambda: _camelo(False, True), 0.9), SMALL),
        ("terra_camelo_pe_b", escala(lambda: _camelo(False, False, "manta_b"), 0.9), SMALL)):
    BUILDERS[_name] = (_fn, _cv)


def terra_tenda(v=0):
    """Tenda de caravana: pano listrado gasto em duas águas sobre três varas, cordas e estacas, tapete na
    entrada (-X), fardos e um odre. Base 3,35 × 2,6 m (1,4 × 1,1 tile), cumeeira ao longo de Y.
    v1: pano azul e creme, aba levantada e um braseiro apagado."""
    m = terra_mats()
    # v2 (Estrada do Sal, 23/12): pano ocre claro com listras de linho cru.
    cor = ((0.42, 0.14, 0.07), (0.08, 0.17, 0.22), (0.6, 0.46, 0.24))[v]
    pano = T.tecido("pano_tenda_b%d" % v, cor, stripe=(0.55, 0.45, 0.28) if v < 2 else (0.74, 0.66, 0.48),
                    along="y", period=0.42, stripe_width=0.32, folds=0.55)
    W, D, H = 3.1, 2.4, 1.85
    for y in (0.25, W / 2 + 0.25, W + 0.05):
        post(D / 2 + 0.1, y, 0.0, H, m, r=0.045)
    tube("cumeeira", [(D / 2 + 0.1, 0.15, H), (D / 2 + 0.1, W + 0.15, H)], 0.035, m["wood"], 5)
    for side in (-1, 1):
        a_ = math.atan2(H - 0.35, D / 2)
        lado = box((0.05, W + 0.1, math.hypot(D / 2, H - 0.35) + 0.05), (D / 2 + 0.1 + side * D / 4, W / 2 + 0.15, (H + 0.35) / 2), pano, "pano",
                   (0, -side * (math.pi / 2 - a_), 0))
    box((D + 0.1, 0.05, 0.25), (D / 2 + 0.1, 0.12, 0.3), pano, "barra")
    for (x, y) in ((-0.25, 0.3), (-0.25, W), (D + 0.4, 0.3), (D + 0.4, W)):
        tube("corda", [(x, y, 0.05), (D / 2 + 0.1 + (0.7 if x > 1 else -0.7), y, 0.9)], 0.012, m["rope_dark"], 3)
        box((0.05, 0.05, 0.18), (x, y, 0.06), m["wood"], "estaca")
    box((1.0, 1.4, 0.03), (-0.1, W / 2 + 0.15, 0.02), m["manta" if v == 0 else "manta_b"], "tapete")
    for (x, y) in ((0.6, 0.55), (0.75, 0.95)):
        box((0.5, 0.38, 0.34), (x, y, 0.17), m["linho"], "fardo", (0, 0, 0.3))
    elipse((0.3, 0.22, 0.4), (0.4, W - 0.25, 0.2), m["pelo_esc"], "odre")
    if v == 1:
        box((0.04, 1.0, 0.7), (-0.05, W / 2 + 0.15, 1.2), pano, "aba_levantada", (0, 0.9, 0))
        M.cylinder(0.2, 0.1, 0.0, m["calcario"], 10, at=(-0.55, 1.0), name="fogueira")
        for k in range(3):
            tube("lenha", [(-0.7 + k * 0.1, 0.9, 0.12), (-0.4, 1.1 - k * 0.08, 0.14)], 0.025, m["pelo_esc"], 4)
    return (0.0, 0.0)


def terra_marco(v=0):
    """Marco de estrada: pedra de arenito com o sinal do caminho gravado (0,48 × 0,48 m). v2 tombado."""
    m = terra_mats()
    pedra = T.liso("marco_estrada_v1", (0.46, 0.34, 0.19), 0.9, 6.0)
    relevo = T.liso("marco_estrada_relevo_v1", (0.30, 0.21, 0.11), 0.9, 6.0)
    if v < 2:
        box((0.48, 0.48, 0.12), (0.24, 0.24, 0.06), m["pedra_t_esc"], "base")
        h = 0.95 if v == 0 else 0.75
        box((0.32, 0.32, h), (0.24, 0.24, 0.12 + h / 2), pedra, "pedra")
        if v == 0:
            M.frustum(0.23, 0.0, 0.18, 0.12 + h, pedra, 4, "ponta", at=(0.24, 0.24))
        else:
            elipse((0.34, 0.34, 0.2), (0.24, 0.24, 0.12 + h), pedra, "topo")
        for k in range(3):
            box((0.16 - k * 0.03, 0.03, 0.05), (0.24, 0.075, 0.35 + k * 0.17), relevo, "sinal")
        box((0.03, 0.14, 0.05), (0.075, 0.24, 0.55), relevo, "seta")
        box((0.33, 0.33, 0.05), (0.24, 0.24, 0.3), m["pinta_ocre"], "faixa")
    else:
        box((0.48, 0.48, 0.1), (0.24, 0.24, 0.05), m["pedra_t_esc"], "base")
        box((0.32, 0.85, 0.3), (0.3, 0.55, 0.16), pedra, "pedra_tombada", (0.05, 0.0, 0.25))
        box((0.03, 0.4, 0.05), (0.135, 0.5, 0.25), relevo, "sinal")
        box((0.18, 0.14, 0.08), (0.05, 0.05, 0.04), pedra, "lasca")
    return (0.0, 0.0)


def terra_muro():
    """Muro quebrado meio enterrado: trecho de 3,6 m ao longo de X (desce para a esquerda), topo irregular,
    um bloco caído e areia acumulada só como volume (sem pintura no chão)."""
    m = terra_mats()
    L, D = 3.6, 0.9
    alturas = (0.55, 0.9, 0.75, 0.4, 0.62, 0.3)
    passo = L / len(alturas)
    for k, h in enumerate(alturas):
        box((passo + 0.02, D * 0.8, h), (k * passo + passo / 2, D / 2, h / 2), m["pedra_t"], "trecho")
        box((passo * 0.6, D * 0.82, 0.08), (k * passo + passo / 2, D / 2, h - 0.02), m["pedra_t_esc"], "coroa")
    box((0.5, 0.4, 0.3), (2.6, -0.15, 0.15), m["pedra_t"], "bloco_caido", (0.2, 0.1, 0.5))
    box((0.3, 0.25, 0.2), (1.2, -0.2, 0.1), m["pedra_t_esc"], "lasca", (0.0, 0.3, 0.9))
    areia = T.liso("areia_volume_v1", (0.50, 0.38, 0.21), 0.95, 3.0)
    elipse((1.6, 0.6, 0.35), (0.9, 0.1, 0.0), areia, "duna")
    elipse((1.2, 0.5, 0.3), (3.0, 0.15, 0.0), areia, "duna")
    return (0.0, 0.0)


for _name, _fn, _cv in (("terra_tenda_a", lambda: terra_tenda(0), LARGE), ("sal_tenda", lambda: terra_tenda(2), LARGE), ("terra_tenda_b", lambda: terra_tenda(1), LARGE),
        ("terra_marco_a", lambda: terra_marco(0), SMALL), ("terra_marco_b", lambda: terra_marco(1), SMALL),
        ("terra_marco_c", lambda: terra_marco(2), SMALL), ("terra_muro", terra_muro, MID)):
    BUILDERS[_name] = (_fn, _cv)


def escr_estela_grande():
    """Marco do Pátio dos Escribas: estela grande de calcário em dois degraus, topo arredondado com o disco
    alado, registro pintado com o escriba diante de Thoth e colunas de texto gravado. Cerca de 3 m."""
    m = norte_mats()
    box((1.3, 0.8, 0.22), (0.45, 0.3, 0.11), m["calcario"], "degrau")
    box((1.1, 0.6, 0.2), (0.45, 0.3, 0.32), m["calcario"], "degrau")
    box((1.12, 0.62, 0.05), (0.45, 0.3, 0.4), m["pinta_azul"], "friso")
    W, Hs = 0.95, 2.35
    box((W, 0.3, Hs), (0.45, 0.3, 0.42 + Hs / 2), m["calcario_liso"], "estela")
    topo = M.cylinder(W / 2, 0.3, 0.0, m["calcario_liso"], 18, name="topo")
    topo.rotation_euler = (math.pi / 2, 0, 0)
    topo.location = (0.45, 0.45, 0.42 + Hs)
    box((0.5, 0.02, 0.1), (0.45, 0.14, 0.42 + Hs + 0.22), m["gold"], "disco_alado")
    box((0.12, 0.02, 0.12), (0.45, 0.135, 0.42 + Hs + 0.22), m["pinta_vermelha"], "disco")
    # Registro pintado: o escriba (vermelho-ocre) diante de Thoth (azul), sobre fundo claro.
    box((W - 0.12, 0.02, 0.55), (0.45, 0.145, 0.42 + Hs - 0.35), m["papiro"] if "papiro" in m else m["pinta_ocre"], "registro")
    box((0.1, 0.02, 0.36), (0.3, 0.135, 0.42 + Hs - 0.38), m["pinta_vermelha"], "escriba")
    box((0.1, 0.02, 0.4), (0.62, 0.135, 0.42 + Hs - 0.36), m["pinta_azul"], "thoth")
    box((0.14, 0.02, 0.06), (0.67, 0.13, 0.42 + Hs - 0.14), m["pinta_azul"], "bico_ibis")
    glifos(0.148, 0.08, 0.82, 0.55, 0.42 + Hs - 0.7, m, 5, 91, mat="tinta", axis="y")
    for (x, y) in ((-0.05, 0.0), (0.95, -0.05)):
        M.frustum(0.08, 0.12, 0.12, 0.0, m["pinta_vermelha"], 6, "flor_oferta", at=(x, y))
    return (0.0, 0.0)


def escr_esteira(v=0):
    """Esteira de junco com rolos de papiro abertos secando, presos por pedrinhas; v1 com rolos enrolados e paleta."""
    m = norte_mats()
    esteira = T.tecido("esteira_junco_b1", (0.46, 0.35, 0.17), stripe=(0.30, 0.21, 0.09), along="x", period=0.12, stripe_width=0.4, folds=0.2)
    pap = m["papyrus"]
    box((1.3, 0.9, 0.03), (0.65, 0.45, 0.015), esteira, "esteira")
    folhas = ((0.35, 0.3), (0.8, 0.28), (0.4, 0.65), (0.95, 0.66)) if v == 0 else ((0.4, 0.3), (0.85, 0.62))
    for (x, y) in folhas:
        box((0.36, 0.26, 0.012), (x, y, 0.04), pap, "folha")
        for (dx, dy) in ((-0.16, -0.11), (0.16, 0.11)):
            elipse((0.05, 0.05, 0.04), (x + dx, y + dy, 0.05), m["calcario"], "pedrinha", seg=6)
        box((0.2, 0.01, 0.012), (x, y - 0.03, 0.047), m["tinta"], "linha")
    if v == 1:
        for k in range(3):
            rolo = M.cylinder(0.04, 0.32, 0.0, pap, 8, name="rolo")
            rolo.rotation_euler = (0, math.pi / 2, 0.3 * k)
            rolo.location = (0.75 + k * 0.05, 0.2 + k * 0.1, 0.07)
        box((0.25, 0.06, 0.02), (0.35, 0.7, 0.04), m["wood"], "paleta")
    return (0.0, 0.0)


def escr_potes():
    """Bandeja baixa com potes de tinta preta e vermelha, jarro de água, paleta e cálamos."""
    m = norte_mats()
    box((0.7, 0.5, 0.06), (0.35, 0.25, 0.03), m["wood"], "bandeja")
    for (x, y, mat) in ((0.18, 0.15, "tinta"), (0.32, 0.12, "pinta_vermelha"), (0.2, 0.35, "pinta_azul")):
        M.cylinder(0.06, 0.08, 0.06, m["clay"], 10, at=(x, y), name="pote")
        M.cylinder(0.045, 0.01, 0.14, m[mat], 10, at=(x, y), name="tinta")
    M.cylinder(0.09, 0.22, 0.06, m["clay"], 10, at=(0.52, 0.32), name="jarro")
    M.frustum(0.09, 0.05, 0.08, 0.28, m["clay"], 10, "gargalo", at=(0.52, 0.32))
    box((0.3, 0.07, 0.02), (0.45, 0.1, 0.07), m["wood"], "paleta")
    for k in range(3):
        tube("calamo", [(0.1 + k * 0.03, 0.42, 0.07), (0.4 + k * 0.03, 0.47, 0.08)], 0.006, m["reed"], 3)
    return (0.0, 0.0)


def escr_varal():
    """Varal de papiros: dois postes de cedro, corda com folhas recém-copiadas penduradas."""
    m = norte_mats()
    for y in (0.0, 1.6):
        box((0.2, 0.2, 0.1), (0.15, y + 0.1, 0.05), m["calcario"], "sapata")
        post(0.15, y + 0.1, 0.1, 1.45, m, r=0.04)
    tube("corda", [(0.15, 0.1, 1.5), (0.15, 0.5, 1.44), (0.15, 0.9, 1.42), (0.15, 1.3, 1.44), (0.15, 1.7, 1.5)], 0.012, m["rope_dark"], 3)
    for k, y in enumerate((0.35, 0.65, 0.95, 1.25)):
        box((0.012, 0.24, 0.36), (0.15, y, 1.43 - 0.18 - (0.02 if k in (1, 2) else 0.0)), m["papyrus"], "folha", (0.05 * (-1) ** k, 0, 0))
        box((0.014, 0.16, 0.02), (0.15, y, 1.36), m["tinta"], "linha")
        box((0.014, 0.12, 0.02), (0.15, y, 1.3), m["pinta_vermelha" if k == 1 else "tinta"], "linha")
    return (0.0, 0.0)


for _name, _fn, _cv in (("escr_estela_grande", escr_estela_grande, LARGE), ("escr_esteira", lambda: escr_esteira(0), MID),
        ("escr_esteira_b", lambda: escr_esteira(1), MID), ("escr_potes", escr_potes, SMALL), ("escr_varal", escr_varal, MID)):
    BUILDERS[_name] = (_fn, _cv)


def arq_mats():
    m = norte_mats()
    m.update({
        "granito_s": T.blocos("granito_sarc_v1", (0.20, 0.19, 0.19), block=(0.9, 0.5), mortar=0.0, joint=0.0),
        "calc_s": T.blocos("calcario_sarc_v2", (0.42, 0.37, 0.29), block=(0.7, 0.45), mortar=0.012, joint=0.1),
        "ouro_s": T.liso("ouro_sarc_v1", (0.80, 0.58, 0.20), 0.45, 2.0),
        "azul_s": T.liso("lapis_sarc_v1", (0.10, 0.22, 0.42), 0.7),
        "cedro_s": T.liso("cedro_pintado_v1", (0.42, 0.24, 0.12), 0.7, 2.5),
        "preto_s": T.liso("betume_v1", (0.07, 0.06, 0.06), 0.55),
        "pele_s": T.liso("rosto_ocre_v1", (0.62, 0.36, 0.16), 0.7),
    })
    return m


def arq_sarcofago(v=0):
    """Sarcófagos do Arquivo, na base 0,9 × 2,1 m do kit antigo (cabeceira para o fundo, +Y).
    v0: caixa de granito com tampa antropoide pintada (rosto dourado, nemes azul, colar, braços cruzados).
    v1: caixa de calcário com tampa deslizada de lado, rachada, interior escuro à vista e lasca no chão.
    v2: ataúde de cedro pintado com olhos de Hórus e faixas de texto, tampa caída encostada."""
    m = arq_mats()
    X, Y = 0.82, 1.95
    cx, cy = 0.45, 1.05
    sombra_contato(m, cx - X / 2, cy - Y / 2, cx + X / 2, cy + Y / 2)
    if v == 0:
        box((X, Y, 0.5), (cx, cy, 0.25), m["granito_s"], "caixa")
        box((X + 0.06, Y + 0.06, 0.06), (cx, cy, 0.03), m["granito_s"], "soco")
        box((X + 0.01, 0.06, 0.32), (cx, cy - Y / 2 + 0.2, 0.25), m["ouro_s"], "faixa_pes")
        sinais("x", lambda z: X / 2, 0.12, 0.45, m["ouro_s"], None, 7) if False else None
        glifos(cx - X / 2, cy - Y / 2 + 0.35, cy + Y / 2 - 0.15, 0.1, 0.45, m, 4, 51, mat="ouro_s", axis="x")
        glifos(cy - Y / 2, cx - X / 2 + 0.12, cx + X / 2 - 0.12, 0.1, 0.45, m, 2, 52, mat="ouro_s", axis="y")
        # Tampa: corpo afunilado aos pés, ombros largos, cabeça com nemes.
        box((X + 0.02, Y + 0.02, 0.07), (cx, cy, 0.535), m["granito_s"], "tampa_laje")
        elipse((X * 0.86, Y * 0.9, 0.26), (cx, cy - 0.03, 0.57), m["cedro_s"], "tampa", seg=16)
        elipse((0.66, 0.5, 0.36), (cx, cy + Y / 2 - 0.34, 0.64), m["azul_s"], "nemes", seg=14)
        for k in range(4):
            box((0.72 - k * 0.05, 0.025, 0.02), (cx, cy + Y / 2 - 0.5 + k * 0.08, 0.75), m["ouro_s"], "listra")
        elipse((0.3, 0.24, 0.24), (cx, cy + Y / 2 - 0.42, 0.74), m["ouro_s"], "rosto", seg=12)
        box((0.04, 0.03, 0.12), (cx, cy + Y / 2 - 0.47, 0.74), m["azul_s"], "barba")
        for (dy, mat) in ((0.0, "azul_s"), (0.07, "ouro_s"), (0.14, "pinta_vermelha"), (0.21, "ouro_s")):
            box((0.62 - dy, 0.06, 0.03), (cx, cy + 0.45 - dy, 0.69 - dy * 0.15), m[mat], "colar")
        for sgn in (-1, 1):
            tube("braco", [(cx + sgn * 0.26, cy + 0.15, 0.66), (cx - sgn * 0.08, cy - 0.12, 0.7)], 0.045, m["pele_s"], 6)
        box((0.06, 0.9, 0.02), (cx, cy - 0.55, 0.69), m["ouro_s"], "faixa_texto")
    elif v == 1:
        box((X, Y, 0.55), (cx, cy, 0.275), m["calc_s"], "caixa")
        box((X - 0.14, Y - 0.14, 0.02), (cx, cy, 0.545), m["hole"], "interior")
        box((X + 0.04, 0.05, 0.42), (cx, cy - Y / 2 + 0.01, 0.3), m["pinta_azul"], "friso")
        glifos(cx - X / 2, cy - Y / 2 + 0.2, cy + Y / 2 - 0.2, 0.12, 0.48, m, 5, 61, axis="x")
        box((X + 0.04, Y * 0.85, 0.12), (cx + 0.12, cy + 0.32, 0.62), m["calc_s"], "tampa", (0, 0, math.radians(-9)))
        box((0.02, 0.5, 0.125), (cx + 0.05, cy + 0.1, 0.62), m["hole"], "racha", (0, 0, math.radians(20)))
        box((0.3, 0.22, 0.1), (cx - 0.55, cy - 0.7, 0.05), m["calc_s"], "lasca", (0.2, 0.1, 0.6))
    else:
        box((X - 0.05, Y - 0.05, 0.42), (cx, cy, 0.21), m["cedro_s"], "ataude")
        box((X - 0.03, 0.05, 0.44), (cx, cy - Y / 2 + 0.03, 0.22), m["pinta_ocre"], "pes")
        for (y0, mat) in ((-0.55, "azul_s"), (-0.1, "ouro_s"), (0.35, "azul_s")):
            box((0.015, 0.07, 0.36), (cx - X / 2 + 0.02, cy + y0, 0.21), m[mat], "faixa")
            box((X - 0.02, 0.07, 0.015), (cx, cy + y0, 0.425), m[mat], "faixa_topo")
        for (y0) in (0.6, 0.78):
            elipse((0.02, 0.06, 0.035), (cx - X / 2 + 0.01, cy + y0, 0.28), m["pinta_vermelha"] if False else m["preto_s"], "olho_horus", seg=8)
            box((0.012, 0.08, 0.012), (cx - X / 2 + 0.005, cy + y0, 0.33), m["preto_s"], "sobrancelha")
        glifos(cx - X / 2 + 0.01, cy - 0.45, cy + 0.25, 0.08, 0.38, m, 3, 71, axis="x")
        box((0.08, Y - 0.15, 0.6), (cx + X / 2 + 0.12, cy, 0.3), m["cedro_s"], "tampa_caida", (0, math.radians(-25), 0))
        box((0.012, Y - 0.4, 0.06), (cx + X / 2 + 0.05, cy, 0.42), m["ouro_s"], "faixa_tampa", (0, math.radians(-25), 0))
    return (0.0, 0.0)


def geral_obelisco(v=0):
    """Obelisco pequeno de rua (o "pillar" antigo, a peça que mais se repete): soco de dois degraus, fuste
    afunilado com coluna de sinais nas duas faces e piramídio. v0 inteiro com piramídio dourado; v1 lascado no
    alto, sem piramídio, com o bloco caído ao pé; v2 com faixa pintada (azul e vermelho) e piramídio de bronze."""
    m = norte_mats()
    pedra = T.liso("arenito_obel_v3", (0.36, 0.25, 0.14), 0.85) if v != 1 else T.liso("arenito_obel_gasto_v3", (0.32, 0.24, 0.15), 0.9)
    box((0.62, 0.62, 0.14), (0.0, 0.0, 0.07), m["calcario"], "soco")
    box((0.46, 0.46, 0.14), (0.0, 0.0, 0.21), pedra, "degrau")
    w0, w1, h = 0.17, 0.11, 1.82 if v != 1 else 1.5
    fuste = M.frustum(w0 * math.sqrt(2), w1 * math.sqrt(2) * (1.0 if v != 1 else 1.12), h, 0.28, pedra, 4, "fuste")
    half = lambda z: w0 + (w1 - w0) * (z - 0.28) / 1.82
    relevo = T.liso("relevo_obel_v1", (0.25, 0.21, 0.15), 0.85)
    sinais("y", half, 0.55, 0.28 + h - 0.15, relevo, None, 31 + v)
    sinais("x", half, 0.55, 0.28 + h - 0.2, relevo, None, 41 + v)
    if v == 0:
        M.frustum(w1 * math.sqrt(2), 0.0, 0.34, 0.28 + h, m["gold"], 4, "piramidio")
    elif v == 2:
        M.frustum(w1 * math.sqrt(2), 0.0, 0.34, 0.28 + h, T.bronze("bronze_obel_v1", (0.45, 0.30, 0.12), (0.2, 0.42, 0.33)), 4, "piramidio")
        for (z, mat) in ((0.42, "pinta_azul"), (0.5, "pinta_vermelha"), (0.58, "pinta_azul")):
            w = half(z) + 0.012
            box((2 * w, 2 * w, 0.06), (0.0, 0.0, z), m[mat], "faixa")
    else:
        box((0.2, 0.06, 0.1), (0.04, 0.06, 0.28 + h + 0.02), pedra, "dente_partido", (0.0, 0.25, 0.0))
        box((0.2, 0.24, 0.2), (-0.45, 0.25, 0.1), pedra, "bloco_caido", (0.15, 0.3, 0.8))
        box((0.1, 0.08, 0.06), (0.3, -0.42, 0.03), pedra, "caco", (0.3, 0.2, 0.4))
    return (0.62, 0.62)


def arq_anubis():
    """Anúbis deitado sobre o santuário-arca: arca preta com friso dourado e varais, chacal de betume com orelhas
    altas, colar e faixas douradas. Peça de destaque no lugar da estátua do Arquivo."""
    m = arq_mats()
    box((0.6, 1.1, 0.55), (0.0, 0.0, 0.3), m["preto_s"], "arca")
    box((0.64, 1.14, 0.06), (0.0, 0.0, 0.6), m["ouro_s"], "cornija")
    box((0.62, 1.12, 0.04), (0.0, 0.0, 0.05), m["ouro_s"], "base")
    for y in (-0.35, 0.0, 0.35):
        box((0.62, 0.04, 0.4), (0.0, y, 0.3), m["ouro_s"], "pilar_dourado")
    for x in (-0.36, 0.36):
        tube("varal", [(x, -0.75, 0.1), (x, 0.75, 0.1)], 0.025, m["wood"], 5)
    k = 1.6
    z0 = 0.63
    P = lambda x, y, z: (x * k, y * k, z0 + (z - z0) * k)
    elipse((0.3 * k, 0.7 * k, 0.24 * k), P(0.0, 0.05, 0.74), m["preto_s"], "corpo", seg=14)
    for x in (-0.08, 0.08):
        box((0.06 * k, 0.32 * k, 0.05 * k), P(x, -0.3, 0.66), m["preto_s"], "pata")
    tube("pescoco", [P(0.0, -0.18, 0.75), P(0.0, -0.28, 0.98)], 0.07 * k, m["preto_s"], 8)
    elipse((0.15 * k, 0.19 * k, 0.15 * k), P(0.0, -0.3, 1.02), m["preto_s"], "cabeca", seg=10)
    tube("focinho", [P(0.0, -0.36, 1.0), P(0.0, -0.5, 0.98)], 0.035 * k, m["preto_s"], 6)
    for x in (-0.05, 0.05):
        M.frustum(0.04 * k, 0.005, 0.15 * k, P(0, 0, 1.07)[2], m["preto_s"], 4, "orelha", at=P(x, -0.28, 0)[:2])
        box((0.02, 0.02, 0.02), P(x * 0.9, -0.4, 1.04), m["ouro_s"], "olho")
    box((0.18 * k, 0.05 * k, 0.04 * k), P(0.0, -0.26, 0.88), m["ouro_s"], "colar")
    elipse((0.1 * k, 0.28 * k, 0.08 * k), P(0.0, 0.42, 0.66), m["preto_s"], "cauda", seg=8)
    return (0.8, 1.6)


def arq_entulho(v=0):
    """Entulho de templo: blocos gravados tombados e um tambor de coluna, sem o liso das pedras antigas."""
    m = arq_mats()
    relevo = T.liso("relevo_obel_v1", (0.25, 0.21, 0.15), 0.85)
    box((0.55, 0.4, 0.32), (0.0, 0.0, 0.16), m["calcario"], "bloco", (0, 0, 0.3))
    box((0.4, 0.015, 0.2), (0.07, -0.24, 0.18), relevo, "registro", (0, 0, 0.3))
    glifos(-0.21, -0.1, 0.25, 0.05, 0.28, m, 2, 81 + v, mat="tinta", axis="x")
    tambor = M.cylinder(0.26, 0.34, 0.0, m["calcario_liso"], 14, at=(0.0, 0.0), name="tambor")
    tambor.rotation_euler = (math.radians(90), 0, math.radians(35 + 40 * v))
    tambor.location = (0.55, 0.45, 0.26)
    for k in range(3):
        box((0.16, 0.12, 0.09), (-0.4 + k * 0.25, 0.45 - k * 0.12, 0.045), m["calcario"], "caco", (0.2 * k, 0.3, 0.7 * k))
    if v == 1:
        box((0.5, 0.35, 0.25), (-0.2, 0.55, 0.12), m["granito"], "bloco_granito", (0, 0.1, -0.4))
    return (1.3, 1.1)


for _name, _fn, _cv in (("arq_sarcofago", lambda: arq_sarcofago(0), MID), ("arq_sarcofago_b", lambda: arq_sarcofago(1), MID),
        ("arq_sarcofago_c", lambda: arq_sarcofago(2), MID), ("geral_obelisco_a", lambda: geral_obelisco(0), SMALL),
        ("geral_obelisco_b", lambda: geral_obelisco(1), SMALL), ("geral_obelisco_c", lambda: geral_obelisco(2), SMALL),
        ("arq_anubis", arq_anubis, SMALL), ("arq_entulho", lambda: arq_entulho(0), SMALL), ("arq_entulho_b", lambda: arq_entulho(1), SMALL)):
    BUILDERS[_name] = (_fn, _cv)


def pere_entulho(v=0):
    """Entulho da Escadaria dos Peregrinos (24/12, no lugar do entulho cinza, que lia como cadeira): blocos de
    arenito quente deitados e partidos, de tamanhos diferentes, um deles rachado em dois, e lascas em volta."""
    m = arq_mats()
    are = T.liso("arenito_entulho_v2", (0.47, 0.31, 0.16), 0.85, 2.5)
    are_esc = T.liso("arenito_entulho_esc_v2", (0.36, 0.23, 0.12), 0.85, 2.5)
    quebra = T.liso("arenito_quebra_v2", (0.60, 0.43, 0.24), 0.9, 2.0)
    s = 1.0 if v == 0 else 0.9
    # Bloco grande deitado, com a quina partida (face clara da quebra).
    box((0.62 * s, 0.42 * s, 0.24), (0.0, 0.0, 0.12), are, "bloco", (0.0, 0.03, 0.25 + 0.5 * v))
    box((0.16, 0.2, 0.1), (0.26 * s, -0.12, 0.22), quebra, "quebra", (0.4, 0.2, 0.25 + 0.5 * v))
    # Bloco rachado em dois, as metades afastadas e inclinadas.
    for k, (x, y, r) in enumerate(((0.62, 0.32, 0.12), (0.86, 0.5, -0.18))):
        box((0.26, 0.3, 0.18), (x, y, 0.09), are_esc if k else are, "metade", (r, 0.06, -0.6 + v * 0.9))
    box((0.02, 0.28, 0.16), (0.74, 0.41, 0.09), m["hole"], "racha", (0.0, 0.0, -0.6 + v * 0.9))
    # Bloco pequeno meio tombado.
    box((0.24, 0.2, 0.15), (-0.42, 0.42, 0.08), are_esc, "bloco_peq", (0.2, 0.15, 0.9 + v))
    # Lascas em volta.
    for k, (x, y) in enumerate(((-0.4, -0.25), (0.35, -0.42), (0.05, 0.55), (1.05, 0.2))[: 4 - v]):
        box((0.1 + 0.03 * (k % 2), 0.08, 0.05), (x, y, 0.025), quebra if k % 2 else are, "lasca", (0.3 * k, 0.2, 0.8 * k))
    return (1.3, 1.1)


BUILDERS["pere_entulho"] = (lambda: pere_entulho(0), SMALL)
BUILDERS["pere_entulho_b"] = (lambda: pere_entulho(1), SMALL)


def sem_areia(fn):
    """A mesma peça sem os montes de areia (materiais "areia*"): o par que sem_contorno_areia.py compara."""
    def build():
        extent = fn()
        for obj in [o for o in bpy.data.objects if o.type == "MESH" and o.active_material is not None
                    and o.active_material.name.startswith("areia")]:
            bpy.data.objects.remove(obj, do_unlink=True)
        return extent
    return build


def geral_cabeca(v=0):
    """Cabeça colossal de faraó meio soterrada (no lugar do kit antigo, que lia como um bote virado): rosto de
    calcário voltado para a câmera, nemes listrado azul e ouro com as abas na areia, ureu na testa e duna em volta.
    v0 nariz partido; v1 mais funda, tombada, com racha e areia por cima."""
    m = arq_mats()
    areia = T.liso("areia_cabeca_v1", (0.60, 0.49, 0.32), 0.95)
    nemes = T.tecido("nemes_v1", (0.70, 0.52, 0.20), stripe=(0.12, 0.24, 0.42), along="z", period=0.16, stripe_width=0.45, folds=0)
    pedra = T.liso("calcario_rosto_v1", (0.62, 0.52, 0.38), 0.85)
    dz = 0.0 if v == 0 else -0.22
    elipse((2.2, 2.0, 0.55), (0.0, 0.05, 0.0), areia, "duna")
    elipse((1.6, 1.5, 1.5), (0.0, 0.25, 0.55 + dz), nemes, "nemes")
    for sx in (-1, 1):
        box((0.3, 0.32, 0.8), (sx * 0.62, -0.25, 0.28 + dz), nemes, "aba", (0.12 * sx, 0, 0.18 * sx))
    box((0.82, 0.3, 0.78), (0.0, -0.42, 0.58 + dz), pedra, "rosto")
    elipse((0.84, 0.5, 0.5), (0.0, -0.35, 0.32 + dz), pedra, "queixo")
    box((0.86, 0.32, 0.08), (0.0, -0.44, 0.98 + dz), m["ouro_s"], "testeira")
    tube("ureu", [(0.0, -0.6, 0.96 + dz), (0.0, -0.64, 1.1 + dz), (0.03, -0.6, 1.16 + dz)], 0.035, m["ouro_s"], 5)
    for sx in (-0.2, 0.2):
        box((0.16, 0.03, 0.05), (sx, -0.585, 0.8 + dz), m["preto_s"], "olho")
        box((0.2, 0.03, 0.02), (sx + 0.02, -0.585, 0.86 + dz), m["preto_s"], "sobrancelha")
    nariz = 0.2 if v == 0 else 0.08
    box((0.12, 0.12, nariz), (0.0, -0.62, 0.72 - nariz / 2 + dz), pedra, "nariz")
    box((0.24, 0.03, 0.03), (0.0, -0.585, 0.5 + dz), m["preto_s"] if v == 0 else pedra, "boca")
    box((0.1, 0.1, 0.18), (0.0, -0.58, 0.3 + dz), pedra, "barba")
    elipse((1.0, 0.7, 0.3), (0.55, -0.55, 0.0), areia, "areia_frente")
    if v == 1:
        box((0.02, 0.32, 0.5), (0.18, -0.45, 0.62 + dz), m["hole"], "racha", (0, 0.3, 0))
        elipse((0.9, 0.8, 0.3), (-0.2, 0.45, 1.15 + dz), areia, "areia_topo")
    return (2.2, 2.2)


def soter_mao():
    """Mão colossal de pedra saindo da duna (Santuário Soterrado, no lugar da cabeça de trás, que ficava por cima
    da outra; 24/12): a mesma duna e base da cabeça, antebraço inclinado com a pulseira de ouro e lápis, a palma
    aberta para o céu e os dedos partidos em alturas diferentes."""
    m = arq_mats()
    areia = T.liso("areia_cabeca_v1", (0.60, 0.49, 0.32), 0.95)
    pedra = T.liso("calcario_rosto_v1", (0.62, 0.52, 0.38), 0.85)
    elipse((2.2, 2.0, 0.55), (0.0, 0.05, 0.0), areia, "duna")
    tube("antebraco", [(0.15, 0.3, 0.05), (0.05, 0.1, 0.6), (0.0, 0.0, 0.95)], lambda t: 0.3 - 0.06 * t, pedra, 12)
    tube("pulseira", [(0.03, 0.06, 0.74), (0.02, 0.04, 0.84)], 0.29, m["ouro_s"], 12)
    tube("pulseira_azul", [(0.025, 0.05, 0.78), (0.022, 0.045, 0.8)], 0.3, m["azul_s"], 12)
    box((0.62, 0.26, 0.42), (0.0, -0.02, 1.12), pedra, "palma", (0.25, 0, 0))
    for k, (x, h) in enumerate(((-0.22, 0.42), (-0.075, 0.5), (0.075, 0.28), (0.22, 0.36))):
        box((0.13, 0.15, h), (x, 0.04, 1.33 + h / 2), pedra, "dedo", (0.25, 0, 0))
        if h < 0.4:
            box((0.12, 0.14, 0.03), (x, 0.06, 1.33 + h), m["hole"], "quebra", (0.25, 0, 0))
    tube("polegar", [(-0.3, -0.06, 1.02), (-0.46, -0.08, 1.24)], 0.07, pedra, 8)
    elipse((1.0, 0.7, 0.3), (0.55, -0.55, 0.0), areia, "areia_frente")
    elipse((0.9, 0.8, 0.35), (0.1, 0.35, 0.1), areia, "areia_braco")
    return (2.2, 2.2)


BUILDERS["soter_mao"] = (escala(girar(soter_mao, -45, (0.0, 0.0)), 1.35), MID)


for _name, _fn in (("geral_cabeca_a", lambda: geral_cabeca(0)), ("geral_cabeca_b", lambda: geral_cabeca(1))):
    BUILDERS[_name] = (escala(girar(_fn, -45, (0.0, 0.0)), 1.35), MID)


def anel(raio, at, rot, mat, name, esp=0.025, seg=28):
    """Aro fino (toro) para a esfera armilar."""
    bpy.ops.mesh.primitive_torus_add(major_radius=raio, minor_radius=esp, major_segments=seg, minor_segments=5, location=at, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def obs_esfera(v=0):
    """Marco do Observatório: esfera armilar de bronze sobre coluna de pedra com capitel de papiro. Aros finos
    (equador, meridiano, eclíptica inclinada) com marcas douradas e o globo pequeno no centro; vazada, para não
    esconder a marca de Iri atrás. v1 com pátina verde mais forte e um aro partido."""
    m = arq_mats()
    bronze = T.bronze("bronze_armilar_v1", (0.56, 0.36, 0.13), (0.18, 0.42, 0.33)) if v == 0 else T.bronze("bronze_armilar_b_v1", (0.42, 0.32, 0.16), (0.2, 0.46, 0.36))
    box((0.66, 0.66, 0.14), (0.0, 0.0, 0.07), m["calcario"], "soco")
    box((0.48, 0.48, 0.12), (0.0, 0.0, 0.2), m["calcario_liso"], "degrau")
    M.cylinder(0.13, 0.85, 0.26, m["calcario_liso"], 12, name="coluna")
    M.frustum(0.13, 0.24, 0.16, 1.11, m["pinta_azul"], 12, "capitel")
    M.cylinder(0.25, 0.04, 1.27, m["ouro_s"], 14, name="abaco")
    c = (0.0, 0.0, 1.78)
    R = 0.42
    anel(R, c, (math.radians(90), 0, math.radians(45)), bronze, "meridiano")
    anel(R, c, (0, 0, 0), bronze, "equador")
    if v == 0:
        anel(R * 0.96, c, (math.radians(23), 0, math.radians(-45)), m["ouro_s"], "ecliptica", esp=0.035)
    else:
        bpy.ops.mesh.primitive_torus_add(major_radius=R * 0.96, minor_radius=0.03, major_segments=28, minor_segments=5, location=c,
                                         rotation=(math.radians(23), 0, math.radians(-45)))
        o = bpy.context.object
        o.name = "ecliptica_partida"
        o.data.materials.append(m["ouro_s"])
        bm = bmesh.new(); bm.from_mesh(o.data)
        dead = [f for f in bm.faces if f.calc_center_median().x > 0.25 and f.calc_center_median().y < -0.1]
        bmesh.ops.delete(bm, geom=dead, context="FACES"); bm.to_mesh(o.data); bm.free()
    anel(R * 0.85, c, (math.radians(90), 0, math.radians(-45)), bronze, "coluro", esp=0.018)
    tube("eixo", [(c[0] - 0.12, c[1] - 0.12, c[2] - R - 0.1), (c[0] + 0.12, c[1] + 0.12, c[2] + R + 0.1)], 0.018, bronze, 5)
    elipse((0.16, 0.16, 0.16), c, m["pinta_azul"], "globo", seg=10)
    tube("suporte", [(0.0, 0.0, 1.31), (0.0, 0.0, c[2] - R + 0.02)], 0.035, bronze, 6)
    for k in range(8):
        a_ = 2 * math.pi * k / 8
        box((0.05, 0.05, 0.05), (c[0] + math.cos(a_) * R, c[1] + math.sin(a_) * R, c[2]), m["ouro_s"], "marca")
    return (0.66, 0.66)


def obs_esfera_grande():
    """Marco do Observatório (pedido do Kauã: GRANDE): esfera armilar de bronze de ~2 m de diâmetro sobre coluna
    alta de pedra, na mesma base da obs_esfera escalada (0,86 m, mesma colisão). Aros grossos com marcas
    douradas, eclíptica dourada, globo azul; vazada, para a marca de Iri seguir visível atrás. ~125 px."""
    m = arq_mats()
    bronze = T.bronze("bronze_armilar_v1", (0.56, 0.36, 0.13), (0.18, 0.42, 0.33))
    box((0.86, 0.86, 0.18), (0.0, 0.0, 0.09), m["calcario"], "soco")
    box((0.64, 0.64, 0.16), (0.0, 0.0, 0.26), m["calcario_liso"], "degrau")
    M.cylinder(0.17, 2.0, 0.34, m["calcario_liso"], 14, name="coluna")
    M.frustum(0.17, 0.3, 0.2, 2.34, m["pinta_azul"], 14, "capitel")
    M.cylinder(0.32, 0.05, 2.54, m["ouro_s"], 16, name="abaco")
    c = (0.0, 0.0, 3.62)
    R = 1.0
    anel(R, c, (math.radians(90), 0, math.radians(45)), bronze, "meridiano", esp=0.05, seg=40)
    anel(R, c, (0, 0, 0), bronze, "equador", esp=0.05, seg=40)
    anel(R * 0.95, c, (math.radians(23), 0, math.radians(-45)), m["ouro_s"], "ecliptica", esp=0.055, seg=40)
    anel(R * 0.86, c, (math.radians(90), 0, math.radians(-45)), bronze, "coluro", esp=0.035, seg=36)
    anel(R * 0.7, (c[0], c[1], c[2] + 0.55), (0, 0, 0), bronze, "tropico_n", esp=0.025, seg=32)
    anel(R * 0.7, (c[0], c[1], c[2] - 0.55), (0, 0, 0), bronze, "tropico_s", esp=0.025, seg=32)
    tube("eixo", [(c[0] - 0.25, c[1] - 0.25, c[2] - R - 0.18), (c[0] + 0.25, c[1] + 0.25, c[2] + R + 0.18)], 0.035, bronze, 6)
    elipse((0.34, 0.34, 0.34), c, m["pinta_azul"], "globo", seg=12)
    tube("suporte", [(0.0, 0.0, 2.59), (0.0, 0.0, c[2] - R + 0.03)], 0.07, bronze, 8)
    for k in range(12):
        a_ = 2 * math.pi * k / 12
        box((0.09, 0.09, 0.09), (c[0] + math.cos(a_) * R, c[1] + math.sin(a_) * R, c[2]), m["ouro_s"], "marca")
    return (0.86, 0.86)


def obs_estela(v=0):
    """Estela astronômica: placa de granito com o céu pintado (faixa azul com estrelas douradas e a deusa do céu
    em arco) sobre colunas de decanos gravadas. v1 com a lista de decanos em tabela e a ponta quebrada."""
    m = arq_mats()
    W, H = 0.62, 1.45 if v == 0 else 1.25
    box((W + 0.24, 0.42, 0.16), (0.0, 0.0, 0.08), m["calcario"], "soco")
    box((W, 0.2, H), (0.0, 0.0, 0.16 + H / 2), m["granito_s"], "placa")
    if v == 0:
        topo = M.cylinder(W / 2, 0.2, 0.0, m["granito_s"], 14, name="topo")
        topo.rotation_euler = (math.pi / 2, 0, 0)
        topo.location = (0.0, 0.1, 0.16 + H)
    else:
        box((W * 0.7, 0.2, 0.14), (-0.08, 0.0, 0.16 + H + 0.05), m["granito_s"], "ponta_quebrada", (0, 0.35, 0))
    zc = 0.16 + H - 0.22
    box((W - 0.08, 0.02, 0.32), (0.0, -0.105, zc), m["azul_s"], "ceu")
    import random
    rnd = random.Random(17 + v)
    for k in range(9):
        box((0.03, 0.02, 0.03), (rnd.uniform(-W / 2 + 0.08, W / 2 - 0.08), -0.118, zc + rnd.uniform(-0.12, 0.12)), m["ouro_s"], "estrela")
    box((W - 0.06, 0.022, 0.03), (0.0, -0.11, zc + 0.17), m["pele_s"], "nut")
    for sx in (-1, 1):
        box((0.03, 0.022, 0.3), (sx * (W / 2 - 0.05), -0.11, zc + 0.03), m["pele_s"], "braco_nut")
    glifos(-0.1, -W / 2 + 0.06, W / 2 - 0.06, 0.25, zc - 0.2, m, 4 if v == 0 else 5, 91 + v, mat="ouro_s" if v == 1 else "tinta")
    return (W + 0.24, 0.42)


def obs_mesa(v=0):
    """Mesa de cálculo do astrônomo: tampo de cedro com mapa do céu aberto, merkhet (fio de prumo) e paleta;
    v1 com relógio de água de alabastro e rolos empilhados."""
    m = arq_mats()
    box((1.0, 0.6, 0.06), (0.0, 0.0, 0.6), m["cedro_s"], "tampo")
    for (x, y) in ((-0.42, -0.24), (0.42, -0.24), (-0.42, 0.24), (0.42, 0.24)):
        box((0.06, 0.06, 0.57), (x, y, 0.285), m["wood"], "pe")
    box((0.6, 0.4, 0.01), (-0.1, 0.0, 0.636), m["papyrus"], "mapa")
    box((0.5, 0.3, 0.008), (-0.1, 0.0, 0.642), m["azul_s"], "ceu_mapa")
    import random
    rnd = random.Random(5 + v)
    for k in range(6):
        box((0.025, 0.025, 0.006), (-0.1 + rnd.uniform(-0.22, 0.22), rnd.uniform(-0.12, 0.12), 0.648), m["ouro_s"], "estrela")
    if v == 0:
        tube("merkhet", [(0.33, -0.1, 0.63), (0.33, -0.1, 1.0)], 0.012, m["wood"], 4)
        tube("braco", [(0.33, -0.1, 1.0), (0.33, 0.08, 1.0)], 0.01, m["wood"], 4)
        tube("fio", [(0.33, 0.08, 1.0), (0.33, 0.08, 0.72)], 0.004, m["rope_dark"], 3)
        elipse((0.04, 0.04, 0.05), (0.33, 0.08, 0.7), m["iron"], "prumo", seg=6)
        box((0.22, 0.06, 0.02), (0.3, 0.2, 0.64), m["wood"], "paleta")
    else:
        M.frustum(0.12, 0.07, 0.24, 0.63, T.liso("alabastro_v1", (0.72, 0.66, 0.52), 0.5), 12, "clepsidra", at=(0.3, 0.05))
        for k in range(3):
            r = M.cylinder(0.035, 0.3, 0.0, m["papyrus"], 8, name="rolo")
            r.rotation_euler = (0, math.pi / 2, 0)
            r.location = (0.2, -0.2 + k * 0.04, 0.67 + k * 0.05)
    return (1.0, 0.6)


def obs_babuino():
    """Babuíno de Thoth sentado no pedestal, com o disco lunar na cabeça: a estátua do Observatório."""
    m = arq_mats()
    pedra = T.liso("quartzito_babuino_v1", (0.46, 0.33, 0.24), 0.8)
    box((0.6, 0.6, 0.5), (0.0, 0.0, 0.25), m["calcario"], "pedestal")
    box((0.64, 0.64, 0.06), (0.0, 0.0, 0.53), m["pinta_azul"], "cornija")
    glifos(-0.3, -0.22, 0.22, 0.06, 0.45, m, 2, 101, axis="x")
    elipse((0.42, 0.44, 0.5), (0.0, 0.04, 0.82), pedra, "corpo")
    elipse((0.5, 0.36, 0.3), (0.0, 0.05, 1.02), pedra, "manto")
    elipse((0.26, 0.26, 0.24), (-0.02, -0.06, 1.2), pedra, "cabeca")
    tube("focinho", [(-0.05, -0.12, 1.18), (-0.1, -0.24, 1.14)], 0.06, pedra, 6)
    for sx in (-1, 1):
        elipse((0.14, 0.22, 0.12), (sx * 0.15, -0.14, 0.62), pedra, "joelho")
        box((0.07, 0.12, 0.2), (sx * 0.12, -0.2, 0.78), pedra, "mao")
    M.cylinder(0.17, 0.04, 0.0, m["ouro_s"], 16, name="disco").rotation_euler = (math.pi / 2, 0, math.radians(-45))
    bpy.context.object.location = (0.0, 0.05, 1.48)
    M.frustum(0.08, 0.1, 0.06, 1.3, m["ouro_s"], 8, "suporte_disco", at=(0.0, 0.05))
    return (0.6, 0.6)


for _name, _fn, _cv in (("obs_esfera", escala(lambda: obs_esfera(0), 1.3), MID), ("obs_esfera_grande", obs_esfera_grande, LARGE), ("obs_esfera_b", escala(lambda: obs_esfera(1), 1.15), MID),
        ("obs_estela", lambda: obs_estela(0), SMALL), ("obs_estela_b", lambda: obs_estela(1), SMALL),
        ("obs_mesa", lambda: obs_mesa(0), SMALL), ("obs_mesa_b", lambda: obs_mesa(1), SMALL), ("obs_babuino", obs_babuino, SMALL)):
    BUILDERS[_name] = (_fn, _cv)


def sal_mats():
    m = mats()
    m.update({
        "sal_monte": T.tecido("sal_monte_v2", (0.74, 0.71, 0.63), stripe=(0.58, 0.54, 0.45), along="z", period=0.14, stripe_width=0.25, folds=0.3),
        "sal_sujo": T.liso("sal_sujo_v1", (0.62, 0.57, 0.48), 0.95, 3.0),
        "sal_tijolo": T.blocos("sal_tijolo_v1", (0.74, 0.71, 0.64), block=(0.3, 0.12), mortar=0.01, joint=0.4),
        "corda_g": T.liso("corda_g_v1", (0.42, 0.33, 0.2), 0.9),
        "marca": T.liso("marca_tinta_v1", (0.32, 0.08, 0.04), 0.8),
    })
    return m


def sal_monte(v=0):
    """Montes de sal da Estrada (base 1,8 × 1,8 m do kit). v0 é o marco: monte alto com crosta suja, pá de cedro
    cravada, cesto cheio, saco aberto e o marco de estrada com a crosta branca. v1 monte baixo com sacos; v2 dois
    montes geminados e a padiola de carregar."""
    m = sal_mats()
    import random
    rnd = random.Random(11 + v)
    if v == 0:
        # Marco do bairro (23/12): 1,5–1,8x a altura do Senu na mesma base 1,8 × 1,8. Pé largo sujo, monte em dois
        # lances com a crosta, a pá grande cravada no alto e o cesto cheio ao pé, de frente para a câmera.
        M.frustum(0.9, 0.82, 0.14, 0.0, m["sal_sujo"], 16, "pe_sujo", at=(0.9, 0.95))
        M.frustum(0.88, 0.62, 0.8, 0.1, m["sal_monte"], 16, "monte", at=(0.9, 0.95))
        M.frustum(0.64, 0.2, 0.95, 0.88, m["sal_monte"], 16, "monte_alto", at=(0.92, 0.97))
        elipse((0.44, 0.44, 0.34), (0.92, 0.97, 1.83), m["sal_monte"], "cume")
        M.frustum(0.1, 0.0, 0.1, 1.98, m["sal_sujo"], 10, "crosta_topo", at=(0.92, 0.97))
        for k in range(7):
            a = k * 0.9
            box((0.1, 0.08, 0.05), (0.9 + math.cos(a) * 0.7, 0.95 + math.sin(a) * 0.7, 0.62 + (k % 3) * 0.06), m["sal_sujo"], "torrao", (0.3, 0.2, a))
        # Pá de cedro grande cravada na face de frente do monte, lâmina enterrada e o cabo inclinado para a câmera.
        tube("cabo_pa", [(0.5, 0.5, 0.95), (0.2, 0.62, 2.1)], 0.055, m["wood"], 6)
        box((0.4, 0.07, 0.46), (0.53, 0.47, 0.8), m["wood"], "lamina", (0.25, 0, 0.75))
        box((0.24, 0.06, 0.06), (0.2, 0.62, 2.1), m["wood"], "punho", (0, 0, -0.75))
        # Cesto de palha grande, cheio, à frente-esquerda, e o saco aberto atrás.
        M.frustum(0.3, 0.36, 0.42, 0.0, m["palha"], 14, "cesto", at=(0.22, 0.55))
        M.cylinder(0.37, 0.05, 0.4, m["corda_g"], 14, at=(0.22, 0.55), name="borda_cesto")
        M.frustum(0.32, 0.06, 0.2, 0.44, m["sal_monte"], 14, "sal_cesto", at=(0.22, 0.55))
        elipse((0.45, 0.34, 0.4), (0.4, 1.62, 0.2), m["linho"] if "linho" in m else m["sal_sujo"], "saco")
        # Marco de estrada: pedra baixa com faixa vermelha, crosta branca no pé.
        box((0.24, 0.18, 0.62), (1.62, 0.2, 0.31), m["stone"] if "stone" in m else m["sal_sujo"], "marco_estrada")
        box((0.25, 0.19, 0.08), (1.62, 0.2, 0.5), m["marca"], "faixa_marco")
        M.frustum(0.2, 0.1, 0.1, 0.0, m["sal_monte"], 8, "crosta", at=(1.62, 0.2))
    elif v == 1:
        M.frustum(0.7, 0.18, 0.55, 0.0, m["sal_monte"], 14, "monte", at=(0.85, 0.9))
        for (x, y) in ((0.2, 1.5), (0.55, 1.65), (1.5, 0.3)):
            elipse((0.38, 0.28, 0.3), (x, y, 0.15), m["sal_sujo"], "saco")
            tube("amarra", [(x - 0.1, y, 0.29), (x + 0.1, y, 0.29)], 0.02, m["corda_g"], 4)
    else:
        M.frustum(0.55, 0.12, 0.6, 0.0, m["sal_monte"], 12, "monte", at=(0.6, 1.1))
        M.frustum(0.45, 0.1, 0.45, 0.0, m["sal_sujo"], 12, "monte_b", at=(1.25, 0.55))
        for y in (0.2, 0.7):
            tube("vara_padiola", [(0.1, y, 0.12), (1.0, y - 0.3, 0.12)], 0.025, m["wood"], 4)
        box((0.55, 0.5, 0.04), (0.55, 0.3, 0.14), m["palha"], "padiola", (0, 0, -0.32))
    for k in range(5):
        box((0.06, 0.06, 0.03), (rnd.uniform(0.0, 1.8), rnd.uniform(0.0, 1.8), 0.015), m["sal_monte"], "grao")
    return (0.0, 0.0)


def geral_caixa(v=0):
    """Caixote de rua (no lugar do "crate" liso): v0 fechado com corda em cruz e marca de tinta; v1 aberto com
    palha e jarros; v2 com tijolos de sal empilhados (Estrada do Sal)."""
    m = sal_mats()
    box((0.75, 0.6, 0.48), (0.35, 0.27, 0.24), m["crate"], "caixote")
    for (sx, sy, x, y) in ((0.79, 0.05, 0.35, -0.03), (0.79, 0.05, 0.35, 0.57), (0.05, 0.64, -0.03, 0.27), (0.05, 0.64, 0.73, 0.27)):
        box((sx, sy, 0.06), (x, y, 0.47), m["frame"], "borda")
        box((sx, sy, 0.06), (x, y, 0.04), m["frame"], "borda_baixa")
    if v == 0:
        box((0.77, 0.62, 0.04), (0.35, 0.27, 0.5), m["crate"], "tampa")
        tube("corda", [(-0.03, 0.27, 0.53), (0.73, 0.27, 0.53)], 0.018, m["corda_g"], 4)
        tube("corda", [(0.35, -0.04, 0.53), (0.35, 0.58, 0.53)], 0.018, m["corda_g"], 4)
        box((0.2, 0.01, 0.16), (0.2, -0.035, 0.26), m["marca"], "marca")
    elif v == 1:
        box((0.68, 0.53, 0.04), (0.35, 0.27, 0.44), m["palha"], "palha")
        for (x, y) in ((0.18, 0.12), (0.5, 0.15), (0.3, 0.42)):
            M.cylinder(0.08, 0.16, 0.45, m["clay"], 10, at=(x, y), name="jarro")
            M.frustum(0.08, 0.04, 0.06, 0.61, m["clay"], 10, "gargalo", at=(x, y))
        box((0.5, 0.5, 0.03), (0.95, 0.55, 0.12), m["crate"], "tampa_encostada", (0, -1.1, 0.3))
    else:
        for k in range(6):
            box((0.3, 0.14, 0.11), (0.18 + (k % 2) * 0.34, 0.12 + (k // 2 % 2) * 0.28, 0.53 + (k // 4) * 0.11), m["sal_tijolo"], "tijolo_sal")
    return (0.0, 0.0)


def geral_barril(v=0):
    """Tonel de aduelas (no lugar do "barrel" liso): v0 com tampa e concha; v1 aberto, cheio de grão, com saco ao pé."""
    m = sal_mats()
    M.cylinder(0.28, 0.55, 0.0, m["stave"], 12, at=(0.27, 0.27), name="tonel")
    for z in (0.08, 0.27, 0.46):
        M.cylinder(0.29, 0.045, z, m["hoop"], 12, at=(0.27, 0.27), name="aro")
    if v == 0:
        M.cylinder(0.27, 0.04, 0.55, m["crate"], 12, at=(0.27, 0.27), name="tampa")
        tube("concha", [(0.2, 0.2, 0.6), (0.45, 0.1, 0.62)], 0.015, m["wood"], 4)
    else:
        M.frustum(0.26, 0.1, 0.1, 0.52, m["palha"], 12, "grao", at=(0.27, 0.27))
        elipse((0.32, 0.26, 0.26), (0.62, 0.0, 0.13), m["sal_sujo"], "saco")
    return (0.0, 0.0)


def sal_banca():
    """Banca do sal: tijolos de sal empilhados, cestos de sal grosso e a balança de braço sob o toldo ocre."""
    m = sal_mats()

    def goods(x0, x1, y0, y1):
        for k in range(8):
            box((0.28, 0.13, 0.1), (x0 + 0.25 + (k % 2) * 0.05, y0 + 0.2 + (k // 2) * 0.3, 0.91 + (k % 2) * 0.1), m["sal_tijolo"], "tijolo_sal")
        for y in (y1 - 0.5, y1 - 0.15):
            M.frustum(0.16, 0.19, 0.13, 0.86, m["palha"], 12, "cesto", at=(x0 + 0.32, y))
            M.frustum(0.16, 0.04, 0.12, 0.99, m["sal_monte"], 12, "sal", at=(x0 + 0.32, y))
        tube("balanca", [(x0 + 0.1, y0 + 0.4, 1.6), (x0 + 0.1, y0 + 1.0, 1.6)], 0.015, m["wood"], 4)
        for y in (y0 + 0.4, y0 + 1.0):
            tube("fio", [(x0 + 0.1, y, 1.6), (x0 + 0.1, y, 1.35)], 0.005, m["corda_g"], 3)
            M.cylinder(0.08, 0.02, 1.33, m["bronze"], 10, at=(x0 + 0.1, y), name="prato")
        M.frustum(0.22, 0.26, 0.32, 0.0, m["palha"], 12, "cesto_chao", at=(x0 - 0.05, y0))
    _stall("toldo_ocre", goods, m)
    return (0.0, 0.0)


for _name, _fn, _cv in (("sal_monte_marco", lambda: sal_monte(0), MID), ("sal_monte_b", lambda: sal_monte(1), SMALL),
        ("sal_monte_c", lambda: sal_monte(2), SMALL), ("geral_caixa_a", lambda: geral_caixa(0), SMALL),
        ("geral_caixa_b", lambda: geral_caixa(1), SMALL), ("sal_caixa", lambda: geral_caixa(2), SMALL),
        ("geral_barril_a", lambda: geral_barril(0), SMALL), ("geral_barril_b", lambda: geral_barril(1), SMALL),
        ("sal_banca", sal_banca, MID)):
    BUILDERS[_name] = (_fn, _cv)


def sal_sacos(v=0):
    """Sacos de sal (no lugar da pilha de sacos bege), na base 1,4 × 1,0 dos fardos: linho claro, quase branco, com a
    boca amarrada em corda escura, a faixa vermelha de tinta da Estrada e o sal grosso escapando. v0 pilha em dois
    andares num estrado; v1 sacos em pé com a boca aberta e uma pá."""
    m = sal_mats()
    m["linho_sal"] = T.tecido("linho_sal_v1", (0.82, 0.78, 0.68), stripe=(0.66, 0.6, 0.5), along="xy", period=0.12, stripe_width=0.2, folds=0.4)
    sombra = T.liso("sombra_sal_v1", (0.05, 0.04, 0.03), 1.0)
    box((1.5, 1.1, 0.006), (0.7, 0.5, 0.003), sombra, "sombra_contato")
    if v == 0:
        box((1.4, 1.0, 0.1), (0.7, 0.5, 0.05), m["wood"], "estrado")
        for i in range(3):
            for j in range(2):
                x, y = 0.25 + i * 0.45, 0.27 + j * 0.46
                elipse((0.44, 0.4, 0.32), (x, y, 0.26), m["linho_sal"], "saco", (0, 0, 0.1 * (i - j)))
                box((0.06, 0.41, 0.06), (x - 0.12, y, 0.38), m["marca"], "faixa")
                tube("amarra", [(x + 0.14, y - 0.18, 0.36), (x + 0.14, y + 0.18, 0.36)], 0.022, m["corda_g"], 4)
        for (x, y) in ((0.48, 0.5), (0.93, 0.5)):
            elipse((0.44, 0.42, 0.32), (x, y, 0.56), m["linho_sal"], "saco_alto", (0, 0, 0.25))
            box((0.06, 0.42, 0.06), (x - 0.12, y, 0.68), m["marca"], "faixa")
            tube("amarra", [(x + 0.15, y - 0.18, 0.66), (x + 0.15, y + 0.18, 0.66)], 0.022, m["corda_g"], 4)
    else:
        for (x, y, h) in ((0.3, 0.3, 0.6), (0.78, 0.26, 0.55), (1.18, 0.38, 0.6), (0.5, 0.74, 0.55), (0.98, 0.76, 0.6)):
            M.cylinder(0.21, h, 0.0, m["linho_sal"], 12, at=(x, y), name="saco")
            M.cylinder(0.215, 0.07, h * 0.45, m["marca"], 12, at=(x, y), name="faixa")
            M.cylinder(0.23, 0.08, h - 0.06, m["linho_sal"], 12, at=(x, y), name="boca_enrolada")
            M.frustum(0.2, 0.05, 0.15, h, m["sal_monte"], 12, "sal", at=(x, y))
        tube("pa", [(0.62, 0.5, 0.75), (0.85, 0.2, 0.15)], 0.03, m["wood"], 5)
        box((0.2, 0.04, 0.24), (0.88, 0.17, 0.12), m["wood"], "lamina", (0.4, 0, 0.9))
    return (0.0, 0.0)


def sal_blocos(v=0):
    """Blocos de sal cortados (no lugar das pedras brancas chatas): placas grossas empilhadas e tombadas, com as
    arestas lascadas e o pó de sal no chão. v1 com a padiola de cordas e um bloco partido."""
    m = sal_mats()
    sombra = T.liso("sombra_sal_v1", (0.05, 0.04, 0.03), 1.0)
    box((1.2, 1.0, 0.006), (0.0, 0.0, 0.003), sombra, "sombra_contato")
    M.cylinder(0.55, 0.012, 0.0, m["sal_monte"], 14, at=(0.05, 0.05), name="po_de_sal")
    for k, (x, y, z, r) in enumerate(((-0.15, -0.1, 0.0, 0.1), (0.25, -0.05, 0.0, -0.15), (0.0, 0.3, 0.0, 0.3), (0.05, 0.05, 0.16, 0.05))):
        box((0.48, 0.32, 0.16), (x, y, z + 0.08), m["sal_tijolo"], "bloco", (0, 0, r))
    box((0.42, 0.3, 0.14), (-0.35, 0.35, 0.16), m["sal_tijolo"], "bloco_tombado", (0.7, 0, 0.5))
    if v == 1:
        for y in (-0.42, -0.2):
            tube("vara", [(-0.5, y, 0.06), (0.45, y + 0.25, 0.06)], 0.025, m["wood"], 4)
        box((0.22, 0.2, 0.12), (0.45, 0.4, 0.06), m["sal_sujo"], "metade", (0.2, 0.3, 1.0))
    return (1.2, 1.0)


for _name, _fn, _cv in (("sal_sacos_a", lambda: sal_sacos(0), SMALL), ("sal_sacos_b", lambda: sal_sacos(1), SMALL),
        ("sal_blocos_a", lambda: sal_blocos(0), SMALL), ("sal_blocos_b", lambda: sal_blocos(1), SMALL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== GRUPO: comum ====
ANCORAS = {}
F45 = math.pi / 4
FRENTE = (-math.sqrt(0.5), -math.sqrt(0.5))


def mec_mats():
    m = norte_mats()
    m.update({
        "granito_mec": T.blocos("granito_mecanismo_v1", (0.30, 0.31, 0.29), block=(0.5, 0.3), mortar=0.02, joint=0.2),
        "verde_pedra": T.liso("pedra_verde_iri_v2", (0.30, 0.38, 0.30), 0.85, 5.0),
        "verde_pedra_esc": T.liso("pedra_verde_iri_esc_v2", (0.24, 0.31, 0.25), 0.85, 5.0),
        "placa_escura": T.liso("placa_inscricao_v2", (0.06, 0.17, 0.18), 0.7, 2.0),
        "placa_jade": T.liso("placa_thoth_v2", (0.06, 0.18, 0.16), 0.6, 2.0),
        "bege": T.blocos("calcario_bege_estela_v1", (0.56, 0.49, 0.36), block=(0.6, 0.35), mortar=0.015, joint=0.15),
        "arenito_quente": T.blocos("arenito_quente_parede_v1", (0.5, 0.36, 0.2), block=(0.6, 0.35), mortar=0.02, joint=0.18),
        "petroleo": T.liso("placa_petroleo_iri_v1", (0.025, 0.08, 0.09), 0.75, 2.0),
        "violeta": T.liso("pedra_selo_v1", (0.36, 0.31, 0.46), 0.6, 2.0),
        "agua_canal": T.liso("agua_canal_v1", (0.12, 0.25, 0.26), 0.25, 1.0),
        "bronze_v": T.bronze("bronze_mecanismo_v1", (0.50, 0.33, 0.12), (0.18, 0.38, 0.30)),
        # Os mesmos tons dos obeliscos novos do mapa: arenito quente, degrau mais claro e a faixa turquesa.
        "arenito": T.liso("arenito_obel_v3", (0.36, 0.25, 0.14), 0.85),
        "arenito_claro": T.blocos("arenito_marco_v1", (0.48, 0.35, 0.19), block=(0.9, 0.45), mortar=0.03, joint=0.2),
        "turquesa": T.liso("faixa_turquesa_mec_v1", (0.07, 0.33, 0.33), 0.7, 2.0),
        "pano_creme_selo": T.liso("corda_selo_v1", (0.52, 0.38, 0.20), 0.85, 8.0),
        "ceu": T.liso("ceu_estrelas_v1", (0.04, 0.08, 0.2), 0.6, 2.0),
    })
    return m


def frente(c, d):
    """Ponto a `d` metros à frente do centro (c, c), na direção da câmera."""
    return (c + FRENTE[0] * d, c + FRENTE[1] * d)


def placa_frente(c, d, w, h, z, mat, name, esp=0.03):
    """Placa fina de frente para a câmera (face larga com normal (-1,-1))."""
    x, y = frente(c, d)
    return box((esp, w, h), (x, y, z + h / 2), mat, name, (0, 0, F45))


def prisma(pts, z0, z1, mat, name, topo=1.0, centro=(0.0, 0.0)):
    """Prisma vertical da planta `pts` (anti-horário), de z0 a z1; `topo` < 1 afunila em volta de `centro`."""
    bm = bmesh.new()
    cx, cy = centro
    de_baixo = [bm.verts.new((x, y, z0)) for x, y in pts]
    de_cima = [bm.verts.new((cx + (x - cx) * topo, cy + (y - cy) * topo, z1)) for x, y in pts]
    n = len(pts)
    bm.faces.new(de_baixo[::-1])
    bm.faces.new(de_cima)
    for k in range(n):
        bm.faces.new([de_baixo[k], de_baixo[(k + 1) % n], de_cima[(k + 1) % n], de_cima[k]])
    return P.obj_from_bm(bm, name, mat)


def chanfrado(c, lado, chanfro):
    """Planta de um quadrado de `lado` centrado em (c, c), com a quina da frente (a da câmera) cortada por uma
    face de frente de `chanfro` m em cada aresta: a peça mostra as duas faces do mapa e uma face estreita de frente,
    onde fica o painel escuro."""
    h = lado / 2
    return [(c - h + chanfro, c - h), (c + h, c - h), (c + h, c + h), (c - h, c + h), (c - h, c - h + chanfro)]


def distancia_chanfro(lado, chanfro):
    """Distância do centro até a face chanfrada, na direção da câmera."""
    return (lado / 2 - chanfro / 2) * math.sqrt(2)


def painel(c, d, largura, altura, z, mat, name, esp=0.025):
    """Painel rebaixado de frente para a câmera, com a face a `d` m do centro (fica 1 cm à frente da pedra)."""
    return placa_frente(c, d + esp / 2 - 0.01, largura, altura, z, mat, name, esp)


# ==== GRUPO: ancoras_main ====
def _ancoras_px(pts, ppm):
    """Mesma projeção de _ground_hull (pecas_tex.py), com a altura: px a partir do pivô."""
    out = {}
    for label, (x, y, z) in pts.items():
        px = (x - y) * math.cos(M.AZIMUTH) * ppm
        py = -(x + y) * math.sin(M.AZIMUTH) * math.sin(M.ELEVATION) * ppm - z * ppm * math.cos(M.ELEVATION)
        out[label] = [round(px, 1), round(py, 1)]
    return out


# ==== GRUPO: mecanismos ====
def _soquete(m, c, mat):
    """Soquete de arenito da alavanca, quina para a frente (passável: fica baixo, 0,28 m), faixa turquesa e a
    fenda de bronze no sentido em que o cabo balança (para trás-esquerda)."""
    box((0.5, 0.5, 0.08), (c, c, 0.04), m["arenito_claro"], "soco")
    box((0.42, 0.42, 0.2), (c, c, 0.18), m[mat], "soquete")
    box((0.43, 0.43, 0.035), (c, c, 0.12), m["turquesa"], "faixa")
    box((0.34, 0.07, 0.02), (c, c, 0.285), m["hole"], "fenda", (0, 0, -F45))
    box((0.38, 0.11, 0.012), (c, c, 0.281), m["bronze_v"], "borda_fenda", (0, 0, -F45))


def mec_alavanca():
    """Alavanca do santuário e do Eco: soquete de arenito com fenda, cabo de madeira grosso com ponteira de bronze,
    erguido para trás-esquerda (como o traço antigo); o pomo verde-água é desenhado em código na âncora "pomo"."""
    m = mec_mats()
    c = 0.0
    _soquete(m, c, "arenito")
    tube("cabo", [(c, c, 0.27), (c - 0.34, c + 0.34, 1.05)], 0.045, m["wood"], 6)
    tube("ponteira", [(c - 0.29, c + 0.29, 0.93), (c - 0.34, c + 0.34, 1.05)], 0.055, m["bronze_v"], 6)
    ANCORAS["mec_alavanca"] = {"pomo": (c - 0.35, c + 0.35, 1.08), "eixo": (c, c, 0.27)}
    return (0.0, 0.0)


def mec_alavanca_represa():
    """Alavanca da represa do aqueduto (a primeira): o mesmo soquete na boca de um canal raso de pedra, a comporta
    baixa de tábuas entre dois postes, e a roda de bronze em pé, de frente, com a corrente até a comporta. Tudo
    rente ao chão (até 0,4 m sem o cabo), porque o item não tem pegada e o jogador passa por cima."""
    m = mec_mats()
    c = 0.0
    # Canal raso atrás, subindo à esquerda (direção +y), quase no chão, com água e a comporta baixa de tábuas.
    box((0.32, 1.2, 0.06), (c + 0.05, c + 0.75, 0.03), m["arenito_claro"], "canal")
    box((0.2, 1.1, 0.015), (c + 0.05, c + 0.75, 0.065), m["agua_canal"], "agua")
    box((0.3, 0.05, 0.22), (c + 0.05, c + 0.42, 0.11), m["wood"], "comporta")
    for s in (-1, 1):
        box((0.06, 0.06, 0.34), (c + 0.05 + s * 0.17, c + 0.42, 0.17), m["wood"], "poste")
    _soquete(m, c, "arenito")
    # Roda de bronze em pé, de frente para a câmera, à direita do soquete, com raios e o eixo.
    rx, ry = c + 0.36, c - 0.1
    roda = M.cylinder(0.17, 0.04, 0.0, m["bronze_v"], 16, name="roda")
    roda.rotation_euler = (math.pi / 2, 0, -F45)
    roda.location = (rx, ry, 0.2)
    for k in range(4):
        raio = box((0.02, 0.3, 0.025), (rx - 0.025, ry - 0.025, 0.2), m["wood"], "raio", (0, 0, 0))
        raio.rotation_euler = (k * math.pi / 4, 0, -F45 + math.pi / 2)
    box((0.08, 0.08, 0.2), (rx + 0.06, ry + 0.06, 0.1), m["arenito"], "apoio_roda")
    tube("corrente", [(rx - 0.02, ry - 0.02, 0.37), (c + 0.2, c + 0.22, 0.36), (c + 0.05, c + 0.42, 0.24)], 0.014, m["iron"], 4)
    tube("cabo", [(c, c, 0.27), (c - 0.36, c + 0.36, 1.1)], 0.048, m["wood"], 6)
    tube("ponteira", [(c - 0.31, c + 0.31, 0.98), (c - 0.36, c + 0.36, 1.1)], 0.058, m["bronze_v"], 6)
    ANCORAS["mec_alavanca_represa"] = {"pomo": (c - 0.37, c + 0.37, 1.13), "eixo": (c, c, 0.27)}
    return (0.0, 0.0)


def _laje_comporta(m):
    """Laje de comporta na base wall ×0,61 (x 0,05..0,52; y -0,34..0,93): granito com moldura de bronze e a
    régua de nível rebaixada, escura, de frente para a câmera; canal com água ao pé."""
    c = 0.29
    box((0.38, 1.0, 0.78), (c, 0.3, 0.39), m["granito_mec"], "laje")
    box((0.42, 1.06, 0.06), (c, 0.3, 0.81), m["calcario_liso"], "cornija")
    # Régua: nicho escuro alto e estreito na face -X (a que a câmera vê), com moldura de bronze.
    box((0.02, 0.2, 0.52), (c - 0.2, 0.3, 0.38), m["placa_escura"], "regua")
    for z in (0.11, 0.65):
        box((0.03, 0.26, 0.03), (c - 0.205, 0.3, z), m["bronze_v"], "moldura")
    for y in (0.17, 0.43):
        box((0.03, 0.03, 0.57), (c - 0.205, y, 0.38), m["bronze_v"], "moldura")
    box((0.3, 0.9, 0.05), (c - 0.35, 0.3, 0.025), m["agua_canal"], "canal")
    return c


def mec_comporta():
    """Comporta das duas fontes (as 4 válvulas): laje com a régua de 6 marcas e o cubo do eixo no alto, onde o
    jogo desenha a roda dourada com a cruz (o símbolo da comporta)."""
    m = mec_mats()
    c = _laje_comporta(m)
    M.cylinder(0.07, 0.12, 0.84, m["bronze_v"], 10, at=(c - 0.1, 0.3), name="cubo_eixo")
    ANCORAS["mec_comporta"] = {"regua_base": (c - 0.215, 0.3, 0.13), "regua_topo": (c - 0.215, 0.3, 0.63),
                               "roda": (c - 0.1, 0.3, 1.08)}
    return (0.0, 0.0)


def mec_altar_mare():
    """Altar da maré (Santuário Soterrado): a mesma laje com a régua, sem o cubo da roda, e no alto uma bacia
    larga de oferenda com borda de bronze e água (o jogo desenha o semicírculo dourado na âncora "oferenda")."""
    m = mec_mats()
    c = _laje_comporta(m)
    M.frustum(0.18, 0.3, 0.16, 0.84, m["calcario_liso"], 20, "bacia", at=(c, 0.3))
    M.frustum(0.31, 0.31, 0.03, 1.0, m["bronze_v"], 20, "borda", at=(c, 0.3))
    M.cylinder(0.27, 0.02, 0.99, m["agua_canal"], 20, at=(c, 0.3), name="agua_bacia")
    ANCORAS["mec_altar_mare"] = {"regua_base": (c - 0.215, 0.3, 0.13), "regua_topo": (c - 0.215, 0.3, 0.63),
                                 "oferenda": (c, 0.3, 1.06)}
    return (0.0, 0.0)


def _selo_postes(m):
    """Base do selo das Catacumbas: soco escuro com dois postes baixos de granito, capitel de bronze e faixa turquesa.
    `lado(t, d)` dá o ponto a `t` m para a direita da tela e `d` m à frente da câmera."""
    s2 = math.sqrt(0.5)
    lado = lambda t, d=0.0: (t * s2 + FRENTE[0] * d, -t * s2 + FRENTE[1] * d)
    for t in (-0.47, 0.47):
        x, y = lado(t)
        box((0.34, 0.34, 0.08), (x, y, 0.04), m["arenito_claro"], "plinto")
        box((0.26, 0.26, 0.05), (x, y, 0.105), m["turquesa"], "faixa")
        prisma([(x - 0.1, y - 0.1), (x + 0.1, y - 0.1), (x + 0.1, y + 0.1), (x - 0.1, y + 0.1)], 0.13, 1.02,
               m["granito_mec"], "poste", topo=0.82, centro=(x, y))
        box((0.2, 0.2, 0.05), (x, y, 1.045), m["bronze_v"], "capitel")
        M.frustum(0.13, 0.0, 0.13, 1.07, m["bronze_v"], 4, "ponta", at=(x, y))
    return lado


def _disco_selo(m, x, y, z, raio=0.27, giro=0.0, deitado=False, fatia=None):
    """Disco do selo: aro de bronze e pedra violeta. Em pé, de frente para a câmera, ou deitado no soco."""
    for r, esp, mat, nome in ((raio, 0.07, "bronze_v", "aro"), (raio * 0.76, 0.1, "violeta", "pedra_violeta")):
        pts = 22
        ini, fim = fatia or (0.0, math.tau)
        bm = bmesh.new()
        ang = [ini + (fim - ini) * k / pts for k in range(pts + (1 if fatia else 0))]
        faces = [[bm.verts.new((s * esp / 2, r * math.cos(a), r * math.sin(a))) for a in ang] for s in (-1, 1)]
        n = len(ang)
        bm.faces.new(faces[0][::-1])
        bm.faces.new(faces[1])
        for k in range(n):
            bm.faces.new([faces[0][k], faces[0][(k + 1) % n], faces[1][(k + 1) % n], faces[1][k]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = P.obj_from_bm(bm, nome, m[mat])
        o.rotation_euler = (0, math.pi / 2 - 0.25, giro) if deitado else (giro, 0, F45)
        o.location = (x, y, z)


def mec_selo():
    """Selo das Catacumbas, fechado (25/12/2026; sem pegada): corda enrolada entre dois postes, como nas portas
    das tumbas, presa pelo disco violeta com aro de bronze. O olho fechado é desenhado em código na âncora "disco"."""
    m = mec_mats()
    lado = _selo_postes(m)
    for z, fim in ((0.84, 0.72), (0.5, 0.6)):
        for t in (-1, 1):
            tube("corda", [(*lado(t * 0.4, 0.1), z), (*lado(t * 0.2, 0.14), fim)], 0.03, m["pano_creme_selo"], 6)
            x, y = lado(t * 0.47)
            box((0.2, 0.2, 0.07), (x, y, z), m["pano_creme_selo"], "volta")
    x, y = lado(0, 0.17)
    _disco_selo(m, x, y, 0.66, 0.25)
    for t in (-0.05, 0.06):
        tube("ponta_corda", [(*lado(t, 0.16), 0.44), (*lado(t * 1.8, 0.18), 0.22 - t)], 0.026, m["pano_creme_selo"], 5)
    ANCORAS["mec_selo"] = {"disco": (*lado(0, 0.23), 0.66)}
    return (0.0, 0.0)


def mec_selo_aberto():
    """O mesmo selo desfeito: a corda partida pende dos postes e o disco está em duas metades no soco."""
    m = mec_mats()
    lado = _selo_postes(m)
    for s in (-1, 1):
        x, y = lado(s * 0.47)
        for z in (0.84, 0.5):
            box((0.2, 0.2, 0.07), (x, y, z), m["pano_creme_selo"], "volta")
        tube("corda", [(*lado(s * 0.4, 0.1), 0.84), (*lado(s * 0.31, 0.13), 0.66), (*lado(s * 0.29, 0.14), 0.36 + 0.08 * s)],
             0.03, m["pano_creme_selo"], 6)
        tube("corda_chao", [(*lado(s * 0.4, 0.1), 0.5), (*lado(s * 0.3, 0.2), 0.1), (*lado(s * 0.2, 0.32), 0.03)], 0.028, m["pano_creme_selo"], 5)
    # As metades, caídas uma para cada lado, com a quebra virada para o meio.
    _disco_selo(m, *lado(-0.08, 0.1), 0.13, 0.25, 0.0, False, (math.pi * 0.08, math.pi * 1.08))
    _disco_selo(m, *lado(0.1, 0.52), 0.05, 0.25, F45 + 0.6, True, (math.pi * 0.5, math.pi * 1.5))
    ANCORAS["mec_selo_aberto"] = {"disco": (*lado(0, 0.15), 0.2)}
    return (0.0, 0.0)


def mec_porta_lembrancas():
    """Fechadura da Porta das Três Lembranças (pillar ×0,62): pilar de arenito chanfrado, quina para a frente,
    faixa turquesa, e a placa de bronze num painel escuro na face de frente; o anel e o traço (ouro fechada,
    verde-água aberta) continuam em código na âncora "placa"."""
    m = mec_mats()
    c, lado, ch = 0.25, 0.4, 0.22
    box((0.56, 0.56, 0.14), (c, c, 0.07), m["arenito_claro"], "plinto")
    box((0.48, 0.48, 0.06), (c, c, 0.17), m["turquesa"], "faixa")
    prisma(chanfrado(c, lado, ch), 0.2, 1.42, m["arenito"], "pilar", topo=0.85, centro=(c, c))
    M.frustum(0.24, 0.0, 0.2, 1.42, m["arenito_claro"], 4, "ponta", at=(c, c))
    d = distancia_chanfro(lado, ch) * 0.94
    painel(c, d, 0.24, 0.36, 0.56, m["placa_escura"], "painel")
    placa_frente(c, d + 0.02, 0.18, 0.26, 0.61, m["bronze_v"], "placa")
    ANCORAS["mec_porta_lembrancas"] = {"placa": (*frente(c, d + 0.04), 0.74)}
    return (0.0, 0.0)


for _name, _fn, _cv in (("mec_alavanca", mec_alavanca, SMALL), ("mec_alavanca_represa", mec_alavanca_represa, SMALL),
        ("mec_comporta", mec_comporta, MID), ("mec_altar_mare", mec_altar_mare, MID), ("mec_selo", mec_selo, SMALL), ("mec_selo_aberto", mec_selo_aberto, SMALL),
        ("mec_porta_lembrancas", mec_porta_lembrancas, SMALL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== GRUPO: pedras ====
def ped_obelisco_giro():
    """Obelisco giratório do Observatório (pillar ×0,62), 10–20% mais alto que o desenho de hoje: plinto de
    arenito claro, faixa turquesa, fuste chanfrado (quina para a frente) e piramídio de bronze. Na face de frente,
    dois painéis azul-petróleo rebaixados: o de baixo com o disco de bronze do mostrador (ponteiro em código) e o de
    cima com o disco onde o jogo grava o sinal (Sol, Lua ou Olho, 9–11 px, em código na âncora "sinal")."""
    m = mec_mats()
    c, lado, ch = 0.25, 0.4, 0.24
    box((0.56, 0.56, 0.14), (c, c, 0.07), m["arenito_claro"], "plinto")
    box((0.48, 0.48, 0.06), (c, c, 0.17), m["turquesa"], "faixa")
    z0, z1, topo = 0.2, 1.52, 0.72
    prisma(chanfrado(c, lado, ch), z0, z1, m["arenito"], "fuste", topo=topo, centro=(c, c))
    M.frustum(lado / 2 * topo * math.sqrt(2), 0.0, 0.24, z1, m["bronze_v"], 4, "piramidion", at=(c, c))
    d0 = distancia_chanfro(lado, ch)
    afina = lambda z: 1 - (1 - topo) * (z - z0) / (z1 - z0)
    zm, zs = 0.62, 1.16
    for z, nome in ((zm, "painel_mostrador"), (zs, "painel_sinal")):
        painel(c, d0 * afina(z), 0.28 * afina(z), 0.36, z - 0.18, m["placa_escura"], nome)
    for z, raio, nome in ((zm, 0.12, "mostrador"), (zs, 0.11, "disco_sinal")):
        disco = M.cylinder(raio, 0.02, 0.0, m["bronze_v"], 18, name=nome)
        disco.rotation_euler = (math.pi / 2, 0, -F45)
        disco.location = (*frente(c, d0 * afina(z) + 0.02), z)
    ANCORAS["ped_obelisco_giro"] = {"mostrador": (*frente(c, d0 * afina(zm) + 0.04), zm),
                                    "sinal": (*frente(c, d0 * afina(zs) + 0.04), zs), "topo": (c, c, z1 + 0.24)}
    return (0.0, 0.0)


def ped_altar_estrelas():
    """Altar das estrelas (pillar ×0,62): base larga de arenito em dois degraus com a faixa turquesa, coluna
    chanfrada com a placa de bronze num painel escuro (anel e traço em código, âncora "placa") e, em cima, o tampo
    inclinado para a câmera com o mapa do céu: azul-noite com pontos dourados."""
    from mathutils import Matrix, Vector
    m = mec_mats()
    c, lado, ch = 0.25, 0.34, 0.2
    box((0.6, 0.6, 0.14), (c, c, 0.07), m["arenito_claro"], "base")
    box((0.48, 0.48, 0.12), (c, c, 0.2), m["arenito"], "degrau")
    box((0.49, 0.49, 0.04), (c, c, 0.28), m["turquesa"], "faixa")
    prisma(chanfrado(c, lado, ch), 0.3, 1.12, m["arenito"], "coluna", topo=0.92, centro=(c, c))
    d = distancia_chanfro(lado, ch)
    painel(c, d * 0.96, 0.22, 0.3, 0.5, m["placa_escura"], "painel")
    placa_frente(c, d * 0.96 + 0.02, 0.16, 0.22, 0.54, m["bronze_v"], "placa")
    # Tampo: laje que cai para a frente (gira em torno do eixo (1,-1)), com o céu e as estrelas no plano dela.
    eixo = Vector((1, -1, 0)).normalized()
    giro = Matrix.Rotation(math.radians(28), 4, eixo)
    centro = Vector((c, c, 1.22))
    laje = box((0.62, 0.62, 0.08), tuple(centro), m["arenito_claro"], "tampo")
    laje.rotation_euler = giro.to_euler()
    ceu = box((0.52, 0.52, 0.02), tuple(centro + giro @ Vector((0, 0, 0.045))), m["ceu"], "ceu")
    ceu.rotation_euler = giro.to_euler()
    for k, (u, v) in enumerate(((-0.16, -0.1), (-0.05, 0.14), (0.1, -0.15), (0.16, 0.08), (0.02, 0.0), (-0.14, 0.17),
                                (0.12, 0.18), (-0.18, -0.18), (0.18, -0.02))):
        p = centro + giro @ Vector((u, v, 0.06))
        estrela = M.cylinder(0.022 if k % 3 else 0.032, 0.012, 0.0, m["gold"], 6, name="estrela")
        estrela.location = tuple(p)
        estrela.rotation_euler = giro.to_euler()
    ANCORAS["ped_altar_estrelas"] = {"placa": (*frente(c, d + 0.03), 0.65)}
    return (0.0, 0.0)


def _estela(m, c, pedra, painel_mat, z1, nome):
    """Estela das pedras de puzzle (pillar ×0,44): soco claro, faixa turquesa, corpo chanfrado com a quina para a
    frente e o alto em pirâmide baixa; o painel escuro rebaixado fica na face de frente. Devolve (d, afina)."""
    lado, ch = 0.32, 0.22
    box((0.42, 0.42, 0.1), (c, c, 0.05), m["arenito_claro"], "soco")
    box((0.36, 0.36, 0.045), (c, c, 0.12), m["turquesa"], "faixa")
    z0, topo = 0.14, 0.9
    prisma(chanfrado(c, lado, ch), z0, z1, pedra, nome, topo=topo, centro=(c, c))
    M.frustum(lado / 2 * topo * math.sqrt(2), 0.04, 0.12, z1, pedra, 4, nome + "_alto", at=(c, c))
    d0 = distancia_chanfro(lado, ch)
    return d0, (lambda z: 1 - (1 - topo) * (z - z0) / (z1 - z0))


def ped_estela_pista():
    """Estela das pistas, lembranças e da inscrição (pillar ×0,44): arenito quente, quina para a frente, e o painel
    azul-petróleo rebaixado de frente, onde o jogo desenha as 3 linhas douradas (âncora "placa")."""
    m = mec_mats()
    c = 0.175
    d, afina = _estela(m, c, m["arenito"], m["placa_escura"], 1.0, "estela")
    z = 0.62
    painel(c, d * afina(z), 0.24, 0.5, z - 0.25, m["placa_escura"], "painel")
    ANCORAS["ped_estela_pista"] = {"placa": (*frente(c, d * afina(z) + 0.02), z)}
    return (0.0, 0.0)


def ped_estela_thoth():
    """Estela de Thoth no Arquivo (pillar ×0,44): a mesma forma em arenito claro, com o disco da lua de bronze no
    alto da face de frente e o painel escuro de jade abaixo; íbis, disco e brilho jade continuam em código."""
    m = mec_mats()
    c = 0.175
    d, afina = _estela(m, c, m["arenito_claro"], m["placa_jade"], 1.04, "estela")
    z = 0.6
    painel(c, d * afina(z), 0.24, 0.52, z - 0.26, m["placa_jade"], "painel")
    lua = M.cylinder(0.07, 0.02, 0.0, m["bronze_v"], 14, name="lua")
    lua.rotation_euler = (math.pi / 2, 0, -F45)
    lua.location = (*frente(c, d * afina(0.94) + 0.015), 0.94)
    ANCORAS["ped_estela_thoth"] = {"placa": (*frente(c, d * afina(z) + 0.02), z)}
    return (0.0, 0.0)


def ped_marca_iri():
    """Marca de Iri (4, uma delas a pedra verde junto à esfera do Observatório): estela de pedra verde do tamanho da
    de hoje, quina para a frente, soco claro com faixa turquesa e o painel azul-petróleo escuro rebaixado de frente
    (o mesmo da pista), onde o jogo desenha o sinal de Hermes (ouro enquanto não achada, verde-água depois)."""
    m = mec_mats()
    c, lado, ch = 0.0, 0.36, 0.24
    box((0.44, 0.44, 0.08), (c, c, 0.04), m["arenito_claro"], "soco")
    box((0.38, 0.38, 0.04), (c, c, 0.1), m["turquesa"], "faixa")
    z0, z1, topo = 0.12, 0.9, 0.88
    prisma(chanfrado(c, lado, ch), z0, z1, m["verde_pedra"], "estela", topo=topo, centro=(c, c))
    M.frustum(lado / 2 * topo * math.sqrt(2), 0.05, 0.1, z1, m["verde_pedra_esc"], 4, "alto", at=(c, c))
    z = 0.5
    d = distancia_chanfro(lado, ch) * (1 - (1 - topo) * (z - z0) / (z1 - z0))
    painel(c, d, 0.26, 0.6, z - 0.3, m["petroleo"], "painel", esp=0.035)
    ANCORAS["ped_marca_iri"] = {"sinal": (*frente(c, d + 0.03), z)}
    return (0.0, 0.0)


def ped_relicario_iri(aberto=False):
    """Caixa de cedro de Iri, quina para a frente e do tamanho da de hoje: fechada, tampa plana (os 4 encaixes
    acendem em código na âncora "tampa"); aberta, a tampa erguida e deitada para trás, mostrando o fundo escuro."""
    m = arq_mats()
    c, s, h = 0.0, 0.62, 0.42
    box((s, s, h), (c, c, h / 2), m["cedro_s"], "caixa")
    box((s + 0.04, s + 0.04, 0.05), (c, c, 0.03), m["ouro_s"], "friso")
    box((s + 0.04, s + 0.04, 0.03), (c, c, h - 0.06), m["ouro_s"], "friso_alto")
    if aberto:
        box((s - 0.08, s - 0.08, 0.01), (c, c, h + 0.002), m["hole"], "interior")
        phi = math.radians(112)
        dz, dy = math.sin(phi) * s / 2, -math.cos(phi) * s / 2
        box((s + 0.02, s + 0.02, 0.05), (c, c + s / 2 + dy, h + dz), m["cedro_s"], "tampa_aberta", (-phi, 0, 0))
    else:
        box((s + 0.03, s + 0.03, 0.06), (c, c, h + 0.03), m["cedro_s"], "tampa")
    ANCORAS["ped_relicario_iri" + ("_aberto" if aberto else "")] = {"tampa": (c, c, h + (0.01 if aberto else 0.06))}
    return (0.0, 0.0)


def ped_relicario_alcova(aberto=False):
    """Relicário das testemunhas (crate ×0,72): como hoje, uma caixa de carga com um barril ao lado, quina para a
    frente. Fechada, a faixa e o pino dourados ficam em código na âncora "fecho"; aberta, sem a cinta, o interior claro
    com o pano turquesa e dois rolos de ponta dourada, e a tampa deitada no chão à esquerda, para não se confundir."""
    m = mats()
    a = arq_mats()
    turquesa = T.liso("pano_turquesa_v1", (0.1, 0.42, 0.42), 0.8, 2.0)
    cx, cy, s = 0.36, 0.2, 0.86
    w, h = 0.78 * s, 0.7 * s
    barril((cx - 0.3, cy + 0.52), 0.0, 0.62, m)
    caixa((cx, cy), 0.0, s, m, rope=not aberto)
    if aberto:
        box((w - 0.04, w - 0.04, 0.012), (cx, cy, h + 0.004), a["calc_s"], "interior_claro")
        box((w - 0.12, w - 0.2, 0.03), (cx, cy, h + 0.02), turquesa, "pano", (0, 0, 0.15))
        for k in (-1, 1):
            tube("rolo", [(cx - 0.18, cy + k * 0.1, h + 0.06), (cx + 0.18, cy + k * 0.1, h + 0.06)], 0.04, a["calc_s"], 8)
            for e in (-1, 1):
                M.cylinder(0.045, 0.03, 0.0, a["ouro_s"], 8, name="ponta").location = (cx + e * 0.19, cy + k * 0.1, h + 0.06)
        # Tampa deitada no chão à esquerda-frente, um pouco torta.
        box((w + 0.08, w + 0.08, 0.06), (cx - 0.62, cy - 0.05, 0.03), m["frame"], "tampa_no_chao", (0, 0, 0.35))
        box((w - 0.04, w - 0.04, 0.02), (cx - 0.62, cy - 0.05, 0.07), m["crate"], "tabuas_tampa", (0, 0, 0.35))
    ANCORAS["ped_relicario_alcova" + ("_aberto" if aberto else "")] = {"fecho": (cx - w / 2 - 0.02, cy - w / 2 - 0.02, h * 0.55)}
    return (0.0, 0.0)


def ped_parede_nomes():
    """A parede dos nomes raspados (descent da Galeria, a estela plana junto às estantes do Arquivo), em vista
    isométrica: laje alta de calcário bege, mais alta que o Senu, com espessura, deitada ao longo de y (mostra a face
    larga -X e o topo da espessura), sobre base de arenito com a faixa turquesa; 3 fileiras de cartuchos com os nomes
    raspados em sulcos escuros. Os 4 sulcos violeta que pulsam continuam em código na âncora "sulcos". Sem pegada."""
    m = mec_mats()
    c = 0.0
    box((0.5, 1.2, 0.16), (c, c, 0.08), m["arenito_claro"], "base")
    box((0.42, 1.1, 0.05), (c, c, 0.185), m["turquesa"], "faixa")
    box((0.24, 0.98, 1.72), (c, c, 0.21 + 0.86), m["arenito_quente"], "laje")
    box((0.3, 1.06, 0.08), (c, c, 1.97), m["arenito_claro"], "cornija")
    face = c - 0.12
    for row in range(3):
        for col in range(3):
            y = (col - 1) * 0.3
            z = 1.6 - row * 0.45
            elipse((0.03, 0.2, 0.34), (face, y, z), m["arenito_claro"], "cartucho")
            elipse((0.03, 0.15, 0.27), (face - 0.008, y, z), m["placa_escura"], "raspado")
            for k in range(3):
                box((0.012, 0.09, 0.022), (face - 0.022, y + (k - 1) * 0.02, z + 0.08 - k * 0.08), m["hole"], "sulco")
    ANCORAS["ped_parede_nomes"] = {"sulcos": (face - 0.03, c, 1.62), "pe": (c, c, 0.0)}
    return (0.0, 0.0)


def ped_pedra_apep():
    """Pedra de Apep (Galeria dos Nomes Apagados, galeria_pedra_apep): bloco de basalto negro mais alto que o de
    hoje (1,4 m), quina para a frente, lascado e afunilado no alto, sobre um soco baixo de calcário rachado; nas
    duas faces, anéis de serpente gastos em relevo. O sulco em S violeta que pulsa continua em código, na âncora
    "sulco" (face chanfrada de frente). A pegada (footprint) é a do código."""
    m = mec_mats()
    basalto = T.liso("basalto_apep_v1", (0.075, 0.068, 0.09), 0.82, 6.0)
    basalto_esc = T.liso("basalto_apep_esc_v1", (0.045, 0.04, 0.055), 0.82, 6.0)
    c, lado, ch = 0.0, 0.5, 0.2
    box((0.62, 0.62, 0.1), (c, c, 0.05), m["arenito_claro"], "soco", (0, 0, 0.06))
    z0, z1, topo = 0.1, 1.28, 0.78
    prisma(chanfrado(c, lado, ch), z0, z1, basalto, "pedra", topo=topo, centro=(c, c))
    # Alto lascado: uma cunha torta em vez de pirâmide lisa.
    M.frustum(lado / 2 * topo * math.sqrt(2) * 0.95, 0.06, 0.16, z1, basalto_esc, 4, "alto", at=(c + 0.03, c - 0.02))
    box((0.16, 0.12, 0.1), (c + 0.12, c + 0.1, z1 + 0.02), basalto, "lasca", (0.2, 0.1, 0.5))
    # Anéis da serpente em relevo raso nas duas faces largas (decoração; o S do puzzle é do código).
    for k in range(4):
        z = 0.3 + k * 0.22
        for face, rot in (((c - lado / 2 - 0.012, c + 0.04 * (k % 2)), (0, 0, 0)), ((c + 0.04 * (k % 2), c - lado / 2 - 0.012), (0, 0, math.pi / 2))):
            box((0.025, 0.2 - 0.02 * k, 0.05), (face[0], face[1], z), basalto_esc, "anel", rot)
    d = distancia_chanfro(lado, ch) * (1 - (1 - topo) * (0.75 - z0) / (z1 - z0))
    painel(c, d, 0.16, 0.6, 0.45, basalto_esc, "face_raspada")
    ANCORAS["ped_pedra_apep"] = {"sulco": (*frente(c, d + 0.02), 0.78)}
    return (0.0, 0.0)


def ped_nicho(aberto=False):
    """Nicho da Galeria (galeria_nicho), na parede ao longo de y: moldura de calcário saliente com lintel de
    cornija e soleira, maior que o vão de hoje. Fechado: a laje do cartucho sem nome (o ponto violeta do selo é
    do código, âncora "selo"). Aberto: a laje sumiu; vão escuro com prateleira e um pano de linho, onde o brilho
    dourado do Nous continua em código (âncora "brilho")."""
    m = mec_mats()
    x, y0, zc = 0.11, -0.12, 1.0
    w, h = 0.62, 0.78
    box((0.1, w + 0.3, 0.14), (x, y0, zc + h / 2 + 0.07), m["arenito_claro"], "lintel")
    box((0.14, w + 0.4, 0.06), (x - 0.02, y0, zc + h / 2 + 0.17), m["arenito_quente"], "cornija")
    box((0.12, w + 0.2, 0.08), (x - 0.01, y0, zc - h / 2 - 0.04), m["arenito_claro"], "soleira")
    for side in (-1, 1):
        box((0.1, 0.13, h + 0.06), (x, y0 + side * (w / 2 + 0.065), zc), m["arenito_quente"], "umbral")
    box((0.03, w + 0.32, 0.035), (x - 0.05, y0, zc + h / 2 + 0.005), m["turquesa"], "faixa")
    if aberto:
        box((0.02, w, h), (x + 0.04, y0, zc), m["hole"], "vao")
        box((0.03, w - 0.06, 0.04), (x - 0.0, y0, zc - h / 2 + 0.18), m["arenito_claro"], "prateleira")
        box((0.035, w * 0.6, 0.05), (x - 0.01, y0 + 0.05, zc - h / 2 + 0.215), m["bege"], "linho")
        ANCORAS["ped_nicho_aberto"] = {"brilho": (x - 0.02, y0, zc + 0.05)}
    else:
        box((0.05, w, h), (x + 0.01, y0, zc), m["bege"], "laje")
        elipse((0.03, w * 0.55, h * 0.78), (x - 0.025, y0, zc), m["arenito_claro"], "cartucho")
        elipse((0.03, w * 0.42, h * 0.64), (x - 0.033, y0, zc), m["placa_escura"], "raspado")
        ANCORAS["ped_nicho"] = {"selo": (x - 0.05, y0, zc + 0.2)}
    return (0.0, 0.0)


def mec_sino_pescador():
    """Sino da travessia (fisher_bell, port_story.gd), r2: poste de acácia com mão-francesa e travessa, sino de
    bronze claro 50% maior que o da r1 com boca dourada e aro escuro, e o cordão de linho com o nó de Hori. Pé de
    basalto escuro (o claro chamava mais atenção que o sino). O quadradinho de estado continua em código (âncora
    "corda")."""
    m = mats()
    a = arq_mats()
    bronze = T.bronze("bronze_sino_pesc_v3", (0.64, 0.40, 0.13), (0.24, 0.46, 0.36))
    px, py = -0.18, 0.18
    box((0.5, 0.5, 0.12), (px, py, 0.06), a["granito_s"], "pedra_pe", (0, 0, 0.3))
    box((0.15, 0.15, 1.85), (px, py, 0.925), m["post"], "poste")
    box((0.13, 0.95, 0.11), (px, py - 0.38, 1.8), m["beam"], "travessa")
    tube("mao_francesa", [(px, py - 0.02, 1.4), (px, py - 0.32, 1.74)], 0.04, m["beam"], 5)
    bx, by = px, py - 0.66
    tube("argola", [(bx, by, 1.75), (bx, by, 1.64)], 0.03, a["preto_s"], 5)
    tube("sino", [(bx, by, 1.64), (bx, by, 1.13)], lambda t: 0.1 + 0.2 * t ** 1.4, bronze, 16)
    tube("aro", [(bx, by, 1.15), (bx, by, 1.1)], 0.32, a["preto_s"], 16)
    tube("boca", [(bx, by, 1.1), (bx, by, 1.06)], 0.3, a["ouro_s"], 16)
    tube("faixa", [(bx, by, 1.45), (bx, by, 1.41)], 0.19, a["ouro_s"], 16)
    tube("cordao", [(bx, by, 1.06), (bx + 0.02, by - 0.02, 0.42)], 0.018, m["rope"], 4)
    M.cylinder(0.045, 0.05, 0.4, m["rope_dark"], 6, name="no").location = (bx + 0.02, by - 0.02, 0.4)
    ANCORAS["mec_sino_pescador"] = {"corda": (bx + 0.02, by - 0.02, 0.32)}
    return (0.0, 0.0)


def ilha_altar(aberto=False):
    """Altar-nicho das ilhas (extra_fixture.gd "niche", hoje isle_v1 altar_*): bloco de calcário claro de 1,34 m,
    quina para a frente sobre a base de hoje, com cornija em gola e faixa turquesa; fechado, a tampa de pedra com
    o íbis (o íbis dourado segue em código, âncora "ibis"); aberto (r2), a tampa deslizada para trás e apoiada na
    borda, inclinada, e o vão com o disco de ouro que brilha (o brilho segue em código, âncora "brilho")."""
    m = mec_mats()
    a = arq_mats()
    s = 1.34
    c = s / 2
    box((s, s, 0.12), (c, c, 0.06), m["arenito_claro"], "base")
    box((s - 0.16, s - 0.16, 0.62), (c, c, 0.12 + 0.31), a["calc_s"], "altar")
    box((s - 0.12, s - 0.12, 0.05), (c, c, 0.5), m["turquesa"], "faixa")
    box((s - 0.02, s - 0.02, 0.1), (c, c, 0.79), m["arenito_claro"], "gola")
    if aberto:
        box((s - 0.4, s - 0.4, 0.02), (c, c, 0.845), m["hole"], "vao")
        tube("disco", [(c - 0.1, c - 0.1, 0.85), (c - 0.1, c - 0.1, 0.87)], 0.2, a["ouro_s"], 14)
        box((s - 0.2, s - 0.2, 0.08), (c + 0.62, c + 0.12, 0.9), a["calc_s"], "tampa_aberta", (0.0, 0.14, 0.0))
        ANCORAS["ilha_altar_aberto"] = {"brilho": (c - 0.1, c - 0.1, 0.88)}
    else:
        box((s - 0.2, s - 0.2, 0.08), (c, c, 0.88), a["calc_s"], "tampa")
        box((0.3, 0.3, 0.02), (c, c, 0.925), m["placa_escura"], "placa")
        ANCORAS["ilha_altar"] = {"ibis": (c, c, 0.95)}
    return (0.0, 0.0)


def ilha_bau(aberto=False):
    """Baú das ilhas (extra_fixture.gd "chest"), r2: cedro escuro em pés baixos, tampa abaulada, cintas e
    cantoneiras de bronze, faixa pintada de lápis e ouro na frente (-X) e fecho dourado (o fio de estado segue em
    código, âncora "fecho"). Aberto: tampa erguida para trás, paredes com a espessura da madeira, forro vermelho
    e ouro dentro (o brilho segue em código, âncora "brilho"). Dentro da base de footprint()."""
    a = arq_mats()
    m = mats()
    cedro = T.liso("cedro_escuro_v1", (0.25, 0.13, 0.06), 0.7, 2.5)
    forro = T.liso("forro_linho_vermelho_v1", (0.50, 0.12, 0.08), 0.8)
    w, l, h, f = 0.42, 0.95, 0.36, 0.06
    cx, cy = w / 2 + 0.02, l / 2 + 0.04
    z0 = f
    for dx in (-1, 1):
        for dy in (-1, 1):
            box((0.07, 0.07, f), (cx + dx * (w / 2 - 0.04), cy + dy * (l / 2 - 0.04), f / 2), a["preto_s"], "pe")
    if aberto:
        t = 0.045
        box((w, l, t), (cx, cy, z0 + t / 2), cedro, "fundo")
        for sx in (-1, 1):
            box((t, l, h), (cx + sx * (w - t) / 2, cy, z0 + h / 2), cedro, "parede")
        for sy in (-1, 1):
            box((w, t, h), (cx, cy + sy * (l - t) / 2, z0 + h / 2), cedro, "parede")
        box((w - 2 * t, l - 2 * t, h - 0.08), (cx, cy, z0 + (h - 0.08) / 2 + 0.02), forro, "forro")
        for k, dy in enumerate((-0.2, 0.0, 0.18)):
            M.cylinder(0.07, 0.03, z0 + h - 0.1 + k * 0.01, a["ouro_s"], 10, name="moedas").location = (cx - 0.02, cy + dy, z0 + h - 0.045 + k * 0.012)
        box((0.08, l, w * 0.9), (cx + w / 2 + 0.06, cy, z0 + h + w * 0.42), cedro, "tampa_aberta", (0, -0.25, 0))
        tube("tampa_curva", [(cx + w / 2 + 0.02, cy - l / 2, z0 + h + w * 0.86), (cx + w / 2 + 0.02, cy + l / 2, z0 + h + w * 0.86)], 0.07, cedro, 10)
        ANCORAS["ilha_bau_aberto"] = {"brilho": (cx - 0.02, cy, z0 + h - 0.04)}
    else:
        box((w, l, h), (cx, cy, z0 + h / 2), cedro, "caixa")
        zc = z0 + h
        def abaular(o):  # meia-cana achatada: a tampa sobe 0,55 do raio, sem sair das paredes
            for v in o.data.vertices:
                v.co.z = zc + (v.co.z - zc) * 0.55
        abaular(tube("tampa", [(cx, cy - l / 2, zc), (cx, cy + l / 2, zc)], w / 2, cedro, 20))
        for y in (cy - l / 2 + 0.14, cy + l / 2 - 0.14):
            abaular(tube("cinta_tampa", [(cx, y - 0.025, zc), (cx, y + 0.025, zc)], w / 2 + 0.012, m["bronze"], 20))
        box((0.04, 0.16, 0.16), (cx - w / 2 - 0.015, cy, z0 + h - 0.02), a["ouro_s"], "fecho")
        ANCORAS["ilha_bau"] = {"fecho": (cx - w / 2 - 0.02, cy, z0 + h * 0.55)}
    for y in (cy - l / 2 + 0.14, cy + l / 2 - 0.14):
        box((w + 0.02, 0.05, h + 0.005), (cx, y, z0 + h / 2), m["bronze"], "cinta")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.06, 0.06, h + 0.01), (cx + sx * w / 2, cy + sy * l / 2, z0 + h / 2), m["bronze"], "cantoneira")
    box((0.012, l - 0.36, 0.07), (cx - w / 2 - 0.004, cy, z0 + h * 0.3), a["azul_s"], "faixa")
    box((0.014, l - 0.36, 0.015), (cx - w / 2 - 0.006, cy, z0 + h * 0.3 + 0.045), a["ouro_s"], "filete")
    box((0.014, l - 0.36, 0.015), (cx - w / 2 - 0.006, cy, z0 + h * 0.3 - 0.045), a["ouro_s"], "filete")
    return (0.0, 0.0)


def ilha_caixa():
    """Caixote lacrado das ilhas (extra_fixture.gd "crate"): tábuas com cintas de corda, o lacre de cera fica em
    código na face de frente (âncora "lacre")."""
    m = mats()
    s = 0.62
    caixa((s / 2 + 0.05, s / 2 + 0.05), 0.0, 0.8, m, rope=True)
    ANCORAS["ilha_caixa"] = {"lacre": (0.03, 0.03, 0.3)}
    return (0.0, 0.0)


def ilha_tora(areia_on=True):
    """Tora de deriva das ilhas (extra_fixture.gd "log"), r2: tronco de palmeira com casca, deitado e meio enterrado
    na areia (montinhos dos lados), nós, a ponta cortada para a frente com anéis e um galho quebrado; o papiro que
    boia em cima segue em código (âncora "papiro")."""
    m = mats()
    casca = T.madeira("tora_casca_v1", (0.30, 0.22, 0.14), along="y", plank=0.12, knots=True)
    cerne = T.liso("tora_cerne_v1", (0.62, 0.50, 0.33), 0.8)
    anel = T.liso("tora_anel_v1", (0.38, 0.27, 0.16), 0.8)
    areia = T.liso("areia_deriva_v1", (0.62, 0.52, 0.36), 0.85)
    r = 0.19
    z = r * 0.55
    tube("tora", [(0.28, -0.12, z), (0.3, 0.5, z + 0.01), (0.32, 1.05, z)], lambda t: r - 0.03 * t, casca, 12)
    tube("corte", [(0.28, -0.13, z), (0.28, -0.135, z)], r - 0.015, cerne, 12)
    for k, rr in enumerate((0.13, 0.08, 0.035)):
        tube("anel", [(0.28, -0.136 - k * 0.001, z), (0.28, -0.14 - k * 0.001, z)], rr, anel if k % 2 == 0 else cerne, 12)
    for (y, ang) in ((0.35, 0.0), (0.78, 2.0)):
        M.cylinder(0.035, 0.04, 0.0, m["post"], 6, name="no").location = (0.28 - r * 0.9, y, z + 0.05)
    tube("galho", [(0.38, 0.62, z + r * 0.8), (0.5, 0.7, z + r * 0.8 + 0.22)], lambda t: 0.045 - 0.02 * t, casca, 6)
    for (x, y, s) in ((0.08, 0.1, 0.18), (0.1, 0.7, 0.2), (0.5, 0.3, 0.18), (0.5, 0.95, 0.16), (0.28, -0.2, 0.14)) if areia_on else ():
        o = M.cylinder(s, 0.07, 0.0, areia, 10, name="areia")
        o.location = (x, y, 0.0)
        o.scale = (1.0, 1.6, 1.0)
    ANCORAS["ilha_tora"] = {"papiro": (0.3, 0.45, z + r + 0.08)}
    return (0.0, 0.0)


def ilha_tabuinha():
    """Plaqueta do íbis meio enterrada (extra_fixture.gd "tablet", atravessável): tabuinha de argila com borda
    gasta, inclinada, saindo da areia; as duas linhas e o brilho seguem em código (âncora "brilho")."""
    a = arq_mats()
    m = mats()
    box((0.5, 0.36, 0.06), (0.05, 0.05, 0.05), m["clay"], "tabuinha", (0.18, 0.0, 0.4))
    box((0.44, 0.04, 0.03), (0.06, -0.05, 0.09), a["calc_s"], "borda", (0.18, 0.0, 0.4))
    ANCORAS["ilha_tabuinha"] = {"brilho": (0.12, 0.0, 0.12)}
    return (0.0, 0.0)


def reg_tabua(papiro=False):
    """Registros do Porteiro (gatekeeper_record.gd): lajota de basalto no chão com o registro em cima: tábua de
    escriba de madeira com cantos de bronze, ou (o 03) uma folha de papiro presa por uma pedra. As linhas escritas
    seguem em código (âncora "texto")."""
    m = mats()
    a = arq_mats()
    box((0.62, 0.48, 0.05), (0.02, 0.02, 0.025), a["granito_s"], "lajota", (0, 0, 0.35))
    if papiro:
        box((0.46, 0.34, 0.012), (0.03, 0.03, 0.06), m["papyrus"], "papiro", (0.0, 0.0, 0.2))
        tube("rolo", [(-0.2, 0.08, 0.07), (0.2, 0.2, 0.07)], 0.025, m["papyrus"], 6)
        box((0.1, 0.09, 0.07), (0.16, -0.08, 0.1), a["calc_s"], "peso")
    else:
        box((0.46, 0.32, 0.05), (0.03, 0.03, 0.08), m["frame"], "tabua", (0.0, 0.0, 0.25))
        for dx, dy in ((-0.2, -0.13), (0.2, 0.13)):
            box((0.06, 0.06, 0.055), (0.03 + dx, 0.03 + dy, 0.085), m["bronze"], "canto", (0.0, 0.0, 0.25))
    ANCORAS["reg_" + ("papiro" if papiro else "tabua")] = {"texto": (0.03, 0.03, 0.1)}
    return (0.0, 0.0)


for _name, _fn, _cv in (("ped_obelisco_giro", ped_obelisco_giro, SMALL), ("ped_altar_estrelas", ped_altar_estrelas, SMALL),
        ("ped_estela_pista", ped_estela_pista, SMALL), ("ped_estela_thoth", ped_estela_thoth, SMALL),
        ("ped_marca_iri", ped_marca_iri, SMALL), ("ped_relicario_iri", lambda: ped_relicario_iri(False), SMALL),
        ("ped_relicario_iri_aberto", lambda: ped_relicario_iri(True), SMALL),
        ("ped_relicario_alcova", lambda: ped_relicario_alcova(False), SMALL),
        ("ped_relicario_alcova_aberto", lambda: ped_relicario_alcova(True), SMALL), ("ped_parede_nomes", ped_parede_nomes, MID),
        ("ped_pedra_apep", ped_pedra_apep, SMALL), ("ped_nicho", lambda: ped_nicho(False), SMALL),
        ("ped_nicho_aberto", lambda: ped_nicho(True), SMALL), ("mec_sino_pescador", mec_sino_pescador, SMALL),
        ("ilha_altar", lambda: ilha_altar(False), SMALL), ("ilha_altar_aberto", lambda: ilha_altar(True), SMALL),
        ("ilha_bau", lambda: ilha_bau(False), SMALL), ("ilha_bau_aberto", lambda: ilha_bau(True), SMALL),
        ("ilha_caixa", ilha_caixa, SMALL), ("ilha_tora", ilha_tora, SMALL), ("ilha_tora_sem_areia", lambda: ilha_tora(False), SMALL), ("ilha_tabuinha", ilha_tabuinha, SMALL),
        ("reg_tabua", lambda: reg_tabua(False), SMALL), ("reg_papiro", lambda: reg_tabua(True), SMALL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== BAIRRO: p2 ====
def vozes_mats():
    m = norte_mats()
    # Pedra de cais aquecida (23/12): o cinza frio destoava do bairro.
    m["pedra_vozes"] = T.blocos("pedra_vozes_v2", (0.45, 0.39, 0.29), block=(0.45, 0.25), mortar=0.03, joint=0.3)
    m["marca_giz"] = T.liso("marca_giz_v1", (0.78, 0.75, 0.66), 0.9, 2.0)
    return m


def vozes_armazem():
    """Armazém das Vozes (Empório de Merit, porta do jogo na face -X): pedra cinza de cais, duas cornetas de bronze
    dos pregoeiros no parapeito, tábua de contagem riscada a giz ao lado da porta e ânforas na face -Y."""
    m = vozes_mats()
    W, D, H = 2.4, 2.3, 2.1
    body = M.battered((W, D, H), 0.0, m["pedra_vozes"], 0.05, at=(W / 2, D / 2), name="corpo")
    box((W + 0.08, D + 0.08, 0.3), (W / 2, D / 2, 0.15), m["calcario"], "soco")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["calcario_liso"], "cornija")
    box((W + 0.03, D + 0.03, 0.1), (W / 2, D / 2, H - 0.28), m["pinta_azul"], "faixa")
    for (sx, sy, x, y) in ((W + 0.1, 0.1, W / 2, 0.0), (0.1, D + 0.1, 0.0, D / 2), (W + 0.1, 0.1, W / 2, D), (0.1, D + 0.1, W, D / 2)):
        box((sx, sy, 0.26), (x, y, H + 0.2), m["pedra_vozes"], "parapeito")
    stains(m, W, D, H, 7)
    doorway(0.0, 0.96, 1.05, 1.45, m)
    window_y(0.0, 1.6, 1.4, m, 0.26, 0.22)
    # Tábua de contagem: riscos a giz em grupos de cinco.
    box((0.03, 0.42, 0.5), (-0.03, 1.75, 1.1), m["wood"], "tabua")
    for k in range(4):
        box((0.01, 0.015, 0.16), (-0.05, 1.6 + k * 0.08, 1.12), m["marca_giz"], "risco")
    box((0.01, 0.3, 0.015), (-0.05, 1.72, 1.12), m["marca_giz"], "risco_cruz", (0.6, 0, 0))
    # Cornetas dos pregoeiros: cones de bronze em hastes, virados para o cais.
    for y in (0.4, 1.9):
        post(0.15, y, H, 0.7, m, mat="bronze", r=0.03)
        horn = M.frustum(0.04, 0.16, 0.45, 0.0, m["bronze"], 12, "corneta", at=(0, 0))
        horn.rotation_euler = (0, -math.pi / 2.4, 0)
        horn.location = (0.05, y, H + 0.78)
    # Face -Y: ânforas encostadas e um caixote.
    for k, x in enumerate((0.35, 0.7, 1.05)):
        anfora((x, -0.3), 0.0, m, 0.55 if k % 2 == 0 else 0.48)
    caixa((1.8, -0.35), 0.0, 0.5, m)
    # Teto em uso (23/12): toldo pequeno de pregoeiro no canto do fundo, fardos e jarros de barro sob ele.
    for (x, y) in ((1.55, 1.25), (2.15, 1.25), (1.55, 2.05), (2.15, 2.05)):
        post(x, y, H + 0.08, 0.75, m, r=0.03)
    awning(1.5, 2.2, 1.2, 2.1, H + 0.88, H + 0.78, "toldo_ocre", m)
    sacks([(1.75, 1.5, H + 0.08), (2.0, 1.75, H + 0.08), (1.75, 1.85, H + 0.08)], m, h=0.42)
    box((0.6, 0.4, 0.3), (0.65, 1.7, H + 0.23), m["sack"], "fardo_teto", (0, 0, 0.25))
    for (x, y, h) in ((0.5, 0.55, 0.5), (0.8, 0.45, 0.44), (0.6, 0.85, 0.48)):
        anfora((x, y), H + 0.08, m, h)
    M.solid(body)
    return (0.0, 0.0)


def vozes_estante_anforas():
    """Estante de três prateleiras com ânforas deitadas (peça nova, sólida, 1,5 × 0,5 m)."""
    m = vozes_mats()
    for x in (0.05, 1.45):
        for y in (0.05, 0.45):
            post(x, y, 0.0, 1.4, m, mat="wood", r=0.035)
    for z in (0.3, 0.75, 1.2):
        box((1.5, 0.5, 0.04), (0.75, 0.25, z), m["wood"], "prateleira")
        for k in range(3):
            # Ânfora deitada (anfora() não devolve os objetos): corpo, ombro e gargalo ao longo de +y.
            x = 0.25 + k * 0.45
            body = M.cylinder(0.11, 0.26, 0.0, m["clay"], 10, name="anfora_deitada")
            body.rotation_euler = (math.pi / 2, 0, 0)
            body.location = (x, 0.38, z + 0.13)
            neck = M.frustum(0.11, 0.04, 0.12, 0.0, m["clay"], 10, "ombro_deitado")
            neck.rotation_euler = (math.pi / 2, 0, 0)
            neck.location = (x, 0.12, z + 0.13)
    return (0.0, 0.0)


def vozes_guindaste():
    """Guindaste de carga em A de cedro, com roldana, corda e rede de jarros suspensa (peça nova, sólida nos pés)."""
    m = vozes_mats()
    for y in (0.0, 1.0):
        tube("perna", [(0.0, y, 0.0), (0.55, 0.5, 2.4)], 0.06, m["wood"], 6)
        tube("perna", [(1.1, y, 0.0), (0.55, 0.5, 2.4)], 0.06, m["wood"], 6)
    M.cylinder(0.1, 0.06, 2.3, m["bronze"], 10, at=(0.55, 0.5), name="roldana")
    tube("corda", [(0.55, 0.5, 2.3), (0.55, 0.5, 1.0)], 0.015, m["rope_dark"], 4)
    tube("corda_puxar", [(0.55, 0.5, 2.3), (1.3, 0.2, 0.05)], 0.012, m["rope_dark"], 4)
    elipse((0.3, 0.3, 0.28), (0.55, 0.5, 0.75), m["rope"], "rede")
    for (dx, dy) in ((-0.1, -0.08), (0.12, 0.05), (0.0, 0.12)):
        anfora((0.55 + dx, 0.5 + dy), 0.55, m, 0.38)
    return (0.0, 0.0)


for _name, _fn, _cv in (("vozes_armazem", escala(vozes_armazem, 1.5), HOUSE), ("vozes_estante_anforas", vozes_estante_anforas, MID),
        ("vozes_guindaste", vozes_guindaste, LARGE)):
    BUILDERS[_name] = (_fn, _cv)


# ==== BAIRRO: caravan ====
def carav_mats():
    m = terra_mats()
    m.update({
        "reboco_carav": T.liso("reboco_carav_v1", (0.62, 0.48, 0.30), 0.9, 4.0),
        "manta_listra": T.tecido("manta_listra_v1", (0.46, 0.14, 0.07), stripe=(0.70, 0.55, 0.22), along="x", period=0.22, stripe_width=0.3, folds=0.25),
        "couro_sela": T.liso("couro_sela_v1", (0.36, 0.20, 0.09), 0.75, 3.0),
        "agua_cocho": T.liso("agua_cocho_v1", (0.16, 0.30, 0.30), 0.3, 1.0),
    })
    return m


def carav_armazem():
    """Armazém da Tenda de Adiam (porta do jogo na face -X, como o Depósito do Mercado): reboco ocre de caravançará,
    toldo listrado sobre a porta, tapete pendurado como insígnia, alforjes e sela na face -Y, tenda no terraço."""
    m = carav_mats()
    W, D, H = 2.4, 2.3, 2.0
    body = M.battered((W, D, H), 0.0, m["reboco_carav"], 0.05, at=(W / 2, D / 2), name="corpo")
    box((W + 0.08, D + 0.08, 0.34), (W / 2, D / 2, 0.17), m["pedra_t"], "soco")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["cornija_t"], "cornija")
    for (sx, sy, x, y) in ((W + 0.1, 0.1, W / 2, 0.0), (0.1, D + 0.1, 0.0, D / 2), (W + 0.1, 0.1, W / 2, D), (0.1, D + 0.1, W, D / 2)):
        box((sx, sy, 0.24), (x, y, H + 0.18), m["reboco_carav"], "parapeito")
    beams_y(0.0, 0.1, W - 0.1, H - 0.12, m, 5)
    stains(m, W, D, H, 5)
    doorway(0.0, 0.96, 1.05, 1.45, m)
    awning(-0.75, 0.05, 0.3, 1.62, 1.85, 1.55, "manta_listra", m)
    for y in (0.3, 1.62):
        post(-0.72, y, 0.0, 1.55, m)
    # Insígnia: tapete de caravana pendurado ao lado da porta.
    box((0.02, 0.45, 0.7), (-0.03, 1.85, 1.2), m["manta_b"], "tapete_insignia")
    window_y(0.0, 1.6, 1.3, m, 0.26, 0.22)
    # Pé da face -Y: alforjes, sela no cavalete e odres.
    for (x, a) in ((0.35, 0.2), (0.9, -0.15)):
        lying_sack(x, -0.32, 0.0, m, ang=a)
    box((0.5, 0.12, 0.45), (1.6, -0.35, 0.22), m["wood"], "cavalete")
    elipse((0.32, 0.22, 0.14), (1.6, -0.35, 0.52), m["couro_sela"], "sela")
    box((0.5, 0.26, 0.03), (1.6, -0.35, 0.46), m["manta"], "manta_sela")
    for x in (2.05, 2.25):
        elipse((0.11, 0.09, 0.2), (x, -0.3, 0.2), m["couro_sela"], "odre")
    # Terraço: tenda de pelo de cabra e fardos.
    for (x, y) in ((0.4, 0.5), (1.5, 0.5), (0.4, 1.6), (1.5, 1.6)):
        post(x, y, H, 0.85, m)
    awning(0.35, 1.55, 0.45, 1.65, H + 0.95, H + 0.75, "manta", m)
    sacks([(1.9, 1.8, H + 0.1), (1.9, 1.3, H + 0.1)], m, 0.45)
    M.solid(body)
    return (0.0, 0.0)


def carav_banca(v=0):
    """Banca do Portão das Caravanas: v0 rolos de tecido e tapetes dobrados; v1 cones de especiaria e incenso."""
    m = carav_mats()

    def goods(x0, x1, y0, y1):
        if v == 0:
            for k in range(5):
                roll = M.cylinder(0.07, 0.55, 0.0, m["manta_listra" if k % 2 else "manta_b"], 8, name="rolo")
                roll.rotation_euler = (math.pi / 2, 0, 0)
                roll.location = (x0 + 0.2 + (k % 3) * 0.1, y0 + 0.3 + k * 0.22, 0.92)
            box((0.5, 0.6, 0.12), (x1 - 0.3, (y0 + y1) / 2, 0.56), m["manta"], "tapetes_dobrados")
        else:
            for k, mat in enumerate(("esp_ocre", "esp_vermelha", "esp_verde", "esp_ocre")):
                M.frustum(0.12, 0.02, 0.22, 0.86, m[mat], 10, "cone_especiaria", at=(x0 + 0.25, y0 + 0.25 + k * 0.32))
            M.cylinder(0.05, 0.25, 0.86, m["bronze"], 8, at=(x1 - 0.35, y1 - 0.3), name="incensario")
    _stall("toldo_barro" if v == 0 else "toldo_ocre", goods, m)
    return (0.0, 0.0)


def carav_lanterna():
    """Poste de caravançará na base da tocha: vara de cedro, lanterna de bronze vazada com chama, odre pendurado."""
    m = carav_mats()
    M.cylinder(0.22, 0.12, 0.0, m["pedra_t"], 10, at=(0.5, 0.5), name="pe")
    post(0.5, 0.5, 0.12, 2.0, m, r=0.06)
    tube("braco", [(0.5, 0.5, 1.95), (0.15, 0.5, 2.0)], 0.03, m["wood"], 4)
    tube("cordinha", [(0.15, 0.5, 2.0), (0.15, 0.5, 1.82)], 0.008, m["rope"], 3)
    M.frustum(0.09, 0.07, 0.22, 1.6, m["bronze"], 8, "lanterna", at=(0.15, 0.5))
    M.frustum(0.05, 0.0, 0.12, 1.66, m["brasa_clara"], 6, "chama", at=(0.15, 0.5))
    M.frustum(0.1, 0.0, 0.08, 1.82, m["bronze"], 8, "tampa", at=(0.15, 0.5))
    elipse((0.09, 0.07, 0.17), (0.62, 0.42, 1.35), m["couro_sela"], "odre")
    return (0.0, 0.0)


def carav_bebedouro():
    """Cocho de pedra para os camelos (peça nova, sólida, 1,4 × 0,6 m): água, balde de couro e pegadas de barro."""
    m = carav_mats()
    box((1.4, 0.6, 0.45), (0.7, 0.3, 0.22), m["pedra_t"], "cocho")
    box((1.24, 0.44, 0.05), (0.7, 0.3, 0.4), m["agua_cocho"], "agua")
    M.frustum(0.13, 0.16, 0.22, 0.0, m["couro_sela"], 10, "balde", at=(1.6, 0.1))
    tube("alca", [(1.48, 0.1, 0.22), (1.6, 0.1, 0.34), (1.72, 0.1, 0.22)], 0.01, m["rope"], 3)
    return (0.0, 0.0)


def carav_selas():
    """Cavalete com duas selas de camelo e mantas (peça nova, sólida, 1,2 × 0,5 m)."""
    m = carav_mats()
    for x in (0.1, 1.1):
        tube("pe", [(x, 0.0, 0.0), (x, 0.25, 0.7), (x, 0.5, 0.0)], 0.03, m["wood"], 4)
    tube("trave", [(0.1, 0.25, 0.7), (1.1, 0.25, 0.7)], 0.04, m["wood"], 6)
    for (x, mat) in ((0.35, "manta"), (0.85, "manta_b")):
        box((0.3, 0.6, 0.03), (x, 0.25, 0.66), m[mat], "manta", (0.35, 0, 0))
        elipse((0.16, 0.24, 0.1), (x, 0.25, 0.78), m["couro_sela"], "sela")
        tube("arco", [(x, 0.1, 0.78), (x, 0.1, 0.95)], 0.02, m["wood"], 4)
    return (0.0, 0.0)


for _name, _fn, _cv in (("carav_armazem", escala(carav_armazem, 1.5), HOUSE), ("carav_banca_tecidos", lambda: carav_banca(0), MID),
        ("carav_banca_especiarias", lambda: carav_banca(1), MID), ("carav_lanterna", carav_lanterna, SMALL),
        ("carav_bebedouro", carav_bebedouro, SMALL), ("carav_selas", carav_selas, SMALL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== BAIRRO: beacon ====
def farol_mats():
    m = norte_mats()
    m["calc_farol"] = T.blocos("calcario_farol_v1", (0.46, 0.44, 0.38), block=(0.55, 0.3), mortar=0.025, joint=0.3)
    m["oleo"] = T.liso("oleo_v1", (0.20, 0.13, 0.04), 0.25, 1.0)
    m["espelho"] = T.liso("espelho_bronze_v1", (0.78, 0.58, 0.28), 0.2, 1.0)
    return m


def farol_braseiro():
    """Braseiro de sinal do Farol na base da tocha (r2, 23/12): pedestal largo de calcário apoiado no chão, com
    degrau e cornija, bacia de bronze e chama baixa; ~1,3 vez a altura do Senu. Lenha encostada no pé."""
    m = farol_mats()
    box((0.95, 0.95, 0.16), (0.5, 0.5, 0.08), m["calcario_liso"], "degrau")
    box((0.72, 0.72, 1.3), (0.5, 0.5, 0.16 + 0.65), m["calc_farol"], "pedestal")
    box((0.86, 0.86, 0.1), (0.5, 0.5, 1.51), m["calcario_liso"], "cornija")
    box((0.74, 0.03, 0.08), (0.5, 0.125, 1.2), m["pinta_azul"], "faixa")
    box((0.03, 0.74, 0.08), (0.125, 0.5, 1.2), m["pinta_azul"], "faixa")
    M.frustum(0.22, 0.42, 0.22, 1.56, m["bronze"], 14, "bacia", at=(0.5, 0.5))
    M.frustum(0.38, 0.2, 0.12, 1.76, m["brasa"], 12, "brasa", at=(0.5, 0.5))
    M.frustum(0.24, 0.1, 0.3, 1.84, m["brasa_clara"], 9, "chama", at=(0.5, 0.5))
    for k in range(3):
        tube("acha", [(0.0 + k * 0.1, -0.05, 0.05), (0.08 + k * 0.1, 0.3, 0.6)], 0.045, m["wood"], 5)
    return (0.0, 0.0)


def farol_bloco(v=0):
    """Blocos caídos do farol (no lugar do entulho): v0 bloco da cornija com ondas gravadas; v1 dois blocos e lascas."""
    m = farol_mats()
    if v == 0:
        box((0.75, 0.45, 0.4), (0.15, 0.1, 0.2), m["calc_farol"], "bloco", (0, 0, 0.35))
        for k in range(4):
            box((0.12, 0.02, 0.05), (-0.1 + k * 0.17, -0.12, 0.3), m["pinta_azul"], "onda", (0, 0, 0.35))
    else:
        box((0.5, 0.4, 0.35), (-0.05, 0.25, 0.17), m["calc_farol"], "bloco", (0, 0, -0.2))
        box((0.42, 0.35, 0.3), (0.35, -0.1, 0.32), m["calc_farol"], "bloco_tombado", (0.4, 0.2, 0.5))
    for k in range(5):
        box((0.08, 0.06, 0.04), (-0.25 + k * 0.17, 0.5 - (k % 2) * 0.7, 0.02), m["calcario_liso"], "lasca")
    return (0.0, 0.0)


def farol_lenha():
    """Lenha do sinal (no lugar do kit_lenha): toras empilhadas sob esteira em varas e um jarro de óleo."""
    m = farol_mats()
    for row in range(3):
        for k in range(4 - row):
            log = M.cylinder(0.08, 0.9, 0.0, m["wood"], 8, name="tora")
            log.rotation_euler = (math.pi / 2, 0, 0)
            log.location = (0.3 + k * 0.17 + row * 0.085, 1.0, 0.08 + row * 0.14)
    for (x, y) in ((0.15, 0.2), (1.1, 0.2), (0.15, 0.95), (1.1, 0.95)):
        post(x, y, 0.0, 1.0, m)
    box((1.15, 0.95, 0.04), (0.62, 0.58, 1.02), m["reed"], "esteira", (0.08, 0, 0))
    anfora((1.0, 0.35), 0.0, m, 0.5)
    return (0.0, 0.0)


def farol_jarros_oleo():
    """Jarros de óleo do farol na areia (no lugar do kit_anforas), funil e concha de bronze, mancha de óleo."""
    m = farol_mats()
    box((1.4, 0.8, 0.12), (0.85, 0.55, 0.06), m["wood"], "estrado")
    for k, (x, y) in enumerate(((0.35, 0.35), (0.75, 0.3), (1.15, 0.35), (0.55, 0.75), (0.95, 0.75))):
        anfora((x, y), 0.12, m, 0.6 if k < 3 else 0.5)
    M.frustum(0.1, 0.02, 0.12, 0.72, m["bronze"], 10, "funil", at=(0.75, 0.3))
    M.cylinder(0.3, 0.005, 0.0, m["oleo"], 14, at=(1.4, 0.0), name="mancha")
    return (0.0, 0.0)


def farol_espelho():
    """Espelho de sinal: disco de bronze polido num suporte giratório de cedro (peça nova, sólida, 0,8 × 0,8 m)."""
    m = farol_mats()
    box((0.6, 0.6, 0.15), (0.4, 0.4, 0.07), m["calc_farol"], "base")
    post(0.4, 0.4, 0.15, 1.1, m, mat="wood", r=0.05)
    tube("garfo", [(0.4, 0.15, 1.1), (0.4, 0.15, 1.6), (0.4, 0.65, 1.6), (0.4, 0.65, 1.1)], 0.03, m["wood"], 4)
    disc = M.cylinder(0.32, 0.03, 0.0, m["espelho"], 20, name="espelho")
    disc.rotation_euler = (0, math.pi / 2.6, 0)
    disc.location = (0.4, 0.4, 1.4)
    return (0.0, 0.0)


def farol_portico():
    """Pórtico do Terraço (r2, 23/12): pilares de calcário com o dobro da largura, afastados para o vão ficar do mesmo
    tamanho; verga alta com ondas azuis e um olho de Hórus grande pintado na face da frente."""
    m = farol_mats()
    piers = ((0.6, 1.66), (0.7, -0.17))
    H = 2.3
    for (x, y) in piers:
        box((0.9, 0.9, 0.22), (x, y, 0.11), m["calcario_liso"], "base_pilar")
        box((0.74, 0.74, H - 0.22), (x, y, 0.22 + (H - 0.22) / 2), m["calc_farol"], "pilar")
        box((0.82, 0.82, 0.1), (x, y, H - 0.05), m["calcario_liso"], "capitel")
    box((0.86, 2.7, 0.66), (0.65, 0.745, H + 0.33), m["calcario_liso"], "verga")
    box((0.02, 2.5, 0.04), (0.215, 0.745, H + 0.03), m["pinta_azul"], "ondas")
        # Olho de Hórus grande, em camadas finas saindo da face -X (x = 0,22): contorno, branco, íris e traços.
    y0, zc = 0.745, H + 0.38
    elipse((0.02, 0.9, 0.3), (0.215, y0, zc), m["tinta"], "olho_contorno")
    elipse((0.02, 0.76, 0.2), (0.21, y0, zc), m["calcario_liso"], "olho_branco")
    elipse((0.02, 0.24, 0.2), (0.205, y0 - 0.04, zc), m["tinta"], "iris")
    box((0.02, 0.9, 0.06), (0.21, y0, zc + 0.22), m["tinta"], "sobrancelha")
    box((0.02, 0.07, 0.24), (0.21, y0 - 0.2, zc - 0.22), m["tinta"], "traco")
    box((0.02, 0.36, 0.06), (0.21, y0 + 0.2, zc - 0.18), m["tinta"], "espiral")
    return (0.0, 0.0)


for _name, _fn, _cv in (("farol_braseiro", farol_braseiro, SMALL), ("farol_bloco", lambda: farol_bloco(0), SMALL),
        ("farol_bloco_b", lambda: farol_bloco(1), SMALL), ("farol_lenha", farol_lenha, MID),
        ("farol_jarros_oleo", farol_jarros_oleo, MID), ("farol_espelho", farol_espelho, SMALL), ("farol_portico", farol_portico, PORTAL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== BAIRRO: a02 ====
def cata_mats():
    m = arq_mats()
    m["linho_mumia"] = T.tecido("linho_envolto_v1", (0.55, 0.49, 0.36), stripe=(0.45, 0.39, 0.27), along="z", period=0.05, stripe_width=0.4, folds=0.2)
    return m


def cata_muro_nichos():
    """Muro das Catacumbas com nichos (r2, 23/12): blocos escuros; cada nicho tem moldura saliente de calcário, fundo
    em sombra e luz quente de lamparina no alto, com vasos claros e fardos de linho bem à vista."""
    m = cata_mats()
    m["luz_nicho"] = T.liso("luz_nicho_v1", (0.62, 0.36, 0.12), 0.9, 2.0)
    m["vaso_claro"] = T.liso("vaso_claro_v1", (0.6, 0.5, 0.36), 0.8, 3.0)
    box((0.6, 2.0, 1.7), (0.48, 0.48, 0.85), m["pedra_arquivo"], "muro")
    face = 0.18
    for k, z in enumerate((0.45, 1.15)):
        for j, y in enumerate((-0.15, 0.48, 1.11)):
            if (k + j) % 2:
                continue
            # Moldura: ombreiras, verga e peitoril saindo da face; dentro, o fundo escuro e a luz da lamparina.
            for dy in (-0.25, 0.25):
                box((0.08, 0.07, 0.56), (face - 0.04, y + dy, z), m["calc_s"], "ombreira")
            box((0.1, 0.58, 0.08), (face - 0.05, y, z + 0.27), m["calc_s"], "verga_nicho")
            box((0.14, 0.58, 0.06), (face - 0.07, y, z - 0.25), m["calc_s"], "peitoril")
            box((0.02, 0.44, 0.46), (face - 0.005, y, z), m["hole"], "fundo")
            box((0.02, 0.3, 0.12), (face - 0.012, y, z + 0.14), m["luz_nicho"], "luz")
            M.cylinder(0.03, 0.03, z + 0.05, m["brasa_clara"], 6, at=(face - 0.04, y + 0.15), name="chama_lamparina")
            if j == 1:
                elipse((0.12, 0.18, 0.09), (face - 0.08, y - 0.04, z - 0.13), m["linho_mumia"], "fardo")
                elipse((0.1, 0.13, 0.07), (face - 0.08, y + 0.08, z - 0.03), m["linho_mumia"], "fardo")
            else:
                for dy, h in ((-0.1, 0.24), (0.08, 0.2)):
                    M.cylinder(0.065, h, z - 0.22, m["vaso_claro"], 8, at=(face - 0.08, y + dy), name="vaso")
                    M.cylinder(0.04, 0.04, z - 0.22 + h, m["vaso_claro"], 8, at=(face - 0.08, y + dy), name="tampa")
    box((0.7, 2.1, 0.1), (0.48, 0.48, 1.75), m["calc_s"], "cornija")
    return (0.0, 0.0)


def cata_coluna_quebrada(v=0):
    """Coluna quebrada das Catacumbas (no lugar das estelas antigas): tambores de calcário com a faixa azul, partida
    em alturas diferentes (v0 alta, v1 baixa com o tambor caído ao lado)."""
    m = cata_mats()
    box((0.62, 0.62, 0.14), (0.35, 0.35, 0.07), m["calc_s"], "base")
    alto = (1.25, 0.55)[v]
    M.cylinder(0.22, alto, 0.14, m["calc_s"], 12, at=(0.35, 0.35), name="fuste")
    M.cylinder(0.235, 0.06, 0.14 + alto * 0.55, m["azul_s"], 12, at=(0.35, 0.35), name="faixa")
    M.frustum(0.22, 0.12, 0.12, 0.14 + alto, m["calc_s"], 7, "quebra", at=(0.37, 0.33))
    if v == 1:
        tambor = M.cylinder(0.2, 0.34, 0.0, m["calc_s"], 12, name="tambor_caido")
        tambor.rotation_euler = (math.pi / 2, 0, 0.5)
        tambor.location = (0.85, 0.2, 0.2)
    for (x, y) in ((0.0, 0.62), (0.7, 0.05)):
        box((0.12, 0.1, 0.08), (x, y, 0.04), m["calc_s"], "lasca", (0, 0, 0.6))
    return (0.0, 0.0)


def cata_lampada():
    """Lamparina das Catacumbas na base da tocha: coluna fina de bronze, prato de barro com chama baixa."""
    m = cata_mats()
    M.cylinder(0.2, 0.08, 0.0, m["calc_s"], 10, at=(0.5, 0.5), name="pe")
    M.cylinder(0.035, 1.3, 0.08, m["bronze"], 8, at=(0.5, 0.5), name="haste")
    M.frustum(0.08, 0.14, 0.06, 1.38, m["clay"], 10, "prato", at=(0.5, 0.5))
    M.frustum(0.04, 0.0, 0.1, 1.44, m["brasa_clara"], 6, "chama", at=(0.5, 0.5))
    return (0.0, 0.0)


def cata_pilar_djed():
    """Pilar djed (no lugar do pilar): coluna com as quatro faixas do topo, em calcário com azul e ouro gastos."""
    m = cata_mats()
    box((0.7, 0.7, 0.15), (0.4, 0.4, 0.07), m["calc_s"], "base")
    M.cylinder(0.2, 1.5, 0.15, m["calc_s"], 12, at=(0.4, 0.4), name="fuste")
    for k in range(4):
        M.cylinder(0.27, 0.07, 1.35 + k * 0.1, m["azul_s" if k % 2 else "ouro_s"], 12, at=(0.4, 0.4), name="faixa_djed")
    M.cylinder(0.22, 0.06, 1.75, m["calc_s"], 12, at=(0.4, 0.4), name="topo")
    return (0.0, 0.0)


def cata_canopos():
    """Os quatro vasos canópicos numa arca baixa (peça nova, sólida, 0,8 × 0,5 m), tampas dos quatro filhos de Hórus."""
    m = cata_mats()
    box((0.8, 0.5, 0.35), (0.4, 0.25, 0.17), m["cedro_s"], "arca")
    box((0.84, 0.54, 0.04), (0.4, 0.25, 0.36), m["ouro_s"], "borda")
    for k in range(4):
        x = 0.15 + k * 0.17
        M.frustum(0.06, 0.075, 0.2, 0.38, m["calc_s"], 10, "vaso", at=(x, 0.25))
        elipse((0.06, 0.06, 0.06), (x, 0.25, 0.63), m["pele_s" if k % 2 else "preto_s"], "tampa")
    return (0.0, 0.0)


for _name, _fn, _cv in (("cata_muro_nichos", cata_muro_nichos, MID), ("cata_lampada", cata_lampada, SMALL),
        ("cata_pilar_djed", cata_pilar_djed, SMALL), ("cata_canopos", cata_canopos, SMALL),
        ("cata_coluna_quebrada", lambda: cata_coluna_quebrada(0), SMALL), ("cata_coluna_quebrada_b", lambda: cata_coluna_quebrada(1), SMALL)):
    BUILDERS[_name] = (_fn, _cv)


# ==== BAIRRO: buried ====
def soter_mats():
    m = arq_mats()
    m.update({
        "areia_s": T.liso("areia_soterrada_v1", (0.62, 0.52, 0.34), 0.95, 3.0),
        "alga": T.liso("alga_mare_v1", (0.14, 0.24, 0.14), 0.8, 2.0),
        "craca": T.liso("craca_v1", (0.70, 0.67, 0.60), 0.9, 2.0),
        "mare": T.liso("linha_mare_v1", (0.24, 0.27, 0.24), 0.9, 2.0),
        "poca": T.liso("poca_mare_v1", (0.14, 0.27, 0.28), 0.25, 1.0),
    })
    return m


def soter_portico():
    """Pórtico afundado (no lugar do arco): os dois pés do arco antigo meio enterrados em areia, linha da maré escura
    e algas; verga inclinada; passagem livre."""
    m = soter_mats()
    piers = ((0.6, 1.49), (0.7, 0.0))
    H = 1.9
    for (x, y) in piers:
        box((0.4, 0.4, H), (x, y, H / 2), m["calc_s"], "pilar")
        box((0.42, 0.42, 0.3), (x, y, 0.65), m["mare"], "linha_mare")
        M.frustum(0.45, 0.15, 0.35, 0.0, m["areia_s"], 10, "duna", at=(x - 0.1, y))
        for k in range(3):
            tube("alga", [(x - 0.21, y - 0.1 + k * 0.1, 0.8), (x - 0.23, y - 0.08 + k * 0.1, 0.45)], 0.02, m["alga"], 3)
    box((0.45, 2.0, 0.28), (0.65, 0.745, H + 0.12), m["calc_s"], "verga", (0.06, 0, 0))
    return (0.0, 0.0)


def soter_coluna():
    """Tambores de coluna tombados com cracas e conchas (no lugar do entulho)."""
    m = soter_mats()
    for k, (x, y) in enumerate(((0.0, 0.1), (0.38, 0.3))):
        drum = M.cylinder(0.24, 0.4, 0.0, m["calc_s"], 12, name="tambor")
        drum.rotation_euler = (math.pi / 2, 0, 0.5 + k)
        drum.location = (x, y, 0.24)
    for k in range(6):
        elipse((0.035, 0.035, 0.02), (-0.15 + k * 0.12, 0.45 - (k % 2) * 0.5, 0.3 if k % 3 == 0 else 0.02), m["craca"], "concha")
    M.frustum(0.5, 0.2, 0.12, 0.0, m["areia_s"], 12, "areia", at=(0.2, 0.15))
    return (0.0, 0.0)


def soter_estatua():
    """Estátua enterrada até o peito (no lugar da estátua): cabeça com nemes, ombros, areia e algas."""
    m = soter_mats()
    M.frustum(0.45, 0.2, 0.35, 0.0, m["areia_s"], 12, "duna", at=(0.4, 0.4))
    box((0.7, 0.35, 0.3), (0.4, 0.4, 0.45), m["calc_s"], "ombros")
    elipse((0.17, 0.15, 0.2), (0.4, 0.4, 0.82), m["calc_s"], "cabeca")
    box((0.42, 0.3, 0.32), (0.4, 0.42, 0.78), m["azul_s"], "nemes")
    tube("alga", [(0.2, 0.25, 0.6), (0.18, 0.2, 0.3)], 0.02, m["alga"], 3)
    return (0.0, 0.0)


def soter_braseiro():
    """Braseiro de maré na base da tocha: tripé de bronze esverdeado, crosta de sal e chama baixa."""
    m = soter_mats()
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.4
        tube("perna", [(0.5 + math.cos(a) * 0.24, 0.5 + math.sin(a) * 0.24, 0.0), (0.5, 0.5, 0.7)], 0.03, m["bronze"], 4)
    M.frustum(0.12, 0.28, 0.18, 0.65, m["bronze"], 12, "bacia", at=(0.5, 0.5))
    M.frustum(0.29, 0.27, 0.04, 0.7, m["craca"], 12, "crosta", at=(0.5, 0.5))
    M.frustum(0.24, 0.07, 0.07, 0.82, m["brasa"], 12, "brasa", at=(0.5, 0.5))
    M.frustum(0.09, 0.0, 0.1, 0.88, m["brasa_clara"], 8, "chama", at=(0.5, 0.5))
    M.frustum(0.4, 0.1, 0.08, 0.0, m["areia_s"], 12, "areia", at=(0.5, 0.5))
    return (0.0, 0.0)


def soter_muro():
    """Muro com a marca das marés (no lugar do muro): linhas escuras em faixas, cracas e areia acumulada."""
    m = soter_mats()
    box((0.6, 2.0, 1.4), (0.48, 0.48, 0.7), m["calc_s"], "muro")
    for k, z in enumerate((0.35, 0.65, 0.9)):
        box((0.62, 2.02, 0.05 + k * 0.02), (0.48, 0.48, z), m["mare"], "faixa_mare")
    for k in range(9):
        elipse((0.03, 0.03, 0.02), (0.17, -0.4 + k * 0.22, 0.25 + (k % 3) * 0.15), m["craca"], "craca")
    M.frustum(0.6, 0.2, 0.3, 0.0, m["areia_s"], 10, "areia", at=(0.1, 0.9))
    return (0.0, 0.0)


def soter_conchas():
    """Conchas e algas secas na areia (peça nova, rasa, sem colisão)."""
    m = soter_mats()
    M.frustum(0.5, 0.35, 0.03, 0.0, m["areia_s"], 14, "areia", at=(0.5, 0.4))
    for k in range(10):
        elipse((0.04, 0.03, 0.015), (0.15 + (k * 0.37) % 0.8, 0.1 + (k * 0.53) % 0.6, 0.03), m["craca"], "concha")
    for k in range(4):
        tube("alga", [(0.2 + k * 0.18, 0.2, 0.03), (0.3 + k * 0.18, 0.5, 0.03)], 0.015, m["alga"], 3)
    return (0.0, 0.0)


def soter_poca():
    """Poça da maré entre lajes (peça nova, rasa, sem colisão)."""
    m = soter_mats()
    M.cylinder(0.45, 0.01, 0.0, m["poca"], 18, at=(0.5, 0.4), name="poca")
    for k in range(5):
        box((0.3, 0.2, 0.05), (0.5 + math.cos(k * 1.3) * 0.5, 0.4 + math.sin(k * 1.3) * 0.4, 0.02), m["calc_s"], "laje", (0, 0, k))
    return (0.0, 0.0)


for _name, _fn, _cv in (("soter_portico", soter_portico, PORTAL), ("soter_coluna", soter_coluna, SMALL),
        ("soter_estatua", soter_estatua, SMALL), ("soter_braseiro", soter_braseiro, SMALL), ("soter_muro", soter_muro, MID),
        ("soter_conchas", soter_conchas, SMALL), ("soter_poca", soter_poca, SMALL)):
    BUILDERS[_name] = (_fn, _cv)

# Pares sem areia (24/12): o contorno só da areia sai com sem_contorno_areia.py.
BUILDERS["soter_mao_sem_areia"] = (escala(girar(sem_areia(soter_mao), -45, (0.0, 0.0)), 1.35), MID)
for _name, _fn in (("geral_cabeca_a", lambda: geral_cabeca(0)), ("geral_cabeca_b", lambda: geral_cabeca(1))):
    BUILDERS[_name + "_sem_areia"] = (escala(girar(sem_areia(_fn), -45, (0.0, 0.0)), 1.35), MID)
for _name in ("soter_coluna", "soter_estatua", "soter_muro", "soter_conchas", "terra_muro"):
    BUILDERS[_name + "_sem_areia"] = (sem_areia(BUILDERS[_name][0]), BUILDERS[_name][1])


# ==== BAIRRO: pilgrim ====
def pere_mats():
    m = terra_mats()
    m["linho_votivo"] = T.tecido("linho_votivo_v1", (0.70, 0.64, 0.50), folds=0.5)
    m["fita"] = T.liso("fita_votiva_v1", (0.55, 0.14, 0.06), 0.8)
    return m


def pere_portico():
    """Pórtico dos Peregrinos na boca norte (no lugar do arco, onde chegam os viajantes): dois pilones baixos nos pés
    do arco, verga com o disco alado, fitas votivas e lamparinas; a passagem fica livre."""
    m = pere_mats()
    piers = ((0.6, 1.49), (0.7, 0.0))
    H = 2.5
    for (x, y) in piers:
        M.battered((0.5, 0.5, H), 0.0, m["pedra_t"], 0.05, at=(x, y), name="pilone")
        for k in range(3):
            box((0.02, 0.05, 0.4 - k * 0.08), (x - 0.27, y - 0.12 + k * 0.12, 1.6 - k * 0.05), m["fita" if k % 2 else "linho_votivo"], "fita")
        M.frustum(0.06, 0.09, 0.05, 1.2, m["clay"], 8, "lamparina", at=(x - 0.3, y))
    box((0.55, 2.1, 0.3), (0.65, 0.745, H + 0.15), m["cornija_t"], "verga")
    elipse((0.02, 0.14, 0.1), (0.37, 0.745, H + 0.15), m["pinta_vermelha"], "disco")
    for s in (-1, 1):
        box((0.02, 0.35, 0.06), (0.37, 0.745 + s * 0.28, H + 0.17), m["pinta_azul"], "asa", (s * 0.2, 0, 0))
    return (0.0, 0.0)


def pere_estela(v=0):
    """Estela votiva dos peregrinos (no lugar da estátua): v0 com as orelhas de Ptah que escutam as preces;
    v1 com sandálias e pão deixados ao pé."""
    m = pere_mats()
    box((0.5, 0.18, 1.0), (0.4, 0.3, 0.5), m["calcario"], "estela")
    M.cylinder(0.25, 0.18, 0.92, m["calcario"], 12, at=(0.4, 0.3), name="topo")
    if v == 0:
        for (x, z) in ((0.28, 0.65), (0.52, 0.65), (0.28, 0.4), (0.52, 0.4)):
            elipse((0.05, 0.02, 0.08), (x, 0.2, z), m["pinta_ocre"], "orelha")
    else:
        box((0.02, 0.4, 0.3), (0.4, 0.2, 0.7), m["pinta_azul"], "registro")
        for x in (0.25, 0.4):
            box((0.1, 0.22, 0.02), (x, 0.0, 0.01), m["couro"] if "couro" in m else m["wood"], "sandalia")
        M.cylinder(0.08, 0.05, 0.0, m["pao"] if "pao" in m else m["clay"], 10, at=(0.6, 0.0), name="pao")
    return (0.0, 0.0)


def pere_banca_agua():
    """Banca da aguadeira (no lugar da barraca): talhas grandes de barro, copos, concha e toldo de palma."""
    m = pere_mats()

    def goods(x0, x1, y0, y1):
        for y in (y0 + 0.3, y0 + 0.8):
            anfora((x0 + 0.3, y), 0.86, m, 0.55)
        for k in range(4):
            M.frustum(0.04, 0.05, 0.08, 0.86, m["clay"], 8, "copo", at=(x0 + 0.2 + (k % 2) * 0.12, y1 - 0.4 + (k // 2) * 0.12))
        tube("concha", [(x0 + 0.5, y1 - 0.2, 0.9), (x0 + 0.65, y1 - 0.1, 1.05)], 0.012, m["wood"], 4)
    _stall("toldo_ocre", goods, m)
    return (0.0, 0.0)


def pere_esteiras():
    """Esteiras de oração (no lugar do tapete, rasa): duas abertas e uma enrolada."""
    m = pere_mats()
    box((0.9, 0.55, 0.02), (0.45, 0.3, 0.01), m["reed"], "esteira", (0, 0, 0.1))
    box((0.9, 0.55, 0.02), (0.55, 1.0, 0.01), m["linho_votivo"], "esteira_b", (0, 0, -0.1))
    roll = M.cylinder(0.07, 0.6, 0.0, m["reed"], 8, name="rolo")
    roll.rotation_euler = (math.pi / 2, 0, 0.2)
    roll.location = (1.2, 0.4, 0.07)
    return (0.0, 0.0)


def pere_cajados():
    """Cajados de peregrino encostados num marco baixo, com cabaça e sandálias gastas (peça nova, sem colisão)."""
    m = pere_mats()
    box((0.3, 0.3, 0.45), (0.15, 0.15, 0.22), m["pedra_t"], "marco")
    for k in range(3):
        tube("cajado", [(0.05 + k * 0.1, -0.25, 0.0), (0.1 + k * 0.06, 0.1, 1.3)], 0.025, m["wood"], 4)
    elipse((0.09, 0.09, 0.12), (0.32, 0.3, 0.55), m["clay"], "cabaca")
    for x in (0.45, 0.6):
        box((0.1, 0.22, 0.02), (x, -0.15, 0.01), m["couro_sela"] if "couro_sela" in m else m["wood"], "sandalia", (0, 0, 0.3))
    return (0.0, 0.0)


for _name, _fn, _cv in (("pere_portico", pere_portico, PORTAL), ("pere_estela", lambda: pere_estela(0), MID),
        ("pere_estela_b", lambda: pere_estela(1), MID), ("pere_banca_agua", pere_banca_agua, MID),
        ("pere_esteiras", pere_esteiras, SMALL), ("pere_cajados", pere_cajados, SMALL)):
    BUILDERS[_name] = (_fn, _cv)


def main():
    if any(n == "totem_v3" for n in sys.argv):
        sys.path.insert(0, str(M.ROOT / "tools/blender/monumentos_3d2d"))
        import totem  # noqa: F401  (antes do render: o import mexe na cena)
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    names = names or list(BUILDERS)
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        fn, canvas = BUILDERS[name]
        T.render(name, fn, ppm, OUT, canvas)
        if name in ANCORAS:
            import json
            path = OUT / f"{name}.json"
            meta = json.loads(path.read_text(encoding="utf-8"))
            meta["ancoras"] = _ancoras_px(ANCORAS[name], ppm)
            path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
        print("PECA_OK", name, flush=True)


if __name__ == "__main__":
    main()
