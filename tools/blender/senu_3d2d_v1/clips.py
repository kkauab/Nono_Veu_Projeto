"""Animações do Senu 3D+2D v1: poses-chave no rig + temporização por quadro (ticks de 1/24 s).

Cada clipe tem `keys` (poses-chave) e `frames`: (u, ticks, marcador). `u` é o índice da chave
(1.5 = metade entre a chave 1 e a 2, com a curva de suavização da chave 1). `ticks` é quanto o
quadro fica na tela a 24 qps: poses de leitura seguram mais, acelerações passam com 1 tick.
Marcadores viram eventos no manifesto: contato, janela_combo, janela_cancelar, fim.
Todos os ajustes (pitch/twist/roll em graus, drop/fwd em metros da armadura) são feitos no rig.
"""

# Atalhos de ossos (eixos do personagem: pitch = frente/trás, roll = abrir/fechar, twist = girar).
UA_R, LA_R, H_R = "upperarm_r", "lowerarm_r", "hand_r"
UA_L, LA_L, H_L = "upperarm_l", "lowerarm_l", "hand_l"
GUARD_SRC = ("idle", 0.0)

# Guarda base: braço da arma à frente, braço livre recolhido, joelhos flexionados.
GUARD = None  # definido após K()


def _flat(bones):
    out = {}
    for bone, spec in (bones or {}).items():
        if "|" in bone:
            out[bone] = spec
            continue
        for axis, deg in ([spec] if isinstance(spec, tuple) else spec):
            out[bone + "|" + axis] = deg
    return out


def K(base=None, **kw):
    """Chave derivada de outra: herda ajustes; ossos somam por eixo (osso|eixo)."""
    key = {"src": GUARD_SRC, "bones": {}}
    if base:
        key.update({k: v for k, v in base.items() if k != "bones"})
        key["bones"] = dict(base.get("bones", {}))
    bones = _flat(kw.pop("bones", None))
    key.update(kw)
    key["bones"].update(bones)
    return key


GUARD = K(yaw=40, narrow=0.15, drop=0.03, pitch=-4, head_level=0.0,
          bones={"neck_01": ("pitch", -14), UA_L: ("roll", -28), LA_L: ("pitch", 25), UA_R: ("roll", 22), LA_R: ("pitch", 18)})

BREATH_IN = K(GUARD, drop=0.025, stretch=0.035, bones={"clavicle_l": ("roll", -3), "clavicle_r": ("roll", 3)})
BREATH_OUT = K(GUARD, drop=0.045, stretch=-0.02, pitch=8)

# Fim do corte 1: lâmina desce cruzando à frente do corpo (ponto de partida do revés).
FOLLOW_1 = K(src=("khopesh_light", 0.15), twist=42, drop=0.08, pitch=14, head_level=0.5,
             bones={UA_R: [("roll", -35), ("pitch", 20)]})

