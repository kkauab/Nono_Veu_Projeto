"""Cabelo, fitas e pontas soltas: cordas de Verlet no espaço da armadura, assadas quadro a quadro.

Uma simulação por clipe serve para as 8 direções (no render só o corpo inteiro gira).
As fitas das mãos também aceitam um GUIA escrito na pose (chicote, laço): ver `curva_guia`.
Nada de sorteio: o mesmo clipe dá sempre os mesmos quadros.
"""
import math

import numpy as np

from figurino_irmas import CORDAS, N

SUB = 5                       # subpassos por tique (1/24 s)
GRAV = 7.0                    # abaixo de 9,8: linho e cabelo caem com peso de luto, sem pressa
FREIO = {"fita": .975, "pano": .93, "cabelo": .90}
CHAO = .025
NOMES = [c["nome"] for c in CORDAS]
FITA = {lado: NOMES.index("fita_" + lado) for lado in ("r", "l")}


def curva_guia(mao, g, compr):
    """Curva da fita: sai da mão no azimute `a` (0 frente, + esquerda dela) e elevação `e`, e gira `ca`/`c` graus
    ao longo do comprimento; `onda` ondula na vertical. `ca` de volta inteira = laço; `c` = arco do chicote."""
    p = np.array(mao, float)
    pts, passo = [p.copy()], compr / (N - 1)
    for i in range(1, N):
        s = (i - .5) / (N - 1)
        a, e = math.radians(g["a"] + g["ca"] * s), math.radians(g["e"] + g["c"] * s)
        p = p + passo * np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])
        q = p.copy()
        q[2] = max(q[2] + g["onda"] * math.sin(s * 9.0 + g["fase"]) * s, CHAO)
        pts.append(q)
    return np.array(pts)


def _capsulas(m):
    peito, cint = m["peito"], m["cintura"]
    pe = (m["pernas"][0][2] + m["pernas"][1][2]) / 2
    corpo = [(m["cabeca"], m["cabeca"] + np.array([0, 0, -.03]), .118, .100), (peito + np.array([0, 0, .06]), peito, .085, .135),
             (peito, cint, .140, .135), (cint, np.array([pe[0], pe[1], .0]), .150, .235)]
    bracos = []
    for om, cot, mao in m["bracos"]:
        bracos += [(om, cot, .062, .050), (cot, mao, .050, .036)]
    return corpo, bracos


def _empurra(p, livre, caps, folga):
    for a, b, ra, rb in caps:
        ab = b - a
        t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        d = p - (a + t[..., None] * ab)
        dist = np.linalg.norm(d, axis=-1)
        r = ra + (rb - ra) * t + folga
        dentro = (dist < r) & livre
        p[dentro] += (d / np.maximum(dist, 1e-6)[..., None] * (r - dist)[..., None])[dentro]


def simular(tiques, laco, voltas=3):
    """tiques: por tique, dict {medida, fita_r, fita_l, vento}. Devolve o estado (pontos, barra) de cada tique."""
    nc = len(CORDAS)
    fita = np.array([c["tipo"] == "fita" for c in CORDAS])
    freio = np.array([FREIO[c["tipo"]] for c in CORDAS])[:, None, None]
    folga = np.array([.030 if c["tipo"] == "cabelo" else .022 for c in CORDAS])[:, None] * np.ones(N)
    folga[[n.startswith("testa") for n in NOMES]] = .065          # por cima do cabelo
    freia_subida = np.array([.10 if c["tipo"] == "fita" else .55 for c in CORDAS])[:, None]
    livre = np.ones((nc, N), bool)
    livre[:, 0] = False
    seq = list(range(len(tiques)))
    ordem = seq * voltas if laco else [0] * 36 + seq              # golpe: assenta 1,5 s na primeira pose
    m = tiques[ordem[0]]["medida"]
    p = np.repeat(m["ancoras"][:, None, :], N, 1)
    for i, c in enumerate(CORDAS):
        p[i, :, 2] -= np.linspace(0, c["compr"], N)
        if c["tipo"] == "fita":
            p[i, :, 0] += np.linspace(0, .3, N) * (-1 if c["nome"].endswith("_r") else 1)
    p[..., 2] = np.maximum(p[..., 2], CHAO)
    q, barra, vbar = p.copy(), np.zeros(2), np.zeros(2)
    saida, relogio, h = {}, 0.0, 1 / 24 / SUB
    antes = m
    giro = 2 * math.pi * 24 * max(1, round(len(seq) / 48)) / len(seq)          # a brisa fecha junto com o clipe
    for passo, k in enumerate(ordem):
        tq = tiques[k]
        m = tq["medida"]
        compr = np.array([c["compr"] for c in CORDAS])
        for lado, i in FITA.items():
            compr[i] *= tq["fita_" + lado]["compr"]
        seg = (compr / (N - 1))[:, None, None]
        vento = np.array(tq["vento"], float)
        corpo, bracos = _capsulas(m)
        guiada = np.zeros(nc, bool)
        for lado, i in FITA.items():
            guiada[i] = tq["fita_" + lado]["w"] > .3
        solto = livre & ~fita[:, None]
        solto[:, :3] = False
        for sub in range(SUB):
            relogio += h
            anc = antes["ancoras"] + (m["ancoras"] - antes["ancoras"]) * (sub + 1) / SUB
            brisa = .35 * np.sin(relogio * giro +np.arange(N) * .5)[None, :, None] * np.array([1.0, .45, 0])
            novo = p + (p - q) * freio + (np.array([0, 0, -GRAV]) + vento + brisa) * h * h
            sobe = np.maximum(novo[..., 2] - p[..., 2], 0)          # pano e cabelo pesam: quase não voam para cima
            novo[..., 2] -= sobe * freia_subida
            q, p = p, novo
            for lado, i in FITA.items():
                g = tq["fita_" + lado]
                if g["w"] > 0:
                    w = 1 - (1 - min(.97, g["w"])) ** (2 / SUB)
                    p[i] += (curva_guia(anc[i], g, compr[i]) - p[i]) * w
            for _ in range(12):
                for par in (0, 1):                      # elos pares e ímpares alternados: estável e rápido
                    p[:, 0] = anc
                    d = p[:, 1:] - p[:, :-1]
                    L = np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-6)
                    corr = d * (1 - seg / L) * .5
                    corr[:, 1 - par::2] = 0
                    p[:, :-1] += corr
                    p[:, 1:] -= corr
                p[:, 0] = anc
            _empurra(p, livre & ~guiada[:, None], corpo, folga)
            _empurra(p, solto, bracos, folga)
            fundo = p[..., 2] < CHAO
            p[fundo, 2] = CHAO
            q[fundo] += (p[fundo] - q[fundo]) * .55       # atrito no chão
            # barra da saia: mola que atrasa em relação ao quadril
            alvo = vento[:2] * .016 - (m["cintura"][:2] - antes["cintura"][:2]) * 1.6
            vbar += ((alvo - barra) * 60 - vbar * 8) * h
            barra = barra + vbar * h
        antes = m
        if passo >= len(ordem) - len(seq):
            saida[k] = (p.copy(), barra.copy())
    return [saida[k] for k in seq]
