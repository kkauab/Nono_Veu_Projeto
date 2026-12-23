"""Vida dos moradores a partir do KayKit Character Animations 1.1 (CC0): sentar no chão, acenar, trabalhar na bancada e
martelar. Gera <nome>_vida.png/.json com render_porto.py -- --atlas <nomes> --vida. Repouso, passo, conversa e as poses
extras continuam em clips_morador.py.
"""
import golpes_presets as GP
from clips_porteiro import K

SIMULA, FERRAMENTA = "Rig_Medium_Simulation.glb", "Rig_Medium_Tools.glb"
FONTE = {"v_senta": (SIMULA, "Sit_Floor_Down"), "v_sentado": (SIMULA, "Sit_Floor_Idle"), "v_levanta": (SIMULA, "Sit_Floor_StandUp"),
         "v_aceno": (SIMULA, "Waving"), "v_bancada": (FERRAMENTA, "Working_A"), "v_martelo": (FERRAMENTA, "Hammering")}
# Só senta quem tem saiote ou capa: em vestido comprido a perna atravessa o pano.
QUEM = {
    "marinheiro": ("sit", "wave"), "velho": ("sit", "wave"), "aguadeira": ("wave",), "caravaneiro": ("wave",), "escriba": ("wave",),
    "padeira": ("wave", "work"), "sacerdote": ("wave",), "mercadora": ("wave",), "peixeira": ("work",), "nakht": ("hammer",),
}
ACOES = {"sit": ("v_senta", "v_sentado", "v_levanta"), "wave": ("v_aceno",), "work": ("v_bancada",), "hammer": ("v_martelo",)}


def _serie(acao, fim, n, ticks, loop, G=None, ajuste=None, peso=None):
    """n quadros igualmente espaçados da fonte; `peso(f)` dosa o ajuste (0 em pé, 1 na pose)."""
    keys = []
    for i in range(n):
        f = i / n if loop else i / (n - 1)
        a = {k: v * (peso(f) if peso else 1.0) for k, v in (ajuste or {}).items() if k != "flip"}
        keys.append(K(src=(acao, f * fim / 24.0), ease="lin", flip=(ajuste or {}).get("flip", 0.0), **a))
    if G is not None:       # começa e termina em pé, igual ao repouso
        keys[0] = keys[-1] = K(G)
    return {"loop": loop, "keys": keys, "frames": [(float(i), ticks) for i in range(n)]}


def clipes(CM, bpy, who, prop):
    G = CM.base(prop)
    fim = {a: bpy.data.actions[a].frame_range[1] for p in QUEM[who] for a in ACOES[p]}
    out = {}
    if "sit" in QUEM[who]:
        chao = {"pitch": 34.0, "drop": 0.19, "flip": -1.0}      # drop: quadril no chão; flip < 0: solta o cajado
        desce = _serie("v_senta", fim["v_senta"], 8, 3, False, None, chao, lambda f: f)
        desce["keys"][0] = K(G)
        sobe = _serie("v_levanta", fim["v_levanta"], 8, 3, False, None, chao, lambda f: 1.0 - f)
        sobe["keys"][-1] = K(G)
        out.update(sit_down=desce, sit=_serie("v_sentado", fim["v_sentado"], 6, 10, True, None, chao), sit_up=sobe)
    if "wave" in QUEM[who]:
        out["wave"] = _serie("v_aceno", fim["v_aceno"], 13, 4, False, G, {"pitch": 8.0})
    if "work" in QUEM[who]:
        out["work"] = _serie("v_bancada", fim["v_bancada"], 10, 4, True, None, {"pitch": 14.0})
    if "hammer" in QUEM[who]:
        out["hammer"] = _serie("v_martelo", fim["v_martelo"] / 2, 10, 3, True, None, {"pitch": 14.0, "flip": 1.0})
    return out


def ligar(CM, rig, who, prop, clips):
    import bpy
    for arquivo in (SIMULA, FERRAMENTA):
        usa = {a: FONTE[a][1] for p in QUEM[who] for a in ACOES[p] if FONTE[a][0] == arquivo}
        if usa:
            GP.instalar(rig, GP.FONTES / arquivo, usa, GP.MAPA_KK, limite=None)
    novos = clipes(CM, bpy, who, prop)
    clips.update(novos)
    return list(novos)