"""Retoque da folha irmas_eco_v2: só os clipes e direções de REFEITOS mudam; o resto vem da v2, pixel a pixel.

A câmera olha de 45 graus para baixo: de frente, tronco inclinado para a frente encurta e vira um volume escuro. Por isso
aqui o golpe pode ter uma pose por direção: `clipe(nome, d)` devolve o clipe da direção d no formato de clips_irmas_v2.py.
Durações, desenhos e contatos são os da v2 (conferidos no fim). O que o formato ganha:
  po        origem "punhado" [(tique, "punhado", quantos, material, até que tique)]: cinza presa nas mãos juntas
            origem "cascata": cai das mãos por cima da cabeça
  rastro    "reta" aceita mais um valor: quanto cada risco se afasta para o lado
"""
import math

import clips_irmas_v2 as C
from clips_irmas_v2 import BASE, FIM, R0, g, g2, misturar, pose

FRENTE, PERFIL = (1, 2, 3), (0, 4)
REFEITOS = {"cortejo": (2,), "po": (0, 1, 2, 3, 4), "pranto": PERFIL, "coro": FRENTE, "nome": PERFIL,
            "intro": range(8), "transition": range(8), "defeat": range(8), "dead": range(8)}


def espelha(p):
    """A mesma pose com os lados trocados (a direção 4 a partir da 0)."""
    q = dict(p)
    for k in ("quadril", "tronco", "cabeca"):
        q[k] = (p[k][0], -p[k][1], -p[k][2])
    q["pelvis"], q["giro"] = (-p["pelvis"][0], *p["pelvis"][1:]), -p["giro"]
    for k in ("mao", "cot", "dedos", "pe", "toca"):
        q[k + "_r"], q[k + "_l"] = p[k + "_l"], p[k + "_r"]
    for a, b in (("r", "l"), ("l", "r")):
        q["fita_" + a] = {**p["fita_" + b], **{k: -p["fita_" + b][k] for k in ("a", "ca", "az", "caz")}}
    return q


def _lado(d, p):
    return espelha(p) if d == 4 else p


def _dois(**k):
    """Mesma medida nas duas mãos: mao=..., cot=..., dedos=..., toca=..."""
    return {n + s: v for n, v in k.items() for s in ("_r", "_l")}


# ------------------------------------------------------------------ cortejo de frente: avança de peito aberto, sem dobrar

C_RECUA = pose(C.RECUA, tronco=(-4, 0, 0), cabeca=(4, 0, 0))
C_PROA = pose(C.PROA, pelvis=(0, .20, .17), quadril=(6, 0, 0), tronco=(12, 0, 0), cabeca=(-42, 0, 0),
              **_dois(mao=(-.13, .38, -.22), cot=(1, 0, -.3), dedos=(-.15, 1, -.3)), pe_r=(.02, -.30, 0, 10), pe_l=(.02, .22, 0, 0),
              fita_r=g2(-128, 58, .50, -92, 40, 1.05), fita_l=g2(128, 52, .50, 92, 40, 1.05))
C_FREIA = pose(C_PROA, pelvis=(0, .12, .14), tronco=(10, 0, 0), cabeca=(-30, 0, 0), boca=.2,
               fita_r=g2(-120, 40, .08, -80, 34, .7, w=.6), fita_l=g2(120, 36, .08, 80, 34, .7, w=.6))

# ------------------------------------------------------------------ po: pega a cinza do chão, ergue as mãos cheias, vira na cabeça

ATRAS = dict(fita_r=g2(-160, 24, .10, -155, 27, 1.35), fita_l=g2(160, 20, .30, 155, 25, 1.45))
P_CATA = C.CATA
P_ERGUE = pose(BASE, pelvis=(0, 0, .04), quadril=(0, 0, 0), tronco=(-8, 0, 0), cabeca=(-14, 0, 0), **ATRAS,
               **_dois(mao=(-.09, .36, .20), cot=(.8, .1, -1), dedos=(-.4, .7, .6)))
