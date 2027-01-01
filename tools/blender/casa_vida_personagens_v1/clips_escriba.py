"""Clipes do Escriba sem rosto: chaves + quadros em tiques de 1/24 s, como nos inimigos do porto.

Os tempos vêm de scripts/actors/enemy_tempo.gd ("escriba") e scripts/actors/life_house_scribe.gd: a preparação de
0,40 s acaba no primeiro `contato` e cada sinal sai 0,70 s depois do anterior. tests/life_house_scribe_test.gd confere.
"""
from clips_porteiro import K

WINDUP, GAP, SIGNS, RECOVER, STAGGER = 0.40, 0.70, 3, 0.90, 1.60

# A palma a partir do ombro: x para a esquerda dele, y para trás, z para cima (metros).
LEAF = dict(l=(0.02, -0.30, -0.20), folha=(0.0, -0.85, 0.15), queda=8.0)
STAND = K(src=("idle", 0.0), yaw=36, narrow=0.45, drop=-0.06, pitch=7, r=(0.10, -0.32, -0.15), pena=(0.55, -0.35, -0.60), **LEAF)


def _at(seconds):
    return round(seconds * 24)


def _write():
    """Três traços no ar. A pena sobe, risca e aponta; no contato o sinal parte."""
    lift = K(STAND, r=(-0.16, -0.16, 0.22), pena=(-0.25, 0.10, 0.95), pitch=2, twist=-16, drop=-0.05, stretch=0.02, brilho=0.35, queda=14.0)
    draw = K(STAND, r=(0.16, -0.34, 0.20), pena=(0.35, -0.55, 0.75), pitch=4, twist=8, brilho=1.0, queda=16.0)
    coil = K(STAND, r=(-0.14, -0.10, 0.10), pena=(-0.45, -0.30, 0.80), pitch=1, twist=-22, drop=-0.02, stretch=-0.03, brilho=0.75, queda=4.0)
    fling = K(STAND, r=(0.02, -0.52, 0.04), pena=(0.10, -1.0, 0.05), pitch=13, twist=18, drop=0.0, fwd=0.05, stretch=0.03, brilho=1.0, queda=30.0)
    hold = K(fling, brilho=0.35, queda=18.0, r=(0.05, -0.48, -0.03), pitch=10, twist=13, pena=(0.15, -1.0, -0.15))
    tired = K(STAND, r=(0.0, -0.20, -0.42), pena=(0.10, -0.65, -0.75), l=(-0.02, -0.26, -0.36), pitch=17, drop=0.06, bones={"Head": ("pitch", 14)})
    keys, frames, tick, events = [], [], 0, {}

    def add(key, start, *tags):
        """`key` vale a partir de `start` (s); os quadros anteriores são fechados aqui."""
        nonlocal tick
        now = _at(start)
        if keys:
            span = now - tick
            parts = max(1, round(span / 2))
            base, extra = divmod(span, parts)
            for j in range(parts):
                frames.append([len(keys) - 1 + j / parts, base + (1 if j < extra else 0)])
        tick = now
        keys.append(key)
        for tag in tags:
            events[tag] = now / 24.0

    add(K(STAND, ease="out"), 0.0)
    add(K(lift, ease="io"), 0.10, "antecipacao")
    add(K(draw, ease="io"), 0.21)
    add(K(coil, ease="in"), 0.33, "corte")
    for n in range(SIGNS):
        at = WINDUP + GAP * n
        add(K(fling, ease="out"), at, "contato" if n == 0 else f"contato_{n + 1}")
        add(K(hold, ease="io"), at + 0.12)
        if n < SIGNS - 1:
            add(K(lift, ease="io"), at + 0.32)
            add(K(draw, ease="io"), at + 0.45)
            add(K(coil, ease="in"), at + 0.60)
    end = WINDUP + GAP * (SIGNS - 1) + 0.16
    add(K(hold, ease="io"), end, "recuperacao")
    add(K(tired, ease="io"), end + 0.24)
    add(K(tired, ease="io", drop=0.075), end + 0.58)
    add(K(STAND), WINDUP + GAP * (SIGNS - 1) + 0.16 + RECOVER)
    return {"loop": False, "keys": keys, "frames": frames, "eventos": events}


