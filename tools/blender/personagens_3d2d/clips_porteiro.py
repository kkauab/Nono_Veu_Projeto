"""Animações do Porteiro Sem Nome 3D+2D: poses-chave no rig + tempos por quadro (ticks de 1/24 s).

Mesmo formato do Senu (tools/blender/senu_3d2d_v1/clips.py). Os golpes seguem as 9 poses e os segundos de
resources/bosses/gatekeeper_attacks.json (guarda, pegada, carga, antecipação, aceleração, CONTATO, continuação,
recuperação, volta à guarda): o contato cai exatamente no mesmo tempo do jogo.
"""

UA_R, LA_R, H_R = "upperarm_r", "lowerarm_r", "hand_r"
UA_L, LA_L, H_L = "upperarm_l", "lowerarm_l", "hand_l"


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
    key = {"src": ("spear_idle", 0.0), "bones": {}}
    if base:
        key.update({k: v for k, v in base.items() if k != "bones"})
        key["bones"] = dict(base.get("bones", {}))
    bones = _flat(kw.pop("bones", None))
    key.update(kw)
    key["bones"].update(bones)
    return key


CLIPS = {}


def frames_from_seconds(seconds, events=None, step=2):
    """9 poses com segundos do jogo -> quadros (u, ticks, eventos...). Chave i no tempo sum(seconds[:i])."""
    events = events or {}
    bounds = [0]
    acc = 0.0
    for s in seconds:
        acc += s
        bounds.append(round(acc * 24))
    frames = []
    for i in range(len(seconds)):
        ticks = bounds[i + 1] - bounds[i]
        n = max(1, round(ticks / step))
        base, extra = divmod(ticks, n)
        for j in range(n):
            u = i + j / n
            fr = (round(u, 3), base + (1 if j < extra else 0))
            ev = tuple(e for uu, e in events.items() if abs(uu - u) < 1e-6)
            frames.append(fr + ev)
    return frames


# Guarda: Chave-Lança erguida na diagonal à frente, mão esquerda na haste, corpo alto e curvado.
GUARD = K(src=("spear_light", 0.0), drop=-0.07, narrow=0.25, pitch=-10, grip=0.22, glow=0.45,
          bones={"neck_01": ("pitch", -16), "Head": ("pitch", -12)})
BREATH_IN = K(GUARD, drop=-0.08, stretch=0.03, glow=0.65)
BREATH_OUT = K(GUARD, drop=-0.05, stretch=-0.02, pitch=-6, glow=0.30)
SETTLE = K(GUARD, drop=-0.04, pitch=-4, glow=0.5)
# Ajoelhado apoiado na Chave-Lança em pé (intro, troca de fase, derrota).
KNEEL = K(GUARD, src=("spear_power", 0.9), drop=0.34, pitch=22, narrow=0.1, glow=0.2,
          bones={"neck_01": ("pitch", 4), "Head": ("pitch", 10)})
FALLEN = K(KNEEL, drop=0.46, pitch=48, twist=10, roll=8)

import json
from pathlib import Path

_DATA = json.loads((Path(__file__).resolve().parents[3] / "resources/bosses/gatekeeper_attacks.json").read_text(encoding="utf-8"))
SECONDS = {k: v["seconds"] for k, v in _DATA["attacks"].items()}
ATTACK_EVENTS = {1.0: "pegada", 3.0: "antecipacao", 4.0: "corte", 5.0: "contato", 7.0: "recuperacao", 8.0: "fim"}
ATTACKS = list(_DATA["order"])
L, H, W = "spear_light", "spear_heavy", "spear_power"


def attack(keys9, name):
    """keys9: 9 poses (guarda..volta à guarda) + GUARD final para a última pose segurar e assentar."""
    return {"loop": False, "keys": keys9 + [K(GUARD)], "frames": frames_from_seconds(SECONDS[name], ATTACK_EVENTS),
            "seconds": SECONDS[name]}


def _charge(deep=0.0, glow_peak=1.0):
    return [
        K(GUARD),
        K(GUARD, src=(L, 0.03), drop=-0.04, twist=8, glow=0.55),
        K(GUARD, src=(L, 0.10), drop=0.04 + deep * 0.5, twist=24 + deep * 40, pitch=2, glow=0.75, ease="out"),
        K(GUARD, src=(L, 0.16), drop=0.08 + deep, twist=32 + deep * 60, pitch=8, glow=glow_peak * 0.95, ease="in"),
        K(GUARD, src=(L, 0.24), drop=0.02, twist=10, pitch=4, glow=glow_peak, ease="lin"),
        K(GUARD, src=(L, 0.32), drop=0.0, twist=-6, pitch=2, glow=glow_peak, grip=0.40),
        K(GUARD, src=(L, 0.42), drop=0.02, twist=-10, pitch=4, glow=0.8, grip=0.40, ease="out"),
        K(GUARD, src=(L, 0.62), drop=0.0, twist=-4, glow=0.6),
        K(SETTLE),
    ]


