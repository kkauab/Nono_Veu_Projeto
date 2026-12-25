"""Móveis 3D+2D dos interiores (os 16 de interiors_v4; a folha antiga e a interiors_decor_v1 do Gustavo ficam
intactas). Cada móvel sai nas 4 vistas da sala girada (room_view.gd): v0 é a sala no lado 0 e vk é a peça girada
-90°·k em volta do centro da base, que é o pivô do jogo (interiors_v4: o centro da base fica no ponto do móvel).

Medidas tiradas da ground_base de art/pixelorama/interiors_v4/export_plan.json (20,1 px por metro em cada eixo do
piso): tile +x = Blender -y, tile +y = Blender -x. A frente decorada das peças FRONT_Y (house_interior.gd) é a
face +y do tile, ou seja a -X do Blender, virada para a câmera em v0 e v3.

Direção (coordenador, 24/12): mais volume, luz e cor que os de hoje: cedro quente, bronze, linho e azul-egípcio,
objetos em cima legíveis na escala real, com o contorno, a escala e o contraste das peças da interiors_decor_v1.

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/moveis.py -- [nomes] [--v=0123]
Saída: qa/objetos_3d/moveis_v1/<nome>_v<k>.png e .json (canvas 128×144, pivô 64,112, como a interiors_v4).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bairros as B  # noqa: E402  (só definições: o main dele não roda no import)

P, M, T = B.P, B.M, B.T
box, tube, elipse = B.box, B.tube, B.elipse
OUT = M.ROOT / "qa/objetos_3d/moveis_v1"
CANVAS = ((128, 144), (64, 112))


def mm():
    """Materiais dos móveis: cedro quente e claro, linho, azul-egípcio, bronze e barro."""
    m = P.mats()
    a = B.arq_mats()
    n = B.norte_mats()
    m.update({
        # r3 (coordenador): 10–15% mais escuro e menos saturado, com veio e nós; o laranja vivo só nos detalhes.
        "cedro": T.madeira("cedro_movel_v4", (0.25, 0.13, 0.065), along="y", plank=0.22, length=1.6, gap=0.0, ground=False, knots=True, streak=(0.58, 0.61)),
        "cedro_x": T.madeira("cedro_movel_x_v4", (0.25, 0.13, 0.065), along="x", plank=0.22, length=1.6, gap=0.0, ground=False, knots=True, streak=(0.58, 0.61)),
        "cedro_z": T.madeira("cedro_movel_z_v4", (0.225, 0.117, 0.06), along="z", plank=0.22, length=1.6, gap=0.0, ground=False, knots=True, streak=(0.58, 0.61)),
        "cedro_liso": T.madeira("cedro_liso_movel_v4", (0.29, 0.155, 0.08), along="y", plank=0.5, length=2.0, gap=0.0, ground=False, streak=(0.6, 0.63)),
        "gasto": T.liso("cedro_gasto_movel_v1", (0.40, 0.26, 0.15), 0.85),
        "sombra": T.liso("sombra_movel_v1", (0.07, 0.045, 0.03), 0.85),
        "bronze_claro": T.liso("bronze_claro_movel_v1", (0.80, 0.58, 0.25), 0.85, 3.0),
        "ferro_claro": T.liso("ferro_claro_movel_v1", (0.40, 0.42, 0.44), 0.85),
        "teal": T.tecido("verde_azul_movel_v1", (0.035, 0.17, 0.18), stripe=(0.72, 0.64, 0.46), along="y", period=0.3, stripe_width=0.14, folds=0.2),
        "teal_z": T.tecido("verde_azul_movel_z_v1", (0.035, 0.17, 0.18), stripe=(0.72, 0.64, 0.46), along="z", period=0.35, stripe_width=0.12, folds=0.35),
        "linho_claro": T.tecido("linho_claro_movel_v1", (0.80, 0.72, 0.56), stripe=None, along="x", folds=0.25),
        "escuro": T.liso("ebano_movel_v1", (0.16, 0.08, 0.04), 0.8),
        "linho": T.tecido("linho_movel_v1", (0.66, 0.58, 0.44), stripe=None, along="x", folds=0.25),
        "linho_z": T.tecido("linho_movel_z_v1", (0.66, 0.58, 0.44), stripe=None, along="z", folds=0.35),
        "azul": T.tecido("azul_egipcio_movel_v1", (0.06, 0.20, 0.42), stripe=(0.66, 0.52, 0.24), along="y", period=0.3, stripe_width=0.18, folds=0.2),
        "azul_z": T.tecido("azul_egipcio_movel_z_v1", (0.06, 0.20, 0.42), stripe=(0.66, 0.52, 0.24), along="z", period=0.35, stripe_width=0.15, folds=0.35),
        "vermelho_z": T.tecido("vermelho_movel_z_v1", (0.42, 0.08, 0.04), stripe=(0.66, 0.52, 0.24), along="z", period=0.4, stripe_width=0.12, folds=0.35),
        "pinta_azul": a["azul_s"],
        "ouro": a["ouro_s"],
        "preto": a["preto_s"],
        "faianca": T.liso("faianca_movel_v1", (0.12, 0.46, 0.50), 0.75, 3.0),
        "barro": T.barro("barro_movel_v2", (0.62, 0.33, 0.15), band=(0.07, 0.20, 0.42), band_z=(0.5, 0.6), band2=(0.80, 0.62, 0.30), band2_z=(0.62, 0.65)),
        "barro_claro": T.barro("barro_claro_movel_v1", (0.70, 0.52, 0.32), band=(0.42, 0.10, 0.05), band_z=(0.08, 0.11)),
        "papiro": T.liso("papiro_movel_v1", (0.78, 0.68, 0.46), 0.85),
        "couro": T.liso("couro_movel_v1", (0.42, 0.20, 0.08), 0.8, 3.0),
        "tijolo": T.blocos("tijolo_forno_movel_v1", (0.42, 0.27, 0.16), block=(0.3, 0.12), mortar=0.02),
        "reboco": T.liso("reboco_forno_movel_v1", (0.55, 0.42, 0.28), 0.85),
        "fuligem": T.liso("fuligem_movel_v1", (0.10, 0.07, 0.05), 0.7),
        "brasa": n.get("brasa") or T.liso("brasa_movel_v1", (1.0, 0.50, 0.12), 0.92, 5.0),
        "brasa_clara": n.get("brasa_clara") or T.liso("brasa_clara_movel_v1", (1.0, 0.82, 0.38), 0.95, 5.0),
        "agua": T.liso("agua_tina_movel_v1", (0.16, 0.34, 0.40), 0.9),
        "pao": n.get("pao") or T.liso("pao_movel_v1", (0.66, 0.42, 0.18), 0.8),
        "fruta": T.liso("roma_movel_v1", (0.55, 0.10, 0.06), 0.8),
    })
    return m


def pernas(xs, ys, h, mat, r=0.035, pata=True, m=None):
    for x in xs:
        for y in ys:
            tube("perna", [(x, y, 0.0), (x, y, h)], r, mat, 6)
            if pata and m is not None:
                elipse((r * 3.2, r * 3.2, r * 2.0), (x, y, r), m["escuro"], "pata")


# ------------------------------------------------------------------ peças

def amphora():
    """Ânfora de despensa (Ø 0,49 m na base de hoje): barro com faixa azul, duas alças e tampa de linho amarrada."""
    m = mm()
    prof = [0.12, 0.26, 0.31, 0.3, 0.22, 0.1]
    tube("corpo", [(0, 0, z) for z in (0.03, 0.16, 0.36, 0.52, 0.66, 0.78)], lambda t: prof[min(5, int(t * 5 + 0.5))], m["barro"], 16)
    tube("pe", [(0, 0, 0.0), (0, 0, 0.05)], 0.14, m["barro"], 12)
    tube("gargalo", [(0, 0, 0.76), (0, 0, 0.92)], 0.1, m["barro"], 12)
    tube("borda", [(0, 0, 0.91), (0, 0, 0.96)], 0.13, m["barro"], 12)
    tube("tampa", [(0, 0, 0.95), (0, 0, 1.01)], 0.135, m["linho"], 12)
    tube("amarra", [(0, 0, 0.93), (0, 0, 0.95)], 0.135, m["pinta_azul"], 12)
    for s in (-1, 1):
        tube("alca", [(s * 0.05, s * 0.09, 0.88), (s * 0.2, s * 0.26, 0.86), (s * 0.22, s * 0.24, 0.62)], 0.035, m["barro"], 6)
    return (0.0, 0.0)


def table():
    """Mesa redonda de cedro (0,9 × 0,85 m) em pés de leão, com pão, jarra, taça e romãs em cima."""
    m = mm()
    tube("tampo", [(0, 0, 0.5), (0, 0, 0.6)], 0.63, m["cedro_liso"], 28)
    tube("borda", [(0, 0, 0.5), (0, 0, 0.53)], 0.64, m["escuro"], 28)
    tube("saia", [(0, 0, 0.36), (0, 0, 0.5)], 0.54, m["cedro_z"], 28)
    tube("friso", [(0, 0, 0.41), (0, 0, 0.45)], 0.545, m["pinta_azul"], 28)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        x, y = math.cos(a) * 0.41, math.sin(a) * 0.41
        tube("perna", [(x * 1.08, y * 1.08, 0.05), (x, y, 0.4)], 0.065, m["cedro_z"], 6)
        elipse((0.16, 0.16, 0.11), (x * 1.1, y * 1.1, 0.055), m["escuro"], "pata")
    tube("prato", [(-0.12, 0.14, 0.6), (-0.12, 0.14, 0.63)], 0.22, m["barro_claro"], 14)
    elipse((0.24, 0.18, 0.12), (-0.14, 0.1, 0.67), m["pao"], "pao")
    elipse((0.16, 0.14, 0.1), (-0.06, 0.25, 0.67), m["pao"], "pao")
    tube("jarra", [(0.18, -0.2, 0.6), (0.18, -0.2, 0.78), (0.18, -0.2, 0.92)], lambda t: 0.12 - 0.065 * t, m["barro"], 12)
    tube("taca", [(-0.26, -0.18, 0.6), (-0.26, -0.18, 0.71)], lambda t: 0.045 + 0.05 * t, m["bronze"], 10)
    for p in ((0.22, 0.2), (0.3, 0.08)):
        elipse((0.11, 0.11, 0.11), (p[0], p[1], 0.655), m["fruta"], "roma")
    return (0.0, 0.0)


def _estante(L, D, H, m):
    """Esqueleto das estantes: 4 montantes, prateleiras e fundo, aberta para -X, cornija azul e ouro."""
    hx, hy = D / 2, L / 2
    for x in (-hx + 0.04, hx - 0.04):
        for y in (-hy + 0.04, hy - 0.04):
            box((0.08, 0.08, H), (x, y, H / 2), m["cedro_z"], "montante")
    box((0.03, L - 0.08, H - 0.1), (hx - 0.02, 0, H / 2), m["cedro_z"], "fundo")
    box((0.01, L - 0.1, H - 0.12), (hx - 0.04, 0, H / 2), m["sombra"], "fundo_sombra")
    # Costas (vistas 1 e 2): tábuas em pé com frestas e duas travessas, como as costas do Gustavo.
    for k in range(1, int(L / 0.24)):
        box((0.006, 0.014, H - 0.12), (hx + 0.002, -hy + k * 0.24, H / 2), m["escuro"], "fresta")
    for z in (0.42, 0.98):
        box((0.03, L - 0.04, 0.07), (hx + 0.015, 0, z), m["cedro"], "travessa")
    for y in (-hy + 0.02, hy - 0.02):
        box((D - 0.06, 0.03, H - 0.1), (0, y, H / 2), m["cedro_z"], "lateral")
    shelves = [0.08, 0.56, 1.04]
    for z in shelves:
        box((D, L, 0.05), (0, 0, z), m["cedro"], "prateleira")
        box((0.02, L - 0.1, 0.012), (-hx + 0.01, 0, z + 0.03), m["gasto"], "gasto")
    box((D + 0.06, L + 0.08, 0.08), (0, 0, H + 0.02), m["cedro"], "topo")
    for z in shelves:
        box((0.03, L, 0.03), (-hx - 0.005, 0, z + 0.02), m["escuro"], "borda")
    for y in (-hy + 0.04, hy - 0.04):
        box((0.03, 0.1, H), (-hx - 0.005, y, H / 2), m["escuro"], "quina")
    box((0.03, L + 0.08, 0.06), (-hx - 0.045, 0, H + 0.02), m["pinta_azul"], "cornija")
    box((0.02, L + 0.08, 0.02), (-hx - 0.065, 0, H + 0.065), m["ouro"], "filete")
    return shelves


def shelf_a():
    """Estante de potes (2,44 × 0,45 m): três andares com jarros de faiança, potes de barro e uma pilha de tigelas."""
    m = mm()
    L, D, H = 2.44, 0.45, 1.5
    shelves = _estante(L, D, H, m)
    for i, z in enumerate(shelves):
        base = z + 0.025
        for j, y in enumerate((-0.9, -0.5, -0.1, 0.32, 0.72)):
            if (i + j) % 3 == 0:
                tube("jarro", [(-0.02, y, base), (-0.02, y, base + 0.2), (-0.02, y, base + 0.32)], lambda t: 0.14 - 0.07 * t, m["faianca"], 10)
                tube("gargalo", [(-0.02, y, base + 0.32), (-0.02, y, base + 0.4)], 0.05, m["faianca"], 8)
            elif (i + j) % 3 == 1:
                tube("pote", [(-0.02, y, base), (-0.02, y, base + 0.16), (-0.02, y, base + 0.3)], lambda t: 0.12 + 0.07 * math.sin(t * math.pi), m["barro"], 10)
            else:
                for k in range(3):
                    tube("tigela", [(-0.02, y, base + k * 0.06), (-0.02, y, base + k * 0.06 + 0.06)], lambda t: 0.11 + 0.05 * t, m["barro_claro"], 10)
    return (0.0, 0.0)


def shelf_b():
    """Estante de papiros (2,14 × 0,75 m): escaninhos com rolos de papiro amarrados, rótulos de linho e uma caixa
    de escriba em cima."""
    m = mm()
    L, D, H = 2.14, 0.75, 1.5
    shelves = _estante(L, D, H, m)
    for y in (-0.36, 0.36):
        box((D - 0.06, 0.04, H - 0.1), (0, y, H / 2), m["cedro_z"], "divisoria")
    for i, z in enumerate(shelves):
        for c, y0 in enumerate((-0.72, 0.0, 0.72)):
            # Rolos deitados ao comprido, em pilha, com as fitas azuis e de linho.
            for r in range(5 if (i + c) % 2 == 0 else 3):
                x = -D / 2 + 0.14 + (r % 3) * 0.17 + (0.08 if r >= 3 else 0)
                zz = z + 0.09 + (0.15 if r >= 3 else 0)
                tube("rolo", [(x, y0 - 0.28, zz), (x, y0 + 0.28, zz)], 0.075, m["papiro"], 8)
                tube("fita", [(x, y0 - 0.04, zz), (x, y0 + 0.04, zz)], 0.079, m["pinta_azul"] if r % 2 else m["vermelho_z"], 8)
    box((0.32, 0.5, 0.12), (0, 0.5, H + 0.16), m["cedro_liso"], "caixa_escriba")
    box((0.02, 0.3, 0.04), (-0.17, 0.5, H + 0.17), m["ouro"], "fecho")
    return (0.0, 0.0)


def bed():
    """Cama de cedro (0,95 × 1,74 m) em pés de leão, colchão de linho, coberta azul-egípcio listrada caída pela
    lateral, cabeceira na ponta +X e o apoio de cabeça de madeira."""
    m = mm()
    hx, hy = 1.74 / 2, 0.95 / 2
    box((1.74, 0.95, 0.08), (0, 0, 0.36), m["cedro_x"], "estrado")
    for x in (-hx + 0.06, hx - 0.06):
        for y in (-hy + 0.06, hy - 0.06):
            tube("perna", [(x, y, 0.0), (x, y, 0.36)], 0.04, m["cedro_z"], 6)
            elipse((0.12, 0.12, 0.08), (x - 0.02, y, 0.04), m["escuro"], "pata")
    box((1.6, 0.86, 0.14), (-0.04, 0, 0.47), m["linho_claro"], "colchao")
    box((1.0, 0.92, 0.05), (-0.34, 0, 0.56), m["teal"], "coberta")
    box((0.94, 0.04, 0.3), (-0.34, -hy - 0.01, 0.42), m["teal_z"], "coberta_lado")
    box((0.08, 0.95, 0.46), (hx - 0.04, 0, 0.58), m["cedro_z"], "cabeceira")
    box((0.1, 1.0, 0.05), (hx - 0.04, 0, 0.83), m["pinta_azul"], "cabeceira_topo")
    box((0.12, 0.3, 0.04), (hx - 0.2, 0, 0.56), m["cedro_liso"], "apoio_base")
    tube("apoio", [(hx - 0.2, -0.12, 0.64), (hx - 0.2, 0.12, 0.64)], 0.06, m["cedro_liso"], 10)
    box((0.06, 0.06, 0.08), (hx - 0.2, 0, 0.6), m["cedro_liso"], "apoio_pe")
    return (0.0, 0.0)


def counter():
    """Balcão (3,03 × 0,75 m): frente (-X) em painéis com moldura de cedro e azul-egípcio, tampo com a balança de
    bronze, jarros de óleo, rolos de tecido e o livro de contas."""
    m = mm()
    L, D, H = 3.03, 0.75, 0.72
    box((D - 0.08, L - 0.08, H - 0.06), (0.02, 0, (H - 0.06) / 2), m["cedro_z"], "corpo")
    box((D + 0.04, L + 0.04, 0.06), (0, 0, H - 0.03), m["cedro_liso"], "tampo")
    box((0.02, L + 0.04, 0.015), (-D / 2 - 0.01, 0, H - 0.005), m["gasto"], "gasto")
    box((0.03, L - 0.1, 0.06), (-D / 2 + 0.02, 0, H - 0.11), m["pinta_azul"], "friso")
    for k in range(4):
        y = -L / 2 + 0.38 + k * 0.76
        box((0.02, 0.6, 0.38), (-D / 2 + 0.03, y, 0.32), m["cedro_liso"], "painel")
        box((0.025, 0.4, 0.22), (-D / 2 + 0.025, y, 0.32), m["azul_z"] if k % 2 else m["vermelho_z"], "almofada")
        box((0.03, 0.64, 0.035), (-D / 2 + 0.02, y, 0.52), m["escuro"], "moldura")
        box((0.03, 0.64, 0.035), (-D / 2 + 0.02, y, 0.12), m["escuro"], "moldura")
    box((0.05, L, 0.07), (-D / 2 + 0.04, 0, 0.035), m["escuro"], "rodape")
    # Lado do vendedor (+X, vistas 1 e 2): três vãos escuros com mercadorias, como nas costas do Gustavo.
    xb = 0.02 + (D - 0.08) / 2
    for k, y in enumerate((-0.95, 0.0, 0.95)):
        box((0.012, 0.66, 0.42), (xb + 0.004, y, 0.33), m["sombra"], "vao")
        box((0.03, 0.72, 0.04), (xb + 0.012, y, 0.56), m["escuro"], "vao_borda")
        box((0.03, 0.72, 0.04), (xb + 0.012, y, 0.1), m["escuro"], "vao_borda")
        for j, (dy, kind) in enumerate(((-0.18, k % 3), (0.16, (k + 1) % 3))):
            yy = y + dy
            if kind == 0:
                tube("pote", [(xb - 0.02, yy, 0.12), (xb - 0.02, yy, 0.26), (xb - 0.02, yy, 0.36)], lambda t: 0.08 - 0.03 * t, m["faianca"], 10)
            elif kind == 1:
                box((0.12, 0.2, 0.3), (xb - 0.04, yy, 0.27), m["linho_z"], "fardo")
            else:
                tube("jarra", [(xb - 0.02, yy, 0.12), (xb - 0.02, yy, 0.28), (xb - 0.02, yy, 0.4)], lambda t: 0.09 - 0.04 * t, m["barro"], 10)
    # A balança no meio do tampo, em bronze claro e grossa o bastante para não virar rabisco.
    box((0.2, 0.2, 0.05), (0.05, -0.2, H + 0.025), m["bronze_claro"], "balanca_pe")
    tube("balanca_haste", [(0.05, -0.2, H + 0.05), (0.05, -0.2, H + 0.36)], 0.026, m["bronze_claro"], 6)
    tube("balanca_braco", [(0.05, -0.48, H + 0.34), (0.05, 0.08, H + 0.34)], 0.022, m["bronze_claro"], 6)
    for y in (-0.46, 0.06):
        tube("fio", [(0.05, y, H + 0.16), (0.05, y, H + 0.34)], 0.014, m["bronze_claro"], 4)
        tube("prato", [(0.05, y, H + 0.13), (0.05, y, H + 0.16)], 0.11, m["bronze_claro"], 12)
    for k, y in enumerate((-1.25, -1.05)):
        tube("jarro_oleo", [(0.05, y, H), (0.05, y, H + 0.18), (0.05, y, H + 0.3)], lambda t: 0.09 - 0.04 * t, m["barro"], 10)
    for k, mat in enumerate((m["linho"], m["azul"], m["vermelho_z"])):
        tube("rolo_tecido", [(-0.2, 0.55 + k * 0.17, H + 0.08), (0.26, 0.55 + k * 0.17, H + 0.08)], 0.08, mat, 10)
    box((0.3, 0.4, 0.05), (0.02, 1.2, H + 0.03), m["papiro"], "livro")
    box((0.04, 0.42, 0.06), (-0.14, 1.2, H + 0.04), m["cedro_liso"], "livro_rolo")
    return (0.0, 0.0)


def trade_chest():
    """Baú de troca da tenda (1,54 × 0,7 m), r2: cedro com cintas e cantoneiras de bronze, tampa abaulada com as
    cintas, fecho dourado grande na frente (-X) e o pano verde-azulado por cima, caindo pelos lados com franja de
    linho, e um saquinho de moedas."""
    m = mm()
    L, D, H = 1.54, 0.7, 0.55
    z0 = 0.05
    box((D, L, H), (0, 0, z0 + H / 2), m["cedro"], "caixa")
    for x in (-D / 2 + 0.06, D / 2 - 0.06):
        for y in (-L / 2 + 0.06, L / 2 - 0.06):
            box((0.1, 0.1, z0), (x, y, z0 / 2), m["escuro"], "pe")
    zc = z0 + H
    def abaular(o):
        for v in o.data.vertices:
            v.co.z = zc + (v.co.z - zc) * 0.45
        return o
    abaular(tube("tampa", [(0, -L / 2, zc), (0, L / 2, zc)], D / 2, m["cedro"], 20))
    for y in (-L / 2 + 0.2, L / 2 - 0.2):
        box((D + 0.02, 0.07, H + 0.005), (0, y, z0 + H / 2), m["bronze_claro"], "cinta")
        abaular(tube("cinta_tampa", [(0, y - 0.035, zc), (0, y + 0.035, zc)], D / 2 + 0.014, m["bronze_claro"], 20))
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.07, 0.07, H + 0.01), (sx * D / 2, sy * L / 2, z0 + H / 2), m["bronze_claro"], "cantoneira")
    box((0.04, 0.2, 0.2), (-D / 2 - 0.02, 0, zc - 0.06), m["ouro"], "fecho")
    box((0.014, L - 0.5, 0.06), (-D / 2 - 0.006, 0, z0 + H * 0.35), m["pinta_azul"], "faixa")
    # O pano por cima, no meio do comprimento: topo, as duas abas caídas e a franja de linho.
    yc, wl = 0.05, 0.72
    abaular(tube("pano", [(0, yc - wl / 2, zc + 0.012), (0, yc + wl / 2, zc + 0.012)], D / 2 + 0.03, m["teal"], 20))
    for sx in (-1, 1):
        box((0.025, wl, 0.26), (sx * (D / 2 + 0.03), yc, zc - 0.12), m["teal_z"], "pano_aba")
        for k in range(9):
            box((0.03, 0.05, 0.07), (sx * (D / 2 + 0.035), yc - wl / 2 + 0.05 + k * (wl - 0.1) / 8, zc - 0.28), m["linho_claro"], "franja")
    elipse((0.15, 0.15, 0.13), (-0.05, -0.5, zc + 0.14), m["couro"], "saco")
    box((0.03, 0.06, 0.03), (-0.05, -0.5, zc + 0.27), m["ouro"], "laco")
    return (0.0, 0.0)


def furnace(frame=0):
    """Forno da forja (2,59 × 1,69 m), r2: bloco de tijolo com cornija azul e cinta de bronze, a boca larga em arco
    na frente (-X) com o fogo bem visível (3 quadros, como o de hoje: a chama sobe e desce), coifa e chaminé, fuligem
    em volta da boca e a pá de bronze encostada."""
    m = mm()
    D, L = 1.69, 2.59
    d, l = D * 0.86, L * 0.78
    fx = -d / 2
    box((D, L, 0.24), (0, 0, 0.12), m["tijolo"], "base")
    box((d, l, 1.0), (0.04, 0, 0.74), m["tijolo"], "corpo")
    box((d + 0.1, l + 0.1, 0.1), (0.04, 0, 1.29), m["reboco"], "cornija")
    box((0.03, l + 0.1, 0.06), (fx - 0.03, 0, 1.29), m["pinta_azul"], "cornija_azul")
    box((d + 0.02, l + 0.02, 0.06), (0.04, 0, 0.3), m["bronze"], "cinta")
    M.frustum(0.62, 0.3, 0.45, 1.34, m["reboco"], 4, "coifa", at=(0.15, 0.25))
    box((0.48, 0.48, 0.75), (0.15, 0.25, 2.1), m["tijolo"], "chamine")
    box((0.56, 0.56, 0.08), (0.15, 0.25, 2.5), m["fuligem"], "boca_chamine")
    # A boca: moldura clara, vão escuro de fuligem, arco e o fogo saindo para a frente.
    box((0.08, 1.2, 0.86), (fx - 0.01, 0, 0.72), m["reboco"], "moldura")
    box((0.1, 0.92, 0.6), (fx - 0.03, 0, 0.62), m["fuligem"], "boca")
    tube("arco", [(fx - 0.06, -0.5, 0.95), (fx - 0.06, 0.5, 0.95)], 0.09, m["tijolo"], 6)
    box((0.06, 0.12, 0.12), (fx - 0.09, 0, 1.04), m["ouro"], "fecho_arco")
    h = (0.38, 0.5, 0.44)[frame]
    box((0.22, 0.8, 0.08), (fx - 0.06, 0, 0.36), m["brasa"], "brasas")
    for k, (y, hh, r) in enumerate(((-0.24, 0.75, 0.16), (0.0, 1.0, 0.22), (0.24, 0.8, 0.16))):
        dy = (0.03, -0.03, 0.02)[(k + frame) % 3]
        M.frustum(r, 0.0, h * hh, 0.38, m["brasa"], 6, "chama", at=(fx - 0.1, y + dy))
        M.frustum(r * 0.55, 0.0, h * hh * 0.7, 0.38, m["brasa_clara"], 6, "chama_clara", at=(fx - 0.16, y + dy))
    tube("pa", [(fx - 0.08, 0.78, 0.0), (fx + 0.05, 0.86, 1.2)], 0.028, m["cedro_z"], 5)
    box((0.04, 0.22, 0.28), (fx - 0.09, 0.76, 0.14), m["bronze_claro"], "pa_lamina", (0.0, -0.2, 0.0))
    return (0.0, 0.0)


def anvil():
    """Bigorna (Ø 0,92 m), r3: toco escuro de acácia com cintas de bronze, a bigorna de ferro escuro com brilho só
    na quina de cima, o chifre, o martelo de bronze e as tenazes."""
    m = mm()
    ferro = T.liso("bigorna_ferro_v2", (0.075, 0.078, 0.088), 0.85)
    face = T.liso("bigorna_face_v2", (0.16, 0.165, 0.18), 0.9)
    quina = T.liso("bigorna_quina_v1", (0.42, 0.43, 0.45), 0.9)
    toco = T.madeira("toco_bigorna_v1", (0.14, 0.075, 0.04), along="z", plank=0.22, length=1.6, gap=0.0, ground=False, knots=True, streak=(0.58, 0.61))
    tube("toco", [(0, 0, 0.0), (0, 0, 0.5)], lambda t: 0.4 - 0.06 * t, toco, 14)
    for z in (0.08, 0.4):
        tube("cinta", [(0, 0, z), (0, 0, z + 0.05)], 0.4 - 0.06 * z / 0.5 + 0.015, m["bronze"], 14)
    box((0.36, 0.5, 0.12), (0, 0.04, 0.56), ferro, "pe_bigorna")
    box((0.42, 0.84, 0.22), (0, 0.04, 0.73), ferro, "bigorna")
    box((0.44, 0.86, 0.04), (0, 0.04, 0.85), face, "face")
    box((0.03, 0.86, 0.02), (-0.215, 0.04, 0.865), quina, "quina")
    tube("chifre", [(0, -0.36, 0.77), (0, -0.58, 0.79), (0, -0.74, 0.82)], lambda t: 0.1 - 0.08 * t, ferro, 8)
    tube("martelo_cabo", [(-0.06, 0.12, 0.9), (-0.42, 0.42, 0.9)], 0.028, m["cedro_liso"], 5)
    box((0.12, 0.22, 0.11), (-0.03, 0.1, 0.93), m["bronze_claro"], "martelo")
    tube("tenaz", [(0.44, -0.36, 0.0), (0.24, -0.22, 0.8)], 0.02, face, 4)
    tube("tenaz2", [(0.46, -0.3, 0.0), (0.24, -0.22, 0.8)], 0.02, face, 4)
    return (0.0, 0.0)


def rack():
    """Suporte de ferramentas da forja (2,24 × 0,5 m): duas travessas de cedro em montantes com tenazes, martelos,
    limas e uma lança de bronze em pé; frente para -X."""
    m = mm()
    L, D, H = 2.24, 0.5, 1.35
    for y in (-L / 2 + 0.06, L / 2 - 0.06):
        box((0.1, 0.1, H), (0.1, y, H / 2), m["cedro_z"], "montante")
        box((D, 0.12, 0.08), (0, y, 0.04), m["cedro"], "pe")
    for z in (0.35, 1.2):
        box((0.08, L, 0.08), (0.1, 0, z), m["cedro"], "travessa")
    box((0.1, L + 0.1, 0.05), (0.1, 0, H + 0.03), m["pinta_azul"], "topo")
    for k in range(7):
        y = -L / 2 + 0.3 + k * 0.27
        kind = k % 3
        if kind == 0:
            tube("cabo", [(0.0, y, 0.3), (0.03, y, 1.25)], 0.03, m["cedro_liso"], 5)
            box((0.1, 0.22, 0.13), (0.0, y, 0.3), m["bronze_claro"], "cabeca_martelo")
        elif kind == 1:
            tube("tenaz", [(-0.02, y - 0.06, 0.2), (0.03, y, 1.24)], 0.022, m["ferro_claro"], 4)
            tube("tenaz", [(-0.02, y + 0.06, 0.2), (0.03, y, 1.24)], 0.022, m["ferro_claro"], 4)
        else:
            box((0.04, 0.1, 0.7), (0.0, y, 0.75), m["bronze_claro"], "lamina")
            tube("cabo_lamina", [(0.0, y, 1.1), (0.02, y, 1.26)], 0.03, m["cedro_liso"], 5)
    tube("lanca", [(-0.05, L / 2 - 0.25, 0.0), (0.0, L / 2 - 0.25, 1.7)], 0.02, m["cedro_liso"], 5)
    M.frustum(0.05, 0.0, 0.2, 1.7, m["bronze"], 4, "ponta", at=(0.0, L / 2 - 0.25))
    return (0.0, 0.0)


def cords():
    """Varal de tecidos da tenda (2,24 × 0,5 m): dois postes com cordas, linho cru, azul-egípcio e vermelho
    pendurados em alturas diferentes e um cesto de novelos ao pé."""
    m = mm()
    L, H = 2.24, 1.7
    for y in (-L / 2 + 0.06, L / 2 - 0.06):
        box((0.1, 0.1, H), (0.05, y, H / 2), m["cedro_z"], "poste")
        box((0.4, 0.14, 0.08), (0.05, y, 0.04), m["cedro"], "pe")
        M.frustum(0.07, 0.0, 0.1, H, m["ouro"], 4, "pinha", at=(0.05, y))
    for z in (1.55, 1.2):
        tube("corda", [(0.05, -L / 2 + 0.06, z), (0.05, 0.0, z - 0.06), (0.05, L / 2 - 0.06, z)], 0.012, m["rope"], 4)
    for k, (y, w, drop, z, mat) in enumerate(((-0.75, 0.42, 0.95, 1.55, m["linho_z"]), (-0.25, 0.38, 0.7, 1.52, m["azul_z"]),
                                              (0.25, 0.44, 0.9, 1.52, m["vermelho_z"]), (0.72, 0.36, 0.62, 1.55, m["linho_z"]),
                                              (-0.5, 0.3, 0.45, 1.16, m["azul_z"]), (0.5, 0.3, 0.5, 1.16, m["linho_z"]))):
        box((0.04, w, drop), (0.02 + 0.02 * (k % 2), y, z - drop / 2), mat, "pano")
    tube("cesto", [(-0.1, 0.0, 0.0), (-0.1, 0.0, 0.25)], lambda t: 0.16 + 0.04 * t, m["rope_dark"], 10)
    for k, mat in enumerate((m["azul"], m["vermelho_z"], m["linho"])):
        elipse((0.12, 0.12, 0.1), (-0.12 + 0.06 * (k - 1), 0.02 * k, 0.27), mat, "novelo")
    return (0.0, 0.0)


def easel():
    """Cavalete de Adiam (Ø ~1,1 m), r2: três pernas de cedro e o mapa das rotas em pergaminho claro, grande e
    voltado para -X, com o Nilo azul, a rota em vermelho, os oásis verdes e as marcas das paradas; um rolo na
    travessa."""
    m = mm()
    perg = T.liso("pergaminho_mapa_v2", (0.78, 0.58, 0.28), 0.9, 2.0)
    tinta = T.liso("tinta_rota_v1", (0.55, 0.10, 0.05), 0.85)
    verde = T.liso("oasis_mapa_v1", (0.10, 0.40, 0.18), 0.85)
    tube("perna", [(-0.3, -0.38, 0.0), (-0.02, 0.0, 1.6)], 0.032, m["cedro_z"], 5)
    tube("perna", [(-0.3, 0.38, 0.0), (-0.02, 0.0, 1.6)], 0.032, m["cedro_z"], 5)
    tube("perna", [(0.42, 0.0, 0.0), (0.0, 0.0, 1.5)], 0.032, m["cedro_z"], 5)
    box((0.08, 0.92, 0.05), (-0.24, 0.0, 0.56), m["cedro"], "travessa")
    tilt = 0.2
    zc, xc = 1.02, -0.16

    def face(y, z, out=0.0):  # ponto sobre a face do mapa (-X), afastado `out` para a câmera
        return (xc - 0.03 + math.sin(tilt) * (z - zc) - out, y, z)

    box((0.04, 0.84, 0.78), (xc + 0.02, 0.0, zc), m["cedro_liso"], "tabua", (0.0, tilt, 0.0))
    box((0.02, 0.76, 0.68), face(0.0, zc), perg, "mapa", (0.0, tilt, 0.0))
    tube("nilo", [face(-0.3, 0.72, 0.012), face(-0.1, 0.92, 0.012), face(-0.2, 1.12, 0.012), face(-0.08, 1.32, 0.012)], 0.038, m["pinta_azul"], 4)
    tube("rota", [face(0.3, 0.74, 0.014), face(0.12, 0.88, 0.014), face(0.22, 1.04, 0.014), face(0.02, 1.2, 0.014), face(-0.18, 1.26, 0.014)], 0.032, tinta, 4)
    for (y, z) in ((0.3, 0.74), (0.22, 1.04), (-0.18, 1.26)):
        elipse((0.045, 0.07, 0.07), face(y, z, 0.02), tinta, "parada")
    for (y, z) in ((0.12, 0.88), (0.02, 1.2)):
        elipse((0.03, 0.07, 0.06), face(y, z, 0.018), verde, "oasis")
    box((0.012, 0.76, 0.03), face(0.0, zc + 0.34, 0.006), m["escuro"], "borda_mapa", (0.0, tilt, 0.0))
    box((0.012, 0.76, 0.03), face(0.0, zc - 0.34, 0.006), m["escuro"], "borda_mapa", (0.0, tilt, 0.0))
    tube("rolo", [(-0.27, -0.32, 0.6), (-0.27, 0.32, 0.6)], 0.04, perg, 8)
    return (0.0, 0.0)


def tub():
    """Tina de têmpera da forja (Ø 1,2 m), r2: aduelas de cedro, três aros de bronze, a borda em anel e a água
    escura à vista, com um lingote esfriando."""
    m = mm()
    tube("tina", [(0, 0, 0.0), (0, 0, 0.36)], lambda t: 0.5 + 0.04 * t, m["cedro_z"], 22)
    for z in (0.06, 0.22):
        tube("aro", [(0, 0, z), (0, 0, z + 0.04)], 0.515 + 0.04 * z / 0.36, m["bronze_claro"], 22)
    tube("agua", [(0, 0, 0.36), (0, 0, 0.37)], 0.52, m["agua"], 22)
    B.anel(0.53, (0, 0, 0.39), (0, 0, 0), m["cedro_liso"], "borda", esp=0.06, seg=28)
    B.anel(0.53, (0, 0, 0.33), (0, 0, 0), m["bronze_claro"], "aro_alto", esp=0.035, seg=28)
    box((0.1, 0.3, 0.06), (0.1, 0.1, 0.37), m["bronze_claro"], "lingote", (0.0, 0.0, 0.4))
    return (0.0, 0.0)


def saddle():
    """Sela de camelo no cavalete (0,95 × 0,8 m): cavalete de cedro, sela de couro com os dois arções altos, manta
    azul-egípcio listrada por baixo e franjas vermelhas."""
    m = mm()
    for x in (-0.3, 0.3):
        tube("perna", [(x, -0.32, 0.0), (x, 0.0, 0.7)], 0.03, m["cedro_z"], 5)
        tube("perna", [(x, 0.32, 0.0), (x, 0.0, 0.7)], 0.03, m["cedro_z"], 5)
    tube("viga", [(-0.42, 0.0, 0.72), (0.42, 0.0, 0.72)], 0.05, m["cedro_liso"], 8)
    box((0.7, 0.8, 0.04), (0.0, 0.0, 0.76), m["azul"], "manta", (0.0, 0.0, 0.0))
    for s in (-1, 1):
        box((0.7, 0.04, 0.32), (0.0, s * 0.42, 0.62), m["azul_z"], "manta_lado")
        box((0.7, 0.05, 0.06), (0.0, s * 0.44, 0.46), m["vermelho_z"], "franja")
    box((0.5, 0.5, 0.1), (0.0, 0.0, 0.83), m["couro"], "sela")
    for x in (-0.26, 0.26):
        tube("arcao", [(x, -0.15, 0.85), (x, 0.0, 1.12), (x, 0.15, 0.85)], 0.035, m["cedro_liso"], 6)
        M.frustum(0.05, 0.02, 0.08, 1.1, m["ouro"], 6, "pomo", at=(x, 0.0))
    return (0.0, 0.0)


def chest(aberto=False):
    """Baú da forja e das tarefas (1,09 × 0,45 m): cedro com cintas e cantoneiras de bronze, tampa abaulada e fecho
    dourado; aberto, a tampa para trás, o forro vermelho e a ferramenta embrulhada em linho."""
    m = mm()
    L, D, H = 1.09, 0.45, 0.42
    for x in (-D / 2 + 0.05, D / 2 - 0.05):
        for y in (-L / 2 + 0.05, L / 2 - 0.05):
            box((0.07, 0.07, 0.05), (x, y, 0.025), m["escuro"], "pe")
    z0 = 0.05
    if aberto:
        t = 0.045
        box((D, L, t), (0, 0, z0 + t / 2), m["cedro"], "fundo")
        for sx in (-1, 1):
            box((t, L, H), (sx * (D - t) / 2, 0, z0 + H / 2), m["cedro"], "parede")
        for sy in (-1, 1):
            box((D, t, H), (0, sy * (L - t) / 2, z0 + H / 2), m["cedro"], "parede")
        box((D - 2 * t, L - 2 * t, H - 0.1), (0, 0, z0 + (H - 0.1) / 2 + 0.02), m["vermelho_z"], "forro")
        box((0.2, 0.5, 0.08), (0, 0.05, z0 + H - 0.06), m["linho"], "embrulho")
        box((0.06, L, D * 0.9), (D / 2 + 0.05, 0, z0 + H + D * 0.42), m["cedro"], "tampa_aberta", (0, -0.25, 0))
    else:
        box((D, L, H), (0, 0, z0 + H / 2), m["cedro"], "caixa")
        zc = z0 + H
        o = tube("tampa", [(0, -L / 2, zc), (0, L / 2, zc)], D / 2, m["cedro"], 18)
        for v in o.data.vertices:
            v.co.z = zc + (v.co.z - zc) * 0.55
        for y in (-L / 2 + 0.16, L / 2 - 0.16):
            c = tube("cinta_tampa", [(0, y - 0.025, zc), (0, y + 0.025, zc)], D / 2 + 0.012, m["bronze_claro"], 18)
            for v in c.data.vertices:
                v.co.z = zc + (v.co.z - zc) * 0.55
        box((0.04, 0.16, 0.16), (-D / 2 - 0.015, 0, zc - 0.02), m["ouro"], "fecho")
    for y in (-L / 2 + 0.16, L / 2 - 0.16):
        box((D + 0.02, 0.05, H + 0.005), (0, y, z0 + H / 2), m["bronze_claro"], "cinta")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.06, 0.06, H + 0.01), (sx * D / 2, sy * L / 2, z0 + H / 2), m["bronze_claro"], "cantoneira")
    box((0.012, L - 0.4, 0.07), (-D / 2 - 0.004, 0, z0 + H * 0.3), m["pinta_azul"], "faixa")
    for dz in (0.045, -0.045):
        box((0.014, L - 0.4, 0.015), (-D / 2 - 0.006, 0, z0 + H * 0.3 + dz), m["ouro"], "filete")
    return (0.0, 0.0)


PECAS = {
    "amphora": amphora, "table": table, "shelf_a": shelf_a, "shelf_b": shelf_b, "bed": bed, "counter": counter,
    "trade_chest": trade_chest, "anvil": anvil, "rack": rack, "cords": cords, "easel": easel, "tub": tub,
    "saddle": saddle, "chest_closed": lambda: chest(False), "chest_open": lambda: chest(True),
    "furnace_f0": lambda: furnace(0), "furnace_f1": lambda: furnace(1), "furnace_f2": lambda: furnace(2),
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [n for n in args if not n.startswith("--")] or list(PECAS)
    views = [int(c) for c in next((a[4:] for a in args if a.startswith("--v=")), "0123")]
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in names:
        for k in views:
            T.render(f"{name}_v{k}", B.girar(PECAS[name], -90 * k, (0.0, 0.0)), ppm, OUT, CANVAS)
            print("MOVEL_OK", name, k, flush=True)


if __name__ == "__main__":
    main()