P_VIRA = pose(BASE, pelvis=(0, -.02, .10), quadril=(2, 0, 0), tronco=(-2, 0, 0), cabeca=(-20, 0, 0), boca=.5, **ATRAS,
              **_dois(mao=(-.02, .10, .42), cot=(1, -.7, .1), dedos=(-1, -.1, -.2), toca=(1, .11, .05, 2.02)),
              pe_r=(.03, -.10, 0, 0), pe_l=(.03, .06, 0, 0))
P_VIRA = pose(P_VIRA, tronco=(-2, -22, 0), cabeca=(-22, -26, 0))          # na direção 0 o rosto vira para a câmera
P_BAIXA = pose(P_VIRA, pelvis=(0, -.04, .17), quadril=(3, 0, 0), tronco=(3, -20, 0), cabeca=(-18, -26, 0), boca=.2)

# De frente as fitas descem dos dois lados do corpo e a cabeça olha para cima: a máscara de cinza fica entre os braços.
LADOS_ = dict(fita_r=g2(-100, 25, .10, -95, 27, 1.3), fita_l=g2(100, 23, .30, 95, 26, 1.4))
F_CATA = pose(P_CATA, pelvis=(0, -.10, .50), quadril=(14, 0, 0), tronco=(34, 0, 0), cabeca=(-10, 0, 0), **_dois(mao=(.02, .20, -.45)))
F_ERGUE = pose(P_ERGUE, fita_r=g2(-65, 20, .05, -60, 17, .75), fita_l=g2(65, 18, .10, 60, 16, .80), **_dois(mao=(-.09, .34, .02), cot=(1, .1, -.8), dedos=(-.4, .8, .5)))
F_VIRA = pose({**P_VIRA, **LADOS_}, tronco=(-2, 0, 0), cabeca=(-26, 0, 0), **_dois(toca=(1, .15, .03, 1.98), cot=(1, -.2, 0), dedos=(-1, 0, .1)))
F_BAIXA = pose(F_VIRA, pelvis=(0, -.04, .16), tronco=(8, 0, 0), cabeca=(-22, 0, 0), boca=.2)


def _po(cata, ergue, vira, baixa):
    return {"po": [(11, "maos", 8, "barra", .5), (12, "punhado", 16, "cinza", 24), (20, "maos", 6, "cinza", .2),
                   (24, "cascata", 44, "cinza", 1.0), (25, "cabeca", 14, "cinza", .7), (27, "cascata", 18, "cinza", 1.0)],
            "chaves": [(0, R0, "io"), (9, cata, "io"), (13, pose(cata, tronco=(cata["tronco"][0] + 4, 0, 0)), "io"), (20, ergue, "io"), (22, ergue, "in"),
                       (25, vira, "io"), (28, baixa, "io"), (30, baixa, "io"), (36, FIM, "io")]}


# ------------------------------------------------------------------ pranto de perfil: o peito vira para a câmera, um braço à frente e o outro atrás

T_ENCOLHE = C.ENCOLHE                                  # fitas soltas: presas, viravam uma vara atravessada no corpo


def _pranto(k=0.0):
    """Direção 0: a direita dela está para a câmera."""
    return pose(C.GRITO, tronco=(-14 - 2 * k, -40 - 2 * k, 0), quadril=(-3, -14, 0), cabeca=(-16 - 3 * k, -14 + 3 * k, 0), boca=1.0,
                mao_l=(.10, .36, .30 + .01 * k), cot_l=(.3, .3, -1), dedos_l=(.1, .8, .8),
                mao_r=(.14, -.36, .26 - .01 * k), cot_r=(.3, -.3, -1), dedos_r=(.1, -.8, .7),
                fita_l=g(.8, 0, 50 + 6 * k, -150), fita_r=g(.8, 180, 46 - 6 * k, -150))


# ------------------------------------------------------------------ coro de frente: bate no chão olhando para quem luta

K_ABRE = pose(C.ABRE, pelvis=(0, -.04, .16), cabeca=(-8, 0, 0), fita_r=g2(-75, 36, .05, -75, 26, .9, w=.6), fita_l=g2(75, 34, .05, 75, 26, .9, w=.6))
K_PEITO = pose(C.PEITO, cabeca=(-8, 0, 0), fita_r=K_ABRE["fita_r"], fita_l=K_ABRE["fita_l"])
K_CHAO = pose(C.CHAO, pelvis=(0, -.10, .60), quadril=(8, 0, 0), tronco=(22, 0, 0), cabeca=(-48, 0, 0),
              **_dois(mao=(.20, .22, -.40), cot=(1, -.5, .2), dedos=(.5, 1, -.15), pe=(.05, -.08, 0, 0)))
