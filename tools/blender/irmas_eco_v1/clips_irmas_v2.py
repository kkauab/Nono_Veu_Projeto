"""Clipes da folha irmas_eco_v2 (contrato da luta). Formato: ver clips_irmas.py. O que a v2 acrescenta:

  direcoes  8 (padrão) ou 1: uma só, de frente para a câmera; no manifesto as 8 chaves apontam para os mesmos quadros
  func_d    função(tique, direção) -> pose, para clipe que muda com a direção (nome)
  antes     clipe que corre antes na simulação dos panos (dead continua defeat)
  solto     True: não força a volta dos panos ao repouso no fim (defeat, dead)
  piso      True: o chão esconde o que está abaixo dele (subir e afundar)
  zera      tiques em que o jogo passa a mirar para onde o corpo já girou (coro)
  po        [(tique, origem, quantos, material, força)]: origem "cabeca", "maos" ou "chao"
  rastro    [(tique, tiques, az0, az1, raio, largura)] arco no chão; [(tique, tiques, "reta", r0, r1, largura)]

Na pose, além do que clips_irmas.py explica:
  toca_r/l  (peso, x, y, z): leva o pulso a um ponto preso à cabeça (medidas do repouso: testa z 1,75, frente -y)
  giro      graus que o corpo inteiro gira para a direita dela (coro)
  poca      quanto o linho se espalha no chão;  some  0 a 1 encolhe a saia;  cab  1 = cabelo por cima do linho caído
  g2(az, r, z, ...) guia da fita com a PONTA num lugar exato do chão, em volta do pivô (r em px do jogo)
"""
import math

import clips_irmas as V1
from clips_irmas import APOIO, PASSO, curva, duracao, misturar, pose

PX = 25.5 * 1.34              # px por unidade da armadura (senu_rig.PIXELS_PER_METER x figurino ESCALA)
G0 = {"al": 0.0, "az": 0.0, "r": 40.0, "z": .1, "caz": 0.0, "cr": 25.0, "cz": .8}
EXTRA = {"toca_r": (0, .1, -.1, 1.9), "toca_l": (0, .1, -.1, 1.9), "giro": 0.0, "poca": 0.0, "some": 0.0, "cab": 1.0}


def g(*a, **k):
    return {**V1.g(*a, **k), **G0}


def g2(az, r, z=.06, caz=None, cr=None, cz=.7, w=.97, onda=0.0, fase=0.0):
    return {**V1.g(w, onda=onda, fase=fase), "al": 1.0, "az": az, "r": r, "z": z,
            "caz": az if caz is None else caz, "cr": r * .6 if cr is None else cr, "cz": cz}


def completa(p):
    p = {**EXTRA, **p}
    for k in ("fita_r", "fita_l"):
        p[k] = {**G0, **p[k]}
    return p


REPOUSO = g(.6, -70, -96, 110)
BASE = completa(V1.LUTO)


def respira(k):
    return completa(V1._respira(k))


R0 = respira(0)
FIM = pose(R0, fita_r=REPOUSO)

# ------------------------------------------------------------------ linho: varre o arco inteiro, da direita para a esquerda dela

ARMA = pose(BASE, pelvis=(-.03, -.08, .10), quadril=(0, -18, 0), tronco=(-6, -46, 8), cabeca=(4, 44, 0),
            mao_r=(.38, -.22, .20), cot_r=(.4, -.3, -1), dedos_r=(.5, -.8, .4),
            mao_l=(.02, .40, .02), cot_l=(1, .1, -.5), dedos_l=(-.5, 1, .1),
            pe_r=(.05, -.16, 0, 0), pe_l=(.02, .10, 0, 0), fita_r=g(.6, -150, 30, -110, onda=.08, fase=1.0))
MEIO = pose(ARMA, pelvis=(0, .06, .18), quadril=(8, 0, 0), tronco=(20, -14, 2), cabeca=(-14, 10, 0),
            mao_r=(.42, .20, -.06), dedos_r=(.8, .5, -.3), mao_l=(.20, .16, .06), fita_r=g2(-98, 50, .25, -72, 40, .7))
