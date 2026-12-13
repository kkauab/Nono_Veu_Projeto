"""Animações dos inimigos comuns do porto 3D+2D (mesmo formato do Senu/Porteiro: chaves + quadros em ticks de 1/24 s).

Tempos do jogo (scripts/actors/enemy_tempo.gd, ritmo ágil de 13/12/2026): preparação (guard 0,38 s, runner 0,28,
lancer 0,48, keeper 0,55) → golpe com o dano na ENTRADA (evento `contato`) → recuperação curta. Antes: 0,76/0,60/0,98/1,08,
golpe 0,22, recuperação 0,78. tests/inimigos_porto_3d2d_test.gd confere que estes valores batem com enemy_tempo.gd. O `contato` dos clipes cai no fim da
preparação; cada clipe tem também hurt (0,17 s), stagger e death.
"""
from clips_porteiro import K, frames_from_seconds

UA_R, LA_R, H_R = "upperarm_r", "lowerarm_r", "hand_r"
UA_L, LA_L, H_L = "upperarm_l", "lowerarm_l", "hand_l"

# Iguais a scripts/actors/enemy_tempo.gd (TEMPO[kind]: windup, strike, recover; STAGGER).
WINDUP = {"guard": 0.38, "runner": 0.28, "lancer": 0.48, "keeper": 0.55}
STRIKES = {"guard": 0.16, "runner": 0.14, "lancer": 0.18, "keeper": 0.22}
RECOVERS = {"guard": 0.40, "runner": 0.32, "lancer": 0.42, "keeper": 0.48}
STAGGER = 0.70
STRIKE, RECOVER = STRIKES, RECOVERS   # manifesto["jogo"]
EVENTS = {1.0: "antecipacao", 2.0: "corte", 3.0: "contato", 4.0: "recuperacao", 5.0: "fim"}

# Guarda base e fontes de cada tipo (clipes do glb da v12)
BASE = {
    "guard": K(src=("idle", 0.0), yaw=36, narrow=0.18, drop=-0.02, pitch=-2,
               bones={"neck_01": ("pitch", -10), UA_L: ("roll", -22), LA_L: ("pitch", 25), UA_R: ("roll", 22), LA_R: ("pitch", 18)}),
    "runner": K(src=("idle", 0.0), yaw=30, narrow=-0.05, drop=0.10, pitch=6,
                bones={UA_L: [("roll", -10), ("pitch", -30)], LA_L: ("pitch", 40), UA_R: ("roll", 18), LA_R: ("pitch", 30)}),
    "lancer": K(src=("spear_idle", 0.0), narrow=0.12, drop=0.03, pitch=-2, grip=0.26),
    "keeper": K(src=("spear_power", 0.97), narrow=0.20, drop=0.0, pitch=0, grip=0.30, glow=0.35),
}
WALK_SRC = {"guard": "walk", "runner": "run", "lancer": "spear_walk", "keeper": "spear_walk"}


def _attack(kind):
    G = BASE[kind]
    w = WINDUP[kind]
    if kind == "guard":        # corte de khopesh de cima para baixo na diagonal, corpo todo
        keys = [K(G, ease="in"),
                K(G, twist=-40, drop=0.08, pitch=4, stretch=-0.04, hip_twist=-12, ease="io",
                  bones={UA_R: ("roll", -70), LA_R: ("pitch", 30), H_R: ("pitch", -25)}),
                K(G, twist=-50, drop=0.10, pitch=6, stretch=-0.06, hip_twist=-16, ease="in",
                  bones={UA_R: ("roll", -84), LA_R: ("pitch", 34), H_R: ("pitch", -30)}),
                K(src=("khopesh_light", 0.12), twist=24, drop=0.09, pitch=14, stretch=0.05, ease="out", head_level=0.5),
                K(src=("khopesh_light", 0.15), twist=40, drop=0.09, pitch=16, ease="io", head_level=0.5,
                  bones={UA_R: [("roll", -30), ("pitch", 20)]}),
                K(G)]
    elif kind == "runner":     # estocada dupla de adagas com bote baixo
        keys = [K(G, ease="in"),
                K(G, twist=-22, drop=0.16, pitch=14, stretch=-0.06, ease="io",
                  bones={UA_R: ("pitch", 40), UA_L: ("pitch", 30)}),
                K(G, twist=-26, drop=0.19, pitch=18, stretch=-0.08, ease="in", bones={UA_R: ("pitch", 46), UA_L: ("pitch", 36)}),
                K(src=("daggers_light", 0.14), twist=12, drop=0.10, pitch=20, stretch=0.07, fwd=-0.10, ease="out"),
                K(src=("daggers_light", 0.22), twist=18, drop=0.12, pitch=16, fwd=-0.08, ease="io"),
                K(G)]
    elif kind == "lancer":     # estocada longa: recolhe a lança, avança o pé e estende
        L = "spear_light"
        keys = [K(G, ease="in"),
                K(G, src=(L, 0.06), drop=0.05, twist=14, pitch=2, ease="io"),
                K(G, src=(L, 0.14), drop=0.09, twist=26, pitch=6, stretch=-0.05, ease="in"),
                K(G, src=(L, 0.30), drop=0.05, twist=-6, pitch=10, stretch=0.05, grip=0.40, ease="out"),
                K(G, src=(L, 0.42), drop=0.06, twist=-2, pitch=8, grip=0.36, ease="io"),
                K(G)]
    else:                      # guardião: ergue o cajado e crava o pé dele no chão (a brasa do incensário aviva)
        W = "spear_power"
        keys = [K(G, ease="in"),
                K(G, src=(W, 0.30), drop=0.06, glow=0.6, ease="io"),
                K(G, src=(W, 0.62), drop=-0.04, glow=1.0, ease="in"),
                K(G, src=(W, 0.82), drop=0.12, pitch=8, glow=1.0, ease="out"),
                K(G, src=(W, 0.95), drop=0.08, pitch=4, glow=0.7, ease="io"),
                K(G)]
    # Aviso curto mas legível: chega rápido à pose carregada e a segura (o brilho/arco do jogo marca o tempo).
    r = RECOVERS[kind]
    seconds = [w * 0.30, w * 0.35, w * 0.35, STRIKES[kind], r * 0.55, r * 0.45]
    return {"loop": False, "keys": keys, "frames": frames_from_seconds(seconds, EVENTS), "seconds": seconds}


