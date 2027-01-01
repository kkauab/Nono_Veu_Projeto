"""Clipes da Estátua do vigia: chaves + quadros em tiques de 1/24 s.

Encara 1,20 s (os olhos acendem), finca a lança e trava a mira por 0,55 s, e o raio sai no `contato`.
Os tempos são os de scripts/actors/enemy_tempo.gd ("vigia"); tests/life_house_guards_test.gd confere.
"""
from clips_porteiro import K

STARE, LOCK, BEAM, RECOVER, OPEN = 1.20, 0.55, 0.18, 1.10, 2.00
ARMS = dict(r=(-0.27, -0.22, -0.28), l=(0.06, -0.02, -0.50), lanca=(0.0, 0.0, 1.0))
STAND = K(src=("idle", 0.0), yaw=10, narrow=0.35, drop=-0.06, **ARMS)


def _frames(spans):
    """[(segundos até a próxima chave, marca)] -> quadros de ~2 tiques, sem perder o instante das marcas."""
    out, at = [], 0.0
    for n, (span, tag, parts) in enumerate(spans):
        first, last = round(at * 24), round((at + span) * 24)
        ticks = last - first
        parts = min(parts, ticks)
        base, extra = divmod(ticks, parts)
        for j in range(parts):
            out.append([n + j / parts, base + (1 if j < extra else 0)] + ([tag] if tag and j == 0 else []))
        at += span
    return out


def clips():
    walk = dict(r=(-0.25, -0.22, -0.28), l=(0.05, 0.04, -0.50), lanca=(0.05, -0.12, 1.0), pitch=4, narrow=0.05)
    lit = K(STAND, olhos=0.45, cabeca=-4, pitch=-2)
    wake = K(STAND, olhos=0.75, cabeca=-8, pitch=-4, drop=-0.07)
    raised = K(wake, olhos=0.9, r=(-0.30, -0.22, -0.06), lanca=(0.0, -0.10, 1.0), l=(0.10, -0.10, -0.46), ease="io")
    slam = K(STAND, olhos=1.0, cabeca=6, pitch=10, drop=0.05, r=(-0.27, -0.28, -0.32), l=(0.16, 0.06, -0.44), lanca=(0.0, 0.06, 1.0))
    fire = K(slam, cabeca=2, pitch=15, drop=0.07, l=(0.22, 0.16, -0.40))
    recoil = K(slam, cabeca=-6, pitch=-3, drop=0.03, olhos=0.7)
    spent = K(STAND, olhos=0.0, cabeca=26, pitch=14, drop=0.05, r=(-0.25, -0.22, -0.34), l=(0.04, -0.06, -0.50))
    # Aberta: o raio bateu na coluna, ou o golpe entrou. Apoia-se na lança, a cabeça pende.
    jolt = K(STAND, pitch=-12, cabeca=-14, drop=0.03, olhos=0.5, r=(-0.26, -0.22, -0.16), l=(0.26, -0.04, -0.36), lanca=(-0.24, 0.05, 1.0))
    open_ = K(STAND, pitch=24, cabeca=24, drop=0.17, olhos=0.0, r=(-0.10, -0.40, -0.16), l=(0.05, -0.12, -0.48), lanca=(0.06, -0.10, 1.0))
    nudge = K(STAND, pitch=-4, cabeca=-5, r=(-0.18, -0.28, -0.24), lanca=(-0.06, 0.0, 1.0))
    return {
        "idle": {"loop": True, "keys": [K(STAND, ease="lin"), K(STAND)], "frames": [(0.0, 24)]},
        "walk": {"loop": True, "keys": [K(src=("walk", 0.0), ease="lin", drop=-0.02, **walk), K(src=("walk", 1.0), drop=-0.02, **walk)],
                 "frames": [(i / 12.0, 3) for i in range(12)]},
        "attack": {"loop": False, "keys": [K(STAND, ease="io"), lit, wake, K(raised, ease="in"), K(slam, ease="io"), K(slam, ease="in"), K(fire, ease="out"), K(recoil, ease="io"), K(spent, ease="io"), K(spent, cabeca=22, ease="io"), STAND],
                   "frames": _frames([(0.45, "antecipacao", 4), (0.45, None, 3), (0.30, None, 4), (0.17, "trava", 3), (0.26, None, 2), (0.12, None, 2),
                                      (0.18, "contato", 4), (0.20, "recuperacao", 3), (0.50, None, 3), (0.40, None, 4)])},
        "hurt": {"loop": False, "keys": [STAND, K(nudge, ease="out"), STAND], "frames": [(0.6, 1, "contato"), (1.0, 2), (1.6, 1, "fim")]},
        "stagger": {"loop": False, "keys": [STAND, K(jolt, ease="io"), K(open_, ease="io"), K(open_, pitch=27, drop=0.19, ease="io"), K(open_, ease="io"), STAND],
                    "frames": _frames([(0.10, "contato", 2), (0.35, None, 4), (0.50, None, 3), (0.50, None, 3), (0.55, None, 6)])},
        "death": {"loop": False, "keys": [K(jolt, quebra=0.0, ease="lin"), K(jolt, quebra=1.0, olhos=0.0)], "frames": [(i / 11.0, 2) for i in range(11)] + [(1.0, 4, "fim")]},
    }


ORDER = ["idle", "walk", "attack", "hurt", "stagger", "death"]
