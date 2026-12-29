"""Vulto Sem Rosto: magro e curvado, manto de afogado que acaba em trapos e fumaça, faixas de linho
soltas nos braços, máscara de osso com o rosto raspado e uma foice de rede.
Uso (com o Python que tem o bpy): python tools/noite/criaturas/vulto.py   (grava em assets/sprites/noite_v1)"""
import math
from pathlib import Path

import numpy as np

from escultor import Corpo, desenha, monta
from malha import Malha, curva, ilumina

MANTO = ('0a0e1e', '141b34', '20294b', '2f3d66', '475c88', '6c84ad')
CAPA = ('0c1119', '18232d', '293a44', '3b525b', '527076', '7c9996')
LINHO = ('3a3540', '6b6262', '988c7e', 'c2b699', 'e4d9b8', 'fbf3da')
FAIXA = ('2b2731', '504a50', '77706a', '9e9482', 'c2b799', 'dfd5b6')
OSSO = ('4a4754', '7c7876', 'aaa294', 'd2c8b0', 'eee4c9', 'fffae8')
NEGRO = ('04060d', '070a14', '0b0f1c', '10162a')
FERRO = ('151a26', '2c3645', '4b5a6a', '73858f', 'a3b4b8', 'dce8e6')
FIO = ('5d6f7c', '8fa3ab', 'c0d0d2', 'eef8f4')
MADEIRA = ('1d1512', '3d2a1e', '64472f', '8f6a45')
OURO = ('3a2614', '71491d', 'b07a2a', 'e0ae48', 'ffe08a')
CORDA = ('2a2220', '53443a', '7e6a54', 'a89272')
PECAS = [MANTO, CAPA, LINHO, FAIXA, OSSO, NEGRO, FERRO, FIO, MADEIRA, OURO, CORDA]
P_MANTO, P_CAPA, P_LINHO, P_FAIXA, P_OSSO, P_NEGRO, P_FERRO, P_FIO, P_MADEIRA, P_OURO, P_CORDA = range(len(PECAS))
OLHO = '9fdcff'
TAMANHO = 1.0
# O linho, o osso, o ouro e a lâmina guardam um pouco da própria cor no escuro.
PROPRIO = {P_LINHO: .30, P_FAIXA: .24, P_OSSO: .24, P_OURO: .55, P_FERRO: .22, P_FIO: .34, P_MADEIRA: .30, P_CORDA: .30, P_CAPA: .10}

CLIPES = {
    'idle': (True, [4] * 8, {}),
    'walk': (True, [3] * 8, {}),
    'attack': (False, [1, 1, 2, 2, 1, 1, 2, 2, 2, 3], {'antecipacao': 2, 'contato': 7, 'recuperacao': 11}),
    'attack_b': (False, [1, 1, 2, 2, 1, 1, 2, 2, 2, 3], {'antecipacao': 2, 'contato': 7, 'recuperacao': 11}),
    'hurt': (False, [1, 2, 1, 1], {}),
    'stagger': (False, [2, 3, 3, 3, 3, 3], {}),
    'death': (False, [2, 2, 2, 2, 2, 2, 2], {}),
}