K_FICA = pose(K_CHAO, tronco=(28, 0, 0), cabeca=(-40, 0, 0), boca=.2, fita_r=g(), fita_l=g())


def _coro():
    v = C._vira
    return {"chaves": [(0, R0, "io"), (10, K_ABRE, "in"), (15, K_PEITO, "io"), (19, K_ABRE, "in"), (23, K_CHAO, "out"), (27, K_FICA, "io"),
                       (33, v(K_ABRE, 62), "in"), (36, v(K_PEITO, 92), "io"), (39, v(K_ABRE, 118), "in"), (42, v(K_CHAO, 120), "out"), (46, v(K_FICA, 120), "io"),
                       (52, v(K_ABRE, 182), "in"), (55, v(K_PEITO, 212), "io"), (58, v(K_ABRE, 238), "in"), (61, v(K_CHAO, 240), "out"), (65, v(K_FICA, 240), "io"),
                       (72, v(FIM, 240), "io")]}


# ------------------------------------------------------------------ nome de perfil: o braço abre em leque, do pé dela ao longe

# elevação do braço, ponta da fita (distância, altura), inclinação do tronco; do sinal mais perto ao mais longe
LEQUE = [(-86, 20, .05, 20), (-50, 42, .05, 14), (-8, 62, .75, 5), (32, 62, 1.65, -3), (70, 44, 2.45, -12)]


def _nome_aponta(j, recua=0.0):
    e, r, z, t = LEQUE[j]
    e = e * (1 - recua) + 70 * recua
    v = C._dir(-6, e, "r")
    k = .49 * (1 - .45 * recua)
    fita = g(.6, 0, 40, -120) if recua else g2(-4, r, z, -4, r * .6, (1.30 + math.sin(math.radians(e)) * .5 + z) / 2 + .05)
    return pose(BASE, pelvis=(0, .02, .05), quadril=(1, -8, 0), tronco=(t * (1 - recua), -14, 0),
                cabeca=(-6, -6, 0) if recua else (4 - .22 * e - t * .5, -6, 0), mao_r=tuple(x * k for x in v), cot_r=(.5, -.5, -.7), dedos_r=v,
                toca_l=(1, .11, -.15, 1.56), mao_l=(.02, .24, .10), cot_l=(1, .2, -.8), dedos_l=(-1, -.1, .15),
                pe_r=(.03, -.08, 0, 0), pe_l=(.03, .08, 0, 0), fita_r=fita)


def _nome(t, d):
    def em(i, recua=0.0):
        return _lado(d, _nome_aponta(i if d == 0 else 4 - i, recua))
    ch = [(0, R0, "io"), (12, em(0, .8), "io"), (20, em(0, 1.0), "in")]
    for i, b in enumerate(C.NOME_BATE):
        ch += [(b, em(i), "lin"), (b + 2, em(i), "io")]
        if i < 4:
            ch.append((b + 5, misturar(em(i, .6), em(i + 1, .6), .5), "in"))
    ch.append((67, FIM, "io"))
    return C.entre(ch, t)


# ------------------------------------------------------------------ subir e cair: o corpo desce em pé, a cabeça some por último

# as mãos cobrem o rosto, e não o cabelo: a cabeça fica erguida
S_SOB = pose(C.SOB, pelvis=(0, -.05, 1.90), quadril=(2, 0, 0), tronco=(4, 0, 0), cabeca=(-14, 0, 0))
S_BROTA = pose(S_SOB, pelvis=(0, -.05, 1.12), some=0)
S_ERGUE = pose(S_SOB, pelvis=(0, -.04, .52), poca=0, some=0)
S_DE_PE = pose(C.DE_PE, tronco=(4, 0, 0), cabeca=(-12, 0, 0))