def clips():
    inn = K(STAND, drop=-0.07, stretch=0.02)
    # Em repouso escreve: a pena corre a linha e volta.
    line_a = K(inn, r=(0.06, -0.33, -0.16))
    line_b = K(STAND, r=(0.16, -0.33, -0.16), pitch=8)
    carry = dict(r=(0.02, -0.28, -0.26), pena=(0.30, -0.65, -0.55), **LEAF)
    flinch = K(STAND, src=("hurt", 0.12), pitch=-12, drop=0.05, r=(-0.20, -0.30, 0.02), l=(0.12, -0.30, 0.0), pena=(-0.5, -0.3, 0.7), folha=(0.3, -0.9, 0.3))
    # O próprio sinal volta: a tinta estoura na folha, ele se dobra e não consegue escrever.
    burst = K(STAND, src=("hurt", 0.12), pitch=-20, drop=0.08, twist=-14, r=(-0.30, -0.16, 0.16), l=(0.28, -0.14, 0.14), pena=(-0.7, 0.1, 0.6), folha=(0.6, -0.6, 0.4))
    daze = K(STAND, pitch=24, drop=0.13, r=(-0.04, -0.20, -0.42), l=(0.04, -0.20, -0.42), pena=(0.0, -0.5, -0.85), folha=(0.1, -0.9, 0.2), bones={"Head": ("pitch", 16)})
    return {
        "idle": {"loop": True, "keys": [K(line_a, ease="io"), K(line_b, ease="io"), K(line_a)],
                 "frames": [(0.0, 5), (0.25, 4), (0.5, 4), (0.75, 4), (1.0, 6), (1.33, 3), (1.66, 3)]},
        "walk": {"loop": True, "keys": [K(src=("walk", 0.0), pitch=5, narrow=0.1, ease="lin", **carry), K(src=("walk", 1.0), pitch=5, narrow=0.1, **carry)],
                 "frames": [(i / 8.0, 3) for i in range(8)]},
        # Foge de frente para Senu: o passo ao contrário, o papiro erguido entre os dois.
        "recuar": {"loop": True, "keys": [
            K(src=("walk", 1.0), pitch=-3, narrow=0.1, ease="lin", r=(-0.04, -0.26, -0.08), pena=(0.0, -0.6, 0.7), l=(-0.10, -0.38, -0.06), folha=(0.0, -0.95, 0.35)),
            K(src=("walk", 0.0), pitch=-3, narrow=0.1, r=(-0.04, -0.26, -0.08), pena=(0.0, -0.6, 0.7), l=(-0.10, -0.38, -0.06), folha=(0.0, -0.95, 0.35))],
            "frames": [(i / 8.0, 2) for i in range(8)]},
        "attack": _write(),
        "hurt": {"loop": False, "keys": [K(STAND), K(flinch, ease="out"), K(STAND)], "frames": [(0.5, 1, "contato"), (1.0, 2), (1.6, 1, "fim")]},
        "stagger": {"loop": False, "keys": [K(STAND), K(burst, ease="io"), K(daze, ease="io"), K(daze, drop=0.15, pitch=27, ease="io"), K(daze, ease="io"), K(STAND)],
                    "frames": [(0.5, 1), (1.0, 4, "contato"), (1.35, 2), (1.7, 2), (2.0, 5), (2.5, 4), (3.0, 5), (3.5, 4), (4.0, 5), (4.35, 2), (4.7, 2), (4.9, 2, "fim")]},
        "death": {"loop": False, "keys": [K(STAND, src=("death", 0.0), livre=1.0, solta=0.0, ease="lin"), K(STAND, src=("death", 1.2), livre=1.0, solta=1.0)],
                  "frames": [(0.0, 2), (0.25, 2), (0.5, 2), (0.75, 2), (1.0, 3, "fim")]},
    }


ORDER = ["idle", "walk", "recuar", "attack", "hurt", "stagger", "death"]
