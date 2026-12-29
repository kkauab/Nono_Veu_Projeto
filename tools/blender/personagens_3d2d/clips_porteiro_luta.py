"""Clipes da luta nova do Porteiro (28/12/2026): os pés ficam presos ao chão.

Diferença para clips_porteiro.py: aqui o corpo tem uma RAIZ (quantos px ele avança em cada tique) e cada pé tem um lugar
no chão. O jogo move o Porteiro pela mesma raiz que está no manifesto, então o pé de apoio não desliza.
Locomoção: laços por DISTÂNCIA (passada em px), um por direção de viagem relativa ao olhar.
Golpes: tempos em tiques de 1/24 s. chaves = [(tique, pose)], raiz = [(tique, px)], passos = [(pé, sai, pousa, px)].
"""
import math

import clips_porteiro as C

K, G, L, H, W = C.K, C.GUARD, C.L, C.H, C.W
PX = 25.5 * 1.30          # px do sprite por unidade do rig (senu_rig.PIXELS_PER_METER x figurino_porteiro.SCALE)
LUTA = {}


def smooth(f):
    f = max(0.0, min(1.0, f))
    return f * f * (3 - 2 * f)


# ------------------------------------------------------------------ locomoção
def loco(nome, viagem, passada, apoio, ergue, quadril, base, balanco=0.03, voo=0.0, torcer=6.0, quadros=12, ponta=22.0):
    """viagem: graus da direção do passo em relação ao olhar (0 frente, + para a direita dele). quadril: giro da bacia."""
    LUTA[nome] = {"tipo": "loco", "loop": True, "viagem": viagem, "passada": passada, "apoio": apoio, "ergue": ergue,
                  "quadril": quadril, "base": base, "balanco": balanco, "voo": voo, "torcer": torcer, "n": quadros,
                  "ponta": ponta}


def loco_pe(c, fase):
    """(avanço em px na direção da viagem, altura, inclinação do pé) para a fase 0..1 de um pé."""
    fase %= 1.0
    curso = c["passada"] * c["apoio"]
    if fase < c["apoio"]:
        f = fase / c["apoio"]
        solta = max(0.0, (f - 0.72) / 0.28)
        return curso * (0.5 - f), 0.045 * solta * solta, c["ponta"] * solta
    q = (fase - c["apoio"]) / (1 - c["apoio"])
    return curso * (-0.5 + smooth(q)), c["ergue"] * math.sin(math.pi * q) + 0.045 * (1 - q) ** 2, c["ponta"] * (1 - q) - 10 * math.sin(math.pi * q)


RONDA = K(G, src=(L, 0.0), drop=0.07, pitch=0, grip=0.24, glow=0.6)
CORRE = K(G, src=("spear_walk", 0.0), drop=0.11, pitch=18, grip=0.30, glow=0.75, bones={"neck_01": ("pitch", -24)})
loco("anda", 0, 34, 0.60, 0.13, 0, K(RONDA, pitch=4))
loco("ronda_d", 90, 32, 0.58, 0.13, 52, RONDA)
loco("ronda_e", -90, 32, 0.58, 0.13, -52, RONDA)
loco("cerca_d", 45, 34, 0.58, 0.13, 38, K(RONDA, pitch=3))
loco("cerca_e", -45, 34, 0.58, 0.13, -38, K(RONDA, pitch=3))
loco("recua", 180, 28, 0.60, 0.11, 0, K(RONDA, pitch=-6))
loco("corre", 0, 84, 0.34, 0.30, 0, CORRE, balanco=0.05, voo=0.05, torcer=12, ponta=48)

# ------------------------------------------------------------------ golpes
def golpe(nome, fim, chaves, raiz=((0, 0),), passos=(), eventos=None, denso=(), loop=False, alto=(), sem_lanca=None, rastro=()):
    """denso: trechos (a, b) com um quadro por tique (o corte); o resto usa dois tiques por quadro."""
    marcas, t = [], 0
    while t < fim:
        marcas.append(t)
        t += 1 if any(a <= t < b for a, b in denso) else 2
    LUTA[nome] = {"tipo": "golpe", "loop": loop, "fim": fim, "chaves": list(chaves), "raiz": list(raiz), "passos": list(passos),
                  "eventos": eventos or {}, "marcas": marcas, "alto": list(alto), "sem_lanca": sem_lanca, "rastro": list(rastro)}


BASE = K(G, drop=0.05)
golpe("guarda", 24, [(0, K(BASE, drop=0.05, pitch=-4, glow=.45)), (12, K(BASE, drop=0.085, pitch=0, twist=3, glow=.7)), (24, K(BASE, drop=0.05, pitch=-4, glow=.45))], loop=True)