def chave(quadros, t):
    """Interpola dicionários de pose em t de 0 a 1."""
    if t <= quadros[0][0]:
        return dict(quadros[0][1])
    for (t0, a), (t1, b) in zip(quadros, quadros[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0)
            return {n: tuple(x + (y - x) * k for x, y in zip(a[n], b[n])) if isinstance(a[n], tuple) else a[n] + (b[n] - a[n]) * k for n in a}
    return dict(quadros[-1][1])


# mao e outra: mãos (frente, direita, altura). corte: rumo da lâmina (giro no chão, subida).
# inclina: tronco para a frente; arrasta: quanto o pano fica para trás; abre: garra da mão livre.
BASE = dict(inclina=5.0, sobe=0.0, mao=(10., 11., 25.), outra=(9., -10., 27.), corte=(.15, -.35), arrasta=2.5, cabeca=0.0, vira=0.0, gira=0.0, abre=.4)


def pose(clipe, i, n):
    t = i / n
    o, q = math.sin(t * math.tau), math.cos(t * math.tau)
    if clipe == 'idle':
        return dict(BASE, sobe=1.4 * o, mao=(10 + .5 * q, 11, 25 + .8 * o), outra=(9 - .5 * q, -10, 27 - 1.2 * o), cabeca=.7 * o, vira=.10 * q, abre=.4 + .25 * o, arrasta=2.5 + q)
    if clipe == 'walk':
        return dict(BASE, inclina=9.0, sobe=2 + 1.8 * o, arrasta=15.0 + 2 * q, mao=(6 + 1.5 * o, 13, 27), outra=(17 - 2 * o, -8, 35 + 1.5 * q), corte=(-.5, -.5), cabeca=2.0 + .5 * o, abre=.9)
    f = i / (n - 1)
    if clipe == 'attack':            # de cima para baixo, na diagonal
        arma = dict(BASE, inclina=-3.0, mao=(-5., 12., 57.), corte=(.3, 1.35), outra=(16., -7., 38.), gira=.55, sobe=3., vira=-.25, arrasta=-1., abre=1.)
        return chave([(0, BASE), (.22, arma), (.38, dict(arma, inclina=-5.0, mao=(-8., 11., 58.), corte=(.4, 1.7), sobe=4.5, gira=.7)),
                      (.52, dict(BASE, inclina=15.0, mao=(23., 3., 38.), corte=(-.2, .35), outra=(-2., -13., 33.), gira=-.3, sobe=1., arrasta=11., abre=1.)),
                      (.64, dict(BASE, inclina=17.0, mao=(20., -9., 17.), corte=(-.9, -.55), outra=(-8., -13., 36.), gira=-.65, arrasta=12., abre=1.)),
                      (.80, dict(BASE, inclina=12.0, mao=(16., -6., 17.), corte=(-.8, -.6), outra=(-3., -13., 31.), gira=-.4, arrasta=7.)), (1, BASE)], f)
    if clipe == 'attack_b':          # de volta, na altura do peito
        arma = dict(BASE, inclina=2.0, mao=(5., -12., 36.), corte=(-1.7, .15), outra=(-5., -12., 29.), gira=-.75, sobe=2., vira=.3, arrasta=1.)
        return chave([(0, dict(BASE, mao=(15., 1., 24.), gira=-.3)), (.22, arma), (.38, dict(arma, mao=(1., -14., 38.), corte=(-2.1, .2), gira=-.95, sobe=3.)),
                      (.52, dict(BASE, inclina=13.0, mao=(25., 0., 35.), corte=(.1, .05), outra=(-4., -13., 30.), gira=.15, arrasta=10.)),
                      (.64, dict(BASE, inclina=12.0, mao=(15., 19., 33.), corte=(1.4, .1), outra=(3., -14., 31.), gira=.75, arrasta=10., abre=1.)),
                      (.80, dict(BASE, inclina=9.0, mao=(13., 17., 29.), corte=(1.1, -.1), gira=.5, arrasta=6.)), (1, BASE)], f)
    if clipe == 'hurt':
        k = (.5, 1.0, .7, .25)[i]
        return dict(BASE, inclina=5 - 15 * k, sobe=k, mao=(10 + 3 * k, 11 + 4 * k, 25 + 10 * k), outra=(9 + 5 * k, -10 - 5 * k, 27 + 11 * k), cabeca=-3 * k, vira=.4 * k, arrasta=2.5 - 9 * k, abre=1.)
    if clipe == 'stagger':
        k = math.sin(math.pi * min(1, (i + 1) / n * 1.05))
        return dict(BASE, inclina=5 + 8 * k + 2 * math.sin(i * 1.9), sobe=-4 * k, mao=(9, 12, 25 - 11 * k), outra=(13, -4, 27 + 14 * k), cabeca=3 * k, vira=.5 * math.sin(i * 1.7) * k, corte=(.3, -1.1), abre=.8)
    return dict(BASE, inclina=5 - 14 * f, sobe=6 * f, mao=(10 - 5 * f, 11 + 7 * f, 25 + 20 * f), outra=(9 - 4 * f, -10 - 8 * f, 27 + 19 * f), cabeca=-3.5 * f, corte=(.3, .8), arrasta=2.5 - 4 * f, abre=1.)


def ondas(a, semente, freq=(3, 5, 8)):
    """Ruído suave que dá a volta no corpo."""
    r = np.random.default_rng(semente).random((len(freq), 2))
    return sum(np.sin(k * a + r[i, 0] * math.tau) * (.6 + .4 * r[i, 1]) for i, k in enumerate(freq)) / len(freq)


def trapos(a, quantos, semente, curto, longo):
    """Barra rasgada em pontas: até onde o pano chega em cada ângulo."""
    x = (a / math.tau * quantos) % quantos
    k = x.astype(int)
    r = np.random.default_rng(semente).random(quantos + 1)
    dente = 1 - np.abs((x - k) - .5) * 2
    return curto + (longo - curto) * dente ** .8 * (.35 + .65 * r[k])


def modelo(clipe, i, n):
    p = pose(clipe, i, n)
    t = i / n * math.tau
    m, c = Malha(), Corpo()
    alto = 3 + p['sobe']
    arr = p['arrasta']
    vivo = 1.8 if clipe in ('walk', 'attack', 'attack_b', 'hurt') else 1.0
    cg, sg = math.cos(p['gira']), math.sin(p['gira'])

    def dobra(z):
        k = np.clip((np.asarray(z, float) - 22) / 26, 0, None)
        return p['inclina'] * k ** 1.3

    def tronco(x, y, z):
        """Do corpo para o mundo: gira os ombros e curva as costas."""
        x, y, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float))
        k = np.clip((z - 24) / 16, 0, 1)
        g = p['gira'] * k
        return np.stack([x * np.cos(g) - y * np.sin(g) + dobra(z), x * np.sin(g) + y * np.cos(g), z + alto - np.abs(p['inclina']) * .02 * np.clip(z - 40, 0, None)], -1)

    # --- túnica: peito cavado, cintura fina, saia de pregas que se abre em trapos
    nu, nv = 120, 46
    a = np.arange(nu) / nu * math.tau
    v = np.linspace(0, 1, nv)
    V, A = np.meshgrid(v, a, indexing='ij')
    perfil = curva([(47, 3.4, 5.4), (42, 4.3, 6.4), (36, 3.6, 4.9), (31, 3.0, 3.9), (26, 3.7, 4.6), (17, 5.4, 6.2), (7, 7.2, 8.2), (-4, 9.2, 10.2)], nv)
    Z, RX, RY = (np.repeat(perfil[:, k:k + 1], nu, 1) for k in range(3))
    baixo = np.clip((30 - Z) / 32, 0, 1)
    prega = 1 + baixo ** .8 * (.17 * np.sin(8 * A + .9 * np.sin(t) + 2.2 * baixo) + .10 * np.sin(13 * A - t + 1.3)) + .05 * (1 - baixo) * np.sin(9 * A)
    X, Y = np.cos(A) * RX * prega, np.sin(A) * RY * prega
    pts = tronco(X, Y, Z)
    lento = baixo ** 1.7
    pts[..., 0] -= arr * lento * (1.35 + .45 * np.cos(A + math.pi))
    pts[..., 0] += vivo * .8 * lento * np.sin(t - 3.2 * baixo + 2 * A)
    pts[..., 1] += vivo * 1.1 * lento * np.sin(t - 2.6 * baixo)
    pts[..., 2] += np.abs(arr) * .10 * lento * (1 - np.cos(A)) * 2
    fim = trapos(A, 11, 5, .80, 1.06)
    m.grade(pts, P_MANTO, vale=(V < fim)[:-1], fecha=True)
    # Por dentro da saia, só escuro.
    m.tubo([(*tronco(0, 0, 30), 2.5), (-arr * .12, 0, 20 + alto, 4.4), (-arr * .45, 0, 12 + alto, 4.6)], P_NEGRO, lados=14)

    # --- capa de rede velha: anel curto nos ombros e o pano comprido às costas
    nv = 22
    V, A = np.meshgrid(np.linspace(0, 1, nv), a, indexing='ij')
    perfil = curva([(50.5, 3.2, 3.2), (49.2, 4.6, 6.4), (46.4, 5.4, 8.6), (43, 6.0, 9.4), (38.5, 6.2, 9.6)], nv)
    Z, RX, RY = (np.repeat(perfil[:, k:k + 1], nu, 1) for k in range(3))
    prega = 1 + V ** 1.5 * (.09 * np.sin(9 * A + 1) + .06 * np.sin(14 * A + t))
    pts = tronco(np.cos(A) * RX * prega, np.sin(A) * RY * prega, Z)
    pts[..., 0] -= arr * .10 * V ** 2
    m.grade(pts, P_CAPA, vale=(V < trapos(A, 13, 9, .58, 1.05))[:-1], fecha=True)

    nu2, nv2 = 60, 44
    V, U = np.meshgrid(np.linspace(0, 1, nv2), np.linspace(-1, 1, nu2), indexing='ij')
    ang = math.pi + U * 1.25
    Z = 47 - 36 * V
    bate = np.sin(t - 4.2 * V + 1.4 * U)
    larg = 8.4 - 1.6 * np.sin(V * 2.4) + 2.0 * V
    X = np.cos(ang) * (5.4 + 1.6 * V) - .8
    Y = np.sin(ang) * larg * (1 + .05 * np.sin(9 * U + 2))
    pts = tronco(X, Y, np.maximum(Z, 30))
    pts[..., 2] += np.minimum(Z - 30, 0)
    solto = V ** 1.4
    pts[..., 0] -= solto * (arr * .95 + 1.5) + V * (.9 * np.sin(8 * U + 1.5 * V + .6 * math.sin(t))) - vivo * 1.3 * solto * bate
    pts[..., 1] += vivo * .9 * solto * np.sin(t - 3 * V)
    pts[..., 2] += solto * (abs(arr) * .42 + vivo * .8 * bate)
    barra = trapos((U + 1) / 2 * math.tau * .999, 8, 21, .62, 1.0)
    rasgo = (np.abs(U - .34) < .05 * (V - .45) * 2) | (np.abs(U + .46) < .06 * (V - .55) * 2)
    furo = ((U - .02) / .10) ** 2 + ((V - .55) / .07) ** 2 < 1
    m.grade(pts, P_CAPA, vale=((V < barra) & ~rasgo & ~furo)[:-1, :-1])

    # --- colar largo de ouro gasto e corda na cintura com o amuleto
    for r, z, falta in ((5.2, 46.6, .9), (6.2, 44.6, 1.05)):
        b = np.linspace(-falta, falta, 9)
        q = tronco(np.cos(b) * (r + .9), np.sin(b) * (r + 2.6), np.full(9, z) - .6 * np.cos(b))
        m.tubo(np.hstack([q, np.full((9, 1), .72)]), P_OURO, lados=7, n=30)
    b = np.linspace(0, math.tau, 13)
    m.tubo(np.hstack([tronco(np.cos(b) * 3.7, np.sin(b) * 4.6, np.full(13, 31.) - .5 * np.cos(b)), np.full((13, 1), .85)]), P_CORDA, lados=7, n=48)
    pende = .5 * math.sin(t) - arr * .15
    for y, comp in ((1.4, 9), (-.4, 12)):
        q0 = tronco(4.1, y, 31)
        m.tubo([(*q0, .7), (q0[0] + .8 + pende * .4, q0[1], q0[2] - comp * .5, .6), (q0[0] + .6 + pende, q0[1] + .3, q0[2] - comp, .45)], P_CORDA, lados=6)
    q0 = tronco(4.7, .5, 30.4)
    m.bola(q0, (.9, 1.7, 1.7), P_OURO, n=12)

    # --- braços: manga rasgada e larga, antebraço enfaixado, mão de osso
    def braco(alvo, lado):
        o = tronco(-.3, 7.2 * lado, 46.2)
        b = np.array((alvo[0] + float(dobra(alvo[2])) * .35, alvo[1], alvo[2] + alto))
        reto = b - o
        longe = np.linalg.norm(reto)
        if longe > 25.4:
            b, longe = o + reto * 25.4 / longe, 25.4
        sobra = math.sqrt(max(0, 13 ** 2 - (longe / 2) ** 2))
        fora = np.array((-.55, lado * .55, -.62))
        ex = (b - o) / longe
        fora -= fora @ ex * ex
        cot = (o + b) / 2 + fora / np.linalg.norm(fora) * sobra
        m.tubo([(*cot, 1.7), (*(cot * .5 + b * .5), 1.75), (*b, 1.25)], P_LINHO, lados=10, n=26, listras=(P_FAIXA, 11))
        # Manga: tubo que se abre e cai pelo lado de baixo.
        nv3, nu3 = 22, 36
        meio = cot * .52 + b * .48
        cam = curva([(*o, 3.5), (*(o * .5 + cot * .5), 3.0), (*cot, 3.0), (*meio, 3.7)], nv3)
        eixo = np.gradient(cam[:, :3], axis=0)
        eixo /= np.linalg.norm(eixo, axis=1)[:, None]
        baixo3 = np.array((0, 0, -1.)) - (eixo @ np.array((0, 0, -1.)))[:, None] * eixo
        baixo3 /= np.linalg.norm(baixo3, axis=1)[:, None] + 1e-6
        lado3 = np.cross(eixo, baixo3)
        th = np.arange(nu3) / nu3 * math.tau
        vv = np.linspace(0, 1, nv3)[:, None]
        r = cam[:, 3:4] * (1 + .10 * np.sin(5 * th + 1)[None] * vv)
        queda = np.maximum(0, np.cos(th))[None] ** 1.5 * np.clip(vv - .45, 0, 1) ** 1.3 * 13
        q = cam[:, None, :3] + baixo3[:, None] * (np.cos(th)[None] * r)[..., None] + lado3[:, None] * (np.sin(th)[None] * r)[..., None]
        q[..., 2] -= queda
        q[..., 0] -= queda * (.06 * arr + .10 * vivo * math.sin(t + lado))
        m.grade(q, P_CAPA, vale=(np.broadcast_to(vv, (nv3, nu3)) < trapos(np.broadcast_to(th, (nv3, nu3)), 7, 31 + lado, .80, 1.1))[:-1], fecha=True)
        # Pontas soltas das faixas.
        for k, (onde, comp) in enumerate(((.62, 13), (.86, 9))):
            s0 = cot * (1 - onde) + b * onde
            f = t + k * 1.7 + lado
            fita = curva([s0, s0 + (-.8 - .12 * arr, lado * .4, -comp * .35), s0 + (-1.2 - .42 * arr + vivo * .9 * math.sin(f), lado * .6, -comp * .68 + .10 * abs(arr)),
                          s0 + (-1.6 - .85 * arr + vivo * 1.8 * math.sin(f - .9), lado * .8 + vivo * math.cos(f), -comp + .28 * abs(arr))], 16)
            w = np.linspace(1.5, .5, 16)[:, None] * np.array((.55, .85, 0))
            m.grade(np.stack([fita - w, fita, fita + w], 1), P_LINHO)
        return b, (b - cot) / np.linalg.norm(b - cot)

    def dedos(b, eixo, abre):
        ac = np.cross(eixo, (0, 0, 1.))
        ac /= np.linalg.norm(ac) + 1e-6
        cima = np.cross(ac, eixo)
        m.tubo([(*b, 1.2), (*(b + eixo * 2.2), 1.45)], P_OSSO, lados=8)
        for k in (-1.4, -.5, .5, 1.4):
            r = b + eixo * 2.2 + ac * k * .8
            m.tubo([(*r, .62), (*(r + eixo * 2.4 + ac * k * abre * .8 + cima * .5), .55), (*(r + eixo * (3.0 + 1.6 * abre) + ac * k * abre * 1.5 - cima * (1.8 - .9 * abre)), .28)], P_OSSO, lados=6, n=9)

    b, eixo = braco(p['outra'], -1)
    dedos(b, eixo, p['abre'])
    mao, eixo = braco(p['mao'], 1)
    m.bola(mao + eixo * 1.3, (1.75, 1.75, 1.6), P_OSSO, n=10)

    # --- foice de rede: cabo curto e um crescente largo, com o fio claro
    giro, sobe = p['corte']
    fr = np.array((math.cos(giro) * math.cos(sobe), math.sin(giro) * math.cos(sobe), math.sin(sobe)))
    la = np.array((-math.sin(giro) * .25, math.cos(giro) * .25, 0)) + np.cross(fr, (0, 1, 0))
    la -= la @ fr * fr
    la /= np.linalg.norm(la)
    if la[2] > 0:
        la = -la
    norma = np.cross(fr, la)
    base = mao + eixo * 1.3
    m.tubo([(*(base - fr * 5), .8), (*(base - fr * 4), 1.05), (*(base + fr * 6), .95)], P_MADEIRA, lados=8, listras=(P_CORDA, 5))
    forma = curva([(5, 0, .8), (10, -3.4, 1.5), (16, -3.6, 2.0), (20.5, -.2, 2.0), (22, 5.2, 1.5), (20.2, 10.2, .9), (17.4, 13.4, .15)], 34)
    tang = np.gradient(forma[:, :2], axis=0)
    tang /= np.linalg.norm(tang, axis=1)[:, None]
    nor = np.stack([-tang[:, 1], tang[:, 0]], 1)
    colunas = []
    for k, esp in ((-1, .0), (-.35, .55), (.45, .4), (1, .0), (.45, -.4), (-.35, -.55)):
        xy = forma[:, :2] + nor * forma[:, 2:3] * k
        colunas.append(base + fr * xy[:, :1] + la * xy[:, 1:] + norma * esp)
    m.grade(np.stack(colunas, 1), np.tile(np.array([P_FERRO, P_FERRO, P_FIO, P_FIO, P_FERRO, P_FERRO]), (33, 1)), fecha=True)

    # --- cabeça: capuz fundo, máscara comprida de osso
    hx = tronco(3.4 + p['cabeca'] * .5, 0, 54.5 - .25 * max(0, p['cabeca']))
    cv, sv = math.cos(p['vira'] + p['gira'] * .5), math.sin(p['vira'] + p['gira'] * .5)

    def rosto(x, y, z):
        x, y, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float))
        x = x - z * .10                 # queixo recolhido, testa à frente
        return np.stack([x * cv - y * sv + hx[0], x * sv + y * cv + hx[1], z + hx[2]], -1)

    def bola(centro, raios, peca, molda=None, q=22):
        th, az = np.meshgrid(np.linspace(0, math.pi, q), np.arange(q) / q * math.tau, indexing='ij')
        e = np.stack([np.sin(th) * np.cos(az), np.sin(th) * np.sin(az), np.cos(th)], -1)
        if molda:
            e = molda(e)
        e = e * raios + centro
        m.grade(rosto(e[..., 0], e[..., 1], e[..., 2]), peca, fecha=True)

    def afina(e):
        e = e.copy()
        e[..., 1] *= 1 - .42 * np.clip(-e[..., 2], 0, 1) ** 1.4
        e[..., 0] *= 1 - .10 * np.clip(-e[..., 2], 0, 1)
        return e
    bola((-.4, 0, 0), (4.3, 4.3, 5.9), P_NEGRO)
    bola((2.5, 0, -1.0), (3.7, 3.45, 5.8), P_OSSO, afina)
    # Capuz: aberto na frente, com a aba avançada e a ponta caída para trás.
    nv, nu = 30, 56
    V, U = np.meshgrid(np.linspace(0, 1, nv), np.linspace(0, 1, nu), indexing='ij')
    r = np.interp(V, (0, .10, .25, .5, .75, 1), (.1, 2.9, 4.6, 5.2, 4.7, 5.8))
    zc = np.interp(V, (0, .10, .25, .5, .75, 1), (8.0, 7.4, 5.4, .4, -4.6, -8.2))
    abre = np.interp(V, (0, .12, .3, .6, 1), (.10, .85, 1.45, 1.80, 1.45))
    fi = abre + U * (math.tau - 2 * abre)
    tras = np.clip(-np.cos(fi), 0, 1)
    X = np.cos(fi) * r * 1.08 + np.clip(np.cos(fi), 0, 1) * 1.1 * (1 - V)
    ponta = tras ** 2.5 * np.exp(-((V - .40) / .24) ** 2)
    X -= ponta * (4.2 + .22 * arr) + tras * np.clip(V - .6, 0, 1) * 5.5
    zc = zc - ponta * (2.2 - .10 * arr)
    r2 = 1 + .035 * np.sin(6 * fi + 7 * V)
    casca = rosto(X, np.sin(fi) * r * r2, zc)
    m.grade(casca, P_CAPA)
    aba = np.concatenate([casca[::-1, 0], casca[1:, -1]])[::3]
    m.tubo(np.hstack([aba, np.full((len(aba), 1), .72)]), P_CAPA, lados=7, n=60)

    # O nome raspado: três riscos na diagonal, duas fendas vazias e um brilho frio lá no fundo.
    def frente(y, z):
        k = 1 - (y / 3.45) ** 2 - ((z + 1.0) / 5.6) ** 2
        return rosto(2.5 + 3.7 * math.sqrt(max(0, k)) + .1, y, z)
    for y in (-1.9, 1.9):
        for dy in (-.6, .1, .8):
            c.ponto(*frente(y + dy, .75), '141828', 1.5)
        c.luz(*frente(y, .1), OLHO, 6.5, .42, 1.6)
    for k in np.linspace(0, 1, 9):
        c.ponto(*frente(2.3 - 3.2 * k, 3.6 - 7.4 * k), '6d6870', 1.3)
    for k in np.linspace(0, 1, 5):
        c.ponto(*frente(-.2 - 1.7 * k, -1.8 - 2.2 * k), '8a8580', 1.3)

    # --- fumaça
    for k in range(9):
        g = (k * .37 + i / n) % 1
        an = k * 2.4 + t * .3
        c.cisco(math.cos(an) * (9 + 5 * g) - arr * (.8 + .7 * g), math.sin(an) * (8 + 5 * g), 1 + 13 * g, ('364d88', '233262')[k % 2])
    c.some = (9 + alto * .3, -3.5, (P_MANTO, P_CAPA, P_NEGRO))   # só o pano vira fumaça
    if clipe == 'death':
        c.queima = ((i + .4) / n) ** .8
        for k in range(18):
            an = k * 2.4
            c.cisco(math.cos(an) * (6 + i * 2.2), math.sin(an) * (6 + i * 2.2), 8 + k * 3 + i * 4, ('364d88', '5270b0')[k % 2])
    c.pecas = [(None, rampa, 0) for rampa in PECAS]
    return m, c


def quadro(clipe, i, n, direcao):
    malha, corpo = modelo(clipe, i, n)
    geo = ilumina(malha, direcao, len(PECAS), TAMANHO)
    return desenha(corpo, direcao, semente=11, borda=('5a7cc4', .36), tamanho=TAMANHO, geometria=geo, proprio=PROPRIO)


if __name__ == '__main__':
    print(monta('vulto', CLIPES, Path(__file__).resolve().parents[3] / 'assets/sprites/noite_v1', quadro, 58.0))