VARRE = pose(ARMA, pelvis=(.05, .15, .27), quadril=(10, 24, 0), tronco=(20, 40, -6), cabeca=(-24, -46, 0),
             mao_r=(-.34, .34, -.14), cot_r=(.5, .5, -.6), dedos_r=(-1, .5, -.3),
             mao_l=(.36, -.20, .26), cot_l=(.5, -1, .2), dedos_l=(.7, -.5, .5),
             pe_r=(.05, -.26, 0, 6), pe_l=(.06, .26, 0, 0), boca=.8, fita_r=g2(72, 62, .06, 28, 48, .62))
SOBRA = pose(VARRE, tronco=(25, 50, -6), mao_r=(-.38, .22, -.24), dedos_r=(-1, .1, -.5), boca=.4,
             fita_r=g2(104, 46, .05, 62, 42, .3, w=.7))

# ------------------------------------------------------------------ cortejo: a proa

OFERTA = pose(BASE, pelvis=(0, -.08, .10), quadril=(-2, 0, 0), tronco=(-8, 0, 0), cabeca=(24, 0, 0),
              mao_r=(-.10, .32, .20), cot_r=(1, .2, -.6), dedos_r=(-.2, .5, 1),
              mao_l=(-.10, .32, .20), cot_l=(1, .2, -.6), dedos_l=(-.2, .5, 1),
              pe_r=(0, -.12, 0, 0), pe_l=(0, .10, 0, 0), fita_r=g(.35, -60, -80, 20), fita_l=g(.35, 60, -80, 20))
RECUA = pose(OFERTA, pelvis=(0, -.16, .24), tronco=(4, 0, 0), cabeca=(30, 0, 0), mao_r=(-.10, .26, .12), mao_l=(-.10, .26, .12))
PROA = pose(OFERTA, pelvis=(0, .22, .34), quadril=(18, 0, 0), tronco=(38, 0, 0), cabeca=(-58, 0, 0),
            mao_r=(-.12, .46, -.12), cot_r=(1, 0, -.4), dedos_r=(-.15, 1, .1), mao_l=(-.12, .46, -.12), cot_l=(1, 0, -.4), dedos_l=(-.15, 1, .1),
            pe_r=(0, -.36, 0, 10), pe_l=(0, .26, 0, 0), boca=.6,
            fita_r=g2(-158, 50, .62, -62, 20, 1.25), fita_l=g2(158, 42, .62, 62, 20, 1.25))
FREIA = pose(PROA, pelvis=(0, .14, .26), tronco=(30, 0, 0), cabeca=(-34, 0, 0), mao_r=(-.06, .42, -.18), mao_l=(-.06, .42, -.18), boca=.2,
             fita_r=g2(-140, 34, .10, -62, 26, .8, w=.6), fita_l=g2(140, 30, .10, 62, 26, .8, w=.6))

# ------------------------------------------------------------------ po: pó na cabeça, curvada

CATA = pose(BASE, pelvis=(0, -.10, .46), quadril=(18, 0, 0), tronco=(50, 0, 0), cabeca=(18, 0, 0),
            mao_r=(-.04, .22, -.44), cot_r=(1, -.2, .2), dedos_r=(-.5, .7, -.5), mao_l=(-.04, .22, -.44), cot_l=(1, -.2, .2), dedos_l=(-.5, .7, -.5),
            pe_r=(.02, -.18, 0, 8), pe_l=(.02, .06, 0, 0))
OFERECE = pose(BASE, pelvis=(0, 0, .03), quadril=(0, 0, 0), tronco=(-8, 0, 0), cabeca=(-22, 0, 0),
               mao_r=(-.06, .18, .44), cot_r=(1, .3, 0), dedos_r=(-.5, .2, .8), mao_l=(-.06, .18, .44), cot_l=(1, .3, 0), dedos_l=(-.5, .2, .8))
CINZAS = pose(BASE, pelvis=(0, -.10, .40), quadril=(14, 0, 0), tronco=(40, 0, 0), cabeca=(30, 0, 0),
              mao_r=(.16, .10, .30), cot_r=(1, .3, .2), dedos_r=(-1, 0, -.1), mao_l=(.16, .10, .30), cot_l=(1, .3, .2), dedos_l=(-1, 0, -.1),
              toca_r=(1, .165, .02, 1.90), toca_l=(1, .165, .02, 1.90), pe_r=(.03, -.18, 0, 8), pe_l=(.03, .06, 0, 0))