V = dict(src=(L, .30), glow=1.0)
VARRE_FIM = K(G, **V, drop=.10, twist=-76, yaw=-24, pitch=8)
golpe("combo", 58, [
    (0, K(BASE)), (4, K(G, **V, drop=.05, twist=58, yaw=14)), (9, K(G, **V, drop=.11, twist=80, yaw=26, pitch=8, ease="in")),
    (11, K(G, **V, drop=.08, twist=40, yaw=12, pitch=10, ease="lin")), (13, K(G, **V, drop=.08, twist=-22, yaw=-8, pitch=12, ease="out")),
    (16, K(VARRE_FIM)), (19, K(VARRE_FIM, drop=.13, twist=-82, yaw=-28, ease="in")),
    (21, K(G, **V, drop=.08, twist=-34, yaw=-8, pitch=10, ease="lin")), (23, K(G, **V, drop=.08, twist=22, yaw=8, pitch=10, ease="out")),
    (26, K(G, **V, drop=.11, twist=52, yaw=14, pitch=8)), (31, K(G, src=(L, .12), drop=.17, twist=54, yaw=10, pitch=10, glow=1, ease="in")),
    (34, K(G, src=(L, .32), drop=.13, twist=-8, pitch=18, glow=1, grip=.40, fwd=.10)), (40, K(G, src=(L, .34), drop=.16, twist=-10, pitch=20, glow=.8, grip=.40, fwd=.10)),
    (47, K(G, src=(L, .40), drop=.15, twist=-6, pitch=14, glow=.5, grip=.36, fwd=.04)), (58, K(BASE))],
    raiz=[(0, 0), (8, 0), (13, 20), (18, 22), (23, 40), (30, 42), (34, 70), (58, 74)],
    passos=[("l", 8, 12, 30), ("r", 11, 15, 20), ("r", 18, 22, 50), ("l", 21, 25, 40), ("l", 30, 33, 88), ("r", 33, 37, 60), ("r", 46, 50, 74), ("l", 51, 56, 74)],
    eventos={"antecipacao": 5, "contato": 13, "contato_2": 23, "ligacao": 26, "brilho_3": 28, "contato_3": 34, "recuperacao": 38}, denso=[(9, 15), (19, 25), (31, 36)], rastro=[(9, 16), (19, 26), (31, 36)])
golpe("combo_fim2", 18, [(0, K(G, **V, drop=.11, twist=52, yaw=14, pitch=8)), (6, K(G, **V, drop=.13, twist=44, yaw=10, pitch=10)), (18, K(BASE))],
    raiz=[(0, 0), (18, 2)], passos=[("l", 8, 12, 2), ("r", 12, 16, 2)])
golpe("prepara", 11, [(0, K(BASE)), (6, K(G, src=(L, .10), drop=.19, twist=40, pitch=12, glow=.9, ease="out")), (11, K(CORRE, drop=.16, pitch=22, glow=1))],
    raiz=[(0, 0), (11, -4)], passos=[("r", 2, 5, -14), ("l", 8, 11, 2)], eventos={"antecipacao": 5})
golpe("freia", 30, [(0, K(CORRE, glow=1)), (3, K(G, src=(L, .32), drop=.15, twist=-8, pitch=22, glow=1, grip=.40, fwd=.12)), (9, K(G, src=(L, .34), drop=.20, twist=-10, pitch=20, glow=.8, grip=.40, fwd=.04)),
    (16, K(G, src=(L, .42), drop=.15, pitch=12, glow=.5)), (30, K(BASE))],
    raiz=[(0, 0), (3, 24), (8, 46), (13, 52), (30, 52)], passos=[("l", 0, 3, 52), ("r", 1, 7, 36), ("r", 15, 19, 52), ("l", 21, 25, 52)], eventos={"contato": 3, "recuperacao": 8}, denso=[(0, 6)], rastro=[(0, 5)])
PRESO = K(G, src=(L, .33), drop=.13, twist=-8, pitch=22, glow=.3, grip=.40, fwd=.10)
golpe("presa", 52, [(0, K(PRESO, pitch=30, drop=.18)), (4, K(PRESO)), (9, K(PRESO, drop=.24, pitch=-8, fwd=-.10)), (13, K(PRESO)), (18, K(PRESO, drop=.25, pitch=-12, fwd=-.12, twist=10)), (22, K(PRESO)),
    (28, K(PRESO, drop=.27, pitch=-14, fwd=-.12)), (32, K(PRESO, drop=.15)), (38, K(PRESO, drop=.28, pitch=-20, fwd=-.14)), (41, K(G, src=(L, .12), drop=.12, pitch=-22, twist=34, glow=.4)), (52, K(BASE))],
    raiz=[(0, 0), (38, 0), (43, -14), (52, -14)], passos=[("l", 39, 43, -14), ("r", 41, 45, -18), ("r", 47, 51, -14)], eventos={"solta": 40})
