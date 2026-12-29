"""Chacal de Cinza: um bicho de cinza seca com brasa por dentro das rachaduras.
Uso: python3 tools/noite/criaturas/chacal.py   (grava em assets/sprites/noite_v1)"""
import math
from pathlib import Path

import numpy as np

from escultor import Corpo, desenha, monta
from vulto import chave

CINZA = ('16161e', '292a34', '41424e', '62646f', '8f9098')
CABECA = ('1b1b24', '34353f', '55565f', '7d7f88', 'aeaeb2')
ESCURO = ('121219', '20212a', '33343f', '4c4e59')
DENTE = 'f4ecd4'
BRASA, QUENTE, OLHO = 'e8672a', 'ffc75e', 'ffb43c'

CLIPES = {
    'idle': (True, [5] * 6, {}),
    'walk': (True, [2] * 8, {}),
    'attack': (False, [2, 2, 4, 1, 2, 2, 3, 3], {'antecipacao': 2, 'contato': 10, 'recuperacao': 13}),
    'attack_b': (False, [2, 2, 4, 1, 2, 2, 3, 3], {'antecipacao': 2, 'contato': 10, 'recuperacao': 13}),
    'hurt': (False, [1, 2, 1, 1], {}),
    'stagger': (False, [2, 3, 3, 3, 3, 3], {}),
    'death': (False, [2, 2, 2, 2, 2, 2], {}),
}
# frente/tras: altura do peito e da anca; patas: (avanço, altura) de FE, FD, TE, TD;
# pesc: subida do pescoço; boca: abertura; rabo: subida; vira: a cabeça para o lado.
BASE = dict(frente=22.0, tras=21.0, fe=(0., 0.), fd=(1., 0.), te=(0., 0.), td=(-1., 0.), pesc=9.0, longe=9.0, boca=0.0, rabo=-6.0, vira=0.0, avanca=0.0, orelha=0.0)


def pose(clipe, i, n):
    t = i / n
    o = math.sin(t * math.tau)
    if clipe == 'idle':
        return dict(BASE, frente=21.6 + .7 * o, tras=21 + .4 * o, pesc=9 + .8 * o, rabo=-6 + 1.5 * o, vira=.6 * math.sin(t * math.tau + 1))
    if clipe == 'walk':              # galope: patas de trás empurram, as da frente alcançam
        def pata(fase, abre):
            a = (t + fase) * math.tau
            return (abre * math.cos(a), max(0.0, 7 * math.sin(a)))
        s = math.sin(t * math.tau + .6)
        return dict(BASE, frente=21 + 2.6 * s, tras=20.5 - 2.6 * s, fe=pata(.02, 12), fd=pata(.14, 12), te=pata(.52, 12), td=pata(.64, 12),
                    pesc=5 - 1.5 * s, longe=12, rabo=2 + 3 * o, orelha=2.5, boca=1.0)
    if clipe in ('attack', 'attack_b'):   # encolhe, salta e fecha a boca
        v = 2.4 if clipe == 'attack' else -2.4
        arma = dict(BASE, frente=14.5, tras=20.0, fe=(5., 0.), fd=(6., 0.), te=(-3., 0.), td=(-4., 0.), pesc=3.0, longe=8.0, boca=1.5, rabo=4.0, avanca=-6.0, vira=v, orelha=3.0)
        salto = dict(BASE, frente=30.0, tras=24.0, fe=(12., 20.), fd=(14., 17.), te=(-11., 5.), td=(-13., 4.), pesc=5.0, longe=12.0, boca=6.0, rabo=5.0, avanca=5.0, orelha=3.0, vira=v * .3)
        morde = dict(BASE, frente=24.0, tras=23.0, fe=(10., 6.), fd=(11., 4.), te=(-5., 2.), td=(-7., 0.), pesc=1.0, longe=13.0, boca=0.6, rabo=2.0, avanca=7.0, vira=-v, orelha=3.0)
        return chave([(0, BASE), (.16, arma), (.30, dict(arma, frente=13.5, avanca=-7.0)), (.44, salto), (.58, morde),
                      (.72, dict(morde, frente=19.0, fe=(5., 0.), fd=(6., 0.), te=(-2., 0.), td=(-3., 0.), avanca=4.0)), (1, BASE)], i / (n - 1))
    if clipe == 'hurt':
        f = (.5, 1.0, .7, .25)[i]
        return dict(BASE, frente=22 - 3 * f, pesc=9 + 3 * f, longe=9 - 4 * f, vira=5 * f, avanca=-4 * f, fe=(5 * f, 2 * f), boca=4 * f, rabo=-6 - 3 * f, orelha=3 * f)
    if clipe == 'stagger':
        f = math.sin(math.pi * min(1, (i + 1) / n * 1.05))
        return dict(BASE, frente=22 - 9 * f, tras=21 - 3 * f, pesc=9 - 7 * f, vira=3 * math.sin(i * 1.8) * f, fe=(5 * f, 0.), fd=(-3 * f, 0.), te=(-4 * f, 0.), rabo=-9., boca=2 * f, orelha=2 * f)
    f = i / (n - 1)
    return dict(BASE, frente=22 - 11 * f, tras=21 - 10 * f, pesc=9 - 6 * f, fe=(6 * f, 0.), fd=(8 * f, 0.), te=(-6 * f, 0.), td=(-8 * f, 0.), boca=3 * f, orelha=2 * f)