# ------------------------------------------------------------------ pranto: o lamento da parede, aberto

ENCOLHE = pose(completa(V1.CURVADA), pelvis=(0, -.08, .16), tronco=(48, 0, 0), cabeca=(32, 0, 0))
GRITO = pose(completa(V1.ERGUIDA), pelvis=(0, .03, 0), quadril=(-4, 0, 0), tronco=(-20, 16, 0), cabeca=(-26, -8, 0),
             mao_l=(.36, .16, .27), cot_l=(.4, -.2, -1), dedos_l=(.7, .25, .8), mao_r=(.36, -.14, .27), cot_r=(.4, -.2, -1), dedos_r=(.7, -.25, .8),
             pe_r=(.05, -.04, 0, 0), pe_l=(.05, .04, 0, 0), fita_r=g(.8, -84, 58, -150), fita_l=g(.8, 84, 58, -150))


def _grita(k):
    return pose(GRITO, tronco=(-18 - 2 * k, 16 + 2 * k, 0), cabeca=(-24 - 3 * k, -8 + 4 * k, 0), fita_r=g(.5, -84, 20 + 10 * k, -110), fita_l=g(.5, 84, 20 - 10 * k, -110))


# ------------------------------------------------------------------ coro: peito e chão, três lados

PEITO = pose(BASE, pelvis=(0, -.02, .02), quadril=(-2, 0, 0), tronco=(-14, 0, 0), cabeca=(-12, 0, 0),
             mao_r=(-.20, .20, -.10), cot_r=(1, .1, -.1), dedos_r=(-1, .1, .4), mao_l=(-.20, .24, -.06), cot_l=(1, .1, -.1), dedos_l=(-1, .1, .4), boca=.5)
ABRE = pose(PEITO, tronco=(-18, 0, 0), mao_r=(.18, .24, .10), mao_l=(.18, .24, .10), dedos_r=(-.3, .6, .8), dedos_l=(-.3, .6, .8))
CHAO = pose(BASE, pelvis=(0, -.12, .52), quadril=(22, 0, 0), tronco=(48, 0, 0), cabeca=(-62, 0, 0),
            mao_r=(.10, .24, -.44), cot_r=(1, -.4, .3), dedos_r=(.35, 1, -.15), mao_l=(.10, .24, -.44), cot_l=(1, -.4, .3), dedos_l=(.35, 1, -.15),
            pe_r=(.05, -.26, 0, 20), pe_l=(.05, -.22, 0, 20), boca=.9,
            fita_r=g2(-56, 62, .04, -46, 38, .10), fita_l=g2(56, 62, .04, 46, 38, .10))
CHAO_FICA = pose(CHAO, tronco=(56, 0, 0), cabeca=(-20, 0, 0), boca=.2, fita_r=g(), fita_l=g())


def _vira(p, graus):
    return pose(p, giro=graus)


# ------------------------------------------------------------------ nome: apaga cinco sinais, da esquerda para a direita da TELA

NOME_BATE = (24, 32, 40, 48, 56)


def alvo_do_sinal(i, d, longe=80.0, passo=44.0):
    """Onde está o sinal i (0 = esquerda da tela) visto do corpo dela: (azimute, + esquerda dela; distância em px)."""
    t = d * math.pi / 4
    x, y = longe * math.cos(t) + (i - 2) * passo, longe * math.sin(t)
    dist = math.hypot(x, y)
    if dist < 24:
        return 0.0, 24.0
    a = -math.degrees((math.atan2(y, x) - t + math.pi) % (2 * math.pi) - math.pi)
    return max(-100.0, min(100.0, a)), dist


def _dir(a, e, k):
    """Direção para a mão k no formato da pose, a partir de azimute e elevação do corpo."""
    a, e = math.radians(a), math.radians(e)
    return ((-1 if k == "r" else 1) * math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))


