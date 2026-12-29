"""Escultor das criaturas da noite: corpos feitos de esferas encadeadas, vistos pela mesma câmera
dos inimigos do Porto, em 8 direções, com volume em rampa de cor, contorno e brilho separado.

Eixos do corpo: x para a frente, y para a direita do bicho, z para cima. Direção 0 olha para a
direita da tela, 2 para baixo (scripts/actors/enemy_3d2d_view.gd). Precisa de numpy, scipy e Pillow.
"""
import json
import math

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation

CHAO, ALTURA = .545, .84           # achatamento do chão e da altura na câmera do jogo
K = 4                              # subpixels por lado
LADO, PIVO = 128, (64, 92)
CONTORNO = (5, 7, 15)
RETICULA = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + .03


def cor(texto):
    return tuple(int(texto[i:i + 2], 16) for i in (0, 2, 4))


def curva(pontos, passo=1.1):
    """Catmull-Rom por (x, y, z, r), com amostras perto o bastante para a pele ficar lisa."""
    p = np.array(pontos, float)
    if len(p) == 1:
        return p
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    saida = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        n = max(2, int(np.linalg.norm(c[:3] - b[:3]) / passo))
        t = np.arange(n)[:, None] / n
        saida.append(.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (-a + 3 * b - 3 * c + d) * t ** 3))
    return np.vstack(saida + [p[-1:]])


class Corpo:
    """Uma pose. `membro` engrossa uma curva, `ponto` pinta um detalhe chapado, `chama` acende."""

    def __init__(self):
        self.pecas, self.pontos, self.luzes, self.poeira = [], [], [], []
        self.some = None            # (z em que começa, z em que acabou) o corpo que vira fumaça
        self.queima = 0.0           # quanto do corpo já se desfez, de 0 a 1

    def membro(self, pontos, rampa, grao=0.0):
        self.pecas.append((curva(pontos), rampa, grao))

    def ponto(self, x, y, z, tom, folga=1.2):
        self.pontos.append((x, y, z, tom, folga))

    def luz(self, x, y, z, tom, raio=0.0, forca=.5, folga=1.2):
        self.pontos.append((x, y, z, tom, folga))
        self.luzes.append((x, y, z, tom, raio, forca, folga))

    def cisco(self, x, y, z, tom):
        self.poeira.append((x, y, z, tom))


def _tela(direcao, sobe, tamanho):
    ang = direcao * math.pi / 4
    c, s = math.cos(ang), math.sin(ang)
    def tela(x, y, z):
        x, y, z = x * tamanho, y * tamanho, z * tamanho
        gx, gy = x * c - y * s, x * s + y * c
        return PIVO[0] + gx, PIVO[1] + gy * CHAO - (z + sobe) * ALTURA, gy * ALTURA + z * CHAO

    return tela


def _esferas(corpo, tela, tamanho):
    n = LADO * K
    perto = np.full((n, n), -1e9)
    qual = np.full((n, n), -1, int)
    luz = np.zeros((n, n))
    alto = np.zeros((n, n))

    for indice, (pontos, _rampa, _grao) in enumerate(corpo.pecas):
        for x, y, z, r in pontos:
            if r <= .15:
                continue
            r *= tamanho
            u, v, d = tela(x, y, z)
            x0, x1 = max(0, int((u - r) * K)), min(n, int((u + r) * K) + 2)
            y0, y1 = max(0, int((v - r) * K)), min(n, int((v + r) * K) + 2)
            if x1 <= x0 or y1 <= y0:
                continue
            nx = ((np.arange(x0, x1) + .5) / K - u) / r
            ny = (((np.arange(y0, y1) + .5) / K - v) / r)[:, None]
            m2 = nx ** 2 + ny ** 2
            dentro = m2 < 1
            nz = np.sqrt(np.maximum(0, 1 - m2))
            fundo = d + nz * r
            janela = (slice(y0, y1), slice(x0, x1))
            melhor = dentro & (fundo > perto[janela])
            perto[janela][melhor] = fundo[melhor]
            qual[janela][melhor] = indice
            luz[janela][melhor] = (-.55 * nx - .8 * ny + .5 * nz)[melhor]
            alto[janela][melhor] = (z - (ny * ALTURA - nz * CHAO) * r / tamanho)[melhor]
    return qual, luz, perto, alto


