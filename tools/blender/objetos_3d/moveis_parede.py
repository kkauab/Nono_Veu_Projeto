"""Peças de parede dos interiores em 3D+2D: as de interiors_decor_v1 (a folha do Gustavo fica intacta), cada uma nos
dois lados em que a parede pode aparecer com a sala girada: v0 é a parede da direita (y0) e v3 a da esquerda (x0).

Medidas em pixels do jogo, tiradas do desenho de hoje: `u` corre ao longo da parede (para a direita na tela), `h` é
a altura a partir do piso, `d` é quanto a peça sai da parede, em metros. O pivô é o pé da parede no meio da peça.
`tally_r` fica de fora de propósito: são riscos na própria parede, não um objeto.

Uso: blender --background --factory-startup --python tools/blender/objetos_3d/moveis_parede.py -- [nomes] [--v=03]
Saída: qa/objetos_3d/moveis_v1/<nome>_v<k>.png e .json, juntados na folha por moveis_folha.py.
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import moveis_decor as D  # noqa: E402

V, B, M, T = D.V, D.B, D.M, D.T
ZERO = (0.0, 0.0)
U, H = 1 / 20.1, 1 / 24.6


def luz(nome="luz_janela_v2", cor=(1.0, 0.88, 0.58)):
    """Cor chapada que não recebe sombra: a claridade que vem de fora."""
    import bpy
    mat = bpy.data.materials.get(nome) or bpy.data.materials.new(nome)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    brilho = nt.nodes.new("ShaderNodeEmission")
    brilho.inputs["Color"].default_value = (*cor, 1.0)
    saida = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(brilho.outputs[0], saida.inputs["Surface"])
    return mat


def mm():
    m = D.mm()
    m.update({
        "gesso": T.liso("gesso_parede_v3", (0.47, 0.49, 0.36), 0.95, 2.0),
        "pele": T.liso("pele_relevo_v1", (0.46, 0.20, 0.09), 0.92),
        "tinta": T.liso("tinta_relevo_v1", (0.06, 0.05, 0.05), 0.9),
        "azul_vivo": T.liso("azul_relevo_v1", (0.07, 0.20, 0.48), 0.9),
        "verde_vivo": T.liso("verde_relevo_v1", (0.08, 0.36, 0.27), 0.9),
        "laranja": T.liso("laranja_relevo_v1", (0.68, 0.27, 0.08), 0.9),
        "branco": T.liso("branco_relevo_v1", (0.86, 0.80, 0.64), 0.92),
        "noite": T.liso("nicho_escuro_v1", (0.03, 0.10, 0.12), 0.9),
        "luz": luz(),
        "fundo": T.liso("fundo_quadro_v1", (0.055, 0.032, 0.022), 0.9),
        "ceu": luz("ceu_tenda_v1", (0.93, 0.80, 0.50)),
        "duna": luz("duna_tenda_v1", (0.80, 0.50, 0.20)),
        "palmeira": luz("palmeira_tenda_v1", (0.16, 0.22, 0.09)),
    })
    return m


def cx(u, h, w, a, mat, d=0.0, e=0.05, ang=0.0, nome="peca"):
    """Caixa de `w` × `a` px centrada em (u, h), de `d` a `d + e` metros da parede; `ang` gira no sentido do relógio."""
    V.box((e, w * U, a * H), (-(d + e / 2), -u * U, h * H), mat, nome, (ang, 0, 0))


def el(u, h, w, a, mat, d=0.05, e=0.1, nome="bojo", ang=0.0):
    V.elipse((e, w * U, a * H), (-d, -u * U, h * H), mat, nome, (ang, 0, 0))


def tb(pts, r, mat, lados=6, nome="fio"):
    V.tube(nome, [(-d, -u * U, h * H) for u, h, d in pts], r, mat, lados)


def vaso(u, h, w, a, mat, m, d=0.12, tampa=None):
    """Potinho em pé numa prateleira, com o pé em `h`."""
    r = w * U / 2
    prof = (0.7, 1.0, 0.9, 0.45, 0.5)
    V.tube("vaso", [(-d, -u * U, (h + a * k) * H) for k in (0, 0.3, 0.6, 0.82, 1.0)], lambda t: r * prof[min(4, int(t * 4 + 0.5))], mat, 12)
    if tampa:
        V.tube("tampa", [(-d, -u * U, (h + a) * H), (-d, -u * U, (h + a + 1.5) * H)], r * 0.5, tampa, 8)


def vara(u0, u1, h, m, d=0.12):
    """Vara presa por dois tornos de madeira, com pontas de bronze."""
    tb([(u0, h, d), (u1, h, d)], 0.045, m["cedro"], 8, "vara")
    for u in (u0, u1):
        el(u, h, 2.6, 3.0, m["bronze_claro"], d, 0.12, "ponta")
    for u in (u0 + 4, u1 - 4):
        tb([(u, h + 0.5, 0.0), (u, h + 0.5, d)], 0.04, m["escuro"], 6, "torno")


def moldura(w, h0, h1, mat, fundo, e=0.09, b=2.2):
    """Quadro: fundo recuado e quatro réguas em volta."""
    cx(0, (h0 + h1) / 2, w, h1 - h0, fundo, 0.0, e * 0.45, nome="fundo")
    for h in (h0 + b / 2, h1 - b / 2):
        cx(0, h, w, b, mat, 0.0, e, nome="regua")
    for s in (-1, 1):
        cx(s * (w - b) / 2, (h0 + h1) / 2, b, h1 - h0, mat, 0.0, e, nome="regua")


def painel(w, h0, h1, m):
    """Relevo pintado: gesso claro com a cercadura de blocos coloridos."""
    cx(0, (h0 + h1) / 2, w, h1 - h0, m["gesso"], 0.0, 0.05, nome="gesso")
    cores = ("azul_vivo", "branco", "laranja", "branco", "verde_vivo", "branco")
    k = 0
    passo = 3.3
    n = int(round(w / passo))
    for h in (h1 - 1.2, h0 + 1.2):
        for i in range(n):
            cx(-w / 2 + (i + 0.5) * w / n, h, w / n, 2.4, m[cores[k % 6]], 0.0, 0.07, nome="bloco")
            k += 1
    n = int(round((h1 - h0 - 4.8) / passo))
    a = (h1 - h0 - 4.8) / n
    for s in (-1, 1):
        for i in range(n):
            cx(s * (w / 2 - 1.2), h0 + 2.4 + (i + 0.5) * a, 2.4, a, m[cores[k % 6]], 0.0, 0.07, nome="bloco")
            k += 1


def figura(u, h, s, m, lado=1, pele="pele", saiote="branco", braco=0.6):
    """Figura egípcia de perfil, andando, sem cabeça; devolve o ponto do pescoço. `s` é a altura em px."""
    z = 0.05
    for du, inc in ((-0.09, 0.1), (0.1, -0.12)):
        cx(u + du * s * lado, h + s * 0.17, s * 0.09, s * 0.36, m[pele], z, 0.03, inc * lado, "perna")
        cx(u + (du * 1.25 + 0.05) * s * lado, h + s * 0.02, s * 0.17, s * 0.05, m[pele], z, 0.03, nome="pe")
    cx(u, h + s * 0.42, s * 0.3, s * 0.24, m[saiote], z, 0.05, nome="saiote")
    cx(u, h + s * 0.55, s * 0.24, s * 0.05, m["ouro"], z, 0.06, nome="cinto")
    cx(u, h + s * 0.68, s * 0.27, s * 0.24, m[pele], z, 0.045, nome="tronco")
    cx(u, h + s * 0.78, s * 0.33, s * 0.07, m["azul_vivo"], z, 0.055, nome="colar")
    cx(u + lado * s * 0.25, h + s * 0.66, s * 0.3, s * 0.07, m[pele], z, 0.045, -lado * braco, "braco")
    cx(u - lado * s * 0.17, h + s * 0.62, s * 0.07, s * 0.3, m[pele], z, 0.045, lado * 0.12, "braco")
    return u, h + s * 0.84


# ------------------------------------------------------------------ varas com coisas penduradas

def amulet_strings_l():
    """Fios de contas com amuletos: sol, olho, ankh, escaravelho e lua."""
    m = mm()
    vara(-17, 17, 46.5, m)
    fios = ((-14, 22, "azul_vivo"), (-7, 26, "verde_vivo"), (0, 23, "branco"), (7, 27, "azul_vivo"), (14, 33, "laranja"))
    for i, (u, h, cor) in enumerate(fios):
        tb([(u, 46, 0.12), (u, h + 2, 0.12)], 0.024, m["corda"], 4)
        k, alt = 0, 42.6
        while alt > h + 4.4:
            el(u, alt, 1.9, 1.9, m[cor if k % 2 else "ouro"], 0.13, 0.08, "conta")
            alt -= 3.0
            k += 1
        if i == 2:  # ankh
            B.anel(1.7 * U, (-0.12, -u * U, (h + 2.4) * H), (0, math.pi / 2, 0), m["ouro"], "ankh", esp=0.04, seg=14)
            cx(u, h - 2.6, 1.5, 6.4, m["ouro"], 0.1, 0.05)
            cx(u, h - 0.6, 5.4, 1.5, m["ouro"], 0.1, 0.05)
        elif i == 1:  # olho
            el(u, h, 6, 4.2, m["branco"], 0.13, 0.08)
            el(u, h, 2.6, 2.8, m["azul_vivo"], 0.17, 0.05)
        elif i == 3:  # escaravelho
            el(u, h, 5, 6.4, m["faianca"], 0.13, 0.12)
            cx(u, h + 2.2, 4.4, 1.1, m["ouro"], 0.14, 0.05)
        else:
            el(u, h, 5.2, 5.6, m["laranja"] if i == 0 else m["ouro"], 0.13, 0.1)
    return ZERO


def cloak_pegs_l():
    """Três mantos na vara: couro, lã trançada e linho listrado de verde."""
    m = mm()
    vara(-19, 19, 44, m)
    for u, w, h0, mat, bar in ((-12.5, 9, 18, "couro", "couro_escuro"), (0, 10, 20, "junco", "laranja"), (12.5, 11, 23, "teal_z", "ouro")):
        meio = (42 + h0) / 2
        cx(u, meio, w, 42 - h0, m[mat], 0.08, 0.1, nome="manto")
        cx(u - w * 0.26, meio - 1, w * 0.24, 40 - h0, m[mat], 0.1, 0.13, nome="dobra")
        cx(u + w * 0.24, meio - 0.5, w * 0.22, 41 - h0, m[mat], 0.1, 0.13, nome="dobra")
        cx(u, h0 + 1.2, w + 0.5, 2.2, m[bar], 0.08, 0.17, nome="barra")
        el(u, 42.5, w * 0.7, 4, m[mat], 0.14, 0.16, "gola")
    return ZERO


def dried_fish_l():
    """Peixes abertos secando em cinco cordões."""
    m = mm()
    vara(-17, 17, 47, m)
    r = random.Random(4)
    for i, u in enumerate((-13.6, -6.8, 0, 6.8, 13.6)):
        n = (2, 2, 2, 3, 2)[i]
        tb([(u, 46.5, 0.13), (u, 46.5 - n * 10, 0.13)], 0.02, m["corda"], 4)
        for k in range(n):
            h = 40.5 - k * 9.6 - (i % 2) * 1.2
            mat = m["peixe"] if (i + k) % 2 else m["peixe_seco"]
            el(u, h, 5.0, 8.2, mat, 0.14, 0.1, "peixe", r.uniform(-0.1, 0.1))
            cx(u, h - 4.6, 4.4, 1.8, mat, 0.11, 0.05, nome="rabo")
            el(u - 0.6, h + 2.4, 1.2, 1.2, m["tinta"], 0.19, 0.03, "olho")
    return ZERO


def herbs_l():
    """Maços de ervas de cabeça para baixo: talos amarrados que se abrem em pontas soltas."""
    m = mm()
    vara(-20, 20, 47, m)
    for i, (u, cor, flor) in enumerate(((-15.5, "folha", "malaquita"), (-7.8, "folha", "lotus"), (0, "junco", "acafrao"), (7.8, "malaquita", "folha"), (15.5, "folha", "vermelho_z"))):
        baixo = 27.5 + (i % 2) * 2.5
        tb([(u, 47, 0.13), (u, 41, 0.13)], 0.035, m[cor], 5, "talo")
        for k in range(5):
            x = (k - 2) * 1.5
            fim = baixo + abs(k - 2) * 1.2 + (k % 2) * 1.2
            tb([(u + x * 0.2, 42.5, 0.13), (u + x * 0.7, 37, 0.14 + (k % 2) * 0.04), (u + x, fim, 0.13)], 0.034, m[cor], 5, "ramo")
            el(u + x, fim, 1.9, 3.0, m[flor], 0.15 + (k % 2) * 0.04, 0.1, "flor")
        tb([(u, 42.8, 0.13), (u, 41.2, 0.13)], 0.075, m["corda"], 8, "laco")
    return ZERO


def seal_tags_l():
    """Etiquetas de barro com selo, penduradas em cordões de alturas diferentes."""
    m = mm()
    vara(-18, 18, 46.5, m)
    for i, (u, h) in enumerate(((-14.5, 24), (-8.5, 30), (-2.8, 23), (3, 31), (8.8, 25), (14.5, 33))):
        tb([(u, 46, 0.13), (u, h + 2, 0.13)], 0.025, m["corda"], 4)
        el(u, h, 6.2, 7.0, m["cobre"] if i % 2 else m["barro_claro"], 0.14, 0.13, "etiqueta")
        el(u, h - 0.3, 3.0, 3.4, m["vermelho_z"] if i % 2 else m["azul_vivo"], 0.2, 0.05, "selo")
    return ZERO


def vestment_pegs_l():
    """Vestes do templo: colar largo, pele de leopardo e túnica de linho."""
    m = mm()
    vara(-17, 17, 47, m)
    for k, (cor, r) in enumerate((("azul_vivo", 4.6), ("ouro", 3.4), ("laranja", 2.2))):
        tb([(-12.5 + r * math.sin(a * 0.35), 39.5 - r * math.cos(a * 0.35) * 0.9, 0.13 + k * 0.015) for a in range(-7, 8)], 0.05, m[cor], 6, "colar")
    tb([(-15.5, 41, 0.12), (-12.5, 46.5, 0.12), (-9.5, 41, 0.12)], 0.02, m["ouro"], 4)
    cx(-12.5, 28, 2.2, 7, m["ouro"], 0.1, 0.05, nome="contrapeso")
    cx(-1.5, 35, 10, 17, m["acafrao"], 0.09, 0.1, nome="leopardo")
    el(-1.5, 45, 6, 6, m["acafrao"], 0.17, 0.16, "cabeca")
    for s in (-1, 1):
        cx(-1.5 + s * 4.5, 26, 3, 7, m["acafrao"], 0.09, 0.09, nome="pata")
    r = random.Random(2)
    for k in range(13):
        el(-1.5 + (k % 3 - 1) * 3.2 + r.uniform(-0.5, 0.5), 28 + (k // 3) * 3.6, 1.6, 1.6, m["tinta"], 0.2, 0.03, "pinta")
    cx(-1.5, 24, 1.6, 9, m["acafrao"], 0.08, 0.07, 0.1, "cauda")
    cx(11, 33, 10.5, 25, m["linho_claro"], 0.08, 0.1, nome="tunica")
    for u in (7.8, 11, 14.2):
        cx(u, 32, 1.8, 23, m["linho_claro"], 0.1, 0.13, nome="dobra")
    cx(11, 21.2, 11, 2, m["azul_vivo"], 0.08, 0.17, nome="barra")
    cx(11, 38, 11, 1.8, m["ouro"], 0.08, 0.17, nome="faixa")
    el(11, 45.4, 7, 3.4, m["linho_claro"], 0.15, 0.16, "gola")
    return ZERO


def net_hooks_l():
    """Rede de pesca pendurada em ondas, com boias de madeira e pesos de pedra."""
    m = mm()
    vara(-19, 19, 46, m)
    def h1(u):
        return 45 - 5 * abs(math.sin((u + 19) * math.pi / 19))
    def h0(u):
        return 20 - 3.5 * math.sin((u + 19) * math.pi / 19) ** 2
    cx(0, 31, 36, 20, m["escuro"], 0.0, 0.02, nome="sombra")
    for s in (-1, 1):
        for k in range(-7, 15):
            pts = []
            for t in range(7):
                u = -19 + k * 3.8 + (t * 4.0)
                u = u if s > 0 else -u
                if -18.5 <= u <= 18.5:
                    pts.append((u, h1(u) + (h0(u) - h1(u)) * t / 6, 0.1))
            if len(pts) > 1:
                tb(pts, 0.022, m["corda"], 4, "malha")
    borda = [(-19 + k * 1.9, h0(-19 + k * 1.9), 0.13) for k in range(21)]
    tb(borda, 0.04, m["corda"], 5, "cabo")
    tb([(p[0], h1(p[0]), 0.13) for p in borda], 0.04, m["corda"], 5, "cabo")
    for k in range(5):
        u = -15.2 + k * 7.6
        el(u, h0(u) - 0.8, 3.4, 3.8, m["pedra_clara"], 0.15, 0.15, "peso")
    for u in (-9.5, 9.5):
        el(u, h1(u), 5.2, 3.6, m["laranja"], 0.16, 0.16, "boia")
    return ZERO


# ------------------------------------------------------------------ quadros e prateleiras

def _lamina(u, h, a, m, ang=0.0, d=0.07):
    """Adaga de bronze em pé, ponta para baixo."""
    c, s = math.cos(ang), math.sin(ang)
    def p(x, y):
        return u + x * c + y * s, h - x * s + y * c
    q = p(0, -a * 0.16)
    cx(q[0], q[1], 2.8, a * 0.66, m["bronze_claro"], d, 0.05, ang, "lamina")
    q = p(0, -a * 0.52)
    cx(q[0], q[1], 1.5, a * 0.12, m["bronze_claro"], d, 0.05, ang, "ponta")
    q = p(0, a * 0.2)
    cx(q[0], q[1], 5.4, 1.8, m["ouro"], d, 0.08, ang, "guarda")
    q = p(0, a * 0.34)
    cx(q[0], q[1], 2.0, a * 0.24, m["couro_escuro"], d, 0.08, ang, "cabo")
    q = p(0, a * 0.48)
    el(q[0], q[1], 3.2, 2.6, m["ouro"], d + 0.04, 0.09, "pomo")


def blades_board_r():
    """Quadro de lâminas da forja: duas adagas, um machado e uma foice."""
    m = mm()
    moldura(31, 14, 47, m["cedro_liso"], m["fundo"])
    _lamina(-10.5, 30, 24, m)
    _lamina(-4, 31.5, 19, m)
    cx(4, 29, 1.9, 24, m["cedro_z"], 0.05, 0.07, nome="cabo")
    el(6.6, 35.5, 7.5, 9.5, m["bronze_claro"], 0.1, 0.06, "machado")
    cx(3.6, 35.5, 3.4, 4, m["corda"], 0.05, 0.1, nome="amarra")
    tb([(11.5, 18.5, 0.1), (11.5, 27, 0.1)], 0.045, m["couro_escuro"], 6, "cabo")
    tb([(11.5, 27, 0.1), (13, 31.5, 0.1), (12.2, 36.5, 0.1), (9.4, 41, 0.1)], 0.055, m["bronze_claro"], 5, "foice")
    return ZERO


def khopesh_pair_r():
    """Dois khopesh cruzados sobre o quadro de cedro, com um disco de ouro no cruzamento."""
    m = mm()
    moldura(26, 12, 51, m["cedro_liso"], m["fundo"])
    for s, d in ((-1, 0.07), (1, 0.12)):
        tb([(s * -8, 16.5, d), (s * -4, 23.5, d)], 0.06, m["azul_vivo"], 6, "cabo")
        cx(s * -4, 23.8, 4.2, 1.6, m["ouro"], d - 0.03, 0.09, s * 0.5, "guarda")
        tb([(s * -4, 24, d), (s * 2.6, 34, d), (s * 7.6, 37.5, d), (s * 8.6, 42.5, d), (s * 5.4, 46.6, d), (s * 2.2, 46.2, d)], lambda t: 0.055 + 0.03 * math.sin(t * 3.1), m["bronze_claro"], 5, "lamina")
    el(0, 30, 5.4, 5.4, m["ouro"], 0.2, 0.07, "disco")
    return ZERO


def manifest_board_r():
    """Quadro com três papiros de carga, escritos em preto e vermelho."""
    m = mm()
    moldura(31, 13, 50, m["cedro_liso"], m["fundo"])
    r = random.Random(6)
    for u, h0, h1 in ((-8.6, 21, 46), (0, 18, 45), (8.6, 22, 46.5)):
        cx(u, (h0 + h1) / 2, 7.0, h1 - h0, m["papiro"], 0.045, 0.04, nome="papiro")
        for h in (h0, h1):
            tb([(u - 3.8, h, 0.1), (u + 3.8, h, 0.1)], 0.035, m["cedro"], 6, "rolo")
        h, k = h1 - 3.4, 0
        while h > h0 + 2.5:
            w = r.uniform(3.2, 5.2)
            cx(u - 2.6 + w / 2, h, w, 1.2, m["laranja"] if k % 4 == 0 else m["tinta"], 0.08, 0.012, nome="linha")
            h -= 2.9
            k += 1
    return ZERO


def recipe_scrolls_l():
    """Escaninho de seis vãos com rolos de papiro empilhados."""
    m = mm()
    moldura(31, 16, 50, m["cedro_liso"], m["sombra"], 0.2, 2.0)
    for u in (-5, 5):
        cx(u, 33, 1.6, 32, m["cedro_z"], 0.0, 0.19, nome="divisao")
    cx(0, 33, 29, 1.8, m["cedro"], 0.0, 0.2, nome="prateleira")
    for i, u in enumerate((-10, 0, 10)):
        for j, h in enumerate((18.2, 34.2)):
            n = 2 if (i + j) % 3 else 3
            for k in range(3):
                if k == 2 and n == 2:
                    continue
                uu = u + (-1.9 if k == 0 else 1.9 if k == 1 else 0)
                hh = h + 1.9 + (3.4 if k == 2 else 0)
                tb([(uu, hh, 0.02), (uu, hh, 0.2)], 0.094, m["papiro"], 10, "rolo")
                tb([(uu, hh, 0.2), (uu, hh, 0.21)], 0.04, m["vermelho_z"] if (i + k) % 2 else m["azul_vivo"], 8, "miolo")
    return ZERO


def _nicho(w, h0, h1, m):
    """Nicho de pedra com cornija pintada."""
    moldura(w, h0, h1 - 5, m["pedra_clara"], m["noite"], 0.2, 2.2)
    n = int(w / 2.4)
    cx(0, h1 - 2.6, w + 3, 5, m["ouro"], 0.0, 0.24, nome="cornija")
    for k in range(n):
        cx(-w / 2 + (k + 0.5) * w / n, h1 - 2.8, w / n * 0.62, 3.6, m[("azul_vivo", "laranja", "verde_vivo")[k % 3]], 0.0, 0.26, nome="pena")


def perfume_niche_r():
    """Nicho de perfumes com duas prateleiras de frascos."""
    m = mm()
    _nicho(25, 11, 54, m)
    cx(0, 30.5, 22, 1.8, m["pedra_clara"], 0.0, 0.2, nome="prateleira")
    for u, h, a, w, mat, t in ((-7, 31.5, 9, 6, "cobre", "ouro"), (0, 31.5, 12, 5.4, "branco", "azul_vivo"), (7, 31.5, 8.5, 6.2, "faianca", "ouro"),
                               (-7.2, 13.4, 10.5, 5.6, "branco", "laranja"), (-0.4, 13.4, 8.5, 6.4, "azul_vivo", "ouro"), (6.8, 13.4, 11.5, 5.4, "barro_claro", "verde_vivo")):
        vaso(u, h, w, a, m[mat], m, 0.13, m[t])
    return ZERO


def nefertem_r():
    """Nicho com a estátua dourada de Nefertem, a flor de lótus na cabeça e um vasinho aos pés."""
    m = mm()
    _nicho(23, 11.5, 53, m)
    cx(-0.8, 15, 11, 2.6, m["pedra_clara"], 0.02, 0.14, nome="base")
    for s in (-1, 1):
        cx(-0.8 + s * 1.5, 19, 2.2, 6, m["ouro"], 0.05, 0.06, nome="perna")
        cx(-0.8 + s * 4, 27, 1.5, 8, m["ouro"], 0.05, 0.05, s * -0.08, "braco")
    cx(-0.8, 23, 6, 4.4, m["branco"], 0.04, 0.09, nome="saiote")
    cx(-0.8, 28.4, 5.6, 6.6, m["ouro"], 0.05, 0.06, nome="tronco")
    cx(-0.8, 31.4, 6.6, 1.5, m["laranja"], 0.05, 0.07, nome="colar")
    cx(-0.8, 34.6, 5.6, 4.6, m["azul_vivo"], 0.03, 0.05, nome="peruca")
    el(-0.8, 34.6, 3.8, 4.6, m["ouro"], 0.1, 0.08, "cabeca")
    for a in (-0.5, 0, 0.5):
        cx(-0.8 + math.sin(a) * 3.4, 39.8, 1.5, 4.6, m["branco"], 0.05, 0.04, a, "petala")
    vaso(7, 12.9, 4.6, 5, m["cobre"], m, 0.14)
    tb([(7, 17.6, 0.14), (7, 21, 0.14)], 0.03, m["verde_vivo"], 5)
    el(7, 22.6, 2.8, 3.2, m["branco"], 0.14, 0.1, "botao")
    return ZERO


def shelf_molds_r():
    """Prateleira de moldes da fundição: caixa de barro, vaso com faixa azul e potes."""
    m = mm()
    cx(-3, 25.5, 42, 2.4, m["cedro"], 0.0, 0.32, nome="prateleira")
    for u in (-17, 11):
        cx(u, 22.6, 2.2, 5, m["escuro"], 0.0, 0.18, nome="mao_francesa")
    for u, a in ((-18.5, 10), (-10.5, 9)):
        cx(u, 26.7 + a / 2, 7.4, a, m["cobre"], 0.05, 0.2, nome="molde")
        cx(u, 26.7 + a / 2, 3.6, a * 0.55, m["escuro"], 0.24, 0.02, nome="cavidade")
    vaso(-1.6, 26.7, 8.6, 17, m["marfim"], m, 0.17, m["azul_vivo"])
    cx(-1.6, 34.5, 7.6, 2, m["azul_vivo"], 0.09, 0.27, nome="faixa")
    vaso(6.4, 26.7, 6.6, 9.5, m["cobre"], m, 0.17)
    vaso(13.4, 26.7, 7.6, 8.5, m["faianca"], m, 0.17, m["ouro"])
    return ZERO


def tools_board_l():
    """Painel de ferramentas: martelo, serra, cinzel, tenaz e enxó, cada uma no seu gancho."""
    m = mm()
    moldura(42, 13.5, 43.5, m["cedro_liso"], m["fundo"], 0.08, 2.0)
    cx(-15.5, 27, 1.9, 18, m["gasto"], 0.05, 0.05, nome="cabo")
    cx(-15.5, 36, 7.4, 4.4, m["ferro_claro"], 0.05, 0.13, nome="martelo")
    cx(-8, 24.5, 4.4, 15, m["bronze_claro"], 0.05, 0.03, nome="serra")
    for k in range(5):
        cx(-5.6, 19 + k * 2.8, 1.2, 1.3, m["bronze_claro"], 0.05, 0.03, 0.78, "dente")
    cx(-8, 35, 3.4, 7, m["marfim"], 0.05, 0.08, nome="punho")
    cx(-1, 23.5, 2.4, 13, m["bronze_claro"], 0.05, 0.06, nome="cinzel")
    cx(-1, 33.8, 3.4, 8, m["gasto"], 0.05, 0.1, nome="punho")
    for s in (-1, 1):
        tb([(6.6 + s * 2.6, 18, 0.1), (6.6 + s * 1.2, 30, 0.1), (6.6 - s * 1.8, 35, 0.1), (6.6, 39, 0.1)], 0.045, m["ferro_claro"], 5, "tenaz")
    cx(15, 27, 1.9, 21, m["gasto"], 0.05, 0.05, nome="cabo")
    cx(13, 37.4, 7.6, 2.6, m["bronze_claro"], 0.05, 0.12, -0.25, "enxo")
    cx(15, 35.4, 3.2, 3, m["corda"], 0.05, 0.11, nome="amarra")
    return ZERO


# ------------------------------------------------------------------ avulsos

def bow_quiver_l():
    """Aljava de couro com flechas e o arco de duas curvas, cada um no seu torno."""
    m = mm()
    tb([(-5, 15, 0.13), (-5, 38, 0.13)], lambda t: 0.11 + 0.04 * t, m["couro"], 10, "aljava")
    for h in (17, 27, 36.5):
        tb([(-5, h, 0.13), (-5, h + 1.8, 0.13)], 0.155, m["ouro"], 10, "aro")
    for k, u in enumerate((-7.4, -5.6, -3.8, -2.4)):
        tb([(u, 37, 0.13), (u - 0.4 + k * 0.2, 44, 0.13)], 0.022, m["gasto"], 4, "flecha")
        cx(u - 0.4 + k * 0.2, 44.4, 1.9, 4.6, m["branco"] if k % 2 else m["vermelho_z"], 0.1, 0.06, nome="pena")
    tb([(-8, 36, 0.16), (-10, 30, 0.2), (-8, 20, 0.16)], 0.03, m["couro_escuro"], 5, "alca")
    tb([(5, 48, 0.1), (8.5, 45, 0.1), (11.6, 38, 0.1), (10.4, 31, 0.1), (11.6, 24, 0.1), (8.5, 17, 0.1), (5, 14, 0.1)], lambda t: 0.035 + 0.04 * math.sin(t * math.pi), m["cedro_liso"], 6, "arco")
    tb([(10.4, 28.6, 0.1), (10.4, 33.4, 0.1)], 0.085, m["azul_vivo"], 8, "punho")
    tb([(5, 48, 0.1), (5, 14, 0.1)], 0.016, m["branco"], 4, "corda")
    cx(8.6, 44.4, 3.4, 2, m["escuro"], 0.0, 0.16, nome="torno")
    return ZERO


def cubit_rods_r():
    """Duas réguas de côvado em ganchos e a corda de medir com nós."""
    m = mm()
    for h, mat in ((42.5, "cedro"), (36, "marfim")):
        cx(-4.5, h, 24, 3.2, m[mat], 0.05, 0.07, nome="covado")
        for k in range(7):
            cx(-15 + k * 3.5, h + 0.4, 0.9, 2.4, m["ouro"] if mat == "cedro" else m["tinta"], 0.115, 0.012, nome="marca")
    for u in (-12, 3):
        cx(u, 39, 1.8, 12, m["escuro"], 0.0, 0.05, nome="gancho")
    for k in range(3):
        B.anel((5.0 - k * 1.1) * U, (-0.1 - k * 0.02, -11.5 * U, 30 * H), (0, math.pi / 2, 0), m["corda"], "corda", esp=0.045, seg=18)
    tb([(11.5, 25, 0.12), (12.4, 21, 0.12), (11.6, 16.5, 0.12)], 0.04, m["corda"], 5)
    for h in (22.5, 18):
        el(12, h, 2.6, 2.4, m["laranja"], 0.13, 0.12, "no")
    cx(11.5, 36, 2, 4, m["escuro"], 0.0, 0.14, nome="torno")
    return ZERO


def flap_l():
    """Janela da tenda: lona enrolada em cima e a paisagem com palmeira lá fora."""
    m = mm()
    cx(0, 44, 14, 20, m["ceu"], 0.0, 0.015, nome="ceu")
    cx(0, 37, 14, 6, m["duna"], 0.0, 0.02, nome="duna")
    cx(-1.5, 42, 1.3, 8, m["palmeira"], 0.015, 0.012, 0.08, "tronco")
    for a in (-1.25, -0.7, 0.7, 1.25):
        cx(-1.4 + math.sin(a) * 2.8, 46.4 + math.cos(a) * 1.2, 1.3, 5.4, m["palmeira"], 0.015, 0.012, a, "palma")
    for s in (-1, 1):
        cx(s * 7.8, 44, 1.8, 22, m["cedro_z"], 0.0, 0.05, nome="umbral")
    cx(0, 33.6, 17.4, 2, m["cedro"], 0.0, 0.08, nome="peitoril")
    tb([(-9, 56.4, 0.07), (9, 56.4, 0.07)], 0.085, m["vermelho_z"], 10, "lona")
    cx(0, 53.6, 16.6, 2.6, m["laranja"], 0.02, 0.05, nome="aba")
    for u in (-5, 5):
        cx(u, 55, 1.4, 6, m["marfim"], 0.0, 0.165, nome="amarra")
    return ZERO


def kilim_r():
    """Tapete de parede: losangos azuis e claros em faixas vermelhas e ocres, com franja."""
    m = mm()
    vara(-20, 20, 54, m, 0.1)
    cx(0, 32.5, 34, 40, m["vermelho_z"], 0.04, 0.05, nome="pano")
    for h in (50.8, 32.5, 14.2):
        cx(0, h, 34, 3.4, m["acafrao"], 0.04, 0.06, nome="faixa")
    for h in (47.6, 35.6, 29.4, 17.4):
        cx(0, h, 34, 1.3, m["branco"], 0.04, 0.065, nome="fio")
    for h in (41.6, 23.4):
        for k in range(4):
            u = -12.6 + k * 8.4
            for lado, mat, e in ((7.0, "azul_vivo", 0.06), (4.6, "branco", 0.07), (2.3, "laranja", 0.08)):
                V.box((e, lado * U * 0.72, lado * U * 0.86), (-(0.04 + e / 2), -u * U, h * H), m[mat], "losango", (math.pi / 4, 0, 0))
    for k in range(12):
        cx(-15.8 + k * 2.87, 10.2, 1.5, 4.6, m["branco"] if k % 2 else m["azul_vivo"], 0.04, 0.06, nome="franja")
    return ZERO


def patrol_map_r():
    """Mapa das rondas: papiro com o rio, as casas, o círculo vermelho e a rota tracejada."""
    m = mm()
    cx(0, 32.8, 26, 28, m["papiro"], 0.02, 0.04, nome="papiro")
    for h in (18.6, 47):
        tb([(-14, h, 0.07), (14, h, 0.07)], 0.05, m["cedro"], 7, "rolo")
    tb([(-12.5, 30, 0.06), (-6, 27, 0.06), (0, 24.5, 0.06), (6, 24, 0.06), (12.5, 20.5, 0.06)], 0.06, m["azul_vivo"], 5, "rio")
    for u, h, w in ((-9, 41, 3.6), (-4, 37, 3), (-8.5, 34.5, 2.6), (0.5, 42, 3), (9.6, 28, 3)):
        cx(u, h, w, 2.6, m["cobre"], 0.055, 0.03, nome="casa")
    B.anel(4.4 * U, (-0.065, -6.4 * U, 37 * H), (0, math.pi / 2, 0), m["vermelho_z"], "circulo", esp=0.035, seg=18)
    cx(6.4, 37, 3, 3, m["tinta"], 0.055, 0.03, nome="torre")
    for k in range(5):
        cx(-6 + k * 2.4, 31.4 + k * 0.7, 1.4, 1.1, m["vermelho_z"], 0.055, 0.02, nome="traco")
    for u in (-11.4, 11.4):
        el(u, 44.4, 2.2, 2.2, m["ouro"], 0.08, 0.06, "prego")
    return ZERO


def route_hide_r():
    """Couro esticado por quatro cordas, com a rota das caravanas pintada."""
    m = mm()
    cantos = [(-9.5, 42), (4, 45.5), (10.5, 38), (9.5, 20), (-1, 16.5), (-10, 24)]
    cx(0, 31, 18, 21, m["couro"], 0.03, 0.05, nome="couro")
    cx(-2, 41, 12, 6, m["couro"], 0.03, 0.05, -0.1, "couro")
    cx(1.6, 20.5, 12, 6, m["couro"], 0.03, 0.05, -0.1, "couro")
    cx(0, 31, 14, 17, m["acafrao"], 0.03, 0.06, nome="couro_claro")
    for (u, h), (pu, ph) in zip((cantos[0], cantos[2], cantos[3], cantos[5]), ((-16, 48), (16, 45), (16, 14), (-16, 17))):
        cx(u * 0.92, h, 6, 6, m["couro"], 0.03, 0.05, 0.78, "ponta")
        tb([(u, h, 0.08), (pu, ph, 0.04)], 0.028, m["corda"], 4)
        el(pu, ph, 2.8, 2.8, m["escuro"], 0.05, 0.1, "estaca")
    tb([(-5.6, 38, 0.1), (-3.4, 33, 0.1), (-4.4, 28, 0.1), (-1, 23.6, 0.1)], 0.045, m["azul_vivo"], 5, "rio")
    tb([(-1.4, 36.5, 0.1), (2, 33, 0.1), (1.4, 28.6, 0.1), (5, 25, 0.1)], 0.028, m["tinta"], 4, "rota")
    cx(3.4, 36.4, 3.6, 3.6, m["laranja"], 0.09, 0.02, 0.78, "piramide")
    cx(5, 24.4, 3, 2.6, m["verde_vivo"], 0.09, 0.02, nome="oasis")
    return ZERO


def salt_tools_r():
    """Pá, rodo e peneira de salineiro encostados na parede."""
    m = mm()
    tb([(-10.5, 27, 0.06), (-10.5, 47.5, 0.06)], 0.034, m["gasto"], 6, "cabo")
    cx(-10.5, 23.4, 7, 9, m["cedro_liso"], 0.03, 0.05, nome="pa")
    cx(-10.5, 18.6, 7, 2, m["branco"], 0.03, 0.07, nome="sal")
    tb([(-0.5, 20, 0.06), (-0.5, 44, 0.06)], 0.034, m["gasto"], 6, "cabo")
    cx(-0.5, 20.4, 9, 2.2, m["cedro_liso"], 0.03, 0.06, nome="rodo")
    for k in range(5):
        cx(-4.1 + k * 1.8, 18.2, 0.9, 2.8, m["gasto"], 0.03, 0.05, nome="dente")
    c = (12, 27)
    tb([(c[0], c[1], 0.02), (c[0], c[1], 0.04)], 5.6 * U, m["branco"], 20, "tela")
    for k in (-1, 0, 1):
        a = math.sqrt(31 - (k * 2.8) ** 2) * 1.75
        cx(c[0] + k * 2.8, c[1], 0.9, a * 0.8, m["vime_escuro"], 0.04, 0.012, nome="fio")
        cx(c[0], c[1] + k * 2.4, a, 0.9, m["vime_escuro"], 0.04, 0.012, nome="fio")
    B.anel(5.7 * U, (-0.05, -c[0] * U, c[1] * H), (0, math.pi / 2, 0), m["cedro_liso"], "aro", esp=0.04, seg=22)
    tb([(12, 32, 0.06), (12, 38, 0.04)], 0.03, m["corda"], 5)
    for u, h in ((-10.5, 45), (-0.5, 41.5), (12, 38)):
        cx(u, h, 2.2, 1.6, m["escuro"], 0.0, 0.1, nome="torno")
    return ZERO


def tack_l():
    """Arreio das caravanas: rolo de corda e cabresto vermelho com guizos e borlas."""
    m = mm()
    for k in range(2):
        B.anel((6.0 - k * 2.3) * U, (-0.08, 9 * U, 32 * H), (0, math.pi / 2, 0), m["corda"] if k == 0 else m["junco"], "corda", esp=0.045, seg=20)
    tb([(-9.5, 26, 0.09), (-10.4, 21, 0.09), (-9.8, 17.5, 0.09)], 0.04, m["corda"], 5)
    cx(-9, 39.6, 2.2, 4, m["escuro"], 0.0, 0.1, nome="torno")
    pts = [(7 + 5.4 * math.sin(a), 38 + 7.4 * math.cos(a), 0.08) for a in [k * math.pi / 8 for k in range(17)]]
    tb(pts, 0.042, m["laranja"], 6, "cabresto")
    tb([(2, 35.6, 0.09), (12, 35.6, 0.09)], 0.04, m["vermelho_z"], 6, "testeira")
    for u in (2, 7, 12):
        el(u, 35.4, 2.2, 2.4, m["ouro"], 0.12, 0.07, "guizo")
    for u, cor in ((3.6, "azul_vivo"), (7, "branco"), (10.4, "azul_vivo")):
        tb([(u, 31 if u != 7 else 30.4, 0.08), (u, 22, 0.08)], lambda t: 0.028 + 0.03 * t, m[cor], 6, "borla")
    cx(7, 47, 2.2, 3.4, m["escuro"], 0.0, 0.1, nome="torno")
    return ZERO


def tariff_tablet_l():
    """Tábua de tarifas em pedra, de topo redondo, com o disco e as linhas gravadas."""
    m = mm()
    cx(0, 33.5, 14, 19, m["pedra"], 0.0, 0.12, nome="estela")
    V.tube("topo", [(0.0, 0.0, 43 * H), (-0.12, 0.0, 43 * H)], 7 * U, m["pedra"], 24)
    cx(0, 25, 15.4, 2.6, m["pedra_clara"], 0.0, 0.17, nome="base")
    cx(0, 34, 10.4, 14.6, m["noite"], 0.11, 0.015, nome="campo")
    el(0, 45, 4.2, 4.2, m["ouro"], 0.13, 0.05, "disco")
    for s in (-1, 1):
        cx(s * 3.6, 45, 3.4, 1.4, m["azul_vivo"], 0.11, 0.03, s * 0.2, "asa")
    r = random.Random(3)
    for k in range(5):
        w = r.uniform(5, 8.4)
        cx(-4.2 + w / 2, 39.4 - k * 2.7, w, 1.2, m["ouro"] if k == 0 else m["marfim"], 0.125, 0.012, nome="linha")
    return ZERO


def window():
    """Janela de pedra com treliça fina e a luz do dia; vão de 35 a 51 px, como a luz do jogo espera."""
    m = mm()
    cx(0, 43, 13, 17, m["luz"], 0.0, 0.02, nome="luz")
    for u in (-1, 1):
        cx(u * 7.8, 43, 3.0, 20, m["pedra_clara"], 0.0, 0.07, nome="umbral")
    cx(0, 52.6, 18.6, 2.8, m["pedra_clara"], 0.0, 0.08, nome="verga")
    cx(0, 54.6, 19.6, 1.6, m["pinta_azul"], 0.0, 0.09, nome="friso")
    cx(0, 33, 19.8, 3.2, m["pedra_clara"], 0.0, 0.12, nome="peitoril")
    for u in (-2.6, 1.8):
        cx(u, 43, 0.95, 17, m["couro_escuro"], 0.02, 0.012, nome="grade")
    for h in (40, 46):
        cx(0, h, 13, 0.95, m["couro_escuro"], 0.02, 0.012, nome="grade")
    return ZERO


# ------------------------------------------------------------------ relevos pintados

def djed_relief_r():
    """Pilar djed dourado sobre azul-noite, com dois cetros."""
    m = mm()
    moldura(23, 12.5, 49.5, m["cedro_liso"], m["noite"], 0.05, 1.8)
    cx(0, 17, 9, 2.2, m["ouro"], 0.02, 0.03, nome="pe")
    cx(0, 26, 4, 17, m["ouro"], 0.02, 0.025, nome="pilar")
    for k in range(4):
        cx(0, 35 + k * 3.2, 9.4, 1.5, m["ouro"], 0.02, 0.035, nome="travessa")
        cx(0, 36.6 + k * 3.2, 3.4, 1.7, m["laranja"], 0.02, 0.025, nome="entre")
    for s in (-1, 1):
        cx(s * 7.4, 28, 1.1, 22, m["faianca"], 0.02, 0.02, nome="cetro")
        cx(s * 6.9, 39.4, 2.8, 1.5, m["faianca"], 0.02, 0.02, s * 0.4, "cabeca")
    return ZERO


def ptah_relief_r():
    """Ptah envolto em linho, barrete azul e o cetro was dourado, diante do altar."""
    m = mm()
    painel(29, 12, 51, m)
    cx(-6, 25.5, 7.4, 20, m["branco"], 0.05, 0.05, nome="mortalha")
    cx(-6, 16, 11, 1.8, m["laranja"], 0.05, 0.05, nome="pedestal")
    cx(-6, 35, 8.4, 3, m["ouro"], 0.05, 0.065, nome="colar")
    el(-5.4, 39.8, 5.6, 6.2, m["verde_vivo"], 0.08, 0.07, "rosto")
    el(-6.2, 41.6, 6.2, 5.4, m["azul_vivo"], 0.08, 0.08, "barrete")
    cx(-2.6, 36, 1.1, 3.6, m["tinta"], 0.05, 0.05, nome="barba")
    cx(-1.8, 30, 4.6, 2, m["verde_vivo"], 0.05, 0.07, nome="maos")
    cx(0.8, 29, 1.5, 26, m["ouro"], 0.05, 0.05, nome="cetro")
    cx(1.6, 42, 4.4, 1.9, m["ouro"], 0.05, 0.06, 0.4, "cetro_topo")
    cx(8, 20, 7, 8, m["cobre"], 0.05, 0.05, nome="altar")
    cx(8, 24.6, 9, 1.8, m["ouro"], 0.05, 0.06, nome="tampo")
    el(6.6, 27, 3.6, 3.4, m["laranja"], 0.09, 0.06, "oferenda")
    el(9.8, 27, 3, 3.4, m["verde_vivo"], 0.09, 0.06, "oferenda")
    for k in range(4):
        cx(8, 44.5 - k * 3.4, (6, 4.4, 5.4, 3.6)[k], 1.5, m[("azul_vivo", "tinta", "laranja", "tinta")[k]], 0.05, 0.02, nome="glifo")
    return ZERO


def thoth_relief_l():
    """Thoth de perfil, cabeça de íbis com o bico curvo, disco da lua e a paleta de escriba."""
    m = mm()
    painel(23, 13, 52, m)
    z, e = 0.05, 0.012
    for u, a in ((-3, 0.0), (1.4, 0.0)):
        cx(u, 20.6, 2.2, 8, m["pele"], z, e, a, "perna")
        cx(u + 1, 16.8, 3.8, 1.5, m["pele"], z, e, nome="pe")
    cx(-0.8, 26.4, 7, 5.6, m["branco"], z, e * 1.6, nome="saiote")
    cx(-0.8, 29.4, 6.4, 1.3, m["ouro"], z, e * 2, nome="cinto")
    cx(-0.8, 33, 5.6, 6.2, m["pele"], z, e * 1.4, nome="tronco")
    cx(-0.8, 35.6, 6.6, 1.7, m["azul_vivo"], z, e * 2, nome="colar")
    cx(4, 32.6, 6, 1.7, m["pele"], z, e * 1.5, -0.35, "braco")
    cx(-4.6, 31.6, 1.7, 7, m["pele"], z, e, 0.1, "braco")
    cx(-1.2, 39.8, 4.2, 6, m["tinta"], z, e * 1.5, nome="cabeca")
    cx(2.0, 40.4, 3.4, 1.5, m["tinta"], z, e * 1.5, 0.25, "bico")
    cx(4.4, 38.6, 3.2, 1.4, m["tinta"], z, e * 1.5, 0.9, "bico")
    cx(-0.4, 40.6, 1.1, 1.1, m["ouro"], z, e * 2.4, nome="olho")
    cx(-1, 45, 6, 2.4, m["ouro"], z, e * 1.5, nome="lua")
    cx(7.4, 35.4, 2.2, 7, m["laranja"], z, e * 1.5, nome="paleta")
    return ZERO


def ship_relief_r():
    """O barco solar: casco curvo, vela com o disco e as ondas."""
    m = mm()
    painel(35, 13.5, 47, m)
    tb([(-13.6, 30.5, 0.08), (-10, 25.6, 0.08), (-4, 23.6, 0.08), (4, 23.6, 0.08), (10, 25.6, 0.08), (13.6, 31, 0.08)], lambda t: 0.05 + 0.08 * math.sin(t * math.pi), m["cobre"], 6, "casco")
    for s in (-1, 1):
        el(s * 13.8, 32, 3.2, 3.6, m["ouro"], 0.1, 0.07, "proa")
    cx(0, 33.4, 1.4, 17, m["couro_escuro"], 0.05, 0.05, nome="mastro")
    cx(0, 36.4, 15, 8.4, m["branco"], 0.06, 0.05, nome="vela")
    for h in (40.8, 31.8):
        cx(0, h, 16.6, 1.3, m["couro_escuro"], 0.06, 0.065, nome="verga")
    el(0, 36.4, 5.6, 5.6, m["laranja"], 0.12, 0.05, "disco")
    cx(8.6, 28.6, 4.6, 4.2, m["ouro"], 0.05, 0.06, nome="cabine")
    for j, h in enumerate((19.6, 17.2)):
        for k in range(8):
            cx(-12.4 + k * 3.6 + j * 1.6, h + (k % 2) * 0.8, 2.9, 1.3, m["azul_vivo"], 0.05, 0.03, nome="onda")
    return ZERO


def weighing_scene_r():
    """A pesagem do coração: a balança de ouro entre Anúbis e o morto, com o coração e a pluma."""
    m = mm()
    painel(35, 11.5, 48, m)
    z, e = 0.05, 0.012
    for u, lado, corpo, pano in ((-11.4, 1, "tinta", "laranja"), (11.4, -1, "pele", "branco")):
        for d in (-1.6, 1.4):
            cx(u + d * lado, 18.6, 1.8, 7, m[corpo], z, e, nome="perna")
        cx(u, 23.6, 5.6, 4.8, m[pano], z, e * 1.6, nome="saiote")
        cx(u, 29, 4.8, 6, m[corpo], z, e * 1.4, nome="tronco")
        cx(u, 31.4, 5.6, 1.4, m["ouro"], z, e * 2, nome="colar")
        cx(u + lado * 3.4, 28, 3.4, 1.5, m[corpo], z, e * 1.5, -lado * 0.4, "braco")
        cx(u, 34.6, 3.8, 4.4, m[corpo], z, e * 1.5, nome="cabeca")
    cx(-8.4, 34, 3, 1.6, m["tinta"], z, e * 1.5, nome="focinho")
    for d in (-1.3, 0.9):
        cx(-11.4 + d, 38, 1.1, 3, m["tinta"], z, e * 1.5, nome="orelha")
    cx(12.2, 35, 3.4, 5, m["azul_vivo"], z, e * 2, nome="peruca")
    cx(0, 26, 1.5, 19, m["ouro"], z, e * 1.5, nome="coluna")
    cx(0, 16.6, 6, 1.7, m["ouro"], z, e * 2, nome="pe")
    cx(0, 35.6, 12, 1.5, m["ouro"], z, e * 2.4, nome="travessao")
    cx(0, 38.4, 3, 3, m["laranja"], z, e * 1.5, 0.785, "sol")
    for s in (-1, 1):
        cx(s * 5.2, 31.6, 0.8, 7, m["couro_escuro"], z, e, nome="fio")
        cx(s * 5.2, 27.6, 4.6, 1.4, m["ouro"], z, e * 2, nome="prato")
    cx(-5.2, 29.6, 2.4, 2.6, m["vermelho_z"], z, e * 3, nome="coracao")
    cx(5.2, 30.4, 1.5, 4.4, m["branco"], z, e * 3, nome="pluma")
    return ZERO


PECAS = {f.__name__: f for f in (
    amulet_strings_l, blades_board_r, bow_quiver_l, cloak_pegs_l, cubit_rods_r, djed_relief_r, dried_fish_l, flap_l,
    herbs_l, khopesh_pair_r, kilim_r, manifest_board_r, nefertem_r, net_hooks_l, patrol_map_r, perfume_niche_r,
    ptah_relief_r, recipe_scrolls_l, route_hide_r, salt_tools_r, seal_tags_l, shelf_molds_r, ship_relief_r, tack_l,
    tariff_tablet_l, thoth_relief_l, tools_board_l, vestment_pegs_l, weighing_scene_r, window)}


if __name__ == "__main__":
    V.PECAS.clear()
    V.PECAS.update(PECAS)
    if not any(a.startswith("--v=") for a in sys.argv):
        sys.argv.append("--v=03")
    V.main()
