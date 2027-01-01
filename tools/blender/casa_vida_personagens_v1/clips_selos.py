"""Clipes do Guardião dos selos. A mão sobe por 0,80 s enquanto o selo acende no chão; no `contato` ele fecha o
punho e o selo estoura. Tempos de scripts/actors/enemy_tempo.gd ("selos"); tests/life_house_guards_test.gd confere.
"""
from clips_porteiro import K
from clips_vigia import _frames

WARNING, LOWER, RECOVER, STAGGER = 0.80, 0.30, 0.90, 0.70
GUARD = dict(l=(-0.06, -0.34, -0.20), escudo=(0.10, -1.0, 0.0))
STAND = K(src=("idle", 0.0), yaw=30, narrow=0.20, drop=-0.02, pitch=3, r=(-0.16, -0.06, -0.46), **GUARD)


def clips():
    breath = K(STAND, drop=-0.035, stretch=0.02, l=(-0.06, -0.34, -0.185))
    carry = dict(src=None, pitch=4, narrow=0.05, r=(-0.16, -0.10, -0.42), **GUARD)
    walk_a, walk_b = (K(**{**carry, "src": ("walk", t)}) for t in (0.0, 1.0))
    back_a, back_b = (K(**{**carry, "src": ("walk", t), "pitch": -2, "l": (-0.10, -0.40, -0.14), "r": (-0.20, -0.02, -0.38)}) for t in (1.0, 0.0))
    gather = K(STAND, r=(-0.10, -0.26, -0.30), pitch=9, drop=0.05, twist=-8, l=(-0.02, -0.32, -0.24))
    lift = K(STAND, r=(-0.20, -0.16, 0.36), pitch=-4, drop=-0.04, twist=-14, stretch=0.03, l=(0.02, -0.32, -0.24), escudo=(0.25, -1.0, 0.0))
    high = K(lift, r=(-0.19, -0.18, 0.46), pitch=-7, drop=-0.055, stretch=0.05)
    crush = K(STAND, r=(-0.08, -0.40, -0.02), pitch=14, drop=0.07, twist=12, stretch=-0.02, l=(0.08, -0.26, -0.26), escudo=(0.45, -0.9, 0.0))
    spent = K(STAND, r=(-0.14, -0.14, -0.48), pitch=14, drop=0.06, l=(0.16, -0.16, -0.36), escudo=(0.95, -0.35, 0.05), bones={"Head": ("pitch", 10)})
    flinch = K(STAND, pitch=-9, drop=0.03, r=(-0.24, -0.14, -0.28), l=(-0.10, -0.38, -0.08))
    jolt = K(STAND, pitch=-15, drop=0.05, twist=-14, r=(-0.34, -0.08, 0.02), l=(0.26, -0.16, -0.18), escudo=(0.9, -0.5, 0.2))
    daze = K(STAND, pitch=20, drop=0.11, r=(-0.10, -0.20, -0.46), l=(0.14, -0.20, -0.36), escudo=(0.8, -0.6, 0.1), bones={"Head": ("pitch", 14)})
    fall = K(STAND, src=("death", 0.0), livre=1.0, solta=0.0, ease="lin")
    return {
        "idle": {"loop": True, "keys": [K(STAND, ease="io"), K(breath, ease="io"), STAND], "frames": [(0.0, 7), (0.33, 4), (0.66, 4), (1.0, 7), (1.33, 4), (1.66, 4)]},
        "walk": {"loop": True, "keys": [K(walk_a, ease="lin"), walk_b], "frames": [(i / 8.0, 3) for i in range(8)]},
        "recuar": {"loop": True, "keys": [K(back_a, ease="lin"), back_b], "frames": [(i / 8.0, 3) for i in range(8)]},
        "attack": {"loop": False, "keys": [K(STAND, ease="io"), K(gather, ease="io"), K(lift, ease="io"), K(high, ease="in"), K(crush, ease="io"), K(crush, pitch=12, ease="io"), K(spent, ease="io"), K(spent, pitch=12, ease="io"), STAND],
                   "frames": _frames([(0.20, "antecipacao", 3), (0.28, None, 4), (0.20, None, 2), (0.12, None, 2), (0.12, "contato", 2), (0.18, None, 2), (0.30, "recuperacao", 3), (0.30, None, 3), (0.30, None, 4)])},
        "hurt": {"loop": False, "keys": [STAND, K(flinch, ease="out"), STAND], "frames": [(0.5, 1, "contato"), (1.0, 2), (1.6, 1, "fim")]},
        "stagger": {"loop": False, "keys": [STAND, K(jolt, ease="io"), K(daze, ease="io"), K(daze, pitch=22, ease="io"), STAND], "frames": _frames([(0.08, "contato", 1), (0.17, None, 3), (0.20, None, 2), (0.25, None, 4)])},
        "death": {"loop": False, "keys": [fall, K(fall, src=("death", 1.2), solta=1.0)], "frames": [(0.0, 2), (0.25, 2), (0.5, 2), (0.75, 2), (1.0, 3, "fim")]},
    }


ORDER = ["idle", "walk", "recuar", "attack", "hurt", "stagger", "death"]