def _slam(lift=0.0, spin=0.0, depth=0.10, pitch=16):
    return [
        K(GUARD),
        K(GUARD, src=(H, 0.05), drop=-0.03, glow=0.55),
        K(GUARD, src=(H, 0.17), drop=-0.06 - lift * 0.5, stretch=0.04, twist=spin * 0.4, glow=0.75, ease="out"),
        K(GUARD, src=(H, 0.30), drop=-0.09 - lift, stretch=0.06, pitch=-8, twist=spin, glow=1.0, ease="in"),
        K(GUARD, src=(H, 0.45), drop=0.0, pitch=6, twist=spin * 0.3, glow=1.0, ease="lin"),
        K(GUARD, src=(H, 0.58), drop=depth, pitch=pitch, twist=-spin * 0.2, glow=1.0),
        K(GUARD, src=(H, 0.70), drop=depth * 0.9, pitch=pitch * 0.8, glow=0.85, ease="out"),
        K(GUARD, src=(H, 1.00), drop=0.02, pitch=4, glow=0.6),
        K(SETTLE),
    ]


CLIPS = {
    "idle": {
        "loop": True,
        "keys": [K(BREATH_OUT, ease="io"), K(BREATH_IN, ease="io"), K(BREATH_OUT)],
        "frames": [(0.0, 8), (0.25, 4), (0.5, 4), (0.75, 4), (1.0, 8), (1.25, 4), (1.5, 4), (1.75, 4)],
    },
    # Fase 2: mais curvado, respiração curta e rápida, inscrições acesas.
    "idle_desperate": {
        "loop": True,
        "keys": [K(BREATH_OUT, pitch=4, drop=0.0, glow=0.7, ease="io"), K(BREATH_IN, pitch=0, drop=-0.02, glow=1.0, ease="io"),
                 K(BREATH_OUT, pitch=4, drop=0.0, glow=0.7)],
        "frames": [(0.0, 4), (0.33, 3), (0.67, 3), (1.0, 4), (1.33, 3), (1.67, 3)],
    },
    # Passo pesado de velho: ciclo spear_walk reamostrado, corpo alto, lança baixa.
    "walk": {
        "loop": True,
        "keys": [K(GUARD, src=("spear_walk", t / 4), ease="lin", grip=0.30, pitch=-8, drop=-0.05) for t in range(5)],
        "frames": [(u / 2, 3) for u in range(8)],
    },
    # Fim da caminhada: o corpo assenta na guarda com um pequeno balanço.
    "settle": {
        "loop": False,
        "keys": [K(GUARD, src=("spear_walk", 0.0), grip=0.30, pitch=-8, drop=-0.05), K(GUARD, drop=0.0, pitch=-6), K(GUARD)],
        "frames": [(0.0, 2), (0.5, 2), (1.0, 3), (1.5, 3), (2.0, 4)],
    },
    "charge": attack(_charge(), "charge"),
    # Varredura Cerimonial: lança na horizontal, gira o tronco de um lado ao outro (arco de 155 graus).
    "sweep": attack([
        K(GUARD),
        K(GUARD, src=(L, 0.30), drop=-0.03, twist=20, glow=0.55),
        K(GUARD, src=(L, 0.30), drop=0.03, twist=55, yaw=12, glow=0.75, ease="out"),
        K(GUARD, src=(L, 0.30), drop=0.07, twist=72, yaw=22, pitch=6, glow=0.95, ease="in"),
        K(GUARD, src=(L, 0.30), drop=0.05, twist=30, yaw=8, pitch=8, glow=1.0, ease="lin"),
        K(GUARD, src=(L, 0.30), drop=0.04, twist=-18, yaw=-8, pitch=8, glow=1.0),
        K(GUARD, src=(L, 0.30), drop=0.05, twist=-60, yaw=-22, pitch=6, glow=0.85, ease="out"),
        K(GUARD, src=(L, 0.40), drop=0.02, twist=-34, yaw=-10, glow=0.6),
        K(SETTLE)], "sweep"),
    # Golpe do Registro: ergue a Chave-Lança e crava à frente (disco de pedra).
    "register": attack(_slam(), "register"),
    # Sino do Esquecimento: ergue a lança em pé, salta e planta o pé da haste; o sino ressoa em anel.
    "bell": attack([
        K(GUARD),
        K(GUARD, src=(W, 0.05), glow=0.6),
        K(GUARD, src=(W, 0.25), drop=0.06, glow=0.8, ease="out"),
        K(GUARD, src=(W, 0.42), drop=0.10, pitch=6, glow=1.0, ease="in"),
        K(GUARD, src=(W, 0.62), drop=-0.04, glow=1.0, ease="lin"),
        K(GUARD, src=(W, 0.80), drop=0.08, pitch=6, glow=1.0),
        K(GUARD, src=(W, 0.95), drop=0.06, pitch=4, glow=0.9, ease="out"),
        K(GUARD, src=(W, 1.30), drop=0.02, glow=0.65),
        K(SETTLE)], "bell"),
    # Última Advertência: antecipação longa com a lança alta de lado, corte diagonal pesado (pede stagger).
    "warning": attack(_slam(lift=0.03, spin=48, depth=0.12, pitch=20), "warning"),
    # Ecos da Investida: investida com carga mais funda; o eco é efeito 2D.
    "echo_charge": attack(_charge(deep=0.04), "echo_charge"),
    # Nomes Esquecidos: crava a lâmina no chão e segura; os nomes acendem em volta.
    "names": attack([
        K(GUARD),
        K(GUARD, src=(W, 0.10), glow=0.6),
        K(GUARD, src=(W, 0.40), drop=0.02, glow=0.85, ease="out"),
        K(GUARD, src=(H, 0.30), drop=-0.06, stretch=0.05, pitch=-6, glow=1.0, ease="in"),
        K(GUARD, src=(H, 0.45), drop=0.04, pitch=10, glow=1.0, ease="lin"),
        K(GUARD, src=(H, 0.62), drop=0.16, pitch=26, glow=1.0),
        K(GUARD, src=(H, 0.66), drop=0.17, pitch=28, glow=1.0, ease="out"),
        K(GUARD, src=(H, 0.95), drop=0.04, pitch=6, glow=0.7),
        K(SETTLE)], "names"),
    # Correntes do Limiar: estocada baixa e longa (a corrente é efeito 2D que prende e desacelera).
    "chains": attack([
        K(GUARD),
        K(GUARD, src=(L, 0.05), drop=0.0, twist=12, glow=0.55),
        K(GUARD, src=(L, 0.12), drop=0.08, twist=36, pitch=8, glow=0.8, ease="out"),
        K(GUARD, src=(L, 0.17), drop=0.13, twist=44, pitch=14, glow=1.0, ease="in"),
        K(GUARD, src=(L, 0.25), drop=0.10, twist=12, pitch=14, glow=1.0, ease="lin"),
        K(GUARD, src=(L, 0.33), drop=0.12, twist=-14, pitch=16, glow=1.0, grip=0.40),
        K(GUARD, src=(L, 0.42), drop=0.12, twist=-16, pitch=14, glow=0.9, grip=0.40, ease="out"),
        K(GUARD, src=(L, 0.62), drop=0.04, twist=-4, glow=0.6),
        K(SETTLE)], "chains"),
    # Golpe do Último Nome: agacha fundo, salta girando e crava com tudo (disco grande; pede stagger perfeito).
    "last_name": attack(_slam(lift=0.06, spin=-70, depth=0.18, pitch=28), "last_name"),
    # Dano leve: recua e volta.
    "hurt": {"loop": False, "keys": [K(GUARD, pitch=-14, twist=12, drop=0.03, glow=0.3, ease="out"), K(GUARD, pitch=-4, twist=4), K(GUARD)],
             "frames": [(0.0, 2), (0.5, 2), (1.0, 3), (1.5, 2)]},
    # Atordoado (parry/stagger): a lança pende, o corpo balança sem equilíbrio.
    "stagger": {"loop": False, "keys": [
        K(GUARD, src=("spear_idle", 0.0), pitch=-18, twist=18, drop=0.06, grip=None, glow=0.2, ease="out"),
        K(GUARD, src=("spear_idle", 0.0), pitch=14, twist=-10, drop=0.12, glow=0.15),
        K(GUARD, src=("spear_idle", 0.0), pitch=8, twist=6, drop=0.10, glow=0.2),
        K(GUARD, src=("spear_idle", 0.0), pitch=12, twist=-4, drop=0.11, glow=0.2),
        K(GUARD)],
        "frames": [(0.0, 2), (0.5, 3), (1.0, 4), (1.5, 4), (2.0, 5), (2.5, 4), (3.0, 4), (3.5, 3), (4.0, 2)]},
    # Troca de fase: cai de joelhos, ergue o rosto (desespero), o Véu acende e ele levanta.
    "transition": {"loop": False, "keys": [
        K(GUARD),
        K(KNEEL),
        K(KNEEL, pitch=30, glow=0.2),
        K(KNEEL, pitch=-16, bones={"neck_01": ("pitch", -30)}, glow=1.0, ease="in"),
        K(GUARD, drop=0.04, pitch=-4, glow=1.0),
        K(GUARD, glow=0.8)],
        "frames": [(0.0, 2), (0.5, 3), (1.0, 6), (1.5, 6), (2.0, 8), (2.5, 4), (3.0, 10), (3.33, 2), (3.67, 2), (4.0, 4), (4.5, 3), (5.0, 3)]},
    # Intro: desperta ajoelhado, ergue-se apoiado na Chave-Lança; as inscrições acendem.
    "intro": {"loop": False, "keys": [
        K(KNEEL, pitch=32, glow=0.0),
        K(KNEEL, pitch=24, glow=0.2),
        K(KNEEL, pitch=-6, bones={"neck_01": ("pitch", -24)}, glow=0.6, ease="in"),
        K(GUARD, drop=0.03, glow=1.0),
        K(GUARD, glow=0.5)],
        "frames": [(0.0, 12), (0.5, 6), (1.0, 6), (1.5, 4), (2.0, 8), (2.5, 3), (2.75, 2), (3.0, 4), (3.5, 4), (4.0, 4)]},
    # Derrota: cambaleia, ajoelha e tomba sobre a lança; o brilho se apaga.
    "defeat": {"loop": False, "keys": [
        K(GUARD, glow=0.6),
        K(GUARD, src=("spear_idle", 0.0), pitch=-16, twist=14, drop=0.08, glow=0.4),
        K(KNEEL, glow=0.25),
        K(KNEEL, pitch=34, glow=0.1),
        K(FALLEN, glow=0.0)],
        "frames": [(0.0, 2), (0.5, 3), (1.0, 4), (1.5, 4), (2.0, 6), (2.5, 5), (3.0, 8), (3.33, 3), (3.67, 2), (4.0, 6)]},
    "dead": {"loop": False, "keys": [K(FALLEN, glow=0.0)], "frames": [(0.0, 12)]},
}