CLIPS = {
    # Respiração no rig: sobe/desce a pélvis e estica a coluna; extremos seguram mais.
    "repouso": {
        "loop": True,
        "keys": [K(BREATH_OUT, ease="io"), K(BREATH_IN, ease="io"), K(BREATH_OUT)],
        "frames": [(0.0, 6), (0.2, 3), (0.4, 3), (0.6, 3), (0.8, 3), (1.0, 7), (1.2, 3), (1.4, 3), (1.6, 3), (1.8, 3)],
    },
    # Corrida: ciclo-fonte reamostrado com inclinação e queda de pélvis nos apoios.
    "corrida": {
        "loop": True,
        "keys": [K(src=("run", 0.0), pitch=2, ease="lin"), K(src=("run", 1.0), pitch=2)],
        "frames": [(i / 10.0, 2) for i in range(10)] + [(1.0, 0)],
    },
    # Partida: agacha, inclina e empurra (antecipação curta) antes do ciclo.
    "partida": {
        "loop": False,
        "keys": [
            K(GUARD, ease="in"),
            K(GUARD, drop=0.085, pitch=16, stretch=-0.05, ease="out"),
            K(src=("run", 0.1), pitch=12, stretch=0.06, ease="lin"),
            K(src=("run", 0.3), pitch=2),
        ],
        "frames": [(0.0, 1), (0.5, 1), (1.0, 1), (1.35, 1), (1.7, 1), (2.0, 1), (2.5, 1), (3.0, 1, "fim")],
    },
    # Parada: crava o pé, joga o tronco para trás (achata) e assenta com leve exagero.
    "parada": {
        "loop": False,
        "keys": [
            K(src=("stop_run_00", 0.0), pitch=2, ease="out"),
            K(src=("stop_run_00", 0.1), pitch=-14, drop=0.10, stretch=-0.06, ease="io"),
            K(GUARD, drop=0.07, pitch=12, stretch=-0.03, ease="io"),
            K(GUARD),
        ],
        "frames": [(0.0, 1), (0.6, 1), (1.0, 2, "poeira"), (1.15, 2), (1.5, 1), (1.75, 1), (2.0, 2, "janela_cancelar"), (2.2, 1),
                   (2.5, 1), (2.75, 1), (3.0, 2, "fim")],
    },
    # Golpe 1: corte horizontal de frente (direita -> esquerda), entra com pé à frente.
    "golpe_1": {
        "loop": False,
        "keys": [
            K(GUARD, ease="in"),
            K(GUARD, twist=-38, drop=0.06, pitch=4, stretch=-0.04, hip_twist=-10, ease="in",
              bones={UA_R: ("roll", -60), LA_R: ("pitch", 30), H_R: ("pitch", -20)}),
            K(src=("khopesh_light", 0.12), twist=22, drop=0.07, pitch=12, stretch=0.05, ease="out", head_level=0.5),
            K(FOLLOW_1, ease="io"),
            K(GUARD),
        ],
        "frames": [(0.3, 1), (0.7, 1), (1.0, 4, "antecipacao"), (1.5, 1, "corte"), (2.0, 2, "contato"),
                   (2.5, 2, "janela_cancelar", "janela_combo"), (2.8, 2), (3.1, 2), (3.4, 2), (3.75, 2, "fim"), (4.0, 2)],
    },
    # Golpe 2: revés ascendente (esquerda -> direita), parte do fim do golpe 1.
    "golpe_2": {
        "loop": False,
        "keys": [
            K(FOLLOW_1, ease="in"),
            K(FOLLOW_1, twist=58, drop=0.10, pitch=18, stretch=-0.05, ease="in",
              bones={UA_R: [("roll", -50), ("pitch", 30)], LA_R: ("pitch", 30)}),
            K(GUARD, twist=-34, drop=0.05, pitch=-4, stretch=0.06, hip_twist=-14, ease="out",
              bones={UA_R: ("roll", -95), LA_R: ("pitch", -10), H_R: ("roll", -25), UA_L: ("roll", 40)}),
            K(GUARD, twist=-46, drop=0.06, pitch=-6, ease="io",
              bones={UA_R: ("roll", -115), LA_R: ("pitch", -20), H_R: ("roll", -30), UA_L: ("roll", 45)}),
            K(GUARD),
        ],
        "frames": [(0.3, 1), (0.7, 1), (1.0, 3, "antecipacao"), (1.5, 1, "corte"), (2.0, 2, "contato"),
                   (2.5, 2, "janela_cancelar", "janela_combo"), (2.8, 2), (3.1, 2), (3.4, 2), (3.75, 2, "fim"), (4.0, 2)],
    },
    # Golpe 3: golpe descendente de finalização, pulo curto e aterrissagem achatada.
    "golpe_3": {
        "loop": False,
        "keys": [
            K(GUARD, twist=-30, drop=0.05, pitch=-4, bones={UA_R: ("roll", -95), H_R: ("roll", -25)}, ease="in"),
            K(GUARD, twist=-10, drop=-0.02, pitch=-20, stretch=0.09, ease="in", lift={"l": (0, 0, 0.06), "r": (0, 0, 0.05)},
              bones={UA_R: ("pitch", -165), LA_R: ("pitch", -35), UA_L: ("pitch", -120), H_R: ("pitch", -30)}),
            K(src=("khopesh_light", 0.12), twist=6, drop=0.13, pitch=30, stretch=-0.08, ease="out", head_level=0.4,
              bones={UA_R: ("pitch", 30), LA_R: ("pitch", 10)}),
            K(src=("khopesh_light", 0.15), twist=8, drop=0.12, pitch=26, stretch=-0.05, ease="io", head_level=0.4,
              bones={UA_R: ("pitch", 45)}),
            K(GUARD),
        ],
        "frames": [(0.0, 1), (0.5, 2), (1.0, 5, "antecipacao"), (1.5, 1, "corte"), (2.0, 3, "contato"),
                   (2.3, 3, "poeira", "janela_cancelar"), (2.6, 3), (3.0, 2, "janela_combo"), (3.2, 2), (3.5, 2, "fim"), (3.75, 2), (4.0, 2)],
    },
    # Golpe pesado: carga longa e baixa, giro amplo com o corpo todo, recuperação pesada.
    "pesado": {
        "loop": False,
        "keys": [
            K(GUARD, ease="in"),
            K(GUARD, twist=-75, drop=0.12, pitch=10, stretch=-0.08, hip_twist=-25, ease="in",
              bones={UA_R: ("roll", -70), LA_R: ("pitch", 20), H_R: ("pitch", -30), UA_L: ("roll", 50)}),
            K(src=("khopesh_light", 0.12), twist=40, drop=0.12, pitch=16, stretch=0.08, hip_twist=15, ease="out",
              head_level=0.5, bones={UA_R: ("twist", 15)}),
            K(src=("khopesh_light", 0.15), twist=78, drop=0.14, pitch=20, stretch=-0.04, hip_twist=25, ease="io",
              head_level=0.5, bones={UA_R: ("twist", 50)}),
            K(GUARD),
        ],
        "frames": [(0.0, 2), (0.5, 3), (0.8, 3), (1.0, 6, "antecipacao"), (1.5, 1, "corte"), (2.0, 4, "contato"),
                   (2.5, 3, "poeira", "janela_cancelar"), (2.8, 2), (3.1, 2), (3.4, 2, "janela_combo"), (3.6, 2), (3.8, 2, "fim"), (3.9, 2), (4.0, 2)],
    },
    # Esquiva: rolamento da fonte reamostrado, saída rápida e chegada em guarda.
    "esquiva": {
        "loop": False,
        "keys": [K(src=("dodge", 0.0), ease="lin"), K(src=("dodge", 0.32), ease="io"), K(GUARD)],
        "frames": [(0.0, 1), (0.14, 1), (0.28, 1), (0.42, 1), (0.56, 1), (0.70, 1), (0.84, 2, "janela_cancelar"), (1.0, 1),
                   (1.25, 1), (1.5, 1), (1.75, 1), (2.0, 1, "fim")],
    },
    # Poder do Khopesh (Q): enrola o corpo e ergue a lâmina, salta e crava no chão (onda de choque).
    "poder": {
        "loop": False,
        "keys": [
            K(GUARD, ease="in"),
            K(GUARD, twist=-44, drop=0.12, pitch=4, stretch=-0.07, hip_twist=-12, ease="io",
              bones={UA_R: ("roll", -100), H_R: ("roll", -30), UA_L: ("roll", 30)}),
            K(GUARD, twist=-50, drop=0.15, pitch=8, stretch=-0.10, hip_twist=-16, ease="in",
              bones={UA_R: ("roll", -108), H_R: ("roll", -34), UA_L: ("roll", 36)}),
            K(GUARD, twist=-10, drop=-0.03, pitch=-22, stretch=0.11, ease="in", lift={"l": (0, 0, 0.08), "r": (0, 0, 0.07)},
              bones={UA_R: ("pitch", -168), LA_R: ("pitch", -36), UA_L: ("pitch", -125), H_R: ("pitch", -32)}),
            K(src=("khopesh_light", 0.12), twist=6, drop=0.16, pitch=34, stretch=-0.11, ease="out", head_level=0.4,
              bones={UA_R: ("pitch", 32), LA_R: ("pitch", 10)}),
            K(src=("khopesh_light", 0.15), twist=8, drop=0.14, pitch=28, stretch=-0.06, ease="io", head_level=0.4,
              bones={UA_R: ("pitch", 46)}),
            K(GUARD),
        ],
        "frames": [(0.0, 1), (0.4, 2), (0.8, 2, "carga"), (1.0, 3, "antecipacao"), (1.5, 3), (2.0, 4), (2.5, 2), (3.0, 1),
                   (3.5, 1, "corte"), (4.0, 4, "contato", "onda"), (4.3, 3, "poeira", "janela_cancelar"), (4.6, 3),
                   (5.0, 3), (5.3, 2, "fim"), (5.6, 2), (6.0, 2)],
    },
}

# Janela da trajetória da lâmina usada nos arcos (smear): (início, corte, contato, fim) em u.
SMEAR_U = {"golpe_1": (1.0, 1.5, 2.0, 2.45), "golpe_2": (1.0, 1.5, 2.0, 2.45), "golpe_3": (1.0, 1.5, 2.0, 2.35),
           "pesado": (1.0, 1.5, 2.0, 2.5), "poder": (3.0, 3.5, 4.0, 4.4)}

ORDER = ["repouso", "corrida", "partida", "parada", "golpe_1", "golpe_2", "golpe_3", "pesado", "esquiva", "poder"]

