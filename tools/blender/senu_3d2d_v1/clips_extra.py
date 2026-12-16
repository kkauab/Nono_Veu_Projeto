"""Senu 3D+2D v1, clipes extras para a campanha (13/12/2026): o que o player.gd usa além dos golpes do laboratório.

Conjuntos (render_senu_3d2d.py -- --conjunto <nome>):
  comum   -> senu_3d2d_v1_comum   (Khopesh na mão): andar, aparo, dano, morte, pegar, interagir, meditar
  adagas  -> senu_3d2d_v1_adagas  (Adagas): repouso, andar, corrida, golpe_1, golpe_2, pesado, poder (Passo de Sombra),
                                   esquiva + os mesmos comuns
  lanca_comum -> senu_3d2d_v1_lanca_comum (Chave-Lança): andar, aparo, dano, morte, pegar, interagir, meditar
  mar     -> senu_3d2d_v1_mar     (sem arma): nado, boiar, mergulho, embarcar, desembarcar

Mesmo formato de clips.py: `keys` + `frames` (u, ticks, eventos...). Eventos novos: aparo (início da guarda),
contato_2 (segundo corte das adagas), pega (mão no chão), toque (mão no objeto), linha_dagua (nado).
"""
import copy

import clips as C
from clips import K, GUARD, UA_R, LA_R, H_R, UA_L, LA_L, H_L

# ------------------------------------------------------------------ comuns (qualquer arma)


def comuns(G, walk_src="walk", hurt_src=("hurt", 0.0), parry_src="parry", extra=None):
    """G = guarda da arma. `extra` são campos herdados em todas as chaves de fonte própria (grip/glow da lança)."""
    x = dict(extra or {})
    bow = K(G, drop=0.20, pitch=34, stretch=-0.06, head_level=0.3,
            bones={UA_R: ("pitch", 40), LA_R: ("pitch", 25), UA_L: ("pitch", 30)})
    reach = K(G, drop=0.04, pitch=8, twist=-6,
              bones={UA_L: [("pitch", -70), ("roll", 10)], LA_L: ("pitch", -10), H_L: ("pitch", -20)})
    # Guarda alta: lâmina atravessada à frente do rosto, tronco recua.
    block = K(G, drop=0.08, pitch=-8, twist=-14, bones={UA_R: [("pitch", -95), ("roll", -25)], LA_R: ("pitch", -35),
                                                       H_R: ("roll", -60), UA_L: [("pitch", -40), ("roll", 15)], LA_L: ("pitch", -50)})
    kneel = K(G, drop=0.40, pitch=6, stretch=-0.04, narrow=0.35, head_level=0.6,
              bones={UA_L: [("pitch", -10), ("roll", -20)], LA_L: ("pitch", 20), UA_R: [("pitch", -10), ("roll", 20)], LA_R: ("pitch", 20),
                     "neck_01": ("pitch", 10)})
    kneel_in = K(kneel, drop=0.385, stretch=0.0)
    return {
        "andar": {"loop": True, "keys": [K(src=(walk_src, 0.0), pitch=2, ease="lin", **x), K(src=(walk_src, 1.0), pitch=2, **x)],
                  "frames": [(i / 8.0, 3) for i in range(8)] + [(1.0, 0)]},
        "aparo": {"loop": False,
                  "keys": [K(G, ease="out"), K(block, ease="io"), K(block, drop=0.09, pitch=-10, ease="io"), K(G)],
                  "frames": [(0.0, 1, "aparo"), (0.6, 1), (1.0, 2), (1.5, 2), (2.0, 2), (2.5, 2), (3.0, 2, "fim")]},
        "dano": {"loop": False,
                 "keys": [K(src=hurt_src, ease="out", **x), K(src=(hurt_src[0], 0.12), pitch=-14, drop=0.06, ease="io", **x),
                          K(src=(hurt_src[0], 0.26), ease="io", **x), K(G)],
                 "frames": [(0.0, 1), (0.5, 1), (1.0, 2), (1.6, 1), (2.0, 1), (2.6, 1), (3.0, 1, "fim")]},
        "morte": {"loop": False,
                  "keys": [K(src=("death", 0.0), ease="lin", **x), K(src=("death", 1.15), ease="lin", **x)],
                  "frames": [(i / 12.0, 2) for i in range(12)] + [(1.0, 6, "fim")]},
        "pegar": {"loop": False,
                  "keys": [K(G, ease="in"), K(bow, ease="io"), K(bow, drop=0.21, ease="io"), K(G)],
                  "frames": [(0.0, 1), (0.5, 2), (1.0, 3, "pega"), (1.5, 2), (2.0, 2), (2.5, 2), (3.0, 1, "fim")]},
        "interagir": {"loop": False,
                      "keys": [K(G, ease="out"), K(reach, ease="io"), K(reach, twist=-4, ease="io"), K(G)],
                      "frames": [(0.0, 1), (0.5, 2), (1.0, 3, "toque"), (1.5, 2), (2.0, 2), (2.5, 1), (3.0, 1, "fim")]},
        "meditar": {"loop": True,
                    "keys": [K(kneel, ease="io"), K(kneel_in, ease="io"), K(kneel)],
                    "frames": [(0.0, 8), (0.33, 4), (0.66, 4), (1.0, 8), (1.33, 4), (1.66, 4)]},
    }