ORDER = ["idle", "idle_desperate", "walk", "settle"] + ATTACKS + ["hurt", "stagger", "transition", "intro", "defeat", "dead"]

# Manto: quanto o corpo puxa a capa (0 parado, 1 corrida) e quanto ela infla, por clipe.
def cape_speed(name, u):
    if name == "walk":
        return 0.45
    if name in ("charge", "echo_charge", "chains"):
        return 0.75 if 3.8 <= u <= 6.5 else (0.25 if 6.5 < u <= 7.5 else 0.0)
    if name in ATTACKS:
        return 0.55 if 3.5 <= u <= 6.5 else 0.0
    if name == "stagger":
        return 0.4 if u < 1.5 else 0.0
    return 0.0


def cape_inflate(name, u):
    if name in ("bell", "last_name", "names"):
        return 0.45 if 3.8 <= u <= 6.0 else 0.0
    if name in ATTACKS:
        return 0.3 if 4.0 <= u <= 6.0 else 0.0
    if name in ("transition", "intro"):
        return 0.5 if 2.6 <= u <= 3.6 else 0.0
    return 0.0


# De onde cada clipe costuma vir (a capa herda o balanço do fim desses clipes).
PRED = {"idle": ["settle", "hurt", "stagger"] + ATTACKS, "idle_desperate": ["transition", "settle"] + ATTACKS,
        "walk": ["idle", "idle_desperate"], "settle": ["walk"], "hurt": ["idle", "walk"],
        "stagger": ["warning", "last_name", "idle"], "transition": ["idle", "hurt"], "intro": [],
        "defeat": ["stagger", "hurt", "idle_desperate"], "dead": ["defeat"]}
PRED.update({a: ["idle", "walk", "settle"] for a in ATTACKS})