def _aponta(i, d, recua=0.0):
    """recua 0: o braço estendido apaga o sinal; 1: a mão recolhida no alto antes do próximo."""
    a, dist = alvo_do_sinal(i, d)
    e = -math.degrees(math.atan(1.25 * PX / dist)) * .8
    costas = d in (5, 6, 7) and abs(a) < 40                      # de costas o corpo taparia o braço: ele passa por cima da cabeça
    if costas:
        e = 62.0
    v = _dir(a, e * (1 - recua) + 42 * recua, "r")
    k = .49 * (1 - .42 * recua)
    r = min(66.0, max(30.0, dist * .72))
    fita = g(.6, a * .8, 40, -120) if recua else g2(a, r, .05, a, r * .62, 3.0 if costas else .95)
    return pose(BASE, pelvis=(0, .06 * (1 - recua), .06 - .03 * recua), quadril=(2, a * .22, 0), tronco=(10 * (1 - recua) - 4 * recua, a * .42, 0),
                cabeca=(-4 + min(16, 420 / dist) * (1 - recua), a * .20, 0),
                mao_r=tuple(x * k for x in v), cot_r=(.7, -.2, -.7), dedos_r=v,
                toca_l=(1, .13, -.16, 1.585), mao_l=(.02, .24, .10), cot_l=(1, .2, -.8), dedos_l=(-1, -.1, .15),
                pe_r=(.03, -.08, 0, 0), pe_l=(.03, .05, 0, 0), fita_r=fita)


def nome(t, d):
    ch = [(0, R0, "io"), (12, _aponta(0, d, .8), "io"), (20, _aponta(0, d, 1.0), "in")]
    for i, b in enumerate(NOME_BATE):
        ch += [(b, _aponta(i, d), "lin"), (b + 2, _aponta(i, d), "io")]
        if i < 4:
            ch.append((b + 5, misturar(_aponta(i, d, .75), _aponta(i + 1, d, .75), .5), "in"))
    ch.append((67, FIM, "io"))
    return entre(ch, t)


def entre(ch, t):
    if t <= ch[0][0]:
        return ch[0][1]
    for (t0, p0, c0), (t1, p1, _) in zip(ch, ch[1:]):
        if t <= t1:
            return misturar(p0, p1, curva(c0, (t - t0) / (t1 - t0)))
    return ch[-1][1]


# ------------------------------------------------------------------ cansaço, dano, desequilíbrio

def cansa(k):
    return pose(BASE, pelvis=(.015, -.03, .07 + .05 * k), quadril=(6, 0, -1), tronco=(16 + 10 * k, 4, 5), cabeca=(12 + 8 * k, -4, 8),
                mao_l=(.20, .20, .18), cot_l=(1, .2, -.6), dedos_l=(-.8, .1, .6), toca_l=(.85, .12, -.17, 1.70),
                mao_r=(.16, .13 + .04 * k, -.44), dedos_r=(.2, .4, -.9), boca=.35 * k, fita_r=REPOUSO)


GOLPEADA = pose(BASE, pelvis=(0, -.14, .08), quadril=(-6, -8, 0), tronco=(-20, -22, -10), cabeca=(-18, -10, -16),
                mao_r=(.38, .24, .02), cot_r=(.6, -.6, -.4), dedos_r=(.6, .9, .2), mao_l=(.38, .20, .12), cot_l=(.6, -.6, -.4), dedos_l=(.7, .8, .4),
                pe_r=(.03, -.20, 0, 0), pe_l=(.02, .06, 0, 0), boca=.7)
ABERTA = pose(GOLPEADA, pelvis=(0, -.20, .12), tronco=(-28, -10, -6), cabeca=(-26, 0, -8), mao_r=(.44, -.06, .22), dedos_r=(1, -.2, .5),
              mao_l=(.44, -.02, .24), dedos_l=(1, -.1, .5), pe_r=(.05, -.30, 0, 0), boca=1.0, fita_r=g(.8, -100, 50, -120), fita_l=g(.8, 100, 50, -120))
JOELHO = pose(BASE, pelvis=(.02, -.14, .50), quadril=(12, 0, 4), tronco=(40, 10, 10), cabeca=(26, 0, 10),
              mao_r=(.06, .20, -.46), cot_r=(1, -.4, .2), dedos_r=(.3, 1, -.2), mao_l=(-.10, .26, -.20), cot_l=(1, 0, 0), dedos_l=(-1, .1, -.1),
              pe_r=(.04, -.36, 0, 40), pe_l=(.04, -.02, 0, 0))

# ------------------------------------------------------------------ subir, trocar, cair