golpe("salto", 42, [(0, K(BASE)), (5, K(G, src=(H, .05), drop=.28, pitch=22, glow=.9, ease="out")), (9, K(G, src=(H, .10), drop=.32, pitch=26, glow=1, ease="in")),
    (11, K(G, src=(H, .22), drop=-.03, pitch=-14, stretch=.06, glow=1)), (16, K(G, src=(H, .30), drop=0, pitch=-24, glow=1, ease="in")), (19, K(G, src=(H, .45), drop=0, pitch=12, glow=1, ease="lin")),
    (20, K(G, src=(H, .58), drop=.24, pitch=34, glow=1)), (25, K(G, src=(H, .64), drop=.30, pitch=36, glow=.8)), (33, K(G, src=(H, .85), drop=.16, pitch=16, glow=.5)), (42, K(BASE))],
    eventos={"antecipacao": 3, "decola": 9, "contato": 20, "recuperacao": 24}, denso=[(17, 23)], alto=[(9, 20)], rastro=[(16, 21)])
golpe("registro", 52, [(0, K(BASE)), (5, K(G, src=(H, .17), drop=-.02, stretch=.04, pitch=-6, glow=.8)), (12, K(G, src=(H, .30), drop=-.05, stretch=.06, pitch=-16, twist=14, glow=1, ease="in")),
    (14, K(G, src=(H, .45), drop=.04, pitch=8, glow=1, ease="lin")), (15, K(G, src=(H, .58), drop=.17, pitch=26, glow=1)), (20, K(G, src=(H, .62), drop=.20, pitch=28, twist=-10, glow=1)),
    (25, K(G, **V, drop=.20, twist=-60, yaw=-14, pitch=18, ease="in")), (27, K(G, **V, drop=.05, twist=8, pitch=-6, ease="lin")), (29, K(G, **V, drop=.0, twist=56, yaw=14, pitch=-14)),
    (36, K(G, **V, drop=.08, twist=44, yaw=10, pitch=-2)), (52, K(BASE))],
    raiz=[(0, 0), (10, 0), (15, 18), (23, 20), (27, 36), (52, 38)], passos=[("l", 9, 14, 30), ("r", 13, 17, 18), ("r", 22, 26, 48), ("l", 27, 31, 36), ("r", 40, 45, 38)],
    eventos={"antecipacao": 8, "contato": 15, "brilho_2": 22, "contato_2": 27, "recuperacao": 31}, denso=[(12, 17), (25, 30)], rastro=[(12, 16), (25, 30)])
golpe("pulo_atras", 15, [(0, K(BASE, drop=.17, pitch=12)), (3, K(G, drop=.0, pitch=-14, glow=.8)), (8, K(G, drop=.0, pitch=-6, glow=.8)), (10, K(G, src=(L, .08), drop=.24, pitch=14, twist=30, glow=.9)), (15, K(G, src=(L, .10), drop=.17, twist=44, pitch=8, glow=1))],
    alto=[(2, 10)], eventos={"decola": 2, "pousa": 10})
golpe("estoca", 30, [(0, K(G, src=(L, .10), drop=.17, twist=44, pitch=8, glow=1)), (6, K(G, src=(L, .15), drop=.21, twist=60, pitch=12, glow=1, ease="in")), (9, K(G, src=(L, .32), drop=.15, twist=-8, pitch=20, glow=1, grip=.40, fwd=.12)),
    (15, K(G, src=(L, .34), drop=.17, twist=-10, pitch=20, glow=.7, grip=.40, fwd=.10)), (30, K(BASE))],
    raiz=[(0, 0), (5, 0), (9, 54), (30, 58)], passos=[("l", 5, 8, 72), ("r", 6, 11, 46), ("r", 19, 23, 58), ("l", 24, 28, 58)], eventos={"antecipacao": 1, "contato": 9, "recuperacao": 13}, denso=[(5, 12)], rastro=[(5, 11)])
golpe("cabo", 26, [(0, K(BASE)), (5, K(G, **V, drop=.13, twist=-62, yaw=-16, pitch=2, ease="in")), (8, K(G, **V, drop=.08, twist=36, yaw=16, pitch=14, fwd=.10)), (13, K(G, **V, drop=.10, twist=48, yaw=18, pitch=12, fwd=.06)), (26, K(BASE))],
    raiz=[(0, 0), (4, 0), (8, 16), (26, 18)], passos=[("r", 3, 7, 28), ("l", 7, 11, 18), ("r", 17, 21, 18)], eventos={"antecipacao": 1, "contato": 8, "recuperacao": 12}, denso=[(4, 11)], rastro=[(5, 10)])