def modelo(clipe, i, n):
    p = pose(clipe, i, n)
    c = Corpo()
    a = p['avanca']
    zf, zt = p['frente'], p['tras']
    meio = lambda k: zt + (zf - zt) * k
    # Tronco magro: peito fundo, barriga recolhida, anca.
    c.membro([(-14 + a, 0, zt, 5.0), (-8 + a, 0, meio(.25) + .8, 4.5), (-1 + a, 0, meio(.5) + .6, 4.7), (7 + a, 0, meio(.8), 6.0), (12 + a, 0, zf + .6, 5.4)], CINZA, .07)
    # Crista de cinza na nuca e no dorso.
    for k in range(6):
        x = 11 - k * 4 + a
        z = meio(.95 - k * .16) + 4.6
        c.membro([(x, 0, z, 1.7), (x - 3, 0, z + 2.6, .5)], ESCURO)
    # Patas: ombro, joelho e pata; a perna de trás dobra ao contrário.
    for nome, x, lado, z, tras in (('fe', 11, -3.4, zf, False), ('fd', 11, 3.4, zf, False), ('te', -14, -3.4, zt, True), ('td', -14, 3.4, zt, True)):
        dx, alto = p[nome]
        topo = np.array((x + a, lado, z - 1.5))
        pe = np.array((x + dx + (a if alto > 0 else a * .3), lado * 1.05, 1.0 + alto))
        reto = pe - topo
        longe = np.linalg.norm(reto)
        if longe > 23:
            pe = topo + reto * 23 / longe
        ramp = CINZA if lado > 0 else ESCURO
        if tras:
            coxa = topo * .55 + pe * .45 + (3.0, 0, 1)
            jarrete = topo * .25 + pe * .75 + (-3.2, 0, 1.5)
            c.membro([(*topo, 4.6), (*coxa, 3.2), (*jarrete, 1.7), (*pe, 1.4)], ramp, .05)
        else:
            joelho = topo * .45 + pe * .55 + (-1.2, 0, .5)
            c.membro([(*topo, 3.9), (*joelho, 2.0), (*pe, 1.4)], ramp, .05)
        c.membro([(*pe, 1.5), (pe[0] + 2.8, pe[1], pe[2] - .2, 1.2)], ramp)
    # Rabo.
    r = p['rabo']
    c.membro([(-17 + a, 0, zt + 1.5, 2.2), (-23 + a, .4 * p['vira'], zt + 1 + r * .5, 3.1), (-29 + a, .8 * p['vira'], zt - 1 + r * 1.2, 2.5), (-34 + a, p['vira'], zt - 3 + r * 1.6, .7)], CINZA, .09)
    # Pescoço e cabeça.
    v = p['vira']
    cx, cy, cz = 13 + a + p['longe'], v, zf + p['pesc'] + 6
    c.membro([(10 + a, 0, zf + 1.5, 5.0), (12 + a + p['longe'] * .4, v * .4, zf + 4 + p['pesc'] * .55, 3.9), (cx - 1.5, cy * .9, cz - 1, 3.5)], CINZA, .06)
    c.membro([(cx, cy - 1.7, cz + .6, 3.9), (cx, cy + 1.7, cz + .6, 3.9)], CABECA)
    c.membro([(cx + 1.5, cy, cz + .3, 3.9), (cx + 4.6, cy * 1.1, cz - .6, 2.9), (cx + 8, cy * 1.25, cz - 1.6, 2.1), (cx + 12, cy * 1.4, cz - 2.4, 1.6)], CABECA)
    b = p['boca']
    c.membro([(cx + 1, cy, cz - 3.0, 2.0), (cx + 6 - b * .2, cy * 1.2, cz - 3.8 - b * .55, 1.4), (cx + 10.5 - b * .4, cy * 1.35, cz - 4.2 - b, 1.0)], ESCURO)
    for lado in (-1, 1):
        o = p['orelha']
        c.membro([(cx - 1, cy + lado * 3.4, cz + 3, 2.3), (cx - 1.6 - o * .8, cy + lado * 4.6, cz + 8 - o * .4, 1.8), (cx - 1.8 - o * 1.9, cy + lado * 5.0, cz + 14.5 - o, .5)], CABECA)
        c.membro([(cx + .3, cy + lado * 3.7, cz + 4.5, 1.2), (cx - .4 - o * .8, cy + lado * 4.6, cz + 8.5 - o * .5, .9)], ESCURO)
        c.luz(cx + 3.2, cy + lado * 3.1, cz + 1.9, OLHO, 5.5, .55, 3.0)
        c.luz(cx + 4.2, cy + lado * 2.4, cz + 1.4, BRASA, 0, 0, 3.0)
        if b > 1.4:
            for k in (5.5, 7.5, 9.5, 11.2):
                c.ponto(cx + k, cy * 1.3 + lado * 1.2, cz - 3.6 - (k > 9), DENTE, 3.0)
    for d in (0, .8):
        c.ponto(cx + 13.1, cy * 1.42 + d - .4, cz - 2.0, '0b0b10', 2.0)
    # Rachaduras em brasa: três em cada lado e uma linha no dorso.
    pulso = .5 + .5 * math.sin(i / n * math.tau)
    for lado in (-1, 1):
        for x0, k, desce in ((-11, .15, 4.4), (-1, .5, 4.6), (8, .85, 5.6)):
            z0 = meio(k)
            for j, (dx, dz) in enumerate(((0, .75), (1.0, .45), (2, .15), (1.0, -.1), (0, -.35), (1.0, -.6))):
                raio = desce * math.sqrt(max(0, 1 - dz * dz)) * .98
                tom = QUENTE if j == 2 or (j == 3 and pulso > .5) else BRASA
                c.luz(x0 + dx + a, lado * raio, z0 + dz * desce, tom, 6.0 if j == 2 else 0, .24 + .10 * pulso, 1.9)
    for x, k in ((-6, .3), (-5, .35), (-4, .4), (4, .7), (5, .72)):
        c.luz(x + a, .4, meio(k) + 5.2, BRASA, 0, 0, 2.6)
    # Cinza que se solta.
    for k in range(6):
        g = (k * .37 + i / n) % 1
        c.cisco(-14 - 14 * g + a, math.sin(k * 2.4) * 7, zt + 4 + 9 * g + k % 3 * 2, '62646f' if k % 2 else '41424e')
    if clipe == 'death':
        c.queima = ((i + .3) / n) ** .8
        for k in range(18):
            x = -16 + (k * 7) % 32
            c.cisco(x - i * 1.5, math.sin(k * 2.4) * (5 + i), 4 + (k * 5) % 18 + i * 3, ('62646f', BRASA, '41424e')[k % 3])
    return c


def quadro(clipe, i, n, direcao):
    return desenha(modelo(clipe, i, n), direcao, semente=23, borda=('4a5a80', .24), tamanho=.92)


if __name__ == '__main__':
    print(monta('chacal', CLIPES, Path(__file__).resolve().parents[3] / 'assets/sprites/noite_v1', quadro, 62.0))