ROSTO = dict(mao_r=(0, .24, .06), mao_l=(0, .24, .06), toca_r=(1, .125, -.16, 1.62), toca_l=(1, .125, -.16, 1.62),
             dedos_r=(-.35, .1, 1), dedos_l=(-.35, .1, 1), cot_r=(.7, .4, -.8), cot_l=(.7, .4, -.8))
SOB = pose(BASE, pelvis=(0, -.05, 1.90), quadril=(6, 0, 0), tronco=(34, 0, 0), cabeca=(30, 0, 0), **ROSTO,
           pe_r=(0, 0, -.40, 0), pe_l=(0, 0, -.40, 0), poca=-.10, some=.62)
BROTA = pose(SOB, pelvis=(0, -.05, 1.12), tronco=(24, 0, 0), poca=-.10, some=0)
ERGUE = pose(SOB, pelvis=(0, -.04, .50), tronco=(34, 0, 0), poca=0, some=0)
DE_PE = pose(BASE, pelvis=(0, 0, .05), tronco=(12, 0, 0), cabeca=(22, 0, 0), **ROSTO)
REVELA = pose(BASE, pelvis=(0, 0, .02), quadril=(-2, 0, 0), tronco=(-8, 0, 0), cabeca=(-12, 0, 0),
              mao_r=(.30, .28, .02), cot_r=(.8, -.2, -.8), dedos_r=(.4, .8, .35), mao_l=(.30, .28, .02), cot_l=(.8, -.2, -.8), dedos_l=(.4, .8, .35), boca=.3)

RENDE = pose(BASE, pelvis=(0, -.04, .06), tronco=(-10, 0, 0), cabeca=(-16, 0, 4), mao_r=(-.08, .24, -.10), cot_r=(1, .1, -.2), dedos_r=(-1, .1, .3),
             mao_l=(.30, .12, -.24), cot_l=(1, -.2, 0), dedos_l=(.4, .3, -.8), boca=.6)
AJOELHA = pose(BASE, pelvis=(0, -.10, .52), quadril=(2, 0, 0), tronco=(10, 0, 0), cabeca=(12, 0, 4), mao_r=(.02, .22, -.34), cot_r=(1, -.2, 0), dedos_r=(-.4, .9, -.3),
               mao_l=(.02, .22, -.34), cot_l=(1, -.2, 0), dedos_l=(-.4, .9, -.3), pe_r=(.03, -.36, 0, 40), pe_l=(.03, -.36, 0, 40), poca=.06)
CAIDA = pose(AJOELHA, pelvis=(0, -.10, .90), tronco=(30, 0, 0), cabeca=(24, 0, 8), mao_r=(.10, .30, -.14), mao_l=(.10, .30, -.14), dedos_r=(.2, 1, -.2), dedos_l=(.2, 1, -.2),
             pe_r=(0, 0, -.40, 0), pe_l=(0, 0, -.40, 0), poca=.06)
LINHO_SO = pose(CAIDA, pelvis=(0, -.10, 1.95), tronco=(50, 0, 0), poca=.02, cab=0.0, mao_r=(.05, .10, -.40), mao_l=(.05, .10, -.40))

# ------------------------------------------------------------------ o contrato

