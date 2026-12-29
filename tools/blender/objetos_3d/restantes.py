"""Peças que ainda estavam no modelo antigo (revisão de 28/12/2026): braseiros, lugar das Adagas do Reverso, casa do sal,
templetes, arcos, escada, muros em ruína e as peças da Ilha do Bennu. Mesmos eixos, escala e materiais de bairros.py:
pivô no canto da frente da base, faces à vista -X (embaixo à esquerda) e -Y (embaixo à direita).

Uso: blender --background --factory-startup --python tools/blender/objetos_3d/restantes.py -- [nomes]
Saída: qa/objetos_3d/bairros_v1/<nome>.png e .json.
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bairros as B  # noqa: E402

M, T = B.M, B.T
box, tube, elipse, lathe = B.box, B.tube, B.elipse, B.lathe
SMALL, MID, LARGE, PORTAL, HOUSE = B.SMALL, B.MID, B.LARGE, B.PORTAL, B.HOUSE
ZERO = (0.0, 0.0)


def mm():
    m = B.farol_mats()
    m.update({
        "fogo": T.liso("fogo_r1", (1.0, 0.42, 0.07), 0.9, 2.0),
        "fogo_claro": T.liso("fogo_claro_r1", (1.0, 0.80, 0.34), 0.95, 2.0),
        "carvao": T.liso("carvao_r1", (0.05, 0.045, 0.05), 0.7, 5.0),
        "arenito": T.blocos("arenito_r1", (0.40, 0.31, 0.19), block=(0.55, 0.30), mortar=0.03, joint=0.3),
        "arenito_liso": T.liso("arenito_liso_r1", (0.47, 0.37, 0.23), 0.86, 3.0),
        "calc_velho": T.blocos("calc_velho_r1", (0.29, 0.27, 0.20), block=(0.5, 0.3), mortar=0.045, joint=0.36),
        "calc_velho_liso": T.liso("calc_velho_liso_r1", (0.355, 0.33, 0.25), 0.84, 3.0),
        "musgo": T.liso("musgo_r1", (0.17, 0.26, 0.10), 0.75, 5.0),
        "basalto": T.liso("basalto_r1", (0.075, 0.08, 0.11), 0.75, 3.0),
        "basalto_claro": T.liso("basalto_claro_r1", (0.14, 0.15, 0.20), 0.8, 3.0),
        "ouro": T.liso("ouro_r1", (0.80, 0.55, 0.16), 0.85, 4.0),
        "jade": T.liso("jade_r1", (0.16, 0.55, 0.46), 0.85, 4.0),
        "jade_claro": T.liso("jade_claro_r1", (0.42, 0.82, 0.70), 0.9, 4.0),
        "roxo": T.tecido("veu_roxo_r1", (0.21, 0.13, 0.32), stripe=(0.36, 0.24, 0.48), period=0.3, stripe_width=0.2, folds=0.45),
        "bronze_v": T.bronze("bronze_velho_r1", (0.36, 0.21, 0.08), (0.14, 0.36, 0.30)),
        "sal": T.liso("sal_r1", (0.86, 0.82, 0.70), 0.93, 3.0),
        "cal": T.reboco("cal_sal_r1", (0.68, 0.63, 0.51), (0.42, 0.28, 0.17)),
        "peixe": T.liso("peixe_r1", (0.34, 0.19, 0.10), 0.8, 4.0),
        "rocha": T.liso("rocha_r1", (0.21, 0.24, 0.24), 0.72, 2.2),
        "rocha_clara": T.liso("rocha_clara_r1", (0.27, 0.28, 0.24), 0.78, 2.2),
        "cedro": T.madeira("cedro_r1", (0.36, 0.20, 0.09), along="z", across="y"),
        "toldo_sal": T.tecido("toldo_sal_r1", (0.62, 0.55, 0.40), stripe=(0.10, 0.30, 0.36), along="y", period=0.36, stripe_width=0.4, folds=0.2),
    })
    return m


def chama(m, x, y, z, s=1.0, quadro=0):
    """Fogo cheio: língua grande torcida, duas pequenas dos lados e o miolo claro à frente."""
    d = (0.03, -0.055, 0.075)[quadro % 3] * s
    alt = (1.0, 0.86, 1.12)[quadro % 3]
    for (dx, dy, h, r) in ((0, 0, 0.62 * alt, 0.2), (-0.13, 0.08, 0.34 / alt, 0.11), (0.11, -0.11, 0.40 * alt, 0.12)):
        tube("chama", [(x + dx * s, y + dy * s, z), (x + dx * s, y + dy * s, z + h * 0.3 * s),
            (x + dx * s + d, y + dy * s - d, z + h * 0.65 * s), (x + dx * s - d, y + dy * s + d, z + h * s)],
            lambda t, r=r: r * s * (0.8 + 0.45 * math.sin(t * 3.0)) * (1 - t) + 0.012, m["fogo"], 9)
    for (dx, dy, h, r) in ((-0.10 + d * 0.5, -0.10, 0.34 * alt, 0.12), (0.02, -0.17, 0.2 / alt, 0.07)):
        tube("miolo", [(x + dx * s, y + dy * s, z + 0.02), (x + dx * s, y + dy * s, z + h * 0.5 * s), (x + dx * s * 0.6, y + dy * s * 0.6, z + h * s)],
            lambda t, r=r: r * s * (1 - t) + 0.01, m["fogo_claro"], 8)


def brasas(m, x, y, z, r, acesa=True, seed=1):
    rnd = random.Random(seed)
    M.cylinder(r, 0.03, z - 0.02, m["carvao"], 16, at=(x, y), name="cinza")
    for k in range(12):
        a, q = k * 2.4, r * math.sqrt((k + 0.5) / 12) * 0.92
        elipse((0.075, 0.07, 0.05), (x + math.cos(a) * q, y + math.sin(a) * q, z + 0.02 + rnd.random() * 0.03),
            m["brasa_clara"] if acesa and k % 3 == 0 else m["brasa"] if acesa and k % 3 == 1 else m["carvao"], "brasa")


def bacia(m, x, y, z, r, h, mat="bronze_v"):
    """Bacia de bronze com bojo, borda virada e friso dourado."""
    lathe([(r, z + h), (r * 1.06, z + h - 0.03), (r * 0.98, z + h * 0.72), (r * 0.72, z + h * 0.28), (r * 0.42, z)], (x, y), m[mat], "bacia", 20)
    B.anel(r * 1.02, (x, y, z + h), (0, 0, 0), m["ouro"], "borda", esp=0.035, seg=22)


# ---------------------------------------------------------------- braseiros

def braseiro_pedra(quadro=0):
    """Santuário, trilhas e portões: plinto de arenito em degraus, garganta com friso azul e bacia de bronze larga."""
    m = mm()
    c = 0.52
    M.solid(box((1.04, 1.04, 0.14), (c, c, 0.07), m["arenito_liso"], "degrau"))
    M.battered((0.8, 0.8, 0.62), 0.14, m["arenito"], 0.05, at=(c, c), name="plinto")
    for ax in (0, 1):
        for k in range(3):
            p = c + (k - 1) * 0.22
            at = (c - 0.39, p, 0.42) if ax == 0 else (p, c - 0.39, 0.42)
            box((0.03, 0.11, 0.28) if ax == 0 else (0.11, 0.03, 0.28), at, m["pinta_azul"] if k != 1 else m["pinta_ocre"], "junco")
    box((0.94, 0.94, 0.07), (c, c, 0.79), m["pinta_azul"], "friso")
    box((1.0, 1.0, 0.1), (c, c, 0.87), m["arenito_liso"], "cornija")
    bacia(m, c, c, 0.92, 0.42, 0.26)
    brasas(m, c, c, 1.15, 0.36)
    chama(m, c, c, 1.12, 1.12, quadro)
    return ZERO


def braseiro_cais(quadro=0):
    """Cais e embarcadouros: cesto de ferro num poste de cedro com pés em cruz, corda, e uma talha de óleo ao lado."""
    m = mm()
    c = 0.46
    for (dx, dy) in ((0.9, 0.16), (0.16, 0.9)):
        box((dx, dy, 0.13), (c, c, 0.07), m["cedro"], "pe")
    M.solid(box((0.2, 0.2, 1.0), (c, c, 0.55), m["cedro"], "poste"))
    for (dx, dy) in ((-0.36, 0), (0.36, 0), (0, -0.36), (0, 0.36)):
        tube("escora", [(c + dx, c + dy, 0.12), (c + dx * 0.2, c + dy * 0.2, 0.55)], 0.045, m["cedro"], 5)
    for z in (0.62, 0.68, 0.74):
        B.anel(0.135, (c, c, z), (0, 0, 0), m["rope"], "corda", esp=0.035, seg=12)
    M.cylinder(0.2, 0.05, 1.03, m["bronze_v"], 14, at=(c, c), name="prato")
    for k in range(10):
        a = k * math.pi / 5
        tube("grade", [(c + math.cos(a) * 0.17, c + math.sin(a) * 0.2, 1.06), (c + math.cos(a) * 0.42, c + math.sin(a) * 0.42, 1.46)], 0.026, m["bronze_v"], 5)
    for (r, z) in ((0.31, 1.24), (0.425, 1.46)):
        B.anel(r, (c, c, z), (0, 0, 0), m["bronze_v"], "aro", esp=0.035, seg=20)
    lathe([(0.36, 1.38), (0.31, 1.24), (0.18, 1.09)], (c, c), m["brasa"], "miolo", 14)
    brasas(m, c, c, 1.4, 0.36)
    chama(m, c, c, 1.36, 1.15, quadro)
    B.anfora((0.0, 0.12), 0.0, m, 0.55)
    return ZERO


def braseiro_ruina(quadro=0):
    """Ilhas, cisterna, claustro e galerias: tambor de coluna quebrada com musgo, bacia verde de azinhavre."""
    m = mm()
    c = 0.5
    M.solid(box((1.0, 1.0, 0.12), (c, c, 0.06), m["calc_velho_liso"], "laje", (0, 0, 0.06)))
    lathe([(0.36, 0.8), (0.4, 0.74), (0.37, 0.46), (0.41, 0.43), (0.4, 0.12)], (c, c), m["calc_velho_liso"], "tambor", 20)
    for k in range(12):
        a = k * math.pi / 6
        tube("canelura", [(c + math.cos(a) * 0.4, c + math.sin(a) * 0.4, 0.16), (c + math.cos(a) * 0.385, c + math.sin(a) * 0.385, 0.72)], 0.018, m["calc_velho"], 4)
    B.anel(0.41, (c, c, 0.44), (0, 0, 0), m["pinta_azul"], "faixa", esp=0.04, seg=22)
    for (x, y, z, s) in ((0.14, 0.3, 0.16, 0.13), (0.3, 0.12, 0.14, 0.12), (0.2, 0.2, 0.3, 0.09), (0.75, 0.08, 0.14, 0.1), (0.13, 0.62, 0.66, 0.08)):
        elipse((s, s, s * 0.6), (x, y, z), m["musgo"], "musgo")
    box((0.28, 0.22, 0.18), (-0.02, 0.86, 0.09), m["calc_velho_liso"], "caco", (0.2, 0.1, 0.6))
    bacia(m, c, c, 0.8, 0.42, 0.24)
    brasas(m, c, c, 1.01, 0.36)
    chama(m, c, c, 0.98, 1.05, quadro)
    return ZERO


def braseiro_casa(quadro=0):
    """Dentro das casas: bacia baixa de cobre em três pés de leão, brasa viva e fogo pequeno."""
    m = mm()
    c = 0.36
    for k in range(3):
        a = k * 2 * math.pi / 3 + math.pi * 1.25
        p = [(c + math.cos(a) * q, c + math.sin(a) * q, z) for (q, z) in ((0.36, 0.03), (0.30, 0.14), (0.33, 0.3), (0.26, 0.42))]
        tube("perna", p, 0.045, m["ouro"], 6)
        elipse((0.075, 0.06, 0.045), p[0], m["ouro"], "pata")
    B.anel(0.24, (c, c, 0.17), (0, 0, 0), m["bronze_v"], "travessa", esp=0.03, seg=18)
    bacia(m, c, c, 0.36, 0.38, 0.24)
    brasas(m, c, c, 0.57, 0.32)
    chama(m, c, c, 0.55, 0.72, quadro)
    return ZERO


def bennu_braseiro(aceso=True, quadro=0):
    """As três chamas do Bennu: coluna de papiro pintada, disco solar com a garça em ouro e taça de lótus."""
    m = mm()
    c = 0.46
    M.solid(M.cylinder(0.46, 0.12, 0.0, m["calcario_liso"], 20, at=(c, c), name="base"))
    M.cylinder(0.36, 0.08, 0.12, m["pinta_azul"], 20, at=(c, c), name="base2")
    lathe([(0.2, 0.98), (0.24, 0.6), (0.27, 0.34), (0.22, 0.2)], (c, c), m["calcario_liso"], "fuste", 18)
    for z, mat in ((0.3, "pinta_vermelha"), (0.38, "ouro"), (0.9, "pinta_vermelha"), (0.97, "ouro")):
        B.anel(0.245 if z < 0.5 else 0.215, (c, c, z), (0, 0, 0), m[mat], "anel", esp=0.04, seg=18)
    # A garça do Bennu no disco, virada para a câmera.
    f = -math.sqrt(0.5)
    cx, cy = c + f * 0.27, c + f * 0.27
    d = M.cylinder(0.19, 0.05, 0.0, m["ouro"], 20, name="disco")
    d.rotation_euler = (math.pi / 2, 0, -math.pi / 4)
    d.location = (cx, cy, 0.66)
    u = (math.sqrt(0.5), -math.sqrt(0.5))
    def p(a, z, k=0.06):
        return (cx + u[0] * a + f * k, cy + u[1] * a + f * k, z)
    tube("garca", [p(0.09, 0.62), p(0.0, 0.66), p(-0.06, 0.70), p(-0.04, 0.77), p(-0.11, 0.77)], 0.026, m["pinta_azul"], 5)
    tube("perna", [p(0.0, 0.66), p(0.0, 0.52)], 0.018, m["pinta_azul"], 4)
    lathe([(0.45, 1.36), (0.43, 1.28), (0.3, 1.1), (0.19, 1.0)], (c, c), m["pinta_azul"], "taca", 20)
    for k in range(10):
        a = k * math.pi / 5
        tube("petala", [(c + math.cos(a) * 0.21, c + math.sin(a) * 0.21, 1.02), (c + math.cos(a) * 0.34, c + math.sin(a) * 0.34, 1.13), (c + math.cos(a) * 0.46, c + math.sin(a) * 0.46, 1.34)],
            lambda t: 0.035 + 0.05 * math.sin(t * 2.6), m["calcario_liso"] if k % 2 else m["jade"], 5)
    B.anel(0.44, (c, c, 1.36), (0, 0, 0), m["ouro"], "borda", esp=0.04, seg=22)
    brasas(m, c, c, 1.35, 0.38, aceso)
    if aceso:
        chama(m, c, c, 1.32, 1.15, quadro)
    return ZERO


# ---------------------------------------------------------------- Adagas do Reverso

def _adaga(m, base, ponta, lam, cabo, lado):
    """Adaga curva: lâmina em foice com fio claro, guarda, punho enrolado e pomo. base→ponta no plano da frente."""
    (a0, z0), (a1, z1) = base, ponta
    f, u = -math.sqrt(0.5), (math.sqrt(0.5), -math.sqrt(0.5))
    c = 0.62
    def p(a, z, k):
        return (c + u[0] * a + f * k, c + u[1] * a + f * k, z)
    n = 9
    pts, fio = [], []
    dx, dz = a1 - a0, z1 - z0
    L = math.hypot(dx, dz)
    nx, nz = -dz / L, dx / L
    for k in range(n):
        t = 0.32 + 0.68 * k / (n - 1)
        b = math.sin((t - 0.32) / 0.68 * math.pi) * 0.10 * lado
        pts.append(p(a0 + dx * t + nx * b, z0 + dz * t + nz * b, 0.30))
        fio.append(p(a0 + dx * t + nx * (b + 0.035 * lado), z0 + dz * t + nz * (b + 0.035 * lado), 0.34))
    tube("lamina", pts, lambda t: 0.085 * (1 - t ** 3) + 0.01, m[lam], 6)
    tube("fio", fio, lambda t: 0.036 * (1 - t ** 3) + 0.008, m[lam + "_claro"], 4)
    tube("punho", [p(a0, z0, 0.31), p(a0 + dx * 0.28, z0 + dz * 0.28, 0.31)], 0.05, m[cabo], 7)
    tube("guarda", [p(a0 + dx * 0.3 - nx * 0.13, z0 + dz * 0.3 - nz * 0.13, 0.33), p(a0 + dx * 0.3 + nx * 0.13, z0 + dz * 0.3 + nz * 0.13, 0.33)], 0.045, m["ouro"], 6)
    elipse((0.075, 0.075, 0.075), p(a0 - dx * 0.03, z0 - dz * 0.03, 0.31), m["ouro"], "pomo")


def adagas(com=True):
    """Lugar das Adagas do Reverso: altar de basalto em dois degraus, estela com o olho fechado do véu, pano roxo e as
    duas lâminas curvas cruzadas num descanso de ouro. Vazio depois de pegar: fica o descanso e o pano."""
    m = mm()
    m["ouro_claro"] = m["fogo_claro"]
    c = 0.62
    M.solid(box((1.5, 1.5, 0.14), (c, c, 0.07), m["basalto_claro"], "degrau"))
    box((1.2, 1.2, 0.14), (c, c, 0.21), m["basalto"], "degrau2")
    M.battered((0.86, 0.86, 0.42), 0.28, m["basalto_claro"], 0.04, at=(c, c), name="mesa")
    box((0.98, 0.98, 0.09), (c, c, 0.74), m["basalto"], "tampo")
    for ax in (0, 1):
        at = (c - 0.5, c, 0.74) if ax == 0 else (c, c - 0.5, 0.74)
        box((0.02, 0.98, 0.035) if ax == 0 else (0.98, 0.02, 0.035), at, m["ouro"], "filete")
    # Pano roxo caindo pela quina da frente.
    box((0.44, 0.44, 0.025), (c - 0.28, c - 0.28, 0.79), m["roxo"], "pano")
    for (sx, sy, x, y) in ((0.025, 0.30, c - 0.51, c - 0.35), (0.30, 0.025, c - 0.35, c - 0.51)):
        box((sx, sy, 0.22), (x, y, 0.68), m["roxo"], "pano_caido")
        box((sx + 0.01, sy, 0.04), (x, y, 0.57), m["ouro"], "franja")
    # Estela atrás, virada para a câmera, com o olho fechado.
    g = -math.pi / 4
    f, u = -math.sqrt(0.5), (math.sqrt(0.5), -math.sqrt(0.5))
    bx = c - f * 0.18
    box((1.06, 0.16, 1.2), (bx, bx, 1.38), m["basalto_claro"], "estela", (0, 0, g))
    t = M.cylinder(0.53, 0.16, 0.0, m["basalto_claro"], 28, name="estela_topo")
    t.rotation_euler = (math.pi / 2, 0, g)
    t.location = (bx - f * 0.08, bx - f * 0.08, 1.98)
    def q(a, z, k=0.10):
        return (bx + u[0] * a + f * k, bx + u[1] * a + f * k, z)
    for s in (-1, 1):
        tube("moldura", [q(s * 0.47, 0.82), q(s * 0.47, 1.98)], 0.022, m["ouro"], 5)
    tube("moldura_topo", [q(0.47 * math.cos(k * math.pi / 12), 1.98 + 0.47 * math.sin(k * math.pi / 12)) for k in range(13)], 0.022, m["ouro"], 5)
    tube("palpebra", [q(-0.22 + k * 0.055, 2.2 - 0.09 * math.sin(k * math.pi / 8), 0.12) for k in range(9)], 0.026, m["jade_claro"], 5)
    for k, a in enumerate((-0.13, 0.0, 0.13)):
        tube("cilio", [q(a, 2.13 if k != 1 else 2.11, 0.12), q(a * 1.25, 2.02 if k != 1 else 1.98, 0.12)], 0.018, m["jade_claro"], 4)
    # Descanso em forquilha.
    for s in (-1, 1):
        tube("descanso", [q(s * 0.17, 0.8, 0.34), q(s * 0.17, 0.98, 0.34), q(s * 0.24, 1.05, 0.38)], 0.035, m["ouro"], 6)
    if com:
        _adaga(m, (-0.40, 0.92), (0.42, 1.80), "jade", "roxo", 1)
        _adaga(m, (0.40, 0.92), (-0.42, 1.80), "ouro", "basalto", -1)
    for (x, y) in ((-0.02, 1.2), (1.2, -0.02)):
        M.frustum(0.09, 0.07, 0.16, 0.14, m["bronze_v"], 10, "lamparina", at=(x, y))
        tube("fogo", [(x, y, 0.3), (x, y, 0.42)], lambda t: 0.05 * (1 - t) + 0.006, m["fogo_claro"], 6)
    return ZERO


# ---------------------------------------------------------------- construções

def casa_sal():
    """Salgadeira da Estrada do Sal: paredes caiadas, pilastras de tijolo, toldo listrado, peixe secando no terraço,
    tanque e montes de sal na face -Y."""
    m = mm()
    W, D, H = 2.4, 2.3, 1.9
    body = M.battered((W, D, H), 0.0, m["cal"], 0.05, at=(W / 2, D / 2), name="corpo")
    up = M.battered((1.25, 1.2, 1.0), H, m["cal"], 0.04, at=(1.72, 1.62), name="andar")
    box((W + 0.1, D + 0.1, 0.34), (W / 2, D / 2, 0.17), m["arenito"], "soco")
    box((W + 0.16, D + 0.16, 0.12), (W / 2, D / 2, H + 0.02), m["arenito_liso"], "cornija")
    box((W + 0.18, D + 0.18, 0.05), (W / 2, D / 2, H - 0.09), m["pinta_azul"], "friso")
    box((1.37, 1.32, 0.1), (1.72, 1.62, H + 1.02), m["arenito_liso"], "cornija_andar")
    B.beams_y(0.0, 0.1, W - 0.1, H - 0.24, m, 6)
    B.doorway(0.0, 0.9, 0.95, 1.4, m, lintel="stone")
    B.awning(-0.85, 0.05, 0.12, 1.72, 1.78, 1.45, "toldo_sal", m)
    for y in (0.16, 1.68):
        B.post(-0.8, y, 0.0, 1.44, m)
    B.window_y(0.0, 0.65, 1.2, m, 0.28, 0.36)
    B.window_y(0.0, 1.75, 1.2, m, 0.28, 0.36)
    B.window_x(1.09, 1.62, H + 0.5, m, 0.26, 0.34)
    B.window_y(1.02, 1.72, H + 0.5, m, 0.26, 0.34)
    # Montes de sal e pá, encostados na face -Y.
    M.frustum(0.42, 0.05, 0.46, 0.0, m["sal"], 14, "monte", at=(0.55, -0.42))
    M.frustum(0.3, 0.04, 0.32, 0.0, m["sal"], 14, "monte", at=(1.05, -0.36))
    tube("pa", [(0.72, -0.62, 0.1), (0.98, -0.12, 1.05)], 0.028, m["wood"], 5)
    box((0.2, 0.05, 0.24), (0.7, -0.66, 0.14), m["wood"], "pa_ponta", (0.5, 0, 0.4))
    # Tina de salmoura.
    M.cylinder(0.32, 0.42, 0.0, m["cedro"], 16, at=(1.85, -0.38), name="tina")
    B.anel(0.325, (1.85, -0.38, 0.12), (0, 0, 0), m["bronze_v"], "aro", esp=0.035, seg=20)
    B.anel(0.325, (1.85, -0.38, 0.4), (0, 0, 0), m["bronze_v"], "aro", esp=0.035, seg=20)
    M.cylinder(0.27, 0.02, 0.41, m["sal"], 16, at=(1.85, -0.38), name="salmoura")
    B.sacks([(-0.35, 1.98, 0.0), (-0.72, 2.12, 0.0)], m, 0.55)
    # Varal de peixe no terraço, sobre a face -Y.
    for x in (0.18, 0.98):
        B.post(x, 0.3, H, 1.05, m)
    for z in (0.55, 0.98):
        tube("vara", [(0.1, 0.3, H + z), (1.06, 0.3, H + z)], 0.028, m["wood"], 5)
        for k in range(5):
            elipse((0.06, 0.04, 0.16), (0.26 + k * 0.16, 0.25, H + z - 0.18), m["peixe"], "peixe")
    B.sacks([(0.35, 1.2, H + 0.06), (0.75, 1.0, H + 0.06)], m, 0.42)
    M.frustum(0.3, 0.05, 0.25, H + 0.06, m["sal"], 12, "monte_teto", at=(0.45, 1.85))
    M.solid(body, up)
    return ZERO


def templete(v=0):
    """Capelinha com escada, duas colunas de papiro e nicho: v0 Claustro (olho do véu e pergaminhos), v1 Ilha do Íbis
    (íbis de Thoth e lua). A frente é a face -X."""
    m = mm()
    W, D = 2.0, 2.3
    x0 = 0.75
    pedra, liso = ("arenito", "arenito_liso") if v == 0 else ("calc_velho", "calc_velho_liso")
    cor = "pinta_azul" if v == 0 else "jade"
    M.solid(box((W + 0.3, D + 0.2, 0.42), (x0 + W / 2, D / 2, 0.21), m[pedra], "plataforma"))
    for k in range(3):
        box((0.24, 1.15, 0.14 * (3 - k)), (x0 - 0.27 - k * 0.24, D / 2, 0.07 * (3 - k)), m[liso], "degrau")
    # Fundo e paredes: caixa aberta na frente.
    H = 2.25
    box((0.2, D, H), (x0 + W - 0.05, D / 2, 0.42 + H / 2), m[pedra], "fundo")
    for y in (0.1, D - 0.1):
        box((W - 0.75, 0.2, H), (x0 + W / 2 + 0.38, y, 0.42 + H / 2), m[pedra], "parede")
    box((1.3, D - 0.3, 0.04), (x0 + 1.1, D / 2, 0.44), m[liso], "piso")
    box((0.05, D - 0.4, H), (x0 + W - 0.2, D / 2, 0.42 + H / 2), m["hole"], "sombra")
    for y in (0.24, D - 0.24):
        lathe([(0.24, 0.42 + H), (0.25, 0.36 + H), (0.14, 0.05 + H), (0.17, 1.5), (0.19, 0.75), (0.15, 0.54), (0.23, 0.5), (0.23, 0.42)], (x0 + 0.2, y), m[liso], "coluna", 16)
        for z, mat in ((H + 0.02, "pinta_vermelha"), (H - 0.08, "ouro"), (0.6, cor)):
            B.anel(0.17, (x0 + 0.2, y, z), (0, 0, 0), m[mat], "anel", esp=0.05, seg=16)
        for k in range(8):
            a = k * math.pi / 4
            tube("petala", [(x0 + 0.2 + math.cos(a) * 0.14, y + math.sin(a) * 0.14, H + 0.08), (x0 + 0.2 + math.cos(a) * 0.25, y + math.sin(a) * 0.25, H + 0.38)], 0.03, m[cor], 4)
    zt = 0.42 + H
    box((W + 0.1, D + 0.1, 0.24), (x0 + W / 2, D / 2, zt + 0.12), m[pedra], "arquitrave")
    box((W + 0.14, D + 0.14, 0.06), (x0 + W / 2, D / 2, zt + 0.26), m[cor], "toro")
    M.frustum((W + 0.1) * 0.72, (W + 0.42) * 0.72, 0.22, zt + 0.29, m[liso], 4, "cavetto", at=(x0 + W / 2, D / 2)) if False else box((W + 0.34, D + 0.34, 0.2), (x0 + W / 2, D / 2, zt + 0.39), m[liso], "cavetto")
    for k in range(9):
        y = -0.05 + k * (D + 0.1) / 8
        box((0.03, 0.12, 0.17), (x0 - 0.18, y, zt + 0.39), m[cor if k % 2 else "pinta_vermelha"], "pluma")
    for k in range(8):
        x = x0 - 0.05 + k * (W + 0.1) / 7
        box((0.12, 0.03, 0.17), (x, -0.18, zt + 0.39), m[cor if k % 2 else "pinta_vermelha"], "pluma")
    zr = zt + 0.49
    for (sx, sy, x, y) in ((W + 0.1, 0.14, 0.0, -0.98), (W + 0.1, 0.14, 0.0, 0.98), (0.14, D - 0.2, -0.86, 0.0), (0.14, D - 0.2, 0.86, 0.0)):
        box((sx, sy, 0.14), (x0 + W / 2 + x, D / 2 + y * 1.12, zr + 0.07), m[pedra], "parapeito")
    box((W - 0.5, D - 0.5, 0.02), (x0 + W / 2, D / 2, zr + 0.01), m[pedra], "laje_teto")
    box((0.62, 0.62, 0.3), (x0 + W / 2 + 0.2, D / 2 + 0.2, zr + 0.15), m[liso], "lanternim")
    M.frustum(0.36, 0.02, 0.34, zr + 0.3, m["ouro" if v == 0 else cor], 4, "piramide", at=(x0 + W / 2 + 0.2, D / 2 + 0.2))
    # Disco alado na arquitrave.
    d = M.cylinder(0.13, 0.05, 0.0, m["ouro"], 16, name="disco")
    d.rotation_euler = (0, math.pi / 2, 0)
    d.location = (x0 - 0.1, D / 2, zt + 0.13)
    for s in (-1, 1):
        for k in range(3):
            box((0.03, 0.62 - k * 0.14, 0.05), (x0 - 0.07, D / 2 + s * (0.46 - k * 0.06), zt + 0.18 - k * 0.055), m[("ouro", cor, "pinta_vermelha")[k]], "asa")
    # Friso lateral pintado e colunas de glifos na face -Y.
    B.glifos(0.0, x0 + 0.85, x0 + W - 0.1, 0.85, 1.95, m, 5, 4 + v)
    box((W - 0.75, 0.03, 0.07), (x0 + W / 2 + 0.38, -0.01, 2.1), m[cor], "faixa")
    box((W - 0.75, 0.03, 0.07), (x0 + W / 2 + 0.38, -0.01, 0.72), m["pinta_ocre"], "faixa")
    # O que mora lá dentro.
    cx, cy = x0 + 0.62, D / 2 + 0.3
    box((0.55, 0.62, 0.62), (cx, cy, 0.75), m["basalto_claro" if v == 0 else "calcario_liso"], "pedestal")
    if v == 0:
        e = M.cylinder(0.33, 0.08, 0.0, m["ouro"], 22, name="disco_veu")
        e.rotation_euler = (0, math.pi / 2, 0)
        e.location = (cx - 0.1, cy, 1.45)
        tube("palpebra", [(cx - 0.13, cy - 0.2 + k * 0.05, 1.47 - 0.07 * math.sin(k * math.pi / 8)) for k in range(9)], 0.03, m["basalto"], 5)
        for a in (-0.12, 0.0, 0.12):
            tube("cilio", [(cx - 0.13, cy + a, 1.41), (cx - 0.13, cy + a * 1.3, 1.31)], 0.022, m["basalto"], 4)
        for k in range(3):
            r = M.cylinder(0.06, 0.42, 0.0, m["linho"] if "linho" in m else m["veu"], 9, name="rolo")
            r.rotation_euler = (math.pi / 2, 0, 0.1 * k)
            r.location = (x0 - 0.02 + (k % 2) * 0.13, 0.62 + 0.05 * k, 0.49 + (0.1 if k == 2 else 0))
    else:
        elipse((0.19, 0.27, 0.19), (cx, cy + 0.04, 1.42), m["calcario_liso"], "corpo_ibis")
        elipse((0.12, 0.17, 0.10), (cx, cy + 0.27, 1.36), m["basalto"], "cauda")
        for s in (-0.07, 0.07):
            tube("perna", [(cx + s, cy + 0.03, 1.28), (cx + s, cy, 1.05)], 0.028, m["basalto"], 5)
        tube("pescoco", [(cx, cy - 0.17, 1.48), (cx, cy - 0.29, 1.62), (cx, cy - 0.24, 1.8)], 0.055, m["basalto"], 7)
        elipse((0.08, 0.1, 0.08), (cx, cy - 0.26, 1.84), m["basalto"], "cabeca")
        tube("bico", [(cx, cy - 0.33, 1.83), (cx, cy - 0.47, 1.76), (cx, cy - 0.53, 1.6)], lambda t: 0.035 * (1 - t) + 0.012, m["ouro"], 5)
        B.anel(0.13, (cx, cy - 0.24, 2.06), (0, math.pi / 2, 0), m["ouro"], "lua", esp=0.045, seg=18)
    for y in (D / 2 - 0.82, D / 2 + 0.82):
        bacia(m, x0 - 0.42, y, 0.18, 0.2, 0.18)
        lathe([(0.12, 0.2), (0.18, 0.0)], (x0 - 0.42, y), m[liso], "pe_bacia", 12)
        brasas(m, x0 - 0.42, y, 0.35, 0.16, True, 3)
        chama(m, x0 - 0.42, y, 0.33, 0.5)
    if v == 1:
        for (x, y, z, s) in ((x0 + 0.95, -0.12, 0.45, 0.12), (x0 + 1.7, -0.1, 0.2, 0.16), (x0 - 0.12, 0.15, 0.3, 0.1), (x0 + 1.4, -0.14, zt + 0.3, 0.11)):
            elipse((s * 1.3, s * 0.5, s), (x, y, z), m["musgo"], "musgo")
    return ZERO


def arco(v=0):
    """Portal de passagem nos mesmos pés do arco antigo: v0 inteiro (pilones, disco alado, cornija de plumas);
    v1 em ruína (um pilar partido, verga quebrada com musgo). A passagem fica livre."""
    m = mm()
    piers = ((0.65, 1.62), (0.65, 0.0))
    pedra, liso = ("arenito", "arenito_liso") if v == 0 else ("calc_velho", "calc_velho_liso")
    H = 2.6
    for k, (x, y) in enumerate(piers):
        h = H if v == 0 or k == 0 else 1.55
        M.solid(box((0.78, 0.68, 0.2), (x, y, 0.1), m[liso], "base"))
        M.battered((0.58, 0.52, h - 0.2), 0.2, m[pedra], 0.03, at=(x, y), name="pilone")
        for z, mat in ((0.42, "pinta_azul"), (0.52, "pinta_ocre")):
            box((0.61, 0.55, 0.07), (x, y, z), m[mat], "faixa")
        if h == H:
            box((0.6, 0.54, 0.07), (x, y, H - 0.25), m["pinta_azul"], "faixa")
            box((0.03, 0.3, 1.1), (x - 0.28, y, 1.5), m[liso], "painel")
            B.glifos(x - 0.295, y - 0.13, y + 0.13, 0.98, 2.05, m, 2, 5 + k, axis="x")
        else:
            box((0.4, 0.34, 0.22), (x + 0.03, y - 0.03, h + 0.08), m[liso], "quebra", (0.12, 0.2, 0.3))
    if v == 0:
        box((0.7, 2.44, 0.32), (0.65, 0.81, H + 0.16), m[pedra], "verga")
        box((0.74, 2.5, 0.06), (0.65, 0.81, H + 0.34), m["pinta_azul"], "toro")
        box((0.96, 2.72, 0.2), (0.65, 0.81, H + 0.47), m[liso], "cornija")
        for k in range(11):
            box((0.03, 0.12, 0.16), (0.16, -0.45 + k * 0.252, H + 0.47), m["pinta_azul" if k % 2 else "pinta_vermelha"], "pluma")
        for k in range(3):
            box((0.12, 0.03, 0.16), (0.35 + k * 0.29, -0.56, H + 0.47), m["pinta_azul" if k % 2 else "pinta_vermelha"], "pluma")
        d = M.cylinder(0.17, 0.06, 0.0, m["ouro"], 18, name="disco")
        d.rotation_euler = (0, math.pi / 2, 0)
        d.location = (0.27, 0.81, H + 0.17)
        for s in (-1, 1):
            for k in range(3):
                box((0.03, 0.8 - k * 0.18, 0.065), (0.29, 0.81 + s * (0.57 - k * 0.08), H + 0.24 - k * 0.075), m[("ouro", "pinta_azul", "pinta_vermelha")[k]], "asa")
    else:
        box((0.68, 1.25, 0.34), (0.65, 1.5, H + 0.16), m[pedra], "verga")
        box((0.5, 0.36, 0.26), (0.66, 0.78, H + 0.12), m[liso], "quebra", (0.35, 0.1, 0.1))
        box((0.9, 0.95, 0.18), (0.65, 1.72, H + 0.42), m[liso], "cornija")
        box((0.5, 0.4, 0.34), (0.55, 2.25, 0.17), m[pedra], "caido", (0.1, 0.05, 0.7))
        box((0.34, 0.28, 0.24), (0.2, -0.45, 0.12), m[liso], "caido", (0.0, 0.1, 0.3))
        for (x, y, z, s) in ((0.36, 1.45, 2.95, 0.16), (0.34, 1.75, 0.95, 0.1), (0.5, -0.28, 1.45, 0.13), (0.3, 1.9, 2.4, 0.12), (0.4, -0.27, 0.28, 0.14), (0.4, 2.2, 0.34, 0.12)):
            elipse((s, s, s * 0.7), (x, y, z), m["musgo"], "musgo")
        for k in range(4):
            tube("vinha", [(0.33, 1.2 + k * 0.17, 2.95), (0.3, 1.22 + k * 0.17, 2.5 - (k % 3) * 0.2)], 0.03, m["musgo"], 4)
    return ZERO


def escada():
    """Escada da Praça dos Três Sinos: cinco degraus de calcário, guardas laterais e topos com estrela de bronze."""
    m = mm()
    W, n = 1.7, 5
    for k in range(n):
        h = 0.24 * (k + 1)
        M.solid(box((0.36, W, h), (0.18 + k * 0.36, W / 2, h / 2), m["calcario"], "degrau"))
        box((0.38, W, 0.05), (0.17 + k * 0.36, W / 2, h), m["calcario_liso"], "piso")
    for y in (-0.12, W + 0.12):
        for k in range(n):
            box((0.36, 0.24, 0.24 * (k + 1) + 0.24), (0.18 + k * 0.36, y, 0.12 * (k + 1) + 0.12), m["calcario"], "guarda")
            box((0.38, 0.28, 0.06), (0.18 + k * 0.36, y, 0.24 * (k + 1) + 0.26), m["calcario_liso"], "capa")
        box((0.03, 0.2, 0.06), (0.0, y, 0.3), m["pinta_azul"], "faixa")
    for k in range(n):
        box((0.36, 0.02, 0.07), (0.18 + k * 0.36, -0.25, 0.24 * k + 0.24), m["pinta_azul"], "faixa_lado")
    M.solid(box((0.5, W + 0.5, 1.2), (2.05, W / 2, 0.6), m["calcario"], "patamar"))
    box((0.54, W + 0.54, 0.07), (2.05, W / 2, 1.22), m["calcario_liso"], "patamar_piso")
    for y in (-0.12, W + 0.12):
        M.frustum(0.07, 0.17, 0.12, 0.48, m["bronze_v"], 12, "lamparina", at=(0.14, y))
        tube("fogo", [(0.14, y, 0.58), (0.14, y, 0.78)], lambda t: 0.07 * (1 - t) + 0.006, m["fogo_claro"], 7)
    return ZERO


def muro_ruina(v=0):
    """Muro quebrado do Claustro (v0) e da Ilha do Íbis (v1): fiadas em degraus, relevo pintado, musgo e cacos."""
    m = mm()
    pedra, liso = ("arenito", "arenito_liso") if v == 0 else ("calc_velho", "calc_velho_liso")
    tops = (0.55, 1.05, 1.75, 2.05, 1.4) if v == 0 else (1.9, 1.5, 0.95, 1.2, 0.5)
    w = 0.46
    for k, h in enumerate(tops):
        y = w * (k + 0.5)
        box((0.46, w, h), (0.35, y, h / 2), m[pedra], "fiada")
        box((0.5, w * 0.9, 0.1), (0.35, y, h + 0.03), m[liso], "topo", (0.05 * ((k % 3) - 1), 0, 0.08 * ((k % 2) * 2 - 1)))
    L = w * len(tops)
    M.solid(box((0.62, L + 0.16, 0.18), (0.35, L / 2, 0.09), m[liso], "soco"))
    box((0.02, L - 0.1, 0.09), (0.11, L / 2, 0.36), m["pinta_azul" if v == 0 else "jade"], "faixa")
    y0 = w * 2.2 if v == 0 else 0.08
    box((0.03, 0.72, 0.9), (0.11, y0 + 0.4, 0.95), m[liso], "relevo")
    B.glifos(0.1, y0 + 0.12, y0 + 0.68, 0.56, 1.36, m, 3, 8 + v, axis="x")
    rnd = random.Random(v + 2)
    for k in range(5):
        s = rnd.uniform(0.14, 0.28)
        box((s, s * 0.8, s * 0.7), (-0.2 + rnd.random() * 0.25, rnd.uniform(0, L), s * 0.33), m[liso], "caco", (0.2, 0.3 * rnd.random(), rnd.random() * 2))
    for k in range(7):
        s = rnd.uniform(0.08, 0.15)
        i = rnd.randrange(len(tops))
        elipse((s, s * 1.3, s * 0.6), (0.14 + rnd.random() * 0.3, w * (i + rnd.random()), rnd.choice((0.2, tops[i] + 0.06))), m["musgo"], "musgo")
    return ZERO


# ---------------------------------------------------------------- Ilha do Bennu e praias

def bennu_altar(aberto=False):
    """Altar do Bennu: arca de calcário com degrau, friso de plumas, disco solar e a garça de ouro. Aberto: a tampa
    desliza e o ovo de ouro brilha dentro."""
    m = mm()
    W, L = 1.35, 2.0      # X (fundo) e Y
    cx, cy = W / 2 + 0.12, L / 2 + 0.12
    M.solid(box((W + 0.5, L + 0.5, 0.16), (cx, cy, 0.08), m["calc_velho_liso"], "degrau"))
    M.battered((W, L, 0.86), 0.16, m["calcario_liso"], 0.03, at=(cx, cy), name="arca")
    x, y = cx - W / 2, cy - L / 2
    for (z, mat, e) in ((0.28, "pinta_azul", 0.09), (0.38, "ouro", 0.05), (0.92, "pinta_azul", 0.07)):
        box((W + 0.03, L + 0.03, e), (cx, cy, z), m[mat], "faixa")
    for k in range(9):
        box((0.03, 0.1, 0.34), (x + 0.0, y + 0.16 + k * (L - 0.32) / 8, 0.65), m[("pinta_azul", "jade", "pinta_vermelha")[k % 3]], "pluma") if abs(k - 4) > 1 else None
    for k in range(6):
        box((0.1, 0.03, 0.34), (x + 0.15 + k * (W - 0.3) / 5, y + 0.0, 0.65), m[("pinta_azul", "jade", "pinta_vermelha")[k % 3]], "pluma")
    d = M.cylinder(0.27, 0.06, 0.0, m["ouro"], 22, name="disco")
    d.rotation_euler = (0, math.pi / 2, 0)
    d.location = (x - 0.05, cy, 0.66)
    tube("garca", [(x - 0.09, cy + 0.17, 0.58), (x - 0.09, cy + 0.02, 0.63), (x - 0.09, cy - 0.06, 0.7), (x - 0.09, cy - 0.02, 0.81), (x - 0.09, cy - 0.15, 0.80)], 0.034, m["pinta_azul"], 6)
    tube("perna", [(x - 0.09, cy + 0.03, 0.62), (x - 0.09, cy + 0.03, 0.46)], 0.022, m["pinta_azul"], 4)
    dz, dy = 1.02, 0.0
    if aberto:
        box((W - 0.2, L - 0.2, 0.05), (cx, cy, 1.02), m["hole"], "vao")
        elipse((0.24, 0.24, 0.32), (cx - 0.12, cy - 0.38, 1.2), m["ouro"], "ovo")
        elipse((0.1, 0.1, 0.14), (cx - 0.28, cy - 0.5, 1.3), m["fogo_claro"], "brilho")
        for k in range(8):
            a = k * math.pi / 4
            tube("palha", [(cx - 0.12 + math.cos(a) * 0.2, cy - 0.38 + math.sin(a) * 0.2, 1.05), (cx - 0.12 + math.cos(a) * 0.36, cy - 0.38 + math.sin(a) * 0.36, 1.16)], 0.03, m["palha"], 4)
        dy = 0.95
    box((W + 0.18, (L + 0.18) if not aberto else L * 0.62, 0.14), (cx, cy + dy * 0.72, dz + 0.07), m["calcario_liso"], "tampa", (0.0 if not aberto else -0.06, 0, 0))
    if not aberto:
        box((W - 0.2, L - 0.3, 0.1), (cx, cy, dz + 0.18), m["calcario_liso"], "tampa2")
        # Bennu deitado na tampa, em ouro e azul.
        z = dz + 0.23
        elipse((0.26, 0.52, 0.2), (cx, cy + 0.2, z + 0.12), m["pinta_azul"], "ave")
        elipse((0.12, 0.40, 0.12), (cx - 0.2, cy + 0.3, z + 0.17), m["ouro"], "asa")
        tube("pescoco", [(cx, cy - 0.2, z + 0.18), (cx, cy - 0.46, z + 0.36), (cx, cy - 0.36, z + 0.66)], 0.085, m["pinta_azul"], 8)
        elipse((0.11, 0.15, 0.11), (cx, cy - 0.42, z + 0.72), m["pinta_azul"], "cabeca")
        tube("bico", [(cx, cy - 0.52, z + 0.72), (cx, cy - 0.85, z + 0.62)], lambda t: 0.055 * (1 - t) + 0.015, m["ouro"], 5)
        tube("crista", [(cx, cy - 0.32, z + 0.8), (cx, cy - 0.05, z + 0.92)], 0.035, m["ouro"], 4)
    for (px, py) in ((-0.05, 0.0), (-0.05, L + 0.24)):
        elipse((0.13, 0.13, 0.08), (px + 0.05, py, 0.2), m["musgo"], "musgo")
    return ZERO


def coluna_quebrada(v=0):
    """Colunas das ilhas: v0 fuste partido alto com capitel de lótus tombado ao pé; v1 base baixa e tambores rolados."""
    m = mm()
    c = 0.42
    M.solid(box((0.84, 0.84, 0.16), (c, c, 0.08), m["calc_velho_liso"], "plinto"))
    h = 1.75 if v == 0 else 0.62
    lathe([(0.25, h), (0.29, h * 0.5), (0.3, 0.3), (0.35, 0.26), (0.35, 0.16)], (c, c), m["calc_velho_liso"], "fuste", 18)
    for k in range(12):
        a = k * math.pi / 6
        tube("canelura", [(c + math.cos(a) * 0.305, c + math.sin(a) * 0.305, 0.3), (c + math.cos(a) * 0.26, c + math.sin(a) * 0.26, h)], 0.02, m["calc_velho"], 4)
    for k, (dx, dy, s) in enumerate(((-0.08, 0.05, 0.2), (0.1, -0.06, 0.15))):
        box((s * 1.3, s * 1.2, s), (c + dx, c + dy, h + s * 0.3), m["calc_velho_liso"], "quebra", (0.3 - k * 0.5, 0.25, k + 0.3))
    B.anel(0.31, (c, c, h * 0.55 if v == 0 else 0.42), (0, 0, 0), m["pinta_azul"], "faixa", esp=0.045, seg=20)
    if v == 0:
        B.anel(0.30, (c, c, h * 0.55 + 0.1), (0, 0, 0), m["pinta_vermelha"], "faixa", esp=0.035, seg=20)
    tam = ((-0.2, 1.12, 0.6),) if v == 0 else ((-0.28, 0.95, 0.5), (1.05, -0.2, 0.45))
    for (x, y, L) in tam:
        d = M.cylinder(0.27, L, 0.0, m["calc_velho_liso"], 16, name="tambor")
        d.rotation_euler = (math.pi / 2, 0, 0.5)
        d.location = (x, y, 0.27)
    for (x, y, z, s) in ((0.12, 0.14, 0.2, 0.13), (0.62, 0.05, 0.18, 0.12), (0.2, 0.5, 0.3, 0.1), (-0.1, 0.8, 0.1, 0.13)):
        elipse((s, s, s * 0.6), (x, y, z), m["musgo"], "musgo")
    return ZERO


def _pedra(m, x, y, sx, sy, sz, mat, seed):
    """Pedra facetada: esfera de poucos lados com os vértices empurrados."""
    rnd = random.Random(seed)
    rings, seg = 5, 9
    prof = []
    for i in range(rings + 1):
        t = i / rings
        prof.append((max(0.02, math.sin((0.08 + 0.6 * t) * math.pi / 1.36 + 0.02) * (0.96 + rnd.random() * 0.1)), math.cos(t * math.pi / 2)))
    o = lathe([(r, z) for (r, z) in prof], (0, 0), m[mat], "pedra", seg)
    for vert in o.data.vertices:
        k = 1.0 + (rnd.random() - 0.5) * 0.24
        vert.co.x *= k * sx
        vert.co.y *= k * sy
        vert.co.z *= sz * (1.0 + (rnd.random() - 0.5) * 0.16)
    o.location = (x, y, 0)
    return o


def rochas(v=0):
    """Pedras de praia: v0 bloco grande com lascas e musgo; v1 par baixo com conchas e linha de maré."""
    m = mm()
    if v == 0:
        M.solid(_pedra(m, 0.55, 0.55, 0.62, 0.72, 0.86, "rocha", 3))
        _pedra(m, 0.12, 0.98, 0.34, 0.3, 0.42, "rocha_clara", 5)
        _pedra(m, 0.98, 0.08, 0.26, 0.3, 0.3, "rocha", 8)
        pts = ((0.2, 0.3, 0.62, 0.15), (0.45, 0.2, 0.72, 0.12), (0.1, 0.82, 0.38, 0.1), (0.75, 0.1, 0.25, 0.1))
    else:
        M.solid(_pedra(m, 0.5, 0.62, 0.56, 0.6, 0.5, "rocha_clara", 11))
        _pedra(m, 0.75, 0.02, 0.38, 0.34, 0.32, "rocha", 13)
        _pedra(m, 0.02, 0.98, 0.2, 0.22, 0.2, "rocha", 17)
        pts = ((0.18, 0.55, 0.33, 0.12), (0.5, 0.12, 0.3, 0.1))
        for k in range(5):
            elipse((0.05, 0.05, 0.035), (0.12 + k * 0.13, 0.16 + (k % 2) * 0.12, 0.05), m["sal"], "concha")
    for (x, y, z, s) in pts:
        elipse((s, s, s * 0.5), (x, y, z), m["musgo"], "musgo")
    return ZERO


def cabeco():
    """Cabeço de amarração do cais: tora de cedro com cinta de bronze, corda enrolada e a ponta solta no chão."""
    m = mm()
    c = 0.3
    M.solid(M.cylinder(0.3, 0.07, 0.0, m["bronze_v"], 16, at=(c, c), name="chapa"))
    M.cylinder(0.2, 0.72, 0.05, m["cedro"], 14, at=(c, c), name="tora")
    M.cylinder(0.25, 0.1, 0.74, m["bronze_v"], 16, at=(c, c), name="tampa")
    M.frustum(0.24, 0.1, 0.07, 0.84, m["bronze_v"], 16, "tampa2", at=(c, c))
    for k in range(5):
        B.anel(0.235, (c, c, 0.2 + k * 0.075), (0.05 * (-1) ** k, 0, 0), m["rope"], "volta", esp=0.045, seg=18)
    tube("ponta", [(c - 0.2, c - 0.12, 0.24), (c - 0.32, c - 0.1, 0.05), (c - 0.42, c + 0.25, 0.04), (c - 0.25, c + 0.45, 0.04), (c - 0.05, c + 0.55, 0.04)], 0.045, m["rope"], 6)
    return ZERO


def rede():
    """Rede de Hori e da praia do naufrágio: montinho de malha com boias de cortiça e pesos de barro."""
    m = mm()
    M.frustum(0.62, 0.2, 0.26, 0.0, m["rope_dark"], 14, "monte", at=(0.6, 0.55))
    M.frustum(0.4, 0.12, 0.2, 0.0, m["rope_dark"], 12, "monte", at=(1.1, 0.75))
    for k in range(9):
        a = k * math.pi / 9
        tube("malha", [(0.6 + math.cos(a) * 0.64, 0.55 + math.sin(a) * 0.64, 0.03), (0.6 + math.cos(a) * 0.2, 0.55 + math.sin(a) * 0.2, 0.28),
            (0.6 - math.cos(a) * 0.2, 0.55 - math.sin(a) * 0.2, 0.28), (0.6 - math.cos(a) * 0.64, 0.55 - math.sin(a) * 0.64, 0.03)], 0.02, m["rope"], 4)
    for r, z in ((0.55, 0.07), (0.4, 0.16), (0.26, 0.24)):
        B.anel(r, (0.6, 0.55, z), (0, 0, 0), m["rope"], "malha", esp=0.022, seg=18)
    for (x, y) in ((0.02, 0.4), (0.12, 0.08), (0.45, -0.08), (0.85, -0.02), (1.35, 0.5)):
        elipse((0.095, 0.095, 0.075), (x, y, 0.08), m["pinta_ocre"], "boia")
    for (x, y) in ((0.02, 0.8), (0.28, 0.0), (1.2, 0.35)):
        elipse((0.07, 0.07, 0.07), (x, y, 0.07), m["clay"], "peso")
    return ZERO


# ---------------------------------------------------------------- objetos de missão

def missao_mirra():
    """Jarro de mirra de Merit: bojo azul, tampa de cera, etiqueta e ramo."""
    m = mm()
    lathe([(0.12, 0.72), (0.09, 0.62), (0.2, 0.5), (0.25, 0.34), (0.2, 0.12), (0.12, 0.0)], (0.28, 0.28), m["pinta_azul"], "jarro", 16)
    for z in (0.3, 0.42):
        B.anel(0.245, (0.28, 0.28, z), (0, 0, 0), m["ouro"], "faixa", esp=0.03, seg=18)
    M.cylinder(0.13, 0.09, 0.7, m["pinta_vermelha"], 12, at=(0.28, 0.28), name="cera")
    tube("ramo", [(0.0, 0.05, 0.04), (0.15, -0.12, 0.08), (0.42, -0.2, 0.1)], 0.025, m["wood"], 5)
    for k in range(5):
        elipse((0.06, 0.05, 0.04), (0.02 + k * 0.09, 0.0 - k * 0.05, 0.12), m["musgo"], "folha")
    for (x, y) in ((-0.05, 0.35), (0.02, 0.48)):
        elipse((0.06, 0.05, 0.05), (x, y, 0.05), m["pinta_ocre"], "resina")
    return ZERO


def missao_tenaz():
    """Tenaz de Nakht: caixa de ferramentas aberta com a tenaz e o martelo por cima."""
    m = mm()
    box((0.5, 0.8, 0.3), (0.3, 0.42, 0.15), m["wood"], "caixa")
    box((0.42, 0.72, 0.04), (0.3, 0.42, 0.31), m["hole"], "vao")
    for y in (0.04, 0.8):
        box((0.54, 0.06, 0.32), (0.3, y, 0.16), m["bronze_v"], "cinta")
    for s in (-1, 1):
        tube("tenaz", [(0.3 + s * 0.1, 0.0, 0.36), (0.3 + s * 0.02, 0.5, 0.42), (0.3 - s * 0.1, 0.66, 0.42), (0.3 - s * 0.03, 0.86, 0.42)], 0.035, m["bronze"], 5)
    elipse((0.05, 0.05, 0.04), (0.3, 0.5, 0.45), m["ouro"], "pino")
    tube("cabo", [(0.02, 0.15, 0.02), (0.02, 0.15, 0.55)], 0.035, m["cedro"], 6)
    box((0.14, 0.3, 0.14), (0.02, 0.15, 0.58), m["basalto_claro"], "martelo")
    return ZERO


def missao_escala():
    """Escala de Adiam: prancheta de cedro com o mapa riscado, régua de bronze e rolo."""
    m = mm()
    for (x, y) in ((0.0, 0.1), (0.0, 0.75), (0.55, 0.42)):
        tube("perna", [(x, y, 0.0), (0.24, 0.42, 1.05)], 0.035, m["cedro"], 5)
    q = box((0.05, 0.78, 0.6), (0.1, 0.42, 0.68), m["wood"], "prancha", (0, 0.32, 0))
    box((0.02, 0.68, 0.5), (0.065, 0.42, 0.68), m["pano_creme"], "mapa", (0, 0.32, 0))
    tube("risco", [(-0.0, 0.2, 0.55), (0.03, 0.4, 0.68), (0.05, 0.55, 0.62), (0.09, 0.66, 0.82)], 0.016, m["pinta_vermelha"], 4)
    tube("regua", [(-0.06, 0.12, 0.42), (-0.06, 0.74, 0.42)], 0.03, m["ouro"], 5)
    r = M.cylinder(0.06, 0.5, 0.0, m["pano_creme"], 9, name="rolo")
    r.rotation_euler = (math.pi / 2, 0, 0.4)
    r.location = (-0.12, 0.62, 0.06)
    return ZERO


BIG = ((512, 460), (256, 400))
QUADROS = {}
for _k in (1, 2):
    for _n, _f in (("braseiro_pedra", braseiro_pedra), ("braseiro_cais", braseiro_cais), ("braseiro_ruina", braseiro_ruina), ("braseiro_casa", braseiro_casa)):
        QUADROS[f"{_n}_f{_k}"] = (lambda f=_f, k=_k: f(k), SMALL)
    QUADROS[f"bennu_braseiro_f{_k}"] = (lambda k=_k: bennu_braseiro(True, k), SMALL)
PECAS = {
    "braseiro_pedra": (braseiro_pedra, SMALL), "braseiro_cais": (braseiro_cais, SMALL), "braseiro_ruina": (braseiro_ruina, SMALL),
    "braseiro_casa": (braseiro_casa, SMALL), "bennu_braseiro": (lambda: bennu_braseiro(True), SMALL),
    "bennu_braseiro_apagado": (lambda: bennu_braseiro(False), SMALL),
    "adagas": (adagas, SMALL), "adagas_vazio": (lambda: adagas(False), SMALL),
    "casa_sal": (B.escala(casa_sal, 1.5), HOUSE), "templete_claustro": (lambda: templete(0), LARGE),
    "templete_ibis": (lambda: templete(1), LARGE), "arco_inteiro": (arco, PORTAL), "arco_ruina": (lambda: arco(1), PORTAL),
    "escada_sinos": (B.escala(escada, 0.72), MID), "muro_claustro": (muro_ruina, MID), "muro_ibis": (lambda: muro_ruina(1), MID),
    "bennu_altar": (B.escala(bennu_altar, 0.84), MID), "bennu_altar_aberto": (B.escala(lambda: bennu_altar(True), 0.84), MID),
    "coluna_a": (coluna_quebrada, SMALL), "coluna_b": (lambda: coluna_quebrada(1), SMALL),
    "rocha_a": (rochas, SMALL), "rocha_b": (lambda: rochas(1), SMALL), "cabeco": (cabeco, SMALL), "rede": (rede, SMALL),
    "missao_mirra": (missao_mirra, SMALL), "missao_tenaz": (missao_tenaz, SMALL), "missao_escala": (missao_escala, SMALL),
}

PECAS.update(QUADROS)

if __name__ == "__main__":
    B.BUILDERS.clear()
    B.BUILDERS.update({"rest_" + k: v for k, v in PECAS.items()})
    B.main()
