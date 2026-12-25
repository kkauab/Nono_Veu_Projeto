"""Peças de chão dos interiores em 3D+2D: as 36 de interiors_decor_v1 (a folha do Gustavo fica intacta), nas 4 vistas
da sala girada. Mesmo contrato, eixos, materiais e escala de moveis.py: base centrada no pivô, medidas da ground_base
de interiors_decor_v1_manifest.json (20,1 px por metro), L ao longo de Y (tile x) e D ao longo de X; frente em -X.

Uso: blender --background --factory-startup --python tools/blender/objetos_3d/moveis_decor.py -- [nomes] [--v=0123]
Saída: qa/objetos_3d/moveis_v1/<nome>_v<k>.png e .json, juntados na folha por moveis_folha.py.
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import moveis as V  # noqa: E402

B, M, T = V.B, V.M, V.T
box, tube, elipse, pernas = V.box, V.tube, V.elipse, V.pernas
ZERO = (0.0, 0.0)


def mm():
    m = V.mm()
    m.update({
        "pedra": T.liso("pedra_decor_v1", (0.36, 0.37, 0.31), 0.84, 3.0),
        "pedra_clara": T.liso("pedra_clara_decor_v1", (0.60, 0.56, 0.44), 0.86, 3.0),
        "pedra_escura": T.liso("pedra_escura_decor_v1", (0.17, 0.19, 0.18), 0.85, 3.0),
        "vime": T.corda("vime_decor_v1", (0.50, 0.33, 0.15), 0.10),
        "vime_escuro": T.corda("vime_escuro_decor_v1", (0.32, 0.19, 0.09), 0.10),
        "corda": T.corda("corda_decor_v1", (0.56, 0.42, 0.22), 0.08),
        "junco": T.tecido("junco_decor_v1", (0.66, 0.52, 0.28), stripe=(0.46, 0.33, 0.16), along="x", period=0.16, stripe_width=0.25, folds=0.1),
        "estopa": T.liso("estopa_decor_v1", (0.52, 0.38, 0.20), 0.82, 4.0),
        "saco": T.liso("saco_grao_decor_v1", (0.72, 0.62, 0.44), 0.86, 3.0),
        "carvao": T.liso("carvao_decor_v1", (0.035, 0.037, 0.045), 0.7, 5.0),
        "sal": T.liso("sal_decor_v1", (0.86, 0.80, 0.66), 0.9, 3.0),
        "sal_sombra": T.liso("sal_sombra_decor_v1", (0.62, 0.62, 0.54), 0.9, 3.0),
        "cobre": T.liso("cobre_decor_v2", (0.44, 0.17, 0.065), 0.8, 3.0),
        "cobre_claro": T.liso("cobre_claro_decor_v2", (0.72, 0.36, 0.14), 0.88, 3.0),
        "malaquita": T.liso("malaquita_decor_v1", (0.06, 0.38, 0.27), 0.8, 5.0),
        "peixe": T.liso("peixe_decor_v1", (0.44, 0.48, 0.46), 0.8, 4.0),
        "peixe_seco": T.liso("peixe_seco_decor_v1", (0.48, 0.32, 0.17), 0.8, 4.0),
        "salmoura": T.liso("salmoura_decor_v1", (0.05, 0.19, 0.23), 0.85, 3.0),
        "lotus": T.liso("lotus_decor_v1", (0.16, 0.30, 0.66), 0.9),
        "folha": T.liso("folha_decor_v1", (0.10, 0.34, 0.20), 0.85),
        "acafrao": T.liso("acafrao_decor_v1", (0.86, 0.45, 0.08), 0.85, 5.0),
        "anil": T.liso("anil_decor_v1", (0.07, 0.14, 0.42), 0.85, 5.0),
        "marfim": T.liso("marfim_decor_v1", (0.84, 0.76, 0.58), 0.92),
        "couro_boi": T.liso("couro_boi_decor_v1", (0.80, 0.70, 0.52), 0.92),
        "couro_escuro": T.liso("couro_escuro_decor_v1", (0.27, 0.13, 0.06), 0.8, 3.0),
        "bronze_velho": T.liso("bronze_velho_decor_v1", (0.50, 0.29, 0.10), 0.82, 3.0),
    })
    return m


def cesto(x, y, r, h, m, mat="vime", z=0.0):
    tube("cesto", [(x, y, z), (x, y, z + h)], lambda t: r * (0.82 + 0.18 * t), m[mat], 14)
    B.anel(r, (x, y, z + h), (0, 0, 0), m["vime_escuro"], "borda_cesto", esp=0.035, seg=16)


def jarro(x, y, r, h, mat, m, z=0.0, tampa=None):
    """Bojo redondo, gargalo e borda; `tampa` fecha com barro ou linho."""
    prof = (0.55, 0.92, 1.0, 0.82, 0.42)
    tube("jarro", [(x, y, z + h * k) for k in (0.0, 0.2, 0.42, 0.62, 0.78)], lambda t: r * prof[min(4, int(t * 4 + 0.5))], mat, 14)
    tube("gargalo", [(x, y, z + h * 0.76), (x, y, z + h * 0.94)], r * 0.36, mat, 10)
    tube("boca", [(x, y, z + h * 0.93), (x, y, z + h)], r * 0.48, tampa or mat, 10)


def saco(x, y, r, h, m, mat="saco"):
    """Saco cheio: fundo largo e assentado, ombros caídos e a boca amarrada em leque."""
    prof = (0.9, 1.0, 0.98, 0.8, 0.45, 0.2)
    tube("saco", [(x, y, h * k) for k in (0.0, 0.18, 0.42, 0.64, 0.8, 0.88)], lambda t: r * prof[min(5, int(t * 5 + 0.5))], m[mat], 12)
    tube("no", [(x, y, h * 0.85), (x, y, h * 0.91)], r * 0.25, m["couro_escuro"], 8)
    tube("boca_saco", [(x, y, h * 0.9), (x, y, h * 1.04)], lambda t: r * (0.16 + 0.24 * t), m[mat], 7)
    box((0.03, r * 0.5, r * 0.4), (x - r * 0.98, y, h * 0.36), m["vermelho_z"], "marca")


# ------------------------------------------------------------------ forja

def workbench():
    """Bancada de Nakht (2,87 × 0,88): tampo grosso, prateleira aberta à frente com potes, morsa de pedra, cinzéis."""
    m = mm()
    L, D, H = 2.87, 0.88, 0.72
    for x in (-D / 2 + 0.08, D / 2 - 0.08):
        for y in (-L / 2 + 0.09, 0.0, L / 2 - 0.09):
            box((0.13, 0.13, H - 0.08), (x, y, (H - 0.08) / 2), m["cedro_z"], "perna")
    box((0.04, L - 0.1, H - 0.14), (D / 2 - 0.08, 0, H / 2 - 0.02), m["sombra"], "fundo")
    box((D - 0.08, L - 0.08, 0.06), (0, 0, 0.14), m["escuro"], "prateleira")
    box((0.02, L - 0.16, H - 0.2), (0.16, 0, H / 2), m["sombra"], "fundo_sombra")
    box((D, L, 0.11), (0, 0, H - 0.05), m["cedro_liso"], "tampo")
    box((0.02, L, 0.03), (-D / 2 - 0.005, 0, H - 0.01), m["gasto"], "gasto")
    for y, mat in ((-1.0, m["barro"]), (-0.7, m["cobre"]), (0.5, m["barro_claro"])):
        jarro(-0.14, y, 0.14, 0.32, mat, m, 0.17)
    box((0.3, 0.44, 0.2), (-0.12, 0.35, 0.27), m["cedro_x"], "caixa")
    box((0.46, 0.5, 0.12), (0.05, 0.98, H + 0.06), m["pedra"], "pedra_afiar")
    box((0.3, 0.3, 0.05), (0.05, 0.98, H + 0.14), m["pedra_escura"], "cuba")
    for k in range(3):
        tube("cinzel", [(-0.28 + k * 0.17, 0.34, H + 0.04), (-0.2 + k * 0.17, -0.02, H + 0.04)], 0.032, m["bronze_claro"], 5)
        tube("cabo", [(-0.2 + k * 0.17, -0.02, H + 0.04), (-0.15 + k * 0.17, -0.2, H + 0.04)], 0.042, m["escuro"], 6)
    tube("cabo_martelo", [(-0.22, -0.4, H + 0.05), (0.18, -0.74, H + 0.05)], 0.035, m["gasto"], 6)
    box((0.14, 0.28, 0.14), (0.2, -0.76, H + 0.08), m["bronze_claro"], "martelo", (0, 0, 0.86))
    jarro(0.05, -1.17, 0.13, 0.3, m["barro"], m, H)
    return ZERO


def bellows(frame=0):
    """Dois foles de pote com pele de couro e varas; os quadros alternam qual está cheio. Bico de barro para -Y."""
    m = mm()
    for k, (x, y) in enumerate(((0.06, 0.46), (-0.06, -0.12))):
        cheio = (k + frame) % 2 == 0
        tube("pote", [(x, y, 0.0), (x, y, 0.16), (x, y, 0.28)], lambda t: 0.17 + 0.09 * math.sin(t * 2.2), m["cobre"], 16)
        B.anel(0.245, (x, y, 0.28), (0, 0, 0), m["corda"], "amarra", esp=0.032, seg=18)
        z = 0.44 if cheio else 0.32
        tube("couro", [(x, y, 0.28), (x, y, z)], lambda t: 0.225 - 0.16 * t, m["couro_escuro"], 14)
        tube("vara", [(x, y, z), (x, y, z + 0.4)], 0.03, m["cedro_z"], 6)
        tube("pega", [(x, y - 0.1, z + 0.4), (x, y + 0.1, z + 0.4)], 0.036, m["gasto"], 6)
        tube("cano", [(x, y - 0.2, 0.1), (0.0, -0.5, 0.1)], 0.045, m["barro_claro"], 8)
    tube("bico", [(0.0, -0.46, 0.12), (0.0, -0.7, 0.1)], lambda t: 0.13 - 0.05 * t, m["cobre_claro"], 12)
    return ZERO


def crucible(frame=0):
    """Cadinho de barro com bronze derretido sobre a base de pedra e brasas; tenaz encostada."""
    m = mm()
    box((0.74, 0.74, 0.24), (0, 0, 0.12), m["pedra"], "base")
    box((0.62, 0.62, 0.03), (0, 0, 0.25), m["carvao"], "cinza")
    for k in range(7):
        a = k * 0.9
        elipse((0.15, 0.15, 0.11), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.29), m["brasa"] if (k + frame) % 2 else m["carvao"], "brasa")
    tube("cadinho", [(0, 0, 0.26), (0, 0, 0.5), (0, 0, 0.68)], lambda t: 0.18 + 0.05 * t, m["cobre"], 16)
    B.anel(0.215, (0, 0, 0.68), (0, 0, 0), m["cobre"], "borda", esp=0.03, seg=18)
    tube("metal", [(0, 0, 0.66), (0, 0, 0.69)], 0.19, m["brasa_clara"] if frame else m["brasa"], 16)
    elipse((0.16, 0.2, 0.03), (0.02 if frame else -0.05, 0.03 if frame else -0.04, 0.69), m["marfim"] if frame else m["brasa_clara"], "brilho")
    for d in (-0.03, 0.04):
        tube("tenaz", [(-0.1, -0.48 + d, 0.02), (-0.03, -0.24 + d, 0.74)], 0.022, m["ferro_claro"], 5)
    return ZERO


def ingots():
    """Lingotes de cobre em pele de boi e barras de bronze, empilhados numa plataforma de cedro."""
    m = mm()
    box((0.92, 1.32, 0.1), (0, 0, 0.12), m["escuro"], "plataforma")
    for y in (-0.5, 0.5):
        box((0.94, 0.12, 0.08), (0, y, 0.04), m["escuro"], "pe")
    def pele(x, y, z, mat):
        """Pele de boi: miolo estreito e os quatro cantos puxados para fora."""
        box((0.24, 0.42, 0.09), (x, y, z), m[mat], "lingote")
        for sx in (-1, 1):
            for sy in (-1, 1):
                box((0.13, 0.12, 0.09), (x + sx * 0.12, y + sy * 0.21, z), m[mat], "canto", (0, 0, sx * sy * 0.5))
    pele(-0.23, 0.34, 0.215, "cobre_claro")
    pele(0.23, 0.34, 0.215, "cobre")
    pele(0.12, 0.36, 0.325, "cobre_claro")
    pele(0.16, 0.38, 0.435, "cobre")
    for k in range(4):
        box((0.13, 0.5, 0.11), (-0.33 + k * 0.22, -0.34, 0.225), m["bronze_claro"] if k == 0 else m["bronze_velho"], "barra")
    for k in range(3):
        box((0.13, 0.5, 0.11), (-0.11 + k * 0.22, -0.34, 0.335), m["bronze_claro"] if k == 0 else m["bronze_velho"], "barra")
    return ZERO


def ore_basket():
    """Cesto de vime com malaquita e cobre bruto, duas pedras no chão."""
    m = mm()
    cesto(0.04, 0.06, 0.34, 0.38, m)
    r = random.Random(4)
    for k in range(11):
        a, d = k * 2.4, 0.06 + 0.024 * k
        s = 0.17 + r.random() * 0.05
        elipse((s, s, s * 0.9), (0.04 + math.cos(a) * d, 0.06 + math.sin(a) * d, 0.46 - d * 0.22), m[("malaquita", "cobre", "malaquita", "pedra")[k % 4]], "minerio", (k, k * 0.5, 0), seg=6)
    elipse((0.17, 0.17, 0.14), (-0.2, -0.42, 0.06), m["malaquita"], "minerio", (0.4, 0.3, 0), seg=6)
    elipse((0.13, 0.13, 0.11), (-0.36, -0.28, 0.05), m["cobre"], "minerio", (0.1, 0.6, 0), seg=6)
    return ZERO


def charcoal_sacks():
    """Um saco de estopa em pé, outro tombado e o carvão derramado."""
    m = mm()
    saco(0.12, 0.34, 0.35, 0.86, m, "estopa")
    elipse((0.5, 0.62, 0.42), (0.14, -0.38, 0.21), m["estopa"], "saco_deitado")
    tube("boca", [(-0.06, -0.36, 0.2), (-0.24, -0.33, 0.17)], lambda t: 0.17 + 0.04 * t, m["estopa"], 10)
    tube("boca_escura", [(-0.24, -0.33, 0.17), (-0.25, -0.33, 0.17)], 0.17, m["carvao"], 10)
    r = random.Random(7)
    for k in range(20):
        s = 0.09 + r.random() * 0.07
        elipse((s, s * 1.3, s), (-0.3 - r.random() * 0.24, -0.26 + (r.random() - 0.4) * 0.8, s * 0.5), m["carvao"], "carvao", (k, k, k), seg=6)
    return ZERO


# ------------------------------------------------------------------ guarda, Merit e Adiam

def incense(frame=0):
    """Incensário alto de bronze com friso azul e brasas em três quadros; a fumaça é pintada por moveis_folha.py
    (sem contorno, como a de antes)."""
    m = mm()
    tube("pe", [(0, 0, 0.0), (0, 0, 0.08), (0, 0, 0.16)], lambda t: 0.25 - 0.16 * t, m["bronze_velho"], 14)
    tube("haste", [(0, 0, 0.14), (0, 0, 1.1)], 0.07, m["cobre"], 10)
    for z, mat in ((0.32, "ouro"), (0.6, "pinta_azul"), (0.88, "ouro")):
        tube("anel", [(0, 0, z), (0, 0, z + 0.06)], 0.095, m[mat], 12)
    tube("taca", [(0, 0, 1.06), (0, 0, 1.22)], lambda t: 0.08 + 0.16 * t, m["bronze_velho"], 14)
    B.anel(0.225, (0, 0, 1.22), (0, 0, 0), m["ouro"], "borda", esp=0.025, seg=16)
    tube("cinza", [(0, 0, 1.2), (0, 0, 1.225)], 0.2, m["carvao"], 12)
    for k in range(4):
        a = k * 1.57 + frame * 0.9
        elipse((0.11, 0.11, 0.07), (math.cos(a) * 0.1, math.sin(a) * 0.1, 1.24), m["brasa_clara"] if (k + frame) % 3 == 0 else m["brasa"], "brasa")
    return ZERO


def spear_rack():
    """Armeiro da guarda (1,75 × 0,48): quatro lanças de bronze e dois escudos de couro de boi malhado."""
    m = mm()
    L, D = 1.75, 0.48
    box((D, L, 0.12), (0, 0, 0.06), m["cedro"], "base")
    for y in (-L / 2 + 0.07, L / 2 - 0.07):
        box((0.12, 0.12, 1.25), (0.08, y, 0.62), m["cedro_z"], "montante")
    for z in (0.62, 1.12):
        box((0.1, L, 0.09), (0.08, 0, z), m["cedro"], "travessa")
    for k in range(4):
        y = 0.55 - k * 0.37
        tube("lanca", [(0.02, y, 0.1), (0.04, y, 1.72)], 0.032, m["cedro_liso"], 6)
        tube("encaixe", [(0.04, y, 1.62), (0.04, y, 1.76)], 0.045, m["pinta_azul"], 6)
        M.frustum(0.09, 0.0, 0.34, 1.76, m["bronze_claro"], 4, "ponta", at=(0.04, y))
    for y in (0.36, -0.34):
        box((0.05, 0.46, 0.5), (-0.15, y, 0.4), m["couro_boi"], "escudo", (0, 0.12, 0))
        tube("escudo_topo", [(-0.145, y, 0.62), (-0.095, y, 0.63)], 0.23, m["couro_boi"], 16)
        for dy, z, s in ((-0.1, 0.52, 0.15), (0.12, 0.34, 0.13), (-0.08, 0.26, 0.1), (0.08, 0.68, 0.12)):
            elipse((0.05, s, s * 0.8), (-0.175 + (z - 0.4) * 0.12, y + dy, z), m["couro_escuro"], "malha")
    return ZERO


def water_jar():
    """Jarra de água de barro num tripé de cedro, concha e tigela ao lado."""
    m = mm()
    for k in range(3):
        a = k * 2.094 + 0.5
        tube("pe", [(math.cos(a) * 0.32, math.sin(a) * 0.32, 0.0), (math.cos(a) * 0.23, math.sin(a) * 0.23, 0.52)], 0.04, m["cedro_z"], 6)
    B.anel(0.27, (0, 0, 0.44), (0, 0, 0), m["cedro_liso"], "aro", esp=0.05, seg=18)
    prof = (0.07, 0.2, 0.3, 0.32, 0.22, 0.12)
    tube("jarra", [(0, 0, z) for z in (0.12, 0.3, 0.5, 0.68, 0.86, 0.96)], lambda t: prof[min(5, int(t * 5 + 0.5))], m["cobre"], 16)
    tube("faixa", [(0, 0, 0.56), (0, 0, 0.62)], 0.33, m["pinta_azul"], 16)
    tube("faixa2", [(0, 0, 0.62), (0, 0, 0.655)], 0.334, m["marfim"], 16)
    tube("gargalo", [(0, 0, 0.94), (0, 0, 1.08)], lambda t: 0.12 + 0.05 * t, m["cobre"], 14)
    B.anel(0.17, (0, 0, 1.08), (0, 0, 0), m["cobre_claro"], "boca", esp=0.035, seg=16)
    tube("agua", [(0, 0, 1.06), (0, 0, 1.085)], 0.14, m["agua"], 12)
    tube("tigela", [(-0.12, -0.42, 0.0), (-0.12, -0.42, 0.13)], lambda t: 0.09 + 0.07 * t, m["barro_claro"], 12)
    return ZERO


def senet():
    """Mesa de senet (1,27 × 0,8): tabuleiro de 3 × 10 casas em marfim e ébano, gaveta e peças."""
    m = mm()
    D, L, H = 0.72, 1.2, 0.34
    box((D, L, H), (0, 0, H / 2 + 0.05), m["cedro_x"], "caixa")
    box((D + 0.05, L + 0.05, 0.05), (0, 0, H + 0.06), m["escuro"], "borda")
    for i in range(3):
        for j in range(8):
            box((0.185, 0.128, 0.02), (-0.21 + i * 0.21, -0.51 + j * 0.146, H + 0.095), m["marfim"] if (i + j) % 2 else m["escuro"], "casa")
    box((0.02, 0.6, 0.15), (-D / 2 - 0.005, 0, 0.24), m["cedro_liso"], "gaveta")
    box((0.04, 0.1, 0.05), (-D / 2 - 0.02, 0, 0.24), m["ouro"], "puxador")
    for i, j, mat in ((0, 1, "pinta_azul"), (1, 3, "ouro"), (2, 2, "pinta_azul"), (0, 5, "ouro"), (2, 6, "pinta_azul")):
        M.frustum(0.055, 0.02, 0.14, H + 0.1, m[mat], 8, "peca", at=(-0.21 + i * 0.21, -0.51 + j * 0.146))
    return ZERO


def mats():
    """Esteira de dormir de junco meio desenrolada, com apoio de cabeça e manta dobrada."""
    m = mm()
    box((0.66, 1.2, 0.04), (0, -0.1, 0.03), m["junco"], "esteira")
    for y in (-0.68, -0.4, 0.1):
        box((0.68, 0.04, 0.045), (0, y, 0.032), m["azul"], "faixa")
    tube("rolo", [(-0.34, 0.54, 0.13), (0.34, 0.54, 0.13)], 0.14, m["junco"], 14)
    for x in (-0.2, 0.2):
        tube("amarra", [(x - 0.025, 0.54, 0.13), (x + 0.025, 0.54, 0.13)], 0.15, m["couro"], 14)
    box((0.34, 0.3, 0.1), (0.1, 0.18, 0.1), m["azul"], "manta")
    box((0.18, 0.26, 0.04), (0, -0.48, 0.07), m["cedro_liso"], "apoio_base")
    box((0.07, 0.08, 0.16), (0, -0.48, 0.16), m["cedro_z"], "apoio_haste")
    tube("apoio", [(-0.0, -0.62, 0.3), (0, -0.48, 0.25), (0, -0.34, 0.3)], 0.045, m["cedro_liso"], 8)
    return ZERO


def mortar():
    """Almofariz de pedra com o pilão, um maço de ervas e um potinho de natrão."""
    m = mm()
    tube("pe", [(0.04, 0.04, 0.0), (0.04, 0.04, 0.1)], 0.17, m["pedra"], 12)
    tube("almofariz", [(0.04, 0.04, 0.08), (0.04, 0.04, 0.36)], lambda t: 0.17 + 0.14 * t, m["pedra"], 16)
    B.anel(0.29, (0.04, 0.04, 0.36), (0, 0, 0), m["pedra_clara"], "borda", esp=0.05, seg=18)
    tube("pasta", [(0.04, 0.04, 0.34), (0.04, 0.04, 0.36)], 0.25, m["folha"], 14)
    tube("pilao", [(0.06, 0.08, 0.34), (0.2, -0.16, 0.86)], lambda t: 0.065 - 0.02 * math.sin(t * math.pi), m["pedra_clara"], 8)
    tube("pote", [(-0.04, -0.4, 0.0), (-0.04, -0.4, 0.2)], lambda t: 0.1 + 0.05 * t, m["barro"], 12)
    elipse((0.24, 0.24, 0.12), (-0.04, -0.4, 0.21), m["sal"], "natrao")
    for k in range(4):
        tube("erva", [(-0.34, 0.12 - k * 0.05, 0.05), (-0.42, 0.44 - k * 0.08, 0.06 + 0.03 * k)], 0.04, m["folha"] if k % 2 else m["malaquita"], 5)
    return ZERO


def spice_baskets():
    """Três cestos rasos de especiarias: açafrão, sal com colher e anil."""
    m = mm()
    for x, y, mat, r in ((0.12, 0.5, "acafrao", 0.27), (-0.1, 0.0, "sal", 0.27), (0.08, -0.5, "anil", 0.27)):
        cesto(x, y, r, 0.2, m)
        M.frustum(r * 0.92, 0.03, 0.17, 0.19, m[mat], 14, "monte", at=(x, y))
    tube("colher", [(-0.1, 0.02, 0.3), (0.12, -0.18, 0.56)], 0.026, m["cedro_liso"], 6)
    return ZERO


def lotus_basin():
    """Bacia de pedra com friso azul, água, folhas e três lótus azuis abertos."""
    m = mm()
    D, L, H = 0.78, 1.08, 0.36
    box((D, L, H), (0, 0, H / 2), m["pedra"], "bacia")
    box((D + 0.05, L + 0.05, 0.07), (0, 0, H), m["pedra_clara"], "borda")
    box((D - 0.12, L - 0.12, 0.03), (0, 0, H + 0.03), m["agua"], "agua")
    for eixo in (0, 1):
        for s in (-1, 1):
            box((0.02, L, 0.07) if eixo == 0 else (D, 0.02, 0.07), (s * D / 2, 0, 0.18) if eixo == 0 else (0, s * L / 2, 0.18), m["pinta_azul"], "friso")
    for x, y in ((-0.18, 0.28), (0.16, 0.06), (-0.12, -0.2), (0.18, -0.34)):
        elipse((0.24, 0.24, 0.03), (x, y, H + 0.05), m["folha"], "folha")
    for x, y, h in ((0.06, 0.26, 0.2), (-0.16, -0.02, 0.1), (0.1, -0.24, 0.28)):
        tube("talo", [(x, y, H), (x, y, H + h)], 0.018, m["folha"], 5)
        M.frustum(0.03, 0.11, 0.12, H + h, m["lotus"], 7, "lotus", at=(x, y))
        elipse((0.09, 0.09, 0.08), (x, y, H + h + 0.13), m["ouro"], "miolo")
    return ZERO


def waterskins():
    """Dois odres de couro pendurados num varal baixo."""
    m = mm()
    for y in (-0.48, 0.48):
        box((0.4, 0.09, 0.07), (0.04, y, 0.035), m["cedro_x"], "pe")
        box((0.07, 0.07, 1.02), (0.04, y, 0.52), m["cedro_z"], "poste")
    tube("vara", [(0, -0.56, 1.02), (0, 0.56, 1.02)], 0.045, m["cedro"], 8)
    for y, mat in ((0.21, "couro"), (-0.21, "couro_escuro")):
        for dx in (-0.09, 0.09):
            tube("tira", [(dx, y, 0.66), (0, y, 1.03)], 0.018, m["corda"], 4)
        elipse((0.44, 0.42, 0.6), (-0.04, y, 0.56), m[mat], "odre")
        tube("bico", [(-0.04, y, 0.28), (-0.08, y, 0.16)], 0.055, m[mat], 8)
        tube("rolha", [(-0.08, y, 0.17), (-0.09, y, 0.12)], 0.06, m["ouro"], 8)
        box((0.02, 0.3, 0.05), (-0.255, y, 0.56), m["pinta_azul"], "faixa")
    return ZERO


def cushions():
    """Duas almofadas bordadas e, entre elas, a bandeja de bronze com chá."""
    m = mm()
    lar = T.tecido("almofada_laranja_v1", (0.60, 0.22, 0.06), stripe=(0.80, 0.58, 0.26), along="y", period=0.24, stripe_width=0.2, folds=0.2)
    for y, mat, c in ((0.5, lar, "azul"), (-0.5, m["azul"], "ouro")):
        elipse((0.8, 0.62, 0.34), (0.02, y, 0.14), mat, "almofada")
        box((0.7, 0.52, 0.16), (0.02, y, 0.14), mat, "almofada_corpo")
        elipse((0.24, 0.2, 0.06), (0.02, y, 0.3), m[c], "bordado")
        for sx in (-1, 1):
            for sy in (-1, 1):
                elipse((0.09, 0.09, 0.09), (0.02 + sx * 0.37, y + sy * 0.28, 0.12), m["ouro"], "borla")
    tube("bandeja", [(-0.16, 0.0, 0.0), (-0.16, 0.0, 0.08)], 0.24, m["bronze_claro"], 16)
    jarro(-0.12, 0.04, 0.09, 0.26, m["cobre"], m, 0.08)
    tube("copo", [(-0.26, -0.1, 0.08), (-0.26, -0.1, 0.17)], 0.05, m["faianca"], 8)
    return ZERO


def bales():
    """Três fardos de tecido amarrados com corda e lacre: dois de linho e um verde-azulado."""
    m = mm()
    def fardo(x, y, z, sx, sy, sz, mat):
        box((sx, sy, sz), (x, y, z + sz / 2), mat, "fardo")
        box((sx + 0.02, 0.045, sz + 0.02), (x, y, z + sz / 2), m["couro"], "corda")
        box((0.045, sy + 0.02, sz + 0.02), (x, y, z + sz / 2), m["couro"], "corda")
        elipse((0.05, 0.12, 0.12), (x - sx / 2 - 0.02, y, z + sz * 0.62), m["vermelho_z"], "lacre")
    fardo(0.04, 0.36, 0.0, 0.84, 0.66, 0.52, m["linho_claro"])
    fardo(0.08, 0.38, 0.52, 0.66, 0.54, 0.4, m["linho"])
    fardo(-0.02, -0.36, 0.0, 0.84, 0.66, 0.5, m["teal"])
    return ZERO


def salt_slabs():
    """Lajes de sal em pilha, amarradas com tiras de couro."""
    m = mm()
    for k in range(3):
        box((0.6 - 0.02 * k, 1.2 - 0.06 * k, 0.17), (0.01 * k, 0.02 * (k % 2), 0.085 + k * 0.18), m["sal"] if k != 1 else m["sal_sombra"], "laje")
    for y in (-0.28, 0.28):
        box((0.63, 0.06, 0.56), (0, y, 0.27), m["couro"], "tira")
    box((0.2, 0.26, 0.14), (-0.02, -0.02, 0.6), m["sal"], "lasca", (0.1, 0, 0.5))
    return ZERO


# ------------------------------------------------------------------ depósitos

def amphora_rack():
    """Estrado de ânforas (3,18 × 0,8): seis ânforas encaixadas, corrimão de cedro e etiquetas."""
    m = mm()
    L, D = 3.18, 0.8
    box((D, L, 0.16), (0, 0, 0.08), m["cedro"], "estrado")
    box((0.05, L, 0.14), (-D / 2 + 0.02, 0, 0.2), m["cedro_liso"], "beira")
    for y in (-L / 2 + 0.07, 0.0, L / 2 - 0.07):
        box((0.11, 0.11, 1.05), (0.28, y, 0.53), m["cedro_z"], "poste")
    box((0.09, L, 0.09), (0.28, 0, 1.03), m["cedro"], "corrimao")
    box((0.07, L, 0.07), (0.28, 0, 0.58), m["cedro"], "corrimao")
    for k in range(6):
        y = 1.26 - k * 0.5
        mat = m[("barro", "barro_claro", "cobre", "barro", "barro_claro", "cobre")[k]]
        prof = (0.08, 0.2, 0.24, 0.23, 0.13, 0.08)
        tube("anfora", [(-0.02, y, z) for z in (0.14, 0.32, 0.56, 0.74, 0.88, 0.96)], lambda t: prof[min(5, int(t * 5 + 0.5))], mat, 14)
        tube("boca", [(-0.02, y, 0.95), (-0.02, y, 1.05)], 0.11, m["linho"] if k % 2 else mat, 10)
        for s in (-1, 1):
            tube("alca", [(-0.02, y + s * 0.08, 0.95), (-0.02, y + s * 0.2, 0.9), (-0.02, y + s * 0.2, 0.74)], 0.03, mat, 5)
        if k % 2 == 0:
            box((0.02, 0.12, 0.1), (-0.26, y, 0.56), m["papiro"], "etiqueta")
    return ZERO


def crate_stack():
    """Pilha de três caixas de cedro com cintas e lacres, a menor em cima, torta."""
    m = mm()
    def caixa(x, y, z, sx, sy, sz, rot=0.0):
        box((sx, sy, sz), (x, y, z + sz / 2), m["cedro"], "caixa", (0, 0, rot))
        for dz in (0.03, sz - 0.03):
            box((sx + 0.04, sy + 0.04, 0.06), (x, y, z + dz), m["escuro"], "cinta", (0, 0, rot))
        for sx2 in (-1, 1):
            for sy2 in (-1, 1):
                c, d = sx2 * sx / 2, sy2 * sy / 2
                box((0.09, 0.09, sz), (x + c * math.cos(rot) - d * math.sin(rot), y + c * math.sin(rot) + d * math.cos(rot), z + sz / 2), m["bronze_velho"], "cantoneira", (0, 0, rot))
        box((0.03, 0.14, 0.12), (x - sx / 2 - 0.015, y, z + sz * 0.5), m["vermelho_z"], "lacre", (0, 0, rot))
    caixa(0, 0, 0.0, 1.04, 1.34, 0.5)
    caixa(0.02, 0.06, 0.5, 0.86, 1.06, 0.4)
    caixa(0.04, 0.1, 0.9, 0.52, 0.6, 0.3, 0.14)
    return ZERO


def sealed_jars():
    """Quatro jarros bojudos com tampa de barro lacrada."""
    m = mm()
    for x, y, r, h, mat in ((0.12, 0.46, 0.27, 0.7, "barro"), (0.2, -0.04, 0.24, 0.76, "barro_claro"), (0.08, -0.46, 0.25, 0.68, "cobre"), (-0.2, 0.06, 0.24, 0.62, "barro_claro")):
        jarro(x, y, r, h, m[mat], m, 0.0, m["escuro"])
        tube("cordao", [(x, y, h * 0.86), (x, y, h * 0.92)], r * 0.42, m["corda"], 10)
        elipse((0.05, 0.1, 0.1), (x - r * 0.96, y, h * 0.46), m["vermelho_z"], "lacre")
    return ZERO


def rope_coils():
    """Dois rolos de corda grossa e a ponta solta."""
    m = mm()
    for k in range(4):
        B.anel(0.29, (0.1, 0.22, 0.06 + k * 0.1), (0, 0, 0), m["corda"] if k % 2 == 0 else m["vime"], "volta", esp=0.12, seg=22)
    for k in range(2):
        B.anel(0.2, (-0.12, -0.36, 0.05 + k * 0.09), (0, 0, 0), m["vime"] if k else m["corda"], "volta", esp=0.1, seg=20)
    tube("ponta", [(-0.3, -0.26, 0.04), (-0.38, 0.02, 0.04), (-0.32, 0.24, 0.04), (-0.4, 0.42, 0.04)], 0.045, m["corda"], 6)
    return ZERO


def grain_sacks():
    """Dois sacos de linho amarrados, um aberto mostrando a cevada, e o alqueire de medir."""
    m = mm()
    saco(0.2, 0.56, 0.35, 0.74, m)
    saco(0.24, -0.14, 0.37, 0.84, m)
    tube("saco_aberto", [(-0.3, 0.26, 0.0), (-0.3, 0.26, 0.2), (-0.3, 0.26, 0.36)], lambda t: 0.27 + 0.03 * math.sin(t * 3.1), m["saco"], 14)
    B.anel(0.26, (-0.3, 0.26, 0.37), (0, 0, 0), m["linho_claro"], "dobra", esp=0.05, seg=16)
    elipse((0.42, 0.42, 0.16), (-0.3, 0.26, 0.37), m["acafrao"], "cevada")
    tube("alqueire", [(-0.2, -0.6, 0.0), (-0.2, -0.6, 0.28)], 0.2, m["cedro_z"], 14)
    for z in (0.04, 0.22):
        tube("aro", [(-0.2, -0.6, z), (-0.2, -0.6, z + 0.04)], 0.212, m["bronze_velho"], 14)
    elipse((0.36, 0.36, 0.1), (-0.2, -0.6, 0.28), m["acafrao"], "cevada")
    return ZERO


def great_balance():
    """A grande balança da Casa de Pesagem: degraus de pedra, coluna de cedro com Maat em ouro, dois pratos."""
    m = mm()
    box((1.06, 1.06, 0.14), (0, 0, 0.07), m["pedra"], "degrau")
    box((0.74, 0.74, 0.12), (0, 0, 0.2), m["pedra_clara"], "degrau")
    tube("haste_disco", [(0, 0, 2.42), (0, 0, 2.6)], 0.05, m["ouro"], 8)
    tube("coluna", [(0, 0, 0.24), (0, 0, 2.3)], 0.085, m["cedro_z"], 10)
    for z in (0.34, 1.2, 2.14):
        tube("anel", [(0, 0, z), (0, 0, z + 0.07)], 0.115, m["ouro"], 12)
    tube("capitel", [(0, 0, 2.26), (0, 0, 2.44)], lambda t: 0.09 + 0.07 * t, m["pinta_azul"], 10)
    tube("travessao", [(0, -0.98, 2.34), (0, 0, 2.42), (0, 0.98, 2.34)], 0.052, m["bronze_claro"], 8)
    tube("disco", [(-0.05, 0, 2.72), (0.05, 0, 2.72)], 0.2, m["ouro"], 16)
    tube("disco_sol", [(-0.06, 0, 2.72), (-0.05, 0, 2.72)], 0.1, m["marfim"], 12)
    for y in (-0.94, 0.94):
        for dx, dy in ((-0.2, 0.0), (0.12, -0.18), (0.12, 0.18)):
            tube("fio", [(dx, y + dy, 1.5), (0, y, 2.34)], 0.018, m["corda"], 4)
        tube("prato", [(0, y, 1.41), (0, y, 1.5)], lambda t: 0.18 + 0.12 * t, m["bronze_claro"], 16)
    elipse((0.17, 0.17, 0.2), (0, 0.94, 1.59), m["cobre"], "coracao")
    box((0.04, 0.12, 0.3), (0, -0.94, 1.66), m["marfim"], "pluma")
    return ZERO


def weights_table():
    """Mesa dos pesos (2,07 × 0,88): pano de linho, fileira de pesos de pedra, um boi de bronze e contas."""
    m = mm()
    L, D, H = 2.07, 0.88, 0.42
    box((D - 0.06, L - 0.06, H - 0.06), (0, 0, (H - 0.06) / 2), m["cedro_x"], "corpo")
    box((D, L, 0.07), (0, 0, H - 0.03), m["cedro_liso"], "tampo")
    for y in (-0.52, 0.52):
        box((0.02, 0.8, 0.2), (-D / 2 + 0.025, y, 0.18), m["escuro"], "gaveta")
        box((0.04, 0.12, 0.05), (-D / 2 + 0.01, y, 0.18), m["ouro"], "puxador")
    box((D - 0.18, L - 0.2, 0.02), (0, 0, H + 0.01), m["linho_claro"], "pano")
    for k in range(5):
        s = 0.24 - k * 0.035
        elipse((s, s, s * 0.95), (0.16, 0.76 - k * 0.24, H + s * 0.42), m["pedra_escura"] if k % 2 == 0 else m["pedra"], "peso")
    elipse((0.16, 0.3, 0.15), (-0.12, 0.42, H + 0.17), m["bronze_claro"], "boi")
    elipse((0.12, 0.13, 0.12), (-0.12, 0.24, H + 0.23), m["bronze_claro"], "boi_cabeca")
    for dx in (-0.05, 0.05):
        for dy in (0.33, 0.51):
            box((0.04, 0.04, 0.12), (-0.12 + dx, dy, H + 0.07), m["bronze_claro"], "boi_perna")
        tube("chifre", [(-0.12 + dx, 0.23, H + 0.28), (-0.12 + dx * 2.2, 0.2, H + 0.37)], 0.02, m["marfim"], 4)
    box((0.34, 0.42, 0.03), (-0.04, -0.44, H + 0.03), m["papiro"], "papiro")
    for k in range(4):
        box((0.24, 0.025, 0.01), (-0.04, -0.3 - k * 0.09, H + 0.05), m["escuro"], "linha")
    for k in range(3):
        B.anel(0.07, (0.02, -0.82, H + 0.03 + k * 0.04), (0, 0, 0), m["ouro"], "anel_ouro", esp=0.035, seg=12)
    return ZERO


def scribe_desk():
    """Mesa baixa do escriba (1,59 × 0,88): papiro aberto, paleta com tintas, cálamos e rolos."""
    m = mm()
    L, D, H = 1.59, 0.88, 0.4
    box((D, L, 0.09), (0, 0, H - 0.04), m["cedro_liso"], "tampo")
    for y in (-L / 2 + 0.1, L / 2 - 0.1):
        box((D - 0.1, 0.1, H - 0.08), (0, y, (H - 0.08) / 2), m["cedro_x"], "lateral")
    box((0.05, L - 0.1, 0.16), (-D / 2 + 0.1, 0, H - 0.16), m["cedro"], "avental")
    box((0.055, L - 0.3, 0.04), (-D / 2 + 0.09, 0, H - 0.16), m["pinta_azul"], "friso")
    box((0.42, 0.74, 0.02), (-0.08, 0.26, H + 0.02), m["marfim"], "papiro")
    for k in range(5):
        box((0.3, 0.03, 0.01), (-0.08, 0.5 - k * 0.12, H + 0.035), m["escuro"] if k else m["vermelho_z"], "linha")
    for y in (-0.12, 0.64):
        tube("vara", [(-0.32, y, H + 0.05), (0.16, y, H + 0.05)], 0.045, m["papiro"], 8)
    box((0.12, 0.42, 0.05), (0.3, 0.22, H + 0.03), m["cedro_x"], "paleta")
    for y, mat in ((0.12, "vermelho_z"), (0.3, "carvao")):
        elipse((0.08, 0.08, 0.04), (0.3, y, H + 0.06), m[mat], "tinta")
    jarro(-0.02, -0.5, 0.11, 0.24, m["cobre"], m, H)
    for k in range(3):
        tube("calamo", [(-0.02, -0.5, H + 0.2), (0.02 - 0.05 * k, -0.52 - 0.05 * k, H + 0.44)], 0.018, m["papiro"], 4)
    for k in range(3):
        tube("rolo", [(0.16 + (k % 2) * 0.13, -0.72, H + 0.06 + (k // 2) * 0.1), (0.16 + (k % 2) * 0.13, -0.34, H + 0.06 + (k // 2) * 0.1)], 0.06, m["papiro"], 8)
    return ZERO


# ------------------------------------------------------------------ sacristia, salgadeira e cobre

def lamp_stand(frame=0):
    """Lampadário de cedro e bronze com a chama em dois quadros."""
    m = mm()
    tube("pe", [(0, 0, 0.0), (0, 0, 0.08), (0, 0, 0.14)], lambda t: 0.23 - 0.12 * t, m["bronze_velho"], 14)
    tube("haste", [(0, 0, 0.12), (0, 0, 1.1)], 0.07, m["cedro_z"], 10)
    for z in (0.34, 0.62, 0.9):
        tube("anel", [(0, 0, z), (0, 0, z + 0.05)], 0.092, m["ouro"], 12)
    tube("flor", [(0, 0, 1.04), (0, 0, 1.2)], lambda t: 0.08 + 0.13 * t, m["pinta_azul"], 10)
    tube("prato", [(0, 0, 1.18), (0, 0, 1.25)], lambda t: 0.19 + 0.03 * t, m["bronze_velho"], 14)
    h = (0.36, 0.46)[frame]
    M.frustum(0.12, 0.0, h, 1.25, m["brasa"], 8, "chama", at=(0, 0.02 if frame else -0.01))
    M.frustum(0.07, 0.0, h * 0.6, 1.26, m["brasa_clara"], 6, "chama_clara", at=(-0.05, 0.0))
    return ZERO


def offering_table():
    """Mesa de oferendas em pedra clara (forma de hetep): pães, jarro, uvas e lótus."""
    m = mm()
    box((0.6, 1.0, 0.24), (0, 0, 0.12), m["pedra"], "pe")
    box((0.82, 1.28, 0.12), (0, 0, 0.3), m["pedra_clara"], "tampo")
    box((0.18, 0.3, 0.12), (-0.48, 0, 0.3), m["pedra_clara"], "bico")
    box((0.03, 0.12, 0.03), (-0.5, 0, 0.365), m["agua"], "canal")
    for y in (0.0, -0.2):
        elipse((0.27, 0.2, 0.15), (0.02, y, 0.42), m["pao"], "pao")
    elipse((0.24, 0.18, 0.13), (0.24, -0.08, 0.42), m["pao"], "pao")
    jarro(0.0, 0.42, 0.13, 0.36, m["cobre"], m, 0.36)
    r = random.Random(3)
    for k in range(9):
        elipse((0.09, 0.09, 0.09), (0.24 + r.random() * 0.12, 0.2 + r.random() * 0.16, 0.4 + 0.05 * (k % 3)), m["anil"], "uva", seg=8)
    for k in range(3):
        tube("talo", [(0.0, -0.5, 0.36), (0.02 + 0.08 * (k - 1), -0.52, 0.62)], 0.018, m["folha"], 4)
        M.frustum(0.03, 0.08, 0.1, 0.6, m["lotus"], 6, "lotus", at=(0.02 + 0.08 * (k - 1), -0.52))
    return ZERO


def naos():
    """Naos de Ptah (1,27 × 0,8): relicário de cedro com cornija dourada, portas abertas em -X e o deus de linho e
    ouro lá dentro; costas em tábuas."""
    m = mm()
    L, D, H = 1.27, 0.8, 1.5
    box((D, L, 0.14), (0, 0, 0.07), m["cedro_liso"], "base")
    box((D - 0.12, 0.09, H - 0.14), (0.02, -L / 2 + 0.12, H / 2 + 0.05), m["cedro_z"], "lateral")
    box((D - 0.12, 0.09, H - 0.14), (0.02, L / 2 - 0.12, H / 2 + 0.05), m["cedro_z"], "lateral")
    box((0.08, L - 0.2, H - 0.14), (D / 2 - 0.1, 0, H / 2 + 0.05), m["cedro_z"], "costas")
    for k in range(4):
        box((0.01, 0.025, H - 0.2), (D / 2 - 0.055, -0.36 + k * 0.24, H / 2 + 0.05), m["escuro"], "fresta")
    for z in (0.45, 1.1):
        box((0.03, L - 0.18, 0.08), (D / 2 - 0.045, 0, z), m["cedro"], "travessa")
    box((0.02, L - 0.28, H - 0.2), (D / 2 - 0.16, 0, H / 2 + 0.05), m["salmoura"], "nicho")
    for s in (-1, 1):
        box((D - 0.2, 0.02, H - 0.2), (0.0, s * (L / 2 - 0.17), H / 2 + 0.05), m["salmoura"], "nicho_lado")
    box((0.1, L - 0.14, 0.16), (-D / 2 + 0.1, 0, H - 0.04), m["pinta_azul"], "verga")
    elipse((0.05, 0.2, 0.1), (-D / 2 + 0.04, 0, H - 0.04), m["ouro"], "disco")
    box((D + 0.02, L + 0.02, 0.1), (0, 0, H + 0.08), m["ouro"], "cornija")
    box((D, L, 0.09), (0, 0, H + 0.17), m["cedro_liso"], "teto")
    for s in (-1, 1):
        box((0.07, 0.1, H - 0.16), (-D / 2 + 0.09, s * (L / 2 - 0.11), H / 2 + 0.05), m["ouro"], "umbral")
    # Ptah: corpo envolto em linho, pele verde, gorro azul e o cetro.
    x = -0.18
    box((0.32, 0.42, 0.12), (x, 0, 0.2), m["pedra_clara"], "pedestal")
    tube("corpo", [(x, 0, 0.24), (x, 0, 0.6), (x, 0, 0.92)], lambda t: 0.15 + 0.03 * t, m["marfim"], 12)
    tube("colar", [(x, 0, 0.86), (x, 0, 0.94)], 0.2, m["ouro"], 12)
    elipse((0.2, 0.2, 0.24), (x, 0, 1.04), m["malaquita"], "rosto")
    elipse((0.22, 0.22, 0.2), (x + 0.02, 0, 1.11), m["pinta_azul"], "gorro")
    tube("cetro", [(x - 0.17, -0.06, 0.26), (x - 0.17, -0.06, 0.98)], 0.026, m["ouro"], 6)
    return ZERO


def salting_vat():
    """Tanque de salga (2,23 × 1,11): pedra com borda clara, salmoura, peixes boiando e o rodo."""
    m = mm()
    L, D, H = 2.23, 1.11, 0.46
    box((D, L, H), (0, 0, H / 2), m["pedra"], "tanque")
    box((D + 0.04, L + 0.04, 0.07), (0, 0, H), m["pedra_clara"], "borda")
    box((D - 0.18, L - 0.18, 0.03), (0, 0, H + 0.03), m["salmoura"], "salmoura")
    r = random.Random(5)
    for k in range(11):
        x, y = -0.3 + (k % 3) * 0.29, 0.86 - k * 0.165
        a = r.random() * 1.6 - 0.8
        elipse((0.1, 0.3, 0.06), (x, y, H + 0.05), m["peixe"] if k % 3 else m["sal"], "peixe", (0, 0, a))
    for x, y in ((-0.47, 0.8), (-0.48, 0.1), (-0.47, -0.62), (0.48, 0.4), (0.3, -1.03)):
        elipse((0.12, 0.3, 0.05), (x, y, H + 0.04), m["sal"], "crosta")
    tube("rodo", [(-0.34, -0.72, H + 0.02), (-0.1, -0.98, H + 0.62)], 0.032, m["cedro_z"], 6)
    box((0.24, 0.08, 0.1), (-0.34, -0.7, H + 0.06), m["cedro_liso"], "pa")
    return ZERO


def fish_rack():
    """Varal de peixe (1,91 × 0,56): duas varas com peixes abertos secando e a calha de sal embaixo."""
    m = mm()
    L = 1.91
    for y in (-L / 2 + 0.07, L / 2 - 0.07):
        box((0.5, 0.13, 0.09), (0, y, 0.045), m["cedro_x"], "pe")
        box((0.12, 0.12, 1.5), (0, y, 0.75), m["cedro_z"], "poste")
    for z in (1.42, 0.9):
        tube("vara", [(0, -L / 2, z), (0, L / 2, z)], 0.045, m["cedro"], 8)
        for k in range(5):
            y = 0.66 - k * 0.33
            mat = m["peixe"] if (k + (z > 1)) % 2 else m["peixe_seco"]
            tube("fio", [(-0.03, y, z), (-0.05, y, z - 0.08)], 0.016, m["corda"], 4)
            elipse((0.08, 0.2, 0.34), (-0.06, y, z - 0.24), mat, "peixe")
            M.frustum(0.09, 0.02, 0.1, z - 0.47, mat, 4, "rabo", at=(-0.06, y))
    box((0.34, 1.5, 0.12), (-0.06, 0, 0.08), m["cedro_liso"], "calha")
    box((0.26, 1.4, 0.05), (-0.06, 0, 0.14), m["sal"], "sal")
    return ZERO


def salt_heap():
    """Monte de sal com a pá de madeira espetada e torrões em volta."""
    m = mm()
    M.frustum(0.66, 0.12, 0.56, 0.0, m["sal"], 18, "monte", at=(0.03, 0.1))
    M.frustum(0.46, 0.1, 0.34, 0.0, m["sal"], 14, "monte2", at=(-0.08, -0.36))
    elipse((0.3, 0.3, 0.14), (0.03, 0.1, 0.55), m["sal"], "topo")
    r = random.Random(9)
    for k in range(9):
        a = k * 0.72
        s = 0.07 + r.random() * 0.06
        elipse((s, s, s), (math.cos(a) * 0.62, math.sin(a) * 0.74, s * 0.4), m["sal_sombra"] if k % 2 else m["sal"], "torrao", seg=6)
    tube("cabo", [(-0.06, -0.12, 0.4), (0.12, -0.42, 1.12)], 0.036, m["cedro_z"], 6)
    box((0.05, 0.24, 0.3), (-0.09, -0.06, 0.34), m["cedro_liso"], "pa", (-0.38, 0.0, 0.0))
    tube("punho", [(0.04, -0.42, 1.12), (0.2, -0.42, 1.12)], 0.032, m["gasto"], 6)
    return ZERO


def fish_baskets():
    """Dois cestos de vime cheios de peixe."""
    m = mm()
    for x, y, n in ((0.08, 0.32, 0), (-0.06, -0.33, 1)):
        cesto(x, y, 0.29, 0.34, m)
        for k in range(7):
            a = k * 0.9 + n
            elipse((0.1, 0.32, 0.09), (x + math.cos(a) * 0.1, y + math.sin(a) * 0.1, 0.38 + 0.022 * (k % 3)), m["peixe"] if k % 3 else m["sal_sombra"], "peixe", (0.25, 0, a))
        tube("rabo", [(x - 0.1, y + 0.08, 0.4), (x - 0.18, y + 0.18, 0.56)], lambda t: 0.03 + 0.045 * t, m["peixe"], 4)
    return ZERO


def anchor_stones():
    """Duas âncoras de pedra furadas, uma em pé e outra deitada, com a corda passada no furo."""
    m = mm()
    for z, l in ((0.12, 0.66), (0.36, 0.6), (0.6, 0.5), (0.82, 0.38)):
        box((0.26, l, 0.25), (0.16, 0.34, z), m["pedra"], "ancora")
    box((0.27, 0.3, 0.05), (0.16, 0.34, 0.95), m["pedra_clara"], "ancora_topo")
    tube("furo", [(0.02, 0.34, 0.7), (0.3, 0.34, 0.7)], 0.1, m["carvao"], 12)
    box((0.66, 0.66, 0.2), (0.0, -0.36, 0.1), m["pedra"], "ancora_deitada")
    box((0.5, 0.5, 0.03), (0.0, -0.36, 0.21), m["pedra_clara"], "face")
    tube("furo", [(0.02, -0.3, 0.22), (0.02, -0.3, 0.24)], 0.1, m["carvao"], 12)
    tube("corda", [(0.0, 0.34, 0.68), (-0.12, 0.3, 0.44), (-0.22, 0.2, 0.05), (-0.36, 0.04, 0.05), (-0.3, -0.12, 0.26), (0.02, -0.28, 0.26)], 0.045, m["corda"], 6)
    return ZERO


def oars_rack():
    """Suporte de remos (1,91 × 0,48): quatro remos em pé com a pá para cima, faixas pintadas."""
    m = mm()
    L, D = 1.91, 0.48
    box((D, L, 0.13), (0, 0, 0.065), m["cedro"], "base")
    for y in (-L / 2 + 0.07, L / 2 - 0.07):
        box((0.13, 0.13, 1.25), (0.05, y, 0.62), m["cedro_z"], "montante")
    box((0.1, L, 0.1), (0.08, 0, 1.0), m["cedro"], "travessa")
    for k in range(4):
        y = 0.6 - k * 0.4
        tube("remo", [(-0.03, y, 0.12), (-0.01, y, 1.4)], 0.036, m["cedro_liso"], 6)
        box((0.05, 0.22, 0.5), (-0.01, y, 1.62), m["cedro_liso"], "pa")
        M.frustum(0.15, 0.03, 0.14, 1.86, m["cedro_liso"], 4, "ponta", at=(-0.01, y))
        box((0.06, 0.23, 0.08), (-0.01, y, 1.5), m["pinta_azul"] if k % 2 else m["vermelho_z"], "faixa")
        box((0.06, 0.23, 0.05), (-0.01, y, 1.72), m["marfim"], "faixa")
    return ZERO


def copper_vessels():
    """Vasilhas de cobre: um vaso grande, um jarro, uma tigela e uma vasilha tombada."""
    m = mm()
    prof = (0.2, 0.29, 0.3, 0.24, 0.18)
    tube("vaso", [(0.14, 0.12, z) for z in (0.0, 0.2, 0.42, 0.58, 0.66)], lambda t: prof[min(4, int(t * 4 + 0.5))], m["cobre"], 16)
    B.anel(0.21, (0.14, 0.12, 0.7), (0, 0, 0), m["cobre_claro"], "borda", esp=0.06, seg=18)
    tube("escuro", [(0.14, 0.12, 0.69), (0.14, 0.12, 0.705)], 0.17, m["sombra"], 12)
    for s in (-1, 1):
        B.anel(0.08, (0.14, 0.12 + s * 0.3, 0.46), (0, math.pi / 2, 0), m["cobre_claro"], "alca", esp=0.03, seg=12)
    tube("faixa", [(0.14, 0.12, 0.38), (0.14, 0.12, 0.43)], 0.306, m["ouro"], 16)
    jarro(-0.04, -0.46, 0.18, 0.54, m["bronze_velho"], m)
    tube("tombada", [(-0.3, 0.34, 0.14), (-0.34, 0.74, 0.14)], lambda t: 0.1 + 0.05 * t, m["cobre"], 14)
    tube("tombada_boca", [(-0.34, 0.74, 0.14), (-0.342, 0.76, 0.14)], 0.12, m["sombra"], 12)
    tube("tigela", [(-0.42, -0.16, 0.0), (-0.42, -0.16, 0.12)], lambda t: 0.08 + 0.08 * t, m["cobre_claro"], 14)
    return ZERO


def crate():
    """Caixote de cedro com pano azul e o barrilete ao lado (a peça "crate" das casas, antes da folha do porto)."""
    m = mm()
    x, y, s = 0.1, 0.22, 0.62
    box((s, s, 0.5), (x, y, 0.27), m["cedro"], "caixote")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.09, 0.09, 0.56), (x + sx * s / 2, y + sy * s / 2, 0.28), m["cedro_z"], "canto")
    for z in (0.06, 0.48):
        box((s + 0.06, s + 0.06, 0.07), (x, y, z), m["cedro_liso"], "regua")
    box((s + 0.1, 0.3, 0.05), (x, y + 0.02, 0.56), m["azul"], "pano")
    box((0.03, 0.3, 0.34), (x - s / 2 - 0.05, y + 0.02, 0.4), m["azul_z"], "pano_caido")
    c = (-0.08, -0.4)
    tube("barrilete", [(c[0], c[1], z) for z in (0.0, 0.14, 0.28, 0.42)], lambda t: 0.17 + 0.04 * math.sin(t * math.pi), m["cedro_z"], 14)
    for z in (0.07, 0.3):
        tube("aro", [(c[0], c[1], z), (c[0], c[1], z + 0.05)], 0.212, m["bronze_velho"], 14)
    tube("tampa", [(c[0], c[1], 0.41), (c[0], c[1], 0.44)], 0.15, m["gasto"], 12)
    return ZERO


def barrel():
    """Barril de cedro com aros de bronze e tampa clara."""
    m = mm()
    tube("barril", [(0, 0, z) for z in (0.0, 0.18, 0.38, 0.58, 0.76)], lambda t: 0.25 + 0.07 * math.sin(t * math.pi), m["cedro_z"], 18)
    for z in (0.06, 0.24, 0.5, 0.67):
        r = 0.25 + 0.07 * math.sin((z + 0.02) / 0.76 * math.pi) + 0.012
        tube("aro", [(0, 0, z), (0, 0, z + 0.055)], r, m["bronze_velho"], 18)
    B.anel(0.24, (0, 0, 0.77), (0, 0, 0), m["cedro_liso"], "borda", esp=0.035, seg=18)
    tube("tampa", [(0, 0, 0.74), (0, 0, 0.765)], 0.23, m["gasto"], 16)
    return ZERO


PECAS = {f.__name__: f for f in (
    workbench, ingots, ore_basket, charcoal_sacks, spear_rack, water_jar, senet, mats, mortar, spice_baskets,
    lotus_basin, waterskins, cushions, bales, salt_slabs, amphora_rack, crate_stack, sealed_jars, rope_coils, grain_sacks,
    great_balance, weights_table, scribe_desk, offering_table, naos, salting_vat, fish_rack, salt_heap, fish_baskets,
    anchor_stones, oars_rack, copper_vessels, crate, barrel)}
for _f, _n in ((bellows, 2), (crucible, 2), (incense, 3), (lamp_stand, 2)):
    for _k in range(_n):
        PECAS[f"{_f.__name__}_f{_k}"] = lambda f=_f, k=_k: f(k)


if __name__ == "__main__":
    V.PECAS.clear()
    V.PECAS.update(PECAS)
    V.main()