D_RENDE = pose(C.RENDE, tronco=(-8, 0, 0), cabeca=(-20, 0, 4), fita_r=g(), fita_l=g())
D_AJOELHA = pose(BASE, pelvis=(0, -.10, .54), quadril=(0, 0, 0), tronco=(4, 0, 0), cabeca=(-16, 0, 6), boca=.3, poca=.06,
                 **_dois(mao=(.20, .22, -.34), cot=(1, -.3, 0), dedos=(.4, .8, -.1), pe=(.03, -.26, -.10, 40)))
D_AFUNDA = pose(D_AJOELHA, pelvis=(0, -.10, 1.00), tronco=(2, 0, 0), cabeca=(-22, 0, 8), boca=.4,
                **_dois(mao=(.34, .16, -.20), cot=(1, 0, .4), dedos=(.7, .6, .1), pe=(0, 0, -.40, 0)))
D_ULTIMO = pose(D_AFUNDA, pelvis=(0, -.10, 1.40), cabeca=(-30, 0, 8), **_dois(mao=(.36, .12, .16), dedos=(.4, .3, .9)))
D_VAZIO = pose(D_ULTIMO, pelvis=(0, -.10, 1.98), cab=0.0, **_dois(mao=(.20, .10, -.30)))

RETOQUE = {
    "cortejo": lambda d: {"rastro": [(20, 2, "reta", 16, 48, .10, .34), (22, 2, "reta", 24, 80, .12, .34)],
                          "chaves": [(0, R0, "io"), (9, pose(C.OFERTA, cabeca=(8, 0, 0)), "io"), (16, C_RECUA, "io"), (19, pose(C_RECUA, pelvis=(0, -.19, .27)), "in"),
                                     (20, misturar(C_RECUA, C_PROA, .75), "lin"), (22, C_PROA, "lin"), (24, pose(C_PROA, tronco=(10, 0, 0)), "io"),
                                     (27, C_FREIA, "io"), (34, FIM, "io")]},
    "po": lambda d: _po(P_CATA, P_ERGUE, _lado(d, P_VIRA), _lado(d, P_BAIXA)) if d in PERFIL else _po(F_CATA, F_ERGUE, F_VIRA, F_BAIXA),
    "pranto": lambda d: {"chaves": [(0, R0, "io"), (13, _lado(d, T_ENCOLHE), "io"), (23, _lado(d, pose(T_ENCOLHE, pelvis=(0, -.10, .22), tronco=(54, 0, 0))), "io"),
                                    (26, _lado(d, T_ENCOLHE), "in"), (29, _lado(d, _pranto()), "out"), (31, _lado(d, _pranto(1)), "io"),
                                    (33, _lado(d, _pranto(-1)), "io"), (35, _lado(d, _pranto(1)), "io"), (41, FIM, "io")]},
    "coro": lambda d: _coro(),
    "nome": lambda d: {"func_d": _nome},
    "intro": lambda d: {"chaves": [(0, S_SOB, "io"), (12, S_BROTA, "io"), (24, S_ERGUE, "io"), (36, S_DE_PE, "io"), (40, S_DE_PE, "io"), (53, FIM, "io")]},
    "transition": lambda d: {},
    "defeat": lambda d: {"chaves": [(0, R0, "io"), (7, D_RENDE, "io"), (11, D_RENDE, "in"), (20, D_AJOELHA, "io"), (26, pose(D_AJOELHA, tronco=(8, 0, 0)), "io"),
                                    (40, D_AFUNDA, "io"), (43, D_AFUNDA, "io")]},
    "dead": lambda d: {"chaves": [(0, D_AFUNDA, "in"), (5, D_ULTIMO, "lin"), (10, D_VAZIO, "io"), (12, D_VAZIO, "io")]},
}


def clipe(n, d):
    base = {k: v for k, v in C.CLIPES[n].items() if k != "direcoes"}
    if d not in REFEITOS.get(n, ()):
        return base
    novo = {**base, **RETOQUE[n](d)}
    if novo["quadros"] != base["quadros"] or novo["eventos"] != base["eventos"]:
        raise ValueError(n + ": o retoque não pode mudar os tempos")
    return novo