CLIPES = {
    "idle": {"laco": True, "quadros": [5] * 8, "eventos": {}, "chaves": [(0, R0, "io"), (18, respira(1), "io"), (23, respira(1), "io")]},
    "walk": {"laco": True, "quadros": [2] * 12, "eventos": {"pe_direito": 0, "pe_esquerdo": 12}, "vento": (0, 2.6, 0),
             "func": lambda t: completa(V1.andar(t)), "passada": 2 * PASSO / APOIO},
    "linho": {"laco": False, "quadros": [3, 3, 4, 4, 3, 2, 3, 2, 3, 3],
              "eventos": {"antecipacao": 0, "corte": 17, "contato": 19, "recuperacao": 22},
              "rastro": [(17, 2, -100, -62, 60, .16), (19, 3, -75, 73, 62, .20), (22, 2, 14, 92, 60, .11)],
              "chaves": [(0, R0, "io"), (10, ARMA, "io"), (16, pose(ARMA, tronco=(-9, -52, 8), pelvis=(-.03, -.11, .13)), "in"), (17, MEIO, "lin"),
                         (19, VARRE, "lin"), (22, pose(VARRE, tronco=(23, 45, -6)), "io"), (24, SOBRA, "io"), (30, FIM, "io")]},
    "cortejo": {"laco": False, "quadros": [3, 4, 4, 4, 4, 1, 2, 2, 3, 3, 4],
                "eventos": {"antecipacao": 0, "avanco": 19.6, "contato": 22, "recuperacao": 24},
                "rastro": [(20, 2, "reta", 16, 48, .10), (22, 2, "reta", 24, 80, .12)],
                "po": [(20, "chao", 10, "cinza", .8)],
                "chaves": [(0, R0, "io"), (9, OFERTA, "io"), (16, RECUA, "io"), (19, pose(RECUA, pelvis=(0, -.19, .27)), "in"),
                           (20, misturar(RECUA, PROA, .75), "lin"), (22, PROA, "lin"), (24, pose(PROA, tronco=(35, 0, 0)), "io"), (27, FREIA, "io"), (34, FIM, "io")]},
    "po": {"laco": False, "quadros": [3, 3, 4, 4, 3, 3, 3, 2, 3, 3, 3, 2],
           "eventos": {"antecipacao": 0, "pega": 10, "contato": 25, "recuperacao": 28},
           "po": [(11, "maos", 8, "barra", .5), (20, "maos", 12, "cinza", .4), (24, "cabeca", 46, "cinza", 1.0), (26, "cabeca", 16, "cinza", .6)],
           "chaves": [(0, R0, "io"), (9, CATA, "io"), (13, pose(CATA, tronco=(54, 0, 0)), "io"), (20, OFERECE, "io"), (22, OFERECE, "in"),
                      (25, CINZAS, "io"), (28, pose(CINZAS, tronco=(46, 0, 0), pelvis=(0, -.10, .43)), "io"), (30, CINZAS, "io"), (36, FIM, "io")]},
    "pranto": {"laco": False, "quadros": [3, 4, 4, 4, 4, 4, 3, 3, 2, 2, 2, 3, 3],
               "eventos": {"antecipacao": 0, "contato": 29, "recuperacao": 35},
               "chaves": [(0, R0, "io"), (13, ENCOLHE, "io"), (23, pose(ENCOLHE, pelvis=(0, -.10, .22), tronco=(54, 0, 0)), "io"), (26, ENCOLHE, "in"),
                          (29, GRITO, "out"), (31, _grita(1), "io"), (33, _grita(-1), "io"), (35, _grita(1), "io"), (41, FIM, "io")]},
    "coro": {"laco": False, "quadros": [4, 4, 4, 3, 4, 4, 4, 3, 3, 3, 3, 3, 4, 3, 3, 3, 3, 3, 4, 4, 3], "zera": (42, 61),
             "eventos": {"antecipacao": 0, "peito": 15, "contato": 23, "peito_2": 36, "contato_2": 42, "peito_3": 55, "contato_3": 61, "recuperacao": 65},
             "po": [(23, "maos", 14, "cinza", .9), (42, "maos", 14, "cinza", .9), (61, "maos", 14, "cinza", .9)],
             "chaves": [(0, R0, "io"), (10, ABRE, "in"), (15, PEITO, "io"), (19, ABRE, "in"), (23, CHAO, "out"), (27, CHAO_FICA, "io"),
                        (33, _vira(ABRE, 62), "in"), (36, _vira(PEITO, 92), "io"), (39, _vira(ABRE, 118), "in"), (42, _vira(CHAO, 120), "out"), (46, _vira(CHAO_FICA, 120), "io"),
                        (52, _vira(ABRE, 182), "in"), (55, _vira(PEITO, 212), "io"), (58, _vira(ABRE, 238), "in"), (61, _vira(CHAO, 240), "out"), (65, _vira(CHAO_FICA, 240), "io"),
                        (72, _vira(FIM, 240), "io")]},
    "nome": {"laco": False, "quadros": [4, 4, 4, 4, 4, 4] + [2, 3, 3] * 5 + [3],
             "eventos": {"antecipacao": 0, "contato": 24, "contato_2": 32, "contato_3": 40, "contato_4": 48, "contato_5": 56, "recuperacao": 59},
             "func_d": nome},
    "exausta": {"laco": True, "quadros": [4] * 6, "eventos": {}, "chaves": [(0, cansa(0), "io"), (10, cansa(1), "io"), (13, cansa(1), "io")]},
    "hurt": {"laco": False, "quadros": [2, 2, 2, 3], "eventos": {},
             "chaves": [(0, GOLPEADA, "io"), (3, pose(GOLPEADA, tronco=(-14, -18, -8), pelvis=(0, -.10, .10)), "io"), (9, FIM, "io")]},
    "stagger": {"laco": False, "quadros": [2, 2, 3, 3, 4, 4, 4, 3, 3, 3], "eventos": {"joelho": 10},
                "chaves": [(0, pose(GOLPEADA, boca=1.0), "out"), (3, ABERTA, "io"), (10, JOELHO, "io"), (15, pose(JOELHO, tronco=(46, 10, 10)), "io"), (21, JOELHO, "io"), (31, FIM, "io")]},
    "intro": {"laco": False, "direcoes": 1, "piso": True, "quadros": [3] * 12 + [4, 4, 4, 5], "eventos": {"sombra": 40},
              "po": [(4, "chao", 10, "cinza", .5), (12, "chao", 8, "cinza", .5)],
              "chaves": [(0, SOB, "io"), (12, BROTA, "io"), (24, ERGUE, "io"), (36, DE_PE, "io"), (40, DE_PE, "io"), (53, FIM, "io")]},
    "transition": {"laco": False, "direcoes": 1, "quadros": [3, 3, 3, 3, 3, 3, 4, 4, 3, 3, 4, 4, 4, 3, 3, 3], "eventos": {"troca": 26},
                   "po": [(26, "maos", 16, "fita", .5)],
                   "chaves": [(0, R0, "io"), (12, pose(DE_PE, tronco=(24, 0, 0), pelvis=(0, -.03, .10)), "io"), (22, pose(DE_PE, tronco=(28, 0, 0), pelvis=(0, -.03, .12)), "in"),
                              (26, REVELA, "io"), (36, pose(REVELA, tronco=(-6, 0, 0), cabeca=(-9, 0, 4)), "io"), (53, FIM, "io")]},
    "defeat": {"laco": False, "direcoes": 1, "piso": True, "solto": True, "quadros": [2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4], "eventos": {"joelhos": 20},
               "po": [(20, "chao", 12, "cinza", .6)],
               "chaves": [(0, R0, "io"), (7, RENDE, "io"), (11, RENDE, "in"), (20, AJOELHA, "io"), (26, pose(AJOELHA, tronco=(14, 0, 0)), "io"), (40, CAIDA, "io"), (43, CAIDA, "io")]},
    "dead": {"laco": False, "direcoes": 1, "piso": True, "solto": True, "antes": "defeat", "quadros": [2, 2, 2, 2, 2, 2], "eventos": {},
             "chaves": [(0, CAIDA, "in"), (10, LINHO_SO, "io"), (12, LINHO_SO, "io")]},
}
ORDEM = list(CLIPES)
DURACAO = {"idle": 40, "walk": 24, "linho": 30, "cortejo": 34, "po": 36, "pranto": 41, "coro": 72, "nome": 67, "exausta": 24, "hurt": 9,
           "stagger": 31, "intro": 53, "transition": 53, "defeat": 43, "dead": 12}
CONTATOS = {"linho": (19,), "cortejo": (22,), "po": (25,), "pranto": (29,), "coro": (23, 42, 61), "nome": NOME_BATE}


def pose_em(clipe, t, d=2):
    if "func_d" in clipe:
        return clipe["func_d"](t, d)
    return V1.pose_em(clipe, t)


def inicios(clipe):
    return [sum(clipe["quadros"][:i]) for i in range(len(clipe["quadros"]))]


def conferir():
    ruins = []
    for n, c in CLIPES.items():
        if duracao(c) != DURACAO[n]:
            ruins.append("%s dura %d tiques, o contrato pede %d" % (n, duracao(c), DURACAO[n]))
        falta = [t for t in (*CONTATOS.get(n, ()), *c.get("zera", ()), *([26] if n == "transition" else []), *([20] if n == "defeat" else [])) if t not in inicios(c)]
        if falta:
            ruins.append("%s: nenhum desenho começa em %s (começam em %s)" % (n, falta, inicios(c)))
    if ruins:
        raise ValueError("\n".join(ruins))


conferir()