SOLTO = K(G, src=("spear_idle", 0.0), grip=None, drop=.12, pitch=6, glow=.3)
golpe("arremesso", 24, [(0, K(BASE)), (8, K(G, src=(H, .22), drop=.10, twist=44, pitch=-10, glow=.9, grip=None)), (12, K(G, src=(H, .28), drop=.13, twist=56, pitch=-14, glow=1, grip=None, ease="in")),
    (15, K(G, src=(H, .48), drop=.08, twist=-20, pitch=16, grip=None, glow=1)), (19, K(G, src=(H, .56), drop=.14, twist=-34, pitch=24, grip=None, glow=.6)), (24, K(SOLTO))],
    raiz=[(0, 0), (11, -4), (16, 18), (24, 20)], passos=[("r", 3, 7, -10), ("l", 10, 14, 32), ("r", 13, 18, 14), ("l", 20, 24, 20)], eventos={"antecipacao": 6, "solta": 15}, denso=[(12, 17)], sem_lanca=15)
golpe("desarmado", 24, [(0, K(SOLTO)), (12, K(SOLTO, drop=.16, pitch=10, twist=4)), (24, K(SOLTO))], loop=True, sem_lanca=0)
golpe("pega", 14, [(0, K(SOLTO, twist=-14)), (3, K(G, src=(L, .20), drop=.10, twist=20, pitch=-4, glow=1)), (7, K(G, src=(L, .12), drop=.16, twist=48, pitch=-8, glow=1)), (14, K(BASE))],
    raiz=[(0, 0), (3, 0), (7, -10), (14, -10)], passos=[("r", 3, 7, -12), ("l", 8, 12, -10), ("r", 11, 14, -10)], sem_lanca=(0, 2), eventos={"pega": 2})
golpe("correntes", 44, [(0, K(BASE)), (6, K(G, src=(L, .10), drop=.13, twist=56, pitch=2, glow=.9)), (12, K(G, src=(L, .16), drop=.18, twist=66, pitch=8, glow=1, ease="in")), (15, K(G, src=(L, .32), drop=.12, twist=-18, pitch=18, glow=1, grip=.40)),
    (21, K(G, src=(L, .32), drop=.13, twist=-16, pitch=16, glow=1, grip=.40, ease="in")), (26, K(G, src=(L, .12), drop=.20, twist=62, yaw=10, pitch=-20, glow=1)), (30, K(G, src=(L, .12), drop=.17, twist=52, pitch=-10, glow=.8)), (44, K(BASE))],
    raiz=[(0, 0), (11, 0), (15, 10), (21, 10), (26, -6), (44, -6)], passos=[("l", 11, 14, 22), ("r", 21, 25, -18), ("l", 24, 28, -2), ("r", 34, 39, -6), ("l", 39, 43, -6)], eventos={"antecipacao": 7, "contato": 15, "puxa": 21, "recuperacao": 30}, denso=[(12, 17), (21, 27)], rastro=[(12, 16)])
CAI = K(C.KNEEL, grip=.22)
golpe("quebra", 14, [(0, K(G, pitch=-22, twist=20, drop=.06, glow=1, ease="out")), (4, K(G, pitch=-8, twist=-14, drop=.16, glow=.4)), (9, K(CAI, drop=.36, pitch=30, glow=.15)), (14, K(CAI))], raiz=[(0, 0), (6, -10), (14, -10)], passos=[("r", 0, 5, -18), ("l", 4, 8, -4)])
golpe("joelho", 24, [(0, K(CAI)), (12, K(CAI, pitch=28, drop=.36, glow=.1)), (24, K(CAI))], loop=True)
golpe("levanta", 14, [(0, K(CAI)), (5, K(CAI, pitch=30, glow=.4)), (14, K(BASE, glow=.9))])
# Joelhos no chão: o pé de trás recua e fica na ponta (deslocamento extra dos pés, px para a frente).
AJOELHA = {"quebra": (7, 11), "joelho": (0, 0), "levanta": (13, 4)}
ORDEM = list(LUTA)


def valor(curva, t):
    for (a, x), (b, y) in zip(curva, curva[1:]):
        if a <= t <= b:
            return x + (y - x) * smooth((t - a) / max(1e-6, b - a))
    return curva[-1][1] if t > curva[-1][0] else curva[0][1]


def pe_golpe(c, pe, t):
    """(px no mundo, altura, inclinação) do pé num tique."""
    x = 0.0
    for lado, sai, pousa, alvo in c["passos"]:
        if lado != pe:
            continue
        if t >= pousa:
            x = alvo
        elif t > sai:
            f = (t - sai) / (pousa - sai)
            return x + (alvo - x) * smooth(f), 0.10 * math.sin(math.pi * f), 26 * (1 - f) - 8 * f
    return x, 0.0, 0.0
