"""Senu 3D+2D com a Chave-Lança (arma lendária do Porteiro): mesmos nomes, quadros, tempos e eventos dos clipes
do Khopesh (clips.py), para o ator do laboratório trocar de arma só trocando de atlas. As poses partem dos
clipes spear_* do glb da v12 (pegada de duas mãos); a mão esquerda segue a haste por IK.

golpe_1 = estocada, golpe_2 = segunda estocada, golpe_3 = varredura girando, pesado = golpe pesado de cima,
poder = Último Chamado (ergue a lança, salta e planta: onda de sino), esquiva = rolamento com a lança.
"""
import copy

import clips as C
from clips import K

L, H, W, RUN = "spear_light", "spear_heavy", "spear_power", "spear_run"
GL = K(src=(L, 0.0), narrow=0.15, drop=0.03, pitch=-4, grip=0.22, glow=0.45)
BIN = K(GL, drop=0.025, stretch=0.035, glow=0.6)
BOUT = K(GL, drop=0.045, stretch=-0.02, pitch=4, glow=0.35)
FOLLOW = K(GL, src=(L, 0.42), grip=0.40, glow=0.8)

KEYS = {
    "repouso": [K(BOUT, ease="io"), K(BIN, ease="io"), K(BOUT)],
    "corrida": [K(src=(RUN, 0.0), pitch=2, grip=0.30, glow=0.45, ease="lin"), K(src=(RUN, 1.0), pitch=2, grip=0.30, glow=0.45)],
    "partida": [K(GL, ease="in"), K(GL, drop=0.085, pitch=16, stretch=-0.05, ease="out"),
                K(src=(RUN, 0.1), pitch=12, stretch=0.06, grip=0.30, glow=0.45, ease="lin"), K(src=(RUN, 0.3), pitch=2, grip=0.30, glow=0.45)],
    "parada": [K(src=("spear_stop_run_00", 0.0), pitch=2, grip=0.30, glow=0.45, ease="out"),
               K(src=("spear_stop_run_00", 0.1), pitch=-14, drop=0.10, stretch=-0.06, grip=0.30, glow=0.45, ease="io"),
               K(GL, drop=0.07, pitch=12, stretch=-0.03, ease="io"), K(GL)],
    "golpe_1": [K(GL, ease="in"),
                K(GL, src=(L, 0.12), twist=22, drop=0.07, pitch=6, stretch=-0.04, glow=0.75, ease="in"),
                K(GL, src=(L, 0.32), twist=-8, drop=0.05, pitch=8, stretch=0.05, grip=0.40, glow=1.0, ease="out"),
                K(FOLLOW), K(GL)],
    "golpe_2": [K(FOLLOW, ease="in"),
                K(GL, src=(L, 0.14), twist=-26, drop=0.08, pitch=8, glow=0.8, ease="in"),
                K(GL, src=(L, 0.30), twist=14, drop=0.05, pitch=6, stretch=0.06, grip=0.40, glow=1.0, ease="out"),
                K(FOLLOW, twist=18), K(GL)],
    "golpe_3": [K(GL, src=(L, 0.30), twist=30, ease="in"),
                K(GL, src=(L, 0.30), twist=70, yaw=16, drop=0.08, pitch=6, stretch=-0.05, glow=0.9, ease="in"),
                K(GL, src=(L, 0.30), twist=-24, yaw=-6, drop=0.10, pitch=10, stretch=0.06, glow=1.0, ease="out"),
                K(GL, src=(L, 0.30), twist=-66, yaw=-18, drop=0.11, pitch=8, glow=0.8, ease="io"), K(GL)],
    "pesado": [K(GL, ease="in"),
               K(GL, src=(H, 0.25), drop=-0.05, stretch=0.06, pitch=-8, glow=0.9, ease="in"),
               K(GL, src=(H, 0.58), drop=0.12, pitch=16, stretch=-0.06, glow=1.0, ease="out"),
               K(GL, src=(H, 0.70), drop=0.11, pitch=12, glow=0.8, ease="io"), K(GL)],
    "esquiva": [K(src=("spear_dodge", 0.0), grip=0.30, glow=0.45, ease="lin"), K(src=("spear_dodge", 0.32), grip=0.30, glow=0.45, ease="io"), K(GL)],
    "poder": [K(GL, ease="in"),
              K(GL, src=(W, 0.20), drop=0.06, glow=0.75, ease="io"),
              K(GL, src=(W, 0.40), drop=0.10, pitch=6, glow=0.95, ease="in"),
              K(GL, src=(W, 0.62), drop=-0.04, glow=1.0, ease="in"),
              K(GL, src=(W, 0.82), drop=0.12, pitch=8, glow=1.0, ease="out"),
              K(GL, src=(W, 0.95), drop=0.08, pitch=4, glow=0.85, ease="io"), K(GL)],
}

CLIPS = {}
for name, clip in C.CLIPS.items():
    new = copy.deepcopy(clip)
    new["keys"] = KEYS[name]
    assert len(new["keys"]) == len(clip["keys"]), name
    CLIPS[name] = new
ORDER = list(C.ORDER)