def clips(kind):
    G = BASE[kind]
    breath_in = K(G, drop=G.get("drop", 0) - 0.02, stretch=0.03, glow=0.5)
    breath_out = K(G, drop=G.get("drop", 0) + 0.015, stretch=-0.02, pitch=G.get("pitch", 0) + 4, glow=0.3)
    walk = WALK_SRC[kind]
    walk_key = {k: v for k, v in G.items() if k in ("grip", "glow")}
    if kind == "keeper":
        walk_key["flip"] = 1.0
    lean = {"guard": 4, "runner": 10, "lancer": 3, "keeper": 6}[kind]
    out = {
        "idle": {"loop": True, "keys": [K(breath_out, ease="io"), K(breath_in, ease="io"), K(breath_out)],
                 "frames": [(0.0, 7), (0.33, 4), (0.66, 4), (1.0, 7), (1.33, 4), (1.66, 4)]},
        "walk": {"loop": True, "keys": [K(src=(walk, 0.0), pitch=lean, ease="lin", **walk_key), K(src=(walk, 1.0), pitch=lean, **walk_key)],
                 "frames": [(i / 8.0, 3) for i in range(8)]},
        "attack": _attack(kind),
        "hurt": {"loop": False, "keys": [K(G, src=("hurt", 0.0)), K(G, src=("hurt", 0.12), pitch=-14, drop=0.05, ease="out"), K(G)],
                 "frames": [(0.0, 1), (1.0, 2, "contato"), (1.5, 1), (2.0, 1, "fim")]},
        "stagger": {"loop": False,
                    "keys": [K(G), K(G, src=("hurt", 0.12), pitch=-20, drop=0.10, twist=14, ease="out"),
                             K(G, src=("hurt", 0.2), pitch=-10, drop=0.14, twist=6, ease="io"), K(G)],
                    "frames": [(0.0, 1), (0.6, 2), (1.0, 4), (1.5, 3), (2.0, 3), (2.5, 2), (3.0, 2, "fim")]},  # 0,70 s
        "death": {"loop": False, "keys": [K(G, src=("death", 0.0), ease="lin"), K(G, src=("death", 1.2), grip=None, ease="out"),
                                          K(src=("death", 1.2))],
                  "frames": [(0.0, 2), (0.25, 2), (0.5, 2), (0.75, 2), (1.0, 3, "fim")]},
    }
    return out


ORDER = ["idle", "walk", "attack", "hurt", "stagger", "death"]


def cape_speed(name, u):
    if name == "walk":
        return 0.7
    if name == "attack":
        return 0.6 if 2.0 <= u <= 4.0 else 0.0
    return 0.0


def cape_inflate(name, u):
    return 0.25 if name == "attack" and 2.6 <= u <= 3.6 else 0.0


PRED = {"idle": ["walk", "attack", "hurt", "stagger"], "walk": ["idle", "attack"], "attack": ["walk", "idle"],
        "hurt": ["idle", "walk"], "stagger": ["attack", "idle"], "death": ["hurt", "idle"]}