COMUM = comuns(GUARD)
COMUM_ORDER = ["andar", "aparo", "dano", "morte", "pegar", "interagir", "meditar"]

# ------------------------------------------------------------------ adagas

DL, DH, DP = "daggers_light", "daggers_heavy", "daggers_power"
GA = K(GUARD, bones={UA_L: ("roll", 22), LA_L: ("pitch", 20)})      # adaga esquerda também à frente
FOLLOW_A = K(src=(DL, 0.27), drop=0.07, pitch=10, head_level=0.4)

ADAGAS = {
    "repouso": copy.deepcopy(C.CLIPS["repouso"]),
    "corrida": copy.deepcopy(C.CLIPS["corrida"]),
    "esquiva": copy.deepcopy(C.CLIPS["esquiva"]),
    # Duplo corte: direita e esquerda em sequência (dois contatos, como o jogo: .075 s e .17 s).
    "golpe_1": {"loop": False,
                "keys": [K(GA, ease="in"), K(src=(DL, 0.04), drop=0.06, pitch=6, ease="in"),
                         K(src=(DL, 0.10), drop=0.07, pitch=12, stretch=0.04, ease="io"),
                         K(src=(DL, 0.20), drop=0.07, pitch=12, twist=-10, ease="out"), K(FOLLOW_A, ease="io"), K(GA)],
                "frames": [(0.0, 1), (1.0, 1, "antecipacao"), (1.5, 1, "corte"), (2.0, 2, "contato"), (2.5, 1),
                           (3.0, 2, "contato_2", "janela_cancelar", "janela_combo"), (3.5, 2), (4.0, 2, "fim"), (4.5, 2), (5.0, 1)]},
    "golpe_2": {"loop": False,
                "keys": [K(FOLLOW_A, ease="in"), K(src=(DL, 0.04), twist=20, drop=0.06, pitch=6, ease="in"),
                         K(src=(DL, 0.10), twist=26, drop=0.08, pitch=14, stretch=0.04, ease="io"),
                         K(src=(DL, 0.20), twist=12, drop=0.08, pitch=12, ease="out"), K(FOLLOW_A, twist=10, ease="io"), K(GA)],
                "frames": [(0.0, 1), (1.0, 1, "antecipacao"), (1.5, 1, "corte"), (2.0, 2, "contato"), (2.5, 1),
                           (3.0, 2, "contato_2", "janela_cancelar", "janela_combo"), (3.5, 2), (4.0, 2, "fim"), (4.5, 2), (5.0, 1)]},
    "pesado": {"loop": False,
               "keys": [K(GA, ease="in"), K(src=(DH, 0.12), drop=0.10, pitch=8, stretch=-0.06, ease="in"),
                        K(src=(DH, 0.28), drop=0.10, pitch=16, stretch=0.06, ease="out"),
                        K(src=(DH, 0.42), drop=0.09, pitch=12, ease="io"), K(GA)],
               "frames": [(0.0, 2), (0.5, 2), (1.0, 4, "antecipacao"), (1.5, 1, "corte"), (2.0, 3, "contato"),
                          (2.5, 2, "poeira", "janela_cancelar"), (3.0, 2), (3.5, 2, "janela_combo", "fim"), (4.0, 2)]},
    # Passo de Sombra: arranca baixo, atravessa e corta em volta no fim.
    "poder": {"loop": False,
              "keys": [K(GA, ease="in"), K(src=(DP, 0.08), drop=0.12, pitch=24, stretch=-0.04, ease="in"),
                       K(src=(DP, 0.22), drop=0.10, pitch=30, stretch=0.08, ease="lin"),
                       K(src=(DP, 0.36), drop=0.10, pitch=10, twist=60, ease="out"), K(src=(DP, 0.44), ease="io"), K(GA)],
              "frames": [(0.0, 1), (1.0, 2, "carga"), (1.5, 1), (2.0, 2), (2.5, 2), (3.0, 2, "contato", "onda"), (3.5, 2),
                         (4.0, 2, "janela_cancelar"), (4.5, 2), (5.0, 1, "fim")]},
}
ADAGAS["repouso"]["keys"] = [K(GA, drop=0.045, stretch=-0.02, pitch=8, ease="io"), K(GA, drop=0.025, stretch=0.035, ease="io"),
                             K(GA, drop=0.045, stretch=-0.02, pitch=8)]
