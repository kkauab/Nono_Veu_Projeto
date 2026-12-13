"""Animações dos moradores 3D+2D: repouso (respiração), andar e conversa (gesto), no formato do Senu/Porteiro.

O jogo (scripts/world/townsfolk.gd + npc_walk_art.gd) usa repouso, 4-8 fases de passo e conversa; aqui o andar
é o ciclo do glb reamostrado em 8 quadros e o repouso é uma pose em pé relaxada (braços soltos).
"""
from clips_porteiro import K

UA_R, LA_R, H_R = "upperarm_r", "lowerarm_r", "hand_r"
UA_L, LA_L, H_L = "upperarm_l", "lowerarm_l", "hand_l"

# Em pé relaxado: parte do quadro do passo com os pés juntos e baixa os braços.
STAND = K(src=("idle", 0.0), yaw=36, narrow=0.25, drop=-0.02, pitch=9,
          bones={"neck_01": ("pitch", -8), "Head": ("pitch", -6), UA_L: ("roll", -30), LA_L: ("pitch", 12), UA_R: ("roll", 30), LA_R: ("pitch", 12)})
PROP = K(src=("spear_power", 0.97), narrow=0.30, drop=-0.02, pitch=-2, grip=0.30)



def base(prop):
    return PROP if prop in ("lanca", "cajado") else STAND


def clips(prop=None):
    G = base(prop)
    inn = K(G, drop=G.get("drop", 0) - 0.012, stretch=0.02)
    out = K(G, drop=G.get("drop", 0) + 0.008, stretch=-0.012, pitch=G.get("pitch", 0) + 2)
    walk_src = "spear_walk" if prop == "lanca" else "walk"      # cajado: passo normal, bastão na mão direita
    extra = {"grip": 0.30} if prop == "lanca" else {}
    talk = K(G, bones={UA_L: [("roll", 20), ("pitch", -40)], LA_L: ("pitch", 60), H_L: ("roll", 20)})
    talk2 = K(G, bones={UA_L: [("roll", 30), ("pitch", -55)], LA_L: ("pitch", 75), H_L: ("roll", -10)}, twist=6)
    return {
        "idle": {"loop": True, "keys": [K(out, ease="io"), K(inn, ease="io"), K(out)],
                 "frames": [(0.0, 9), (0.33, 4), (0.66, 4), (1.0, 9), (1.33, 4), (1.66, 4)]},
        "walk": {"loop": True, "keys": [K(src=(walk_src, 0.0), pitch=2, narrow=0.1, ease="lin", **extra),
                                        K(src=(walk_src, 1.0), pitch=2, narrow=0.1, **extra)],
                 "frames": [(i / 8.0, 3) for i in range(8)]},
        "talk": {"loop": True, "keys": [K(G, ease="io"), K(talk, ease="io"), K(talk2, ease="io"), K(talk, ease="io"), K(G)],
                 "frames": [(0.0, 4), (0.5, 3), (1.0, 5), (1.5, 3), (2.0, 5), (2.5, 3), (3.0, 4), (3.5, 3)]},
    }


# Poses extras (13/12/2026): carga no ombro (parado e andando), curvar-se (pegar/soltar carga, rezar),
# pescar (só quem tem `fish`) e tocar alaúde (só quem tem `oud`). glow > 0,75 mostra a carga; flip mostra vara/alaúde.
CARRY_ARM = {UA_L: [("roll", -70), ("pitch", -60)], LA_L: ("pitch", 120)}


def extra_clips(prop=None, fish=False, oud=False):
    G = base(prop)
    carry = K(G, glow=1.0, bones=CARRY_ARM)
    carry_in = K(carry, drop=G.get("drop", 0) - 0.012, stretch=0.02)
    walk_src = "spear_walk" if prop == "lanca" else "walk"
    bow = K(G, drop=0.08, stretch=-0.02,
            bones={"spine_01": ("pitch", 16), "spine_02": ("pitch", 14), "spine_03": ("pitch", 8), "neck_01": ("pitch", -4),
                   LA_L: ("pitch", 30), LA_R: ("pitch", 30)})
    out = {
        "carry_idle": {"loop": True, "keys": [K(carry, ease="io"), K(carry_in, ease="io"), K(carry)],
                       "frames": [(0.0, 9), (0.5, 6), (1.0, 9), (1.5, 6)]},
        "carry_walk": {"loop": True, "keys": [K(src=(walk_src, 0.0), pitch=4, narrow=0.1, glow=1.0, ease="lin", bones=CARRY_ARM),
                                              K(src=(walk_src, 1.0), pitch=4, narrow=0.1, glow=1.0, bones=CARRY_ARM)],
                       "frames": [(i / 8.0, 3) for i in range(8)]},
        "bend": {"loop": True, "keys": [K(G, ease="io"), K(bow, ease="io"), K(bow, ease="io"), K(G)],
                 "frames": [(0.0, 4), (0.5, 3), (1.0, 10), (1.5, 3), (2.0, 10), (2.5, 4)]},
    }
    if fish:
        # vara inclinada para a frente e para cima (mão direita girada), não a estocada da lança
        bones = {H_R: [("roll", -65), ("pitch", 15)]}
        rod = K(PROP, flip=1.0, grip=None, bones=bones)
        tug = K(rod, pitch=PROP.get("pitch", 0) - 3)
        out["fish"] = {"loop": True, "keys": [K(rod, ease="io"), K(tug, ease="io"), K(rod)],
                       "frames": [(0.0, 12), (0.5, 4), (1.0, 12), (1.5, 4)]}
    if oud:
        strum = {UA_L: [("roll", -30), ("pitch", -40)], LA_L: ("pitch", 90), UA_R: [("roll", 25), ("pitch", -25)], LA_R: ("pitch", 70)}
        play = K(G, flip=1.0, bones=strum)
        play2 = K(play, bones={H_R: ("pitch", 25), LA_R: ("pitch", 80)})
        out["play"] = {"loop": True, "keys": [K(play, ease="io"), K(play2, ease="io"), K(play)],
                       "frames": [(0.0, 3), (0.5, 3), (1.0, 3), (1.5, 3)]}
    return out


ORDER = ["idle", "walk", "talk"]
EXTRA_ORDER = ["carry_idle", "carry_walk", "bend", "fish", "play"]


def cape_speed(name, u):
    return 0.45 if name in ("walk", "carry_walk") else 0.0


def cape_inflate(name, u):
    return 0.0


PRED = {"idle": ["walk", "talk"], "walk": ["idle"], "talk": ["idle"],
        "carry_idle": ["carry_walk"], "carry_walk": ["carry_idle"], "bend": ["idle"], "fish": ["idle"], "play": ["idle"]}
