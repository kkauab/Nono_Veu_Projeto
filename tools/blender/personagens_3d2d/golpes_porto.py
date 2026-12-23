"""Golpes, danos e repouso extra dos inimigos do porto a partir de presets CC0 (os mesmos de golpes_presets.py do Senu).

Ligado por render_porto.py -- --golpes. Cada tipo ganha attack (novo), attack_b, hurt_b e
idle_b (olha em volta); hurt e stagger de clips_porto.py ficaram, por serem mais expressivos que os do preset. Os tempos vêm de clips_porto (WINDUP/STRIKES/RECOVERS/STAGGER, iguais a enemy_tempo.gd): só muda a arte.
"""
import golpes_presets as GP
from clips_porteiro import K

KK_DANO = {"k_dano_a": "Hit_A"}
NOVOS = ["attack", "attack_b", "hurt_b", "idle_b"]
# quadros da fonte: recolhe, carrega (segura), desce, contato, segue, volta
POSES = {
    "guard": {"attack": ("p_combo", (2.5, 4, 5.2, 6.6, 9, 11)), "attack_b": ("p_combo", (34.5, 35.8, 37, 38, 41, 52))},
    "runner": {"attack": ("k_estoca", (4, 8, 9.6, 11.5, 17, 24)), "attack_b": ("k_fatia", (6, 11, 13.5, 15.6, 20, 23.5))},
    "lancer": {"attack": ("k2_estoca", (3, 7.5, 9.8, 12, 16, 24)), "attack_b": ("k2_talha", (7, 14, 19.3, 22, 27, 34))},
    "keeper": {"attack": ("k2_talha", (7, 14, 19.3, 22, 27, 34)), "attack_b": ("k2_fatia", (3.5, 7, 9.4, 11.4, 16, 22))},
}
AJUSTE = {"guard": {}, "runner": {"drop": 0.05, "pitch": 5}, "lancer": {"grip": 0.34, "mostra": 1.0}, "keeper": {"grip": 0.32, "mostra": 1.0}}


def instalar(rig, kind):
    f = GP.FONTES
    if kind == "guard":
        GP.instalar(rig, f / "UAL2_Standard.glb", {"p_combo": GP.CLIPES_FONTE["p_combo"]})
    else:
        GP.instalar(rig, f / "Rig_Medium_CombatMelee.glb", GP.KK_ADAGAS if kind == "runner" else GP.KK_LANCA, GP.MAPA_KK)
    GP.instalar(rig, f / "Rig_Medium_General.glb", KK_DANO, GP.MAPA_KK)


def _ticks(segundos):
    """Arredonda pelo acumulado: o contato e o fim caem no mesmo tick do jogo."""
    out, t, ant = [], 0.0, 0
    for s in segundos:
        t += s
        n = max(ant + 1, int(round(t * 24)))
        out.append(n - ant)
        ant = n
    return out


def _golpe(C, kind, nome):
    acao, q = POSES[kind][nome]
    G, w, s, r = C.BASE[kind], C.WINDUP[kind], C.STRIKES[kind], C.RECOVERS[kind]
    brilho = (0.5, 1.0, 1.0, 1.0, 0.7, 0.4) if kind == "keeper" else (0.5,) * 6
    extra = [dict(AJUSTE[kind], glow=b) for b in brilho]
    keys = [K(G)] + [K(src=(acao, f / 24.0), ease="lin", **e) for f, e in zip(q, extra)] + [K(G)]
    us = [0.6, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 6.5]
    seg = [w * 0.16, w * 0.20, w * 0.50, w * 0.14, s, r * 0.35, r * 0.30, r * 0.35]
    ev = {2: "antecipacao", 3: "corte", 4: "contato", 5: "recuperacao", 7: "fim"}
    quadros = [(u, t) + ((ev[i],) if i in ev else ()) for i, (u, t) in enumerate(zip(us, _ticks(seg)))]
    return {"loop": False, "keys": keys, "frames": quadros}


def clipes(C, kind):
    G = C.BASE[kind]
    segura = {k: G[k] for k in ("grip", "glow") if k in G}
    d = G.get("drop", 0)
    dano = lambda a, q, **kw: K(src=(a, q / 24.0), ease="lin", **dict(segura, mostra=AJUSTE[kind].get("mostra", 0.0), **kw))
    return {
        "attack": _golpe(C, kind, "attack"),
        "attack_b": _golpe(C, kind, "attack_b"),
        "hurt_b": {"loop": False, "keys": [K(G), dano("k_dano_a", 3), dano("k_dano_a", 5), K(G)],
                   "frames": [(0.6, 1), (1.0, 2, "contato"), (2.0, 1), (2.6, 1, "fim")]},
        # olha para os dois lados, troca o peso de perna
        "idle_b": {"loop": True, "keys": [K(G, drop=d + 0.01, ease="io"), K(G, drop=d, twist=G.get("twist", 0) + 16, hip_twist=5, side=0.02, ease="io"),
                                          K(G, drop=d + 0.015, twist=G.get("twist", 0) - 14, hip_twist=-4, side=-0.02, ease="io"), K(G, drop=d + 0.01)],
                   "frames": [(0.0, 3), (0.5, 3), (1.0, 7), (1.5, 4), (2.0, 7), (2.5, 3), (2.8, 3)]},
    }


def ligar(C, rig, kind, clips):
    instalar(rig, kind)
    clips.update(clipes(C, kind))
    C.ORDER = ["idle", "walk", "attack", "hurt", "stagger", "death", "attack_b", "hurt_b", "idle_b"]
    C.PRED = dict(C.PRED, attack_b=C.PRED["attack"], hurt_b=C.PRED["hurt"], idle_b=["idle"])
    base_v, base_i = C.cape_speed, C.cape_inflate
    if not getattr(C, "_golpes", False):
        C._golpes = True
        C.cape_speed = lambda n, u: base_v(n[:-2] if n.endswith("_b") else n, u * 0.75 if n.startswith("attack") else u)
        C.cape_inflate = lambda n, u: base_i(n[:-2] if n.endswith("_b") else n, u * 0.75 if n.startswith("attack") else u)