ADAGAS.update(comuns(GA))
ADAGAS_ORDER = ["repouso", "corrida", "esquiva", "golpe_1", "golpe_2", "pesado", "poder"] + COMUM_ORDER

# ------------------------------------------------------------------ mar (sem arma)

# Braçada de crawl vista de cima: um braço à frente, o outro atrás (eixos como nos golpes: pitch negativo = à frente).
ARMS_STROKE_A = {UA_R: ("pitch", -150), LA_R: ("pitch", -10), UA_L: ("pitch", 30), LA_L: ("pitch", 20)}
ARMS_STROKE_B = {UA_R: ("pitch", 30), LA_R: ("pitch", 20), UA_L: ("pitch", -150), LA_L: ("pitch", -10)}
TREAD = K(src=("idle", 0.0), narrow=0.1, pitch=10, bones={UA_L: ("roll", -55), UA_R: ("roll", 55), LA_L: ("pitch", 30), LA_R: ("pitch", 30)})
SWIM = K(src=("idle", 0.0), lie=80, narrow=0.1, head_level=1.0, bones={"neck_01": ("pitch", -45), "Head": ("pitch", -20)})
MAR = {
    # Nado de superfície: em pé na água, tronco inclinado e braçadas; o jogo corta abaixo da linha d'água (peito).
    "nado": {"loop": True,
             "keys": [K(TREAD, pitch=24, bones=ARMS_STROKE_A, ease="io"), K(TREAD, pitch=24, bones=ARMS_STROKE_B, ease="io"),
                      K(TREAD, pitch=24, bones=ARMS_STROKE_A)],
             "frames": [(0.0, 3), (0.25, 2), (0.5, 2), (0.75, 2), (1.0, 3), (1.25, 2), (1.5, 2), (1.75, 2)]},
    "boiar": {"loop": True,
              "keys": [K(TREAD, ease="io"), K(TREAD, drop=0.015, bones={UA_L: ("roll", -10), UA_R: ("roll", 10)}, ease="io"), K(TREAD)],
              "frames": [(0.0, 6), (0.5, 4), (1.0, 6), (1.5, 4)]},
    # Mergulho: corpo deitado, nadando sob a água (o jogo desenha com tom de água por cima).
    "mergulho": {"loop": True,
                 "keys": [K(SWIM, bones=ARMS_STROKE_A, ease="io"), K(SWIM, bones=ARMS_STROKE_B, ease="io"), K(SWIM, bones=ARMS_STROKE_A)],
                 "frames": [(0.0, 3), (0.25, 2), (0.5, 2), (0.75, 2), (1.0, 3), (1.25, 2), (1.5, 2), (1.75, 2)]},
    # Pulo para dentro/fora do barco (o jogo levanta o sprite no arco): agacha, salta, aterrissa.
    "embarcar": {"loop": False,
                 "keys": [K(GUARD, ease="in"), K(GUARD, drop=0.12, pitch=18, stretch=-0.06, ease="out"),
                          K(GUARD, drop=-0.02, pitch=-6, stretch=0.08, lift={"l": (0, 0, 0.10), "r": (0, 0, 0.06)}, ease="io"),
                          K(GUARD, drop=0.10, pitch=14, stretch=-0.05, ease="io"), K(GUARD)],
                 "frames": [(0.0, 1), (0.5, 2), (1.0, 2), (1.5, 2), (2.0, 3), (2.5, 2), (3.0, 2), (3.5, 1), (4.0, 1, "fim")]},
}
MAR["desembarcar"] = copy.deepcopy(MAR["embarcar"])
MAR_ORDER = ["nado", "boiar", "mergulho", "embarcar", "desembarcar"]