def desenha(corpo, direcao, semente=0, borda=None, sobe=0.0, tamanho=1.0, geometria=None, proprio=None):
    """Devolve (corpo RGBA, brilho RGBA) do quadro. `geometria`, quando vem de fora (malha.py), traz
    quatro mapas de LADO*K: peça, luz, profundidade e altura; sem ela, as esferas do corpo.
    `proprio`: {peça: quanto da cor dela resiste ao azul da noite}."""
    tela = _tela(direcao, sobe, tamanho)
    qual, luz, perto, alto = geometria if geometria is not None else _esferas(corpo, tela, tamanho)
    bloco = lambda m: m.reshape(LADO, K, LADO, K).transpose(0, 2, 1, 3).reshape(LADO, LADO, K * K)
    q, l, d, z = bloco(qual), bloco(luz), bloco(perto), bloco(alto)
    cheio = q >= 0
    cobre = cheio.mean(2)
    tem = cobre >= .45
    conta = np.maximum(cheio.sum(2), 1)
    claro = (l * cheio).sum(2) / conta
    altura = (z * cheio).sum(2) / conta
    frente = np.where(cheio, d, -1e9).max(2)
    dono = np.where(tem, np.take_along_axis(q, np.where(cheio, d, -1e9).argmax(2)[..., None], 2)[..., 0], -1)

    yy, xx = np.mgrid[0:LADO, 0:LADO]
    # A retícula anda com o corpo, não com a tela: presa ao pivô.
    ponto = RETICULA[yy % 4, xx % 4]
    acaso = np.random.default_rng(semente)
    ruido = acaso.random((LADO, LADO))
    if corpo.some:
        z0, z1 = corpo.some[:2]
        sumiu = (z0 - altura) / (z0 - z1) > ponto
        tem &= ~(sumiu & np.isin(dono, corpo.some[2])) if len(corpo.some) > 2 else ~sumiu
    if corpo.queima > 0:
        tem &= ~(corpo.queima > ruido * .55 + ponto * .45)

    rgb = np.zeros((LADO, LADO, 3))
    pinta = np.tile(np.array([[0, 2], [3, 1]]) / 4 - .375, (LADO // 2, LADO // 2)) * .10
    for indice, (_pontos, rampa, grao) in enumerate(corpo.pecas):
        onde = tem & (dono == indice)
        if not onde.any():
            continue
        tons = np.array([cor(t) for t in rampa])
        valor = claro + pinta + (np.random.default_rng(indice).normal(0, grao, claro.shape) if grao else 0)
        rgb[onde] = tons[np.clip(((valor + .35) / 1.35 * len(tons)).astype(int), 0, len(tons) - 1)][onde]
    # Contorno de dentro: onde uma peça passa na frente de outra bem mais funda.
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        vizinho = np.roll(frente, (dy, dx), (0, 1))
        outro = np.roll(dono, (dy, dx), (0, 1))
        funda = tem & (outro >= 0) & (outro != dono) & (vizinho - frente > 2.2)
        rgb[funda] = rgb[funda] * .3

    brilho = np.zeros((LADO, LADO, 4))
    for x, y, zz, tom, folga in corpo.pontos:
        u, v, fundo = tela(x, y, zz)
        i, j = int(v), int(u)
        if 0 <= i < LADO and 0 <= j < LADO and tem[i, j] and fundo + folga > frente[i, j]:
            rgb[i, j] = cor(tom)
    for x, y, zz, tom, raio, forca, folga in corpo.luzes:
        u, v, fundo = tela(x, y, zz)
        i, j = int(v), int(u)
        if not (0 <= i < LADO and 0 <= j < LADO and tem[i, j] and fundo + folga > frente[i, j]):
            continue
        if raio:
            dist = np.hypot(xx - j, yy - i) / raio
            anel = np.floor(np.clip(1 - dist, 0, 1) * 4) / 4 * forca
            maior = anel > brilho[..., 3]
            brilho[maior] = np.concatenate([np.broadcast_to(cor(tom), (*anel.shape, 3)), anel[..., None]], 2)[maior]
    for x, y, zz, tom, raio, forca, folga in corpo.luzes:
        u, v, fundo = tela(x, y, zz)
        i, j = int(v), int(u)
        if 0 <= i < LADO and 0 <= j < LADO and tem[i, j] and fundo + folga > frente[i, j]:
            brilho[i, j] = (*cor(tom), 1.0)
            rgb[i, j] = np.array(cor(tom)) * .22      # escuro por baixo: somada à noite, a brasa não desbota

    crua = rgb.copy()
    fora = binary_dilation(tem) & ~tem
    alfa = np.where(tem, 1.0, np.where(fora, .92, 0))
    rgb[fora] = CONTORNO
    if borda:
        # Fio de luz da lua no alto do corpo, para a silhueta não sumir no chão escuro.
        beira = tem & (~np.roll(tem, 1, 0) | ~np.roll(tem, 1, 1)) & (brilho[..., 3] < .3)
        brilho[beira] = (*cor(borda[0]), borda[1])
    if proprio:
        # Soma a cor da peça ao que já brilha ali e volta para cor + força.
        soma = brilho[..., :3] * brilho[..., 3:]
        for indice, forca in proprio.items():
            onde = tem & (dono == indice) & (brilho[..., 3] < .9)
            soma[onde] += crua[onde] * forca
        forte = np.minimum(soma.max(2) / 255, 1)
        brilho = np.dstack([np.divide(soma, np.maximum(forte, 1e-6)[..., None]).clip(0, 255), forte])
    for x, y, zz, tom in corpo.poeira:
        u, v, _ = tela(x, y, zz)
        i, j = int(v), int(u)
        if 0 <= i < LADO and 0 <= j < LADO and not tem[i, j]:
            rgb[i, j] = cor(tom)
            alfa[i, j] = .85
    a = Image.fromarray(np.dstack([rgb, alfa * 255]).clip(0, 255).astype('uint8'), 'RGBA')
    b = Image.fromarray(np.dstack([brilho[..., :3], brilho[..., 3] * 255]).clip(0, 255).astype('uint8'), 'RGBA')
    return a, b


def monta(nome, clipes, pasta, fazer, passada, largura=2048):
    """Encaixa os quadros em prateleiras e grava <nome>.png, <nome>_brilho.png e <nome>.json.
    `clipes`: {clipe: (loop, ticks, eventos em ticks)}; `fazer(clipe, i, n, dir)` devolve (corpo, brilho)."""
    from concurrent.futures import ProcessPoolExecutor
    tarefas = [(c, d, i) for c, (_l, t, _e) in clipes.items() for d in range(8) for i in range(len(t))]
    with ProcessPoolExecutor(4) as fila:
        quadros = list(fila.map(fazer, [t[0] for t in tarefas], [t[2] for t in tarefas], [len(clipes[t[0]][1]) for t in tarefas], [t[1] for t in tarefas], chunksize=8))
    caixas = []
    for (a, b) in quadros:
        q, w = a.getbbox(), b.getbbox()
        juntas = [x for x in (q, w) if x] or [(PIVO[0], PIVO[1], PIVO[0] + 1, PIVO[1] + 1)]
        caixas.append((min(x[0] for x in juntas), min(x[1] for x in juntas), max(x[2] for x in juntas), max(x[3] for x in juntas)))
    ordem = sorted(range(len(quadros)), key=lambda k: caixas[k][1] - caixas[k][3])
    lugar, x, y, linha = {}, 1, 1, 0
    for k in ordem:
        w, h = caixas[k][2] - caixas[k][0], caixas[k][3] - caixas[k][1]
        if x + w + 1 > largura:
            x, y, linha = 1, y + linha + 1, 0
        lugar[k] = (x, y)
        x, linha = x + w + 1, max(linha, h)
    folhas = [Image.new('RGBA', (largura, y + linha + 1)) for _ in range(2)]
    manifesto = {'versao': 'noite_v1', 'tipo': nome, 'fps': 24, 'passada': passada, 'fonte': 'tools/noite/criaturas', 'clipes': {}}
    for c, (loop, ticks, eventos) in clipes.items():
        manifesto['clipes'][c] = {'loop': loop, 'ticks': ticks, 'duracao': round(sum(ticks) / 24, 4), 'eventos': {e: round(t / 24, 4) for e, t in eventos.items()}, 'direcoes': {str(d): [] for d in range(8)}}
    for k, (c, d, _i) in enumerate(tarefas):
        q = caixas[k]
        for folha, arte in zip(folhas, quadros[k]):
            folha.paste(arte.crop(q), lugar[k])
        manifesto['clipes'][c]['direcoes'][str(d)].append([*lugar[k], q[2] - q[0], q[3] - q[1], q[0] - PIVO[0], q[1] - PIVO[1]])
    pasta.mkdir(parents=True, exist_ok=True)
    folhas[0].save(pasta / f'{nome}.png')
    folhas[1].save(pasta / f'{nome}_brilho.png')
    (pasta / f'{nome}.json').write_text(json.dumps(manifesto, separators=(',', ':')))
    return folhas[0].size, len(quadros)
