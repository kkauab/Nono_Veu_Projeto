"""Clipes do Arquivista: parado, andar, chuva de nomes, apagar a luz, página em branco, revelado, dano e entrega.

Os tempos são os de scripts/actors/archivist.gd; tests/archivist_test.gd confere.
"""
from clips_porteiro import K
from clips_vigia import _frames

ARMS = dict(r=(-0.20, -0.22, -0.14), l=(0.14, -0.34, -0.10), cajado=(0.0, -0.04, 1.0), pagina=(0.10, -1.0, 0.10))
STAND = K(src=("idle", 0.0), yaw=20, narrow=0.40, drop=-0.06, olhos=0.5, luz=0.6, **ARMS)
RAIN = dict(aviso=0.90, cai=0.30, volta=0.80)
SHUT = dict(aviso=0.60, solta=0.20, volta=0.70)
BLANK = dict(aviso=1.10, solta=0.35, volta=1.00)
REVEALED = 2.00


def clips():
    breath = K(STAND, drop=-0.075, stretch=0.02, l=(0.14, -0.34, -0.075), olhos=0.65, luz=0.75)
    step = dict(ARMS, yaw=0, narrow=0.10, drop=-0.05, olhos=0.5, luz=0.6, pitch=5)
    # Chuva: o cajado sobe, bate no chão, e os nomes caem do teto.
    gather = K(STAND, pitch=8, drop=0.02, r=(-0.22, -0.28, -0.22), l=(0.06, -0.28, -0.20), olhos=0.7)
    lift = K(STAND, pitch=-7, stretch=0.03, drop=-0.08, r=(-0.22, -0.18, 0.26), l=(0.30, -0.18, 0.20), cajado=(0.05, 0.05, 1.0), pagina=(0.3, -0.9, 0.5), olhos=1.0, luz=1.0)
    high = K(lift, pitch=-10, r=(-0.22, -0.16, 0.34), l=(0.36, -0.12, 0.30), drop=-0.09, stretch=0.045)
    strike = K(STAND, pitch=12, drop=0.05, r=(-0.20, -0.34, -0.26), l=(0.34, -0.20, -0.16), pagina=(0.6, -0.7, -0.1), olhos=1.0, luz=1.0)
    # Apagar: recolhe a luz da página e a arremessa com a pena.
    wind = K(STAND, pitch=-3, twist=-24, r=(-0.38, 0.00, 0.10), cajado=(-0.35, 0.50, 0.75), l=(0.10, -0.42, 0.02), olhos=0.8, luz=1.0)
    throw = K(STAND, pitch=12, twist=22, drop=0.04, fwd=0.05, r=(-0.04, -0.50, 0.06), cajado=(0.10, -0.95, 0.35), l=(0.28, -0.10, -0.20), olhos=1.0, luz=0.1)
    # Página em branco: abre os braços, a página acende inteira, e ele a fecha contra o peito.
    offer = K(STAND, pitch=-5, drop=-0.07, r=(-0.42, -0.14, 0.02), cajado=(-0.20, 0.0, 1.0), l=(0.40, -0.20, 0.10), pagina=(0.2, -0.95, 0.35), olhos=0.9, luz=1.0)
    wide = K(offer, pitch=-11, stretch=0.04, r=(-0.46, -0.08, 0.14), l=(0.46, -0.12, 0.24), olhos=1.0)
    close = K(STAND, pitch=16, drop=0.07, r=(-0.06, -0.36, -0.10), l=(0.02, -0.36, -0.06), cajado=(0.25, -0.20, 0.95), olhos=1.0, luz=1.0)
    spent = K(STAND, pitch=11, drop=0.03, r=(-0.18, -0.26, -0.26), l=(0.10, -0.26, -0.28), olhos=0.25, luz=0.2, bones={"Head": ("pitch", 8)})
    # Revelado: a luz o pega. Ergue a manga diante do rosto e se encolhe.
    jolt = K(STAND, pitch=-16, drop=0.03, twist=-12, r=(-0.38, -0.14, 0.00), l=(0.30, -0.24, 0.16), cajado=(-0.35, 0.1, 0.9), olhos=1.0, luz=0.0)
    hide = K(STAND, pitch=20, drop=0.12, twist=10, r=(-0.20, -0.30, -0.24), l=(-0.06, -0.34, 0.14), pagina=(-0.2, -0.9, 0.1), cajado=(0.15, -0.15, 1.0), olhos=0.15, luz=0.0)
    flinch = K(STAND, pitch=-8, drop=0.01, r=(-0.26, -0.16, -0.12), l=(0.22, -0.28, 0.0), olhos=0.9)
    # Entrega: cai de joelhos sem morrer, estende a pena com as duas mãos e baixa a cabeça.
    sink = K(STAND, pitch=14, drop=0.16, r=(-0.18, -0.30, -0.28), l=(0.14, -0.26, -0.30), olhos=0.4, luz=0.2)
    kneel = K(STAND, pitch=18, drop=0.40, fwd=-0.04, r=(-0.10, -0.40, -0.16), l=(0.10, -0.40, -0.16), cajado=(1.0, -0.10, 0.05), pagina=(0.2, -0.6, 0.8), olhos=0.3, luz=0.5)
    give = K(kneel, pitch=12, r=(-0.08, -0.50, -0.02), l=(0.10, -0.50, -0.02), olhos=0.6, luz=0.8, bones={"Head": ("pitch", 10)})
    return {
        "idle": {"loop": True, "keys": [K(STAND, ease="io"), K(breath, ease="io"), STAND], "frames": [(0.0, 7), (0.33, 5), (0.66, 5), (1.0, 7), (1.33, 5), (1.66, 5)]},
        "walk": {"loop": True, "keys": [K(src=("walk", 0.0), ease="lin", **step), K(src=("walk", 1.0), **step)], "frames": [(i / 10.0, 3) for i in range(10)]},
        "chuva": {"loop": False, "keys": [K(STAND, ease="io"), K(gather, ease="io"), K(lift, ease="io"), K(high, ease="in"), K(strike, ease="io"), K(strike, pitch=9, ease="io"), K(spent, ease="io"), STAND],
                  "frames": _frames([(0.18, "antecipacao", 3), (0.34, None, 4), (0.26, None, 2), (0.12, None, 2), (0.14, "contato", 2), (0.16, None, 2), (0.45, "recuperacao", 4), (0.35, None, 4)])},
        "apagar": {"loop": False, "keys": [K(STAND, ease="io"), K(wind, ease="io"), K(wind, twist=-29, ease="in"), K(throw, ease="out"), K(throw, pitch=9, ease="io"), K(spent, ease="io"), STAND],
                   "frames": _frames([(0.28, "antecipacao", 4), (0.20, None, 2), (0.12, None, 2), (0.10, "contato", 2), (0.10, None, 1), (0.35, "recuperacao", 3), (0.35, None, 4)])},
        "pagina": {"loop": False, "keys": [K(STAND, ease="io"), K(offer, ease="io"), K(wide, ease="io"), K(wide, pitch=-13, ease="in"), K(close, ease="io"), K(close, pitch=13, ease="io"), K(spent, ease="io"), STAND],
                   "frames": _frames([(0.35, "antecipacao", 4), (0.40, None, 4), (0.23, None, 2), (0.12, None, 2), (0.15, "contato", 2), (0.20, None, 2), (0.55, "recuperacao", 4), (0.45, None, 4)])},
        "stagger": {"loop": False, "keys": [STAND, K(jolt, ease="io"), K(hide, ease="io"), K(hide, pitch=23, drop=0.14, ease="io"), K(hide, ease="io"), STAND],
                    "frames": _frames([(0.10, "contato", 2), (0.35, None, 4), (0.50, None, 3), (0.50, None, 3), (0.55, None, 5)])},
        "hurt": {"loop": False, "keys": [STAND, K(flinch, ease="out"), STAND], "frames": [(0.5, 1, "contato"), (1.0, 2), (1.6, 1, "fim")]},
        "death": {"loop": False, "keys": [K(jolt, ease="io"), K(sink, ease="io"), K(kneel, ease="io"), K(give, ease="io"), give],
                  "frames": _frames([(0.40, "contato", 4), (0.50, None, 5), (0.50, "entrega", 4), (0.40, "fim", 1)])},
    }


ORDER = ["idle", "walk", "chuva", "apagar", "pagina", "stagger", "hurt", "death"]