# Transições para a simulação da capa (figurino_capa.PRED): de onde cada clipe novo costuma vir.
PRED = {
    "andar": ["repouso", "parada", "andar"], "aparo": ["repouso", "andar", "corrida"], "dano": ["repouso", "corrida", "golpe_1"],
    "morte": ["dano"], "pegar": ["repouso", "andar"], "interagir": ["repouso", "andar"], "meditar": ["repouso"],
    "nado": ["boiar"], "boiar": ["nado"], "mergulho": ["nado"], "embarcar": ["repouso"], "desembarcar": ["repouso"],
}

SETS = {"comum": (COMUM, COMUM_ORDER), "adagas": (ADAGAS, ADAGAS_ORDER), "mar": (MAR, MAR_ORDER)}


# ------------------------------------------------------------------ torre (fase 2, 15/12/2026)

def toque(G, extra=None):
    """tocar_totem: Senu chega, estende o braço esquerdo e apoia a palma na pedra; depois respira
    recebendo a energia. Eventos: "toque" (a palma encosta) e "laco" (início do laço de respiração:
    o jogo repete [laco, fim] enquanto o menu da torre está aberto)."""
    x = dict(extra or {})
    reach = K(G, drop=0.035, pitch=4, twist=-8, **x,
              bones={UA_L: [("pitch", -14), ("roll", 6)], LA_L: ("pitch", -22), H_L: ("pitch", -20)})
    touch = K(G, drop=0.045, pitch=9, twist=-14, fwd=0.03, **x,
              bones={UA_L: [("pitch", -26), ("roll", -2)], LA_L: ("pitch", -5), H_L: ("pitch", -45),
                     "neck_01": ("pitch", -6)})
    # Eixos do rig (medidos nas prévias de 15/12): com a guarda (yaw 40), pitch -26/roll -2 deixa o braço
    # esquerdo à frente, na altura do peito, de lado (vista 0) e na diagonal de frente/costas.
    # Recebendo: a mão fica na pedra, o peito enche e esvazia, a cabeça sobe um pouco.
    breathe_in = K(touch, drop=0.03, stretch=0.035, pitch=6,
                   bones={"neck_01": ("pitch", -14), "clavicle_l": ("roll", -3), "clavicle_r": ("roll", 3)})
    breathe_out = K(touch, drop=0.055, stretch=-0.02, pitch=11, bones={"neck_01": ("pitch", -2)})
    return {"tocar_totem": {
        "loop": False,
        "keys": [K(G, ease="out"), K(reach, ease="io"), K(touch, ease="io"), K(breathe_in, ease="io"),
                 K(breathe_out, ease="io"), K(breathe_in)],
        "frames": [(0.0, 2), (0.5, 2), (1.0, 2), (1.5, 2), (2.0, 4, "toque"), (2.5, 3),
                   (3.0, 6, "laco"), (3.33, 4), (3.66, 4), (4.0, 6), (4.33, 4), (4.66, 4)],
    }}


TOTEM_ORDER = ["tocar_totem"]
# Atlas próprio por arma (senu_3d2d_v1_totem_*): o clipe entra sem refazer os atlas anteriores.
TOTEM_BASE = {"totem_comum": "comum", "totem_adagas": "adagas", "totem_lanca": "lanca_comum"}
SETS["totem_comum"] = (toque(GUARD), TOTEM_ORDER)
SETS["totem_adagas"] = (toque(GA), TOTEM_ORDER)
PRED["tocar_totem"] = ["repouso", "andar"]

