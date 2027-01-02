"""Renderiza o Senu 3D+2D v1 quadro a quadro no Blender e monta atlas + manifesto.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/senu_3d2d_v1/render_senu_3d2d.py
  ... -- --preview golpe_1,golpe_2 --dirs 0,1,2     (folha de conferência em qa/senu_3d2d_v1/previa_*.png)
"""
import json
import math
import pickle
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import importlib  # noqa: E402

import numpy as np  # noqa: E402

import clips as C  # noqa: E402
import pose_ops as P  # noqa: E402
import senu_rig as R  # noqa: E402

for mod in (R, P, C):
    importlib.reload(mod)

ROOT = R.ROOT
OUT_DIR = ROOT / "assets/sprites/senu_3d2d_v1"
QA_DIR = ROOT / "qa/senu_3d2d_v1"
import os  # noqa: E402
SCRATCH = ROOT / f"tmp/senu_3d2d_v1_render_{os.getpid()}.png"   # um por processo: dá para renderizar conjuntos em paralelo
NUMERIC = ("narrow", "yaw", "drop", "fwd", "side", "hip_twist", "pitch", "twist", "roll", "stretch", "head_level", "glow", "grip", "lie", "mostra")
ATLAS_NAME = "senu_3d2d_v1"
LANCA = False
SKIN = ""          # roupa de skins.py; vazio = a original


def ease(kind, f):
    if kind == "in":
        return f * f
    if kind == "out":
        return 1 - (1 - f) * (1 - f)
    if kind == "io":
        return f * f * (3 - 2 * f)
    return f


def keyed(clip, u):
    keys = clip["keys"]
    i = min(int(math.floor(u)), len(keys) - 1)
    f = u - i
    a = keys[i]
    b = keys[min(i + 1, len(keys) - 1)]
    e = ease(a.get("ease", "io"), f) if b is not a else 0.0
    off = {n: a.get(n, 0.0) + (b.get(n, 0.0) - a.get(n, 0.0)) * e for n in NUMERIC}
    names = set(a["bones"]) | set(b["bones"])
    off["bones"] = {n: a["bones"].get(n, 0.0) + (b["bones"].get(n, 0.0) - a["bones"].get(n, 0.0)) * e for n in names}
    lift = {}
    for s in ("l", "r"):
        la = a.get("lift", {}).get(s, (0, 0, 0))
        lb = b.get("lift", {}).get(s, (0, 0, 0))
        lift[s] = tuple(la[j] + (lb[j] - la[j]) * e for j in range(3))
    off["lift"] = lift
    return a, b, e, off


def pose_clip(scene, rig, clip, u, swing=(0.0, 0.0, 0.0), cape=None):
    a, b, e, off = keyed(clip, u)
    if a["src"][0] == b["src"][0]:
        t = a["src"][1] + (b["src"][1] - a["src"][1]) * e
        base = R.sample_clip(scene, rig, a["src"][0], t)
    else:
        base = R.blend(R.sample_clip(scene, rig, *a["src"]), R.sample_clip(scene, rig, *b["src"]), e)
    R.apply_pose(rig, base)
    # "lie": deita o corpo inteiro para a frente (graus em torno do eixo lateral), para o nado e o mergulho.
    rig.rotation_euler.x = math.radians(off.get("lie", 0.0))
    P.update()
    P.apply_offsets(rig, off)
    if R.FIGURINO == "nilo":
        import figurino_nilo
        figurino_nilo.pose(rig, swing)
    elif R.FIGURINO == "classico":
        import figurino_classico
        figurino_classico.pose(rig, swing, off.get("narrow", 0.0))
    elif R.FIGURINO in CAPAS:
        cape_mod().pose(rig, swing, off.get("narrow", 0.0), cape)
    if LANCA:
        import figurino_porteiro as FP
        if off.get("mostra"):
            import golpes_presets
            golpes_presets.mostrar_arma(rig, off["mostra"])
        FP.two_hand(rig, off.get("grip") or 0.30)
        FP.set_glow(off.get("glow", 0.5))


def cape_mod():
    """Módulo da capa em uso: figurino_capa (cadeia única) ou figurino_capa2 (3 cadeias, mais solta)."""
    return importlib.import_module("figurino_" + R.FIGURINO if R.FIGURINO in ("capa2", "capa3", "capa4") else "figurino_capa")


CAPAS = ("capa", "capa2", "capa3", "capa4")   # capa4: pano que não entra no corpo (30/12/2026); capa3: ombros, dobras que abrem e vento no corpo da capa (13/12/2026)


def preparar_capa(scene, rig, clips):
    """capa3: mede ombros e pés no rig em cada quadro antes de simular as molas (nada muda nas outras capas)."""
    mod = cape_mod()
    if hasattr(mod, "preparar_sinais"):
        def pose_fn(name, u):
            R.face(rig, 0)
            pose_clip(scene, rig, clips[name], u)
        # conjuntos sem "repouso" (comum, lança comum, mar): o primeiro quadro do primeiro clipe é a base
        rest = ("repouso", 0.0) if "repouso" in clips else (next(iter(clips)), 0.0)
        mod.preparar_sinais(clips, pose_fn, rig, rest=rest)


def twist_of(name, u):
    off = keyed(C.CLIPS[name], u)[3]
    return off.get("twist", 0.0) + off.get("hip_twist", 0.0)


def ribbon_swing(cape):
    """Pontas da faixa acompanham a capa (mesma mola, menos amplitude)."""
    if cape is None:
        return (0.0, 0.0, 0.0)
    return (-(cape[0] - 7.0) * 0.7, cape[1] * 0.8, 0.0)


def render_layers(scene, direction, check=False):
    """Capa em camada própria, composta por direção: nunca corta o corpo na imagem final.

    Vistas de frente/lado: corpo sobre a capa. Vistas de costas: capa sobre o corpo, exceto braço, ombreira e
    Khopesh quando, na profundidade real, estão na frente da capa (golpes por cima do ombro não somem).
    Com check=True conta:
      - erros: pixels fora da regra (deve ser 0);
      - corrigidos: pixels em que a capa 3D atravessaria o corpo e a ordem de camadas escondeu;
      - bracos: pixels de braço/arma mostrados por cima da capa nas vistas de costas.
    """
    import figurino_capa as FCap
    FCap.set_layer("corpo")
    body_raw = R.render_rgba(scene, SCRATCH)
    FCap.set_layer("capa")
    cape_raw = R.render_rgba(scene, SCRATCH)
    body, cape = R.pixel_pass(body_raw), R.pixel_pass(cape_raw)
    front = direction in FCap.CAPE_IN_FRONT
    top, bottom = (cape, body) if front else (body, cape)
    out = np.where(top[..., 3:4] > 0, top, bottom)
    arm_px = np.zeros(out.shape[:2], bool)
    both_raw = None
    if front and cape[..., 3].any():
        FCap.set_layer("bracos")
        arms_raw = R.render_rgba(scene, SCRATCH)
        FCap.set_layer("tudo")
        both_raw = R.render_rgba(scene, SCRATCH)
        aa = arms_raw[..., 3] >= 0.5
        arm_in_body = np.abs(body_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03
        arm_in_front = np.abs(both_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03
        arm_px = aa & arm_in_body & arm_in_front & (body[..., 3] > 0) & (cape[..., 3] > 0)
        # 1 px de folga (contorno) em volta do braço revelado, só onde o corpo tem pixel
        grow = arm_px.copy()
        grow[1:] |= arm_px[:-1]; grow[:-1] |= arm_px[1:]; grow[:, 1:] |= arm_px[:, :-1]; grow[:, :-1] |= arm_px[:, 1:]
        arm_px = grow & (body[..., 3] > 0)
        out[arm_px] = body[arm_px]
    FCap.set_layer("tudo")
    stats = None
    if check:
        if both_raw is None:
            both_raw = R.render_rgba(scene, SCRATCH)
        guard = (top[..., 3] > 0) & ~arm_px
        erros = int(np.count_nonzero(guard & np.any(np.abs(out - top) > 1e-6, axis=-1)))
        corrigidos = 0
        if not front:
            ba, ca = body_raw[..., 3] >= 0.5, cape_raw[..., 3] >= 0.5
            near_cape = np.abs(both_raw[..., :3] - cape_raw[..., :3]).sum(-1) < 0.02
            far_body = np.abs(both_raw[..., :3] - body_raw[..., :3]).sum(-1) > 0.06
            corrigidos = int(np.count_nonzero(ba & ca & near_cape & far_body))
        stats = {"erros": erros, "corrigidos": corrigidos, "bracos": int(np.count_nonzero(arm_px))}
    return out, stats


CAPE_STATS = {}


def render_cels(scene, rig, clip, u, cape=None):
    """As 8 direções de um quadro. Na capa4 a pose é montada uma vez só; girar o boneco dá os mesmos pixels."""
    cels = [render_cel(scene, rig, clip, u, 0, cape)]
    if R.FIGURINO != "capa4":
        return cels + [render_cel(scene, rig, clip, u, d, cape) for d in range(1, 8)]
    import figurino_capa4 as F4
    embaixo = F4.bolsa_embaixo(rig)
    for d in range(1, 8):
        R.face(rig, d)
        P.update()
        CAPE_STATS["quadros"] += 1
        cels.append(compor_real(scene, embaixo))
    return cels


def render_cel(scene, rig, clip, u, direction, cape=None):
    R.face(rig, direction)
    pose_clip(scene, rig, clip, u, ribbon_swing(cape), cape)
    if R.FIGURINO == "capa4":
        import figurino_capa4 as F4
        if direction == 0:          # geometria não depende da direção: mede uma vez por quadro
            geo = F4.cruzamentos(rig)
            for k, v in geo.items():
                CAPE_STATS["cruza_" + k] = CAPE_STATS.get("cruza_" + k, 0) + v
            CAPE_STATS["quadros_cruzando"] = CAPE_STATS.get("quadros_cruzando", 0) + int(sum(v for k, v in geo.items() if k != "bolsa") > 0)
        CAPE_STATS["quadros"] = CAPE_STATS.get("quadros", 0) + 1
        return compor_real(scene, F4.bolsa_embaixo(rig))
    if R.FIGURINO == "capa3":
        import figurino_capa3 as F3
        img, stats = compor_profundidade(camadas_brutas(scene, direction), direction)
        if direction == 0:          # geometria não depende da direção: mede uma vez por quadro
            geo, depth = F3.penetracao(rig)
            stats["atravessa_pernas"], stats["atravessa_bracos"] = geo["pernas"], geo["bracos"]
            stats["quadros_atravessando"] = int(geo["pernas"] + geo["bracos"] > 0)
        for k, v in stats.items():
            CAPE_STATS[k] = CAPE_STATS.get(k, 0) + v
        CAPE_STATS["quadros"] = CAPE_STATS.get("quadros", 0) + 1
        return img
    if R.FIGURINO in CAPAS:
        img, stats = render_layers(scene, direction, check=True)
        for k, v in stats.items():
            CAPE_STATS[k] = CAPE_STATS.get(k, 0) + v
        CAPE_STATS["quadros"] = CAPE_STATS.get("quadros", 0) + 1
        return img
    return R.pixel_pass(R.render_rgba(scene, SCRATCH))


def preview(scene, rig, names, dirs):
    rows = []
    for name in names:
        clip = C.CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        for d in dirs:
            cells = []
            for fr in frames:
                px = render_cel(scene, rig, clip, fr[0], d)[20:124, 16:120]
                # Faixa inferior indica a duração do quadro (1 px por tick, em ciano).
                bar = np.zeros((4, px.shape[1], 4), np.float32)
                bar[1:3, 2:2 + 6 * fr[1], :] = (0.2, 0.8, 0.9, 1)
                if len(fr) > 2:
                    bar[1:3, -10:-2, :] = (0.95, 0.3, 0.2, 1)
                cells.append(np.concatenate([px, bar], axis=0))
            rows.append(np.concatenate(cells, axis=1))
    width = max(r.shape[1] for r in rows)
    rows = [np.pad(r, ((0, 0), (0, width - r.shape[1]), (0, 0))) for r in rows]
    sheet = np.concatenate(rows, axis=0)
    bg = np.ones_like(sheet)
    bg[..., :3] = (0.60, 0.56, 0.48)
    alpha = sheet[..., 3:4]
    comp = sheet * alpha + bg * (1 - alpha)
    comp[..., 3] = 1
    comp = comp.repeat(3, 0).repeat(3, 1)
    R.save_png(comp, QA_DIR / ("previa_" + "_".join(names) + ".png"))


def build_all(scene, rig):
    cels = []
    manifest = {
        "versao": "senu_3d2d_v1",
        "fps": 24,
        "tile": list(R.TILE),
        "pivo": list(R.PIVOT),
        "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
        "fonte": "assets/models/senu_quaternius_v12/senu.glb (rig v12) + tools/blender/senu_3d2d_v1/clips.py",
        "clipes": {},
    }
    started = time.time()
    all_states = {}
    if R.FIGURINO in CAPAS:
        guardado = SKIN and ROOT / f"tmp/skins/estados_{ATLAS_NAME}.pkl"   # a roupa não muda o pano: uma conta serve a todas as skins
        if guardado and guardado.exists():
            all_states = pickle.loads(guardado.read_bytes())
        elif SKIN:
            preparar_capa(scene, rig, {n: C.CLIPS[n] for n in C.ORDER})
            all_states, _ = cape_mod().simular_todos({n: C.CLIPS[n] for n in C.ORDER}, twist_of)
            guardado.parent.mkdir(parents=True, exist_ok=True)
            guardado.write_bytes(pickle.dumps(all_states))
        else:
            figurino_capa = cape_mod()
            preparar_capa(scene, rig, {n: C.CLIPS[n] for n in C.ORDER})
            all_states, finals = figurino_capa.simular_todos({n: C.CLIPS[n] for n in C.ORDER}, twist_of)
            old_states, old_finals = figurino_capa.simular_todos({n: C.CLIPS[n] for n in C.ORDER}, twist_of, herdar=False)
            saltos = {"antes_px": figurino_capa.medir_saltos(old_states, old_finals),
                      "depois_px": figurino_capa.medir_saltos(all_states, finals)}
            for k in ("antes_px", "depois_px"):
                v = list(saltos[k].values()) or [0.0]   # conjunto do totem: nenhum antecessor no mesmo atlas
                saltos[k.replace("_px", "_max")] = max(v)
                saltos[k.replace("_px", "_medio")] = round(sum(v) / len(v), 2)
            (QA_DIR / "capa_transicoes.json").write_text(json.dumps(saltos, ensure_ascii=False, indent=1), encoding="utf-8")
            print(f"CAPA_TRANSICOES antes max={saltos['antes_max']} medio={saltos['antes_medio']} depois max={saltos['depois_max']} medio={saltos['depois_medio']}")
    for name in C.ORDER:
        clip = C.CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        info = {"loop": clip["loop"], "ticks": [f[1] for f in frames], "eventos": {}, "direcoes": {}}
        elapsed = 0
        for fr in frames:
            for tag in fr[2:]:
                info["eventos"].setdefault(tag, round(elapsed / 24.0, 4))
            elapsed += fr[1]
        info["duracao"] = round(elapsed / 24.0, 4)
        info["eventos"].setdefault("fim", info["duracao"])
        states = all_states.get(name, [None] * len(frames))
        prontas = {(j, d): px for j, (fr, st) in enumerate(zip(frames, states))
                   for d, px in enumerate(render_cels(scene, rig, clip, fr[0], st))}
        for d in range(8):
            rects = []
            for j, fr in enumerate(frames):
                px = prontas[j, d]
                rect = R.used_rect(px)
                if rect is None:
                    raise RuntimeError(f"quadro vazio {name} {d} {fr}")
                x, y, w, h = rect
                if x <= 0 or y <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError(f"quadro encostado na borda {name} {d} {fr} {rect}")
                cels.append(px[y:y + h, x:x + w])
                rects.append([len(cels) - 1, x, y, w, h])
            info["direcoes"][str(d)] = rects
        manifest["clipes"][name] = info
        print(f"CLIP {name}: {len(frames)} quadros x 8, {info['duracao']} s, eventos {info['eventos']} ({time.time() - started:.0f}s)")
    # Empacotamento em prateleiras.
    width, cursor, shelf, places = 1024, [1, 1], 0, []
    for cel in cels:
        h, w = cel.shape[:2]
        if cursor[0] + w + 1 > width:
            cursor = [1, cursor[1] + shelf + 1]
            shelf = 0
        places.append(tuple(cursor))
        cursor[0] += w + 1
        shelf = max(shelf, h)
    height = cursor[1] + shelf + 1
    atlas = np.zeros((height, width, 4), np.float32)
    for cel, (x, y) in zip(cels, places):
        atlas[y:y + cel.shape[0], x:x + cel.shape[1]] = cel
    for info in manifest["clipes"].values():
        for d, rects in info["direcoes"].items():
            # [x_atlas, y_atlas, w, h, ox, oy]: ox/oy = canto do recorte relativo ao pivô dos pés.
            info["direcoes"][d] = [[places[i][0], places[i][1], w, h, x - R.PIVOT[0], y - R.PIVOT[1]]
                                   for i, x, y, w, h in rects]
    R.save_png(atlas, OUT_DIR / (ATLAS_NAME + ".png"))
    (OUT_DIR / (ATLAS_NAME + ".json")).write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    if CAPE_STATS:
        manifest["verificacao_capa"] = dict(CAPE_STATS)
        (OUT_DIR / (ATLAS_NAME + ".json")).write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
        (QA_DIR / "verificacao_capa_atlas.json").write_text(json.dumps(CAPE_STATS, indent=1), encoding="utf-8")
        print(f"CAPA_VERIFICADA {CAPE_STATS}")
    print(f"ATLAS_OK {len(cels)} quadros {width}x{height} em {time.time() - started:.0f}s")


def _sheet(rows, bg_rgb, zoom):
    width = max(r.shape[1] for r in rows)
    rows = [np.pad(r, ((0, 0), (0, width - r.shape[1]), (0, 0))) for r in rows]
    sheet = np.concatenate(rows, axis=0)
    bg = np.ones_like(sheet)
    bg[..., :3] = bg_rgb
    alpha = sheet[..., 3:4]
    comp = sheet * alpha + bg * (1 - alpha)
    comp[..., 3] = 1
    return comp.repeat(zoom, 0).repeat(zoom, 1)


DESIGN_DIR = "previa_3"
DESIGN_FIG = "classico"
OLD_DIRS = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]


def old_senu_row():
    """Senu atual do jogo (senu_shared_v6, repouso) reduzido à escala do jogo (0,26), pivô alinhado."""
    import bpy
    man = json.loads((ROOT / "assets/sprites/senu_shared_v6_manifest.json").read_text(encoding="utf-8"))
    img = bpy.data.images.load(str(ROOT / "assets/sprites/senu_shared_v6.png"))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    cells = []
    for name in OLD_DIRS:
        idx = man["clips"]["idle"]["directions"][name][0]
        x, y, cw, ch = man["frame_regions"][idx]
        frame = px[y:y + ch, x:x + cw].copy()
        frame[..., :3] *= frame[..., 3:4]
        k = 4  # média em blocos 4x4 e depois reamostragem para 0,26
        small = frame[: ch // k * k, : cw // k * k].reshape(ch // k, k, cw // k, k, 4).mean(axis=(1, 3))
        scale = 0.26 * k
        oh, ow = int(small.shape[0] * scale), int(small.shape[1] * scale)
        ys = (np.arange(oh) / scale).astype(int)
        xs = (np.arange(ow) / scale).astype(int)
        res = small[ys][:, xs]
        a = res[..., 3:4]
        res[..., :3] = np.where(a > 0, res[..., :3] / np.maximum(a, 1e-4), 0)
        res[..., 3] = (res[..., 3] > 0.5).astype(np.float32)
        cell = np.zeros((96, 88, 4), np.float32)
        px0 = int(round(44 - 192 * 0.26))
        py0 = int(round(68 - 280 * 0.26))
        ys0, xs0 = max(0, py0), max(0, px0)
        sub = res[ys0 - py0: ys0 - py0 + 96 - ys0, xs0 - px0: xs0 - px0 + 88 - xs0]
        cell[ys0:ys0 + sub.shape[0], xs0:xs0 + sub.shape[1]] = sub
        cells.append(cell)
    bpy.data.images.remove(img)
    return np.concatenate(cells, axis=1)


def design():
    """Folha de aprovação do figurino: v1 x Guerreiro do Nilo, 8 direções em guarda + poses de ação."""
    out = QA_DIR / "design" / DESIGN_DIR
    crop = (slice(28, 124), slice(24, 112))
    results = {}
    for fig in (None, DESIGN_FIG):
        scene, rig = R.reset_scene(fig)
        guard = [render_cel(scene, rig, C.CLIPS["repouso"], 0.0, d)[crop] for d in (2, 1, 0, 7, 6, 5, 4, 3)]
        acts = []
        for name, u, d, sw in (("golpe_1", 2.0, 1, (-25, 10, 0)), ("golpe_3", 1.0, 1, (20, 0, 0)),
                               ("corrida", 0.3, 0, (-35, 0, 0)), ("pesado", 2.0, 2, (-20, -25, 0)), ("esquiva", 0.42, 1, (30, 0, 0))):
            R.face(rig, d)
            pose_clip(scene, rig, C.CLIPS[name], u, sw if fig else (0, 0, 0))
            acts.append(R.pixel_pass(R.render_rgba(scene, SCRATCH))[crop])
        results[fig] = (np.concatenate(guard, axis=1), np.concatenate(acts, axis=1))
    stone = (0.47, 0.45, 0.39)
    new = results[DESIGN_FIG]
    old = old_senu_row()
    tag = "senu_classico"
    # Em cima: Senu atual do jogo. Embaixo: prévia 3 (3D renderizado).
    R.save_png(_sheet([old, new[0]], stone, 4), out / f"turnaround_antigo_x_{tag}.png")
    R.save_png(_sheet([results[None][1], new[1]], stone, 4), out / f"poses_v1_x_{tag}.png")
    pick = lambda row: np.concatenate([row[:, 88 * i:88 * (i + 1)] for i in (0, 1, 2, 4)], axis=1)
    R.save_png(_sheet([pick(old), pick(new[0])], stone, 6), out / f"ampliacao_antigo_x_{tag}.png")
    R.save_png(_sheet([old, new[0]], stone, 1), out / f"turnaround_antigo_x_{tag}_1x.png")


CAPE_SEQ = [("corrida", 2), ("parada", 1), ("golpe_1", 1), ("golpe_2", 1), ("golpe_3", 1), ("esquiva", 1), ("repouso", 1)]
CAPE_VIEWS = ((2, "frente"), (0, "lado"), (6, "costas"))


def _gif_rgb(img, bg):
    a = img[..., 3:4]
    rgb = img[..., :3] * a + np.array(bg)[None, None, :] * (1 - a)
    q = np.clip(np.round(rgb * 255), 0, 255).astype(np.uint8)
    return [[tuple(int(v) for v in px) for px in row] for row in q]


def cape_preview():
    """Prévia 4: capa em camada própria com molas assadas. Folhas, GIF e verificação de atravessamento."""
    sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    out = QA_DIR / "design" / "previa_4"
    out.mkdir(parents=True, exist_ok=True)
    crop = (slice(28, 124), slice(24, 112))
    stone = (0.47, 0.45, 0.39)
    scene, rig = R.reset_scene("capa")
    # Sequência contínua: a capa carrega o balanço de um movimento para o próximo.
    seq = []
    for name, reps in CAPE_SEQ:
        frames = [f for f in C.CLIPS[name]["frames"] if f[1] > 0]
        seq += [(name, f[0], f[1]) for f in frames] * reps
    import figurino_capa as FCap
    states = FCap.simular(seq, twist_of)
    report = {"quadros": len(seq), "vistas": {}, "erros": 0, "corrigidos": 0}
    panels = []
    for d, label in CAPE_VIEWS:
        cells, err, fix = [], 0, 0
        for (name, u, _), st in zip(seq, states):
            R.face(rig, d)
            pose_clip(scene, rig, C.CLIPS[name], u, ribbon_swing(st), st)
            img, stats = render_layers(scene, d, check=True)
            cells.append(img[crop])
            err += stats["erros"]
            fix += stats["corrigidos"]
        report["vistas"][label] = {"erros": err, "corrigidos": fix}
        report["erros"] += err
        report["corrigidos"] += fix
        panels.append(cells)
        print(f"VISTA {label}: erros={err} corrigidos={fix}")
    gif_frames = []
    for i in range(len(seq)):
        row = np.concatenate([panels[v][i] for v in range(len(CAPE_VIEWS))], axis=1)
        gif_frames.append(_gif_rgb(row.repeat(3, 0).repeat(3, 1), stone))
    delays = [max(2, round(t * 100 / 24)) for _, _, t in seq]
    G.write_gif(gif_frames, out / "capa_frente_lado_costas_3x.gif", delays)
    # Folha estática: 1 linha por vista, quadros-chave da sequência.
    keys = list(range(0, len(seq), max(1, len(seq) // 16)))[:16]
    rows = [np.concatenate([panels[v][i] for i in keys], axis=1) for v in range(len(CAPE_VIEWS))]
    R.save_png(_sheet(rows, stone, 3), out / "capa_quadros_chave.png")
    # Turnaround em guarda (8 direções) com o Senu atual do jogo em cima.
    guard = []
    for d in (2, 1, 0, 7, 6, 5, 4, 3):
        R.face(rig, d)
        pose_clip(scene, rig, C.CLIPS["repouso"], 0.0)
        guard.append(render_layers(scene, d)[0][crop])
    new = np.concatenate(guard, axis=1)
    old = old_senu_row()
    R.save_png(_sheet([old, new], stone, 4), out / "turnaround_antigo_x_previa_4.png")
    pick = lambda row: np.concatenate([row[:, 88 * i:88 * (i + 1)] for i in (0, 1, 2, 4)], axis=1)
    R.save_png(_sheet([pick(old), pick(new)], stone, 6), out / "ampliacao_antigo_x_previa_4.png")
    (out / "verificacao_capa.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"CAPA_OK quadros={len(seq)} erros={report['erros']} corrigidos={report['corrigidos']}")


def compare_cape_gif():
    """Capa atual (1 cadeia) x capa nova (3 cadeias): corrida, parada, esquiva e poder; diagonal frente-direita e costas."""
    sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    seq = []
    for name, reps in (("repouso", 1), ("partida", 1), ("corrida", 2), ("parada", 1), ("repouso", 1), ("esquiva", 1),
                       ("poder", 1), ("repouso", 1)):
        frames = [f for f in C.CLIPS[name]["frames"] if f[1] > 0]
        seq += [(name, f[0], f[1]) for f in frames] * reps
    crop = (slice(12, 128), slice(10, 126))
    panels = {}
    for fig in ("capa", "capa2"):
        scene, rig = R.reset_scene(fig)
        states = cape_mod().simular(seq, twist_of)
        for d in (1, 6):
            cells = []
            for (name, u, _), st in zip(seq, states):
                R.face(rig, d)
                pose_clip(scene, rig, C.CLIPS[name], u, ribbon_swing(st), st)
                cells.append(render_layers(scene, d)[0][crop])
            panels[(fig, d)] = cells
        print(f"COMPARA {fig} ok")
    stone = (0.47, 0.45, 0.39)
    order = [("capa", 1), ("capa2", 1), ("capa", 6), ("capa2", 6)]
    frames = []
    for i in range(len(seq)):
        row = np.concatenate([panels[k][i] for k in order], axis=1)
        frames.append(_gif_rgb(row.repeat(3, 0).repeat(3, 1), stone))
    delays = [max(2, round(t * 100 / 24)) for _, _, t in seq]
    out = QA_DIR / "design" / "previa_5"
    out.mkdir(parents=True, exist_ok=True)
    G.write_gif(frames, out / "capa_atual_x_nova_3x.gif", delays)
    keys = [i for i, (n, u, _) in enumerate(seq) if (n, round(u, 2)) in
            (("corrida", 0.3), ("corrida", 0.8), ("parada", 1.0), ("parada", 2.5), ("esquiva", 0.42), ("poder", 3.0), ("poder", 4.3))]
    keys = sorted(set(keys))[:8]
    rows = [np.concatenate([panels[k][i] for i in keys], axis=1) for k in order]
    R.save_png(_sheet(rows, stone, 3), out / "capa_atual_x_nova_quadros.png")
    print(f"COMPARA_OK {len(seq)} quadros")


def compare_cape3_gif():
    """Capa2 (atual) x capa3: repouso, andar e corrida, de costas (6) e na diagonal de costas (7)."""
    sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    import clips_extra as CE
    C.CLIPS = dict(C.CLIPS, andar=CE.COMUM["andar"])
    seq = []
    for name, reps in (("repouso", 2), ("andar", 3), ("corrida", 3), ("parada", 1), ("repouso", 1)):
        frames = [f for f in C.CLIPS[name]["frames"] if f[1] > 0]
        seq += [(name, f[0], f[1]) for f in frames] * reps
    used = {n: C.CLIPS[n] for n in ("repouso", "andar", "corrida", "parada")}
    crop = (slice(12, 128), slice(10, 126))
    dirs = (6, 7)
    panels = {}
    for fig in ("capa2", "capa3"):
        scene, rig = R.reset_scene(fig)
        preparar_capa(scene, rig, used)
        states = cape_mod().simular(seq, twist_of)
        for d in dirs:
            cells = []
            for (name, u, _), st in zip(seq, states):
                R.face(rig, d)
                pose_clip(scene, rig, C.CLIPS[name], u, ribbon_swing(st), st)
                cells.append(render_layers(scene, d)[0][crop])
            panels[(fig, d)] = cells
        print(f"COMPARA {fig} ok")
    stone = (0.47, 0.45, 0.39)
    order = [("capa2", 6), ("capa3", 6), ("capa2", 7), ("capa3", 7)]
    frames = []
    for i in range(len(seq)):
        row = np.concatenate([panels[k][i] for k in order], axis=1)
        frames.append(_gif_rgb(row.repeat(3, 0).repeat(3, 1), stone))
    delays = [max(2, round(t * 100 / 24)) for _, _, t in seq]
    out = ROOT / "qa/senu_campanha/capa_v3"
    out.mkdir(parents=True, exist_ok=True)
    G.write_gif(frames, out / "capa_atual_x_nova_costas_3x.gif", delays)
    picks = []
    for clip in ("repouso", "andar", "corrida"):
        idx = [i for i, (n, _, _) in enumerate(seq) if n == clip]
        picks += idx[:: max(1, len(idx) // 3)][:3]
    rows = [np.concatenate([panels[k][i] for i in picks], axis=1) for k in order]
    R.save_png(_sheet(rows, stone, 3), out / "capa_atual_x_nova_quadros.png")
    print(f"COMPARA3_OK {len(seq)} quadros")


def camadas_brutas(scene, direction=0):
    """Renders crus de corpo, capa, membros e tudo junto (profundidade real).

    De costas (capa na frente), "membros" são só braços/ombreiras/armas: uma perna que a capa alcança por trás
    fica sob a capa (de costas isso é natural); de frente/lado entram também pernas e pontas da faixa.
    """
    import figurino_capa as FCap
    import figurino_capa3 as F3
    raw = {}
    limbs = "bracos" if direction in FCap.CAPE_IN_FRONT else "membros"
    for layer in ("corpo", "capa", limbs, "tudo"):
        F3.set_layer(layer)
        raw["membros" if layer == limbs else layer] = R.render_rgba(scene, SCRATCH)
    F3.set_layer("tudo")
    return raw


def compor_real(scene, bolsa_embaixo=False):
    """Capa v4: quem está na frente vem da profundidade real, pixel a pixel, em qualquer direção.

    O contorno de 1 px entre capa e corpo (como nas capas anteriores) fica do lado de quem está atrás.
    """
    import figurino_capa4 as F4
    raw = {}
    for layer in ("corpo", "capa", "corpo_visivel") + (("capa_visivel",) if bolsa_embaixo else ()):
        F4.set_layer(layer)
        raw[layer] = R.render_rgba(scene, SCRATCH)
    if bolsa_embaixo:
        F4.set_layer("capa_visivel", sem_bolsa=True)
        sem = R.render_rgba(scene, SCRATCH)
        raw["corpo_visivel"][(sem[..., 3] >= 0.5) & (raw["capa_visivel"][..., 3] < 0.5)] = 0.0
        raw["capa_visivel"] = sem
    F4.set_layer("tudo")
    corpo, capa, vc = (raw[k][..., 3] >= 0.5 for k in ("corpo", "capa", "corpo_visivel"))
    vk = raw["capa_visivel"][..., 3] >= 0.5 if bolsa_embaixo else capa.copy()     # onde há capa e o corpo não aparece, é ela
    vk &= ~vc
    junto = np.where(vk[..., None], raw["capa"], raw["corpo"])
    junto[..., 3] = (vc | vk).astype(np.float32)
    out = R.pixel_pass(junto)
    gola = vc & (out[..., 1] > out[..., 0] * 1.2)      # a gola é da mesma cor da capa: sem risco entre as duas
    # frente = pixels visíveis de uma camada que tapam a outra; o anel cai na camada tapada
    for frente, atras, cheia in ((vc & ~gola, vk, capa), (vk, vc & ~gola, corpo)):
        anel = _grow(frente & cheia, atras) & atras & ~frente
        cor = np.zeros_like(out[..., :3])
        n = np.zeros(anel.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            m = np.roll(frente & cheia, (dy, dx), (0, 1))
            cor += np.roll(out[..., :3], (dy, dx), (0, 1)) * m[..., None]
            n += m
        borda = np.round((R.OUTLINE + cor / np.maximum(n, 1)[..., None] * 0.18) * 24) / 24
        out[anel, :3] = borda[anel]
    return out


def _grow(mask, limit):
    g = mask.copy()
    g[1:] |= mask[:-1]; g[:-1] |= mask[1:]; g[:, 1:] |= mask[:, :-1]; g[:, :-1] |= mask[:, 1:]
    return g & limit


def compor_profundidade(raw, direction):
    """Capa v3: a regra por direção (capa atrás do corpo de frente/lado, na frente de costas) vale para tronco e
    cabeça; para braços, pernas e armas manda a profundidade real do render conjunto.

    Devolve (imagem, estatísticas): 'revelados' = px de membro/capa trocados pela profundidade;
    'conflito_regra' = px de membro em que a regra antiga (só por direção) contradiz a profundidade real.
    """
    import figurino_capa as FCap
    body_raw, cape_raw, limbs_raw, both_raw = raw["corpo"], raw["capa"], raw["membros"], raw["tudo"]
    body, cape = R.pixel_pass(body_raw), R.pixel_pass(cape_raw)
    back_view = direction in FCap.CAPE_IN_FRONT
    top, bottom = (cape, body) if back_view else (body, cape)
    out = np.where(top[..., 3:4] > 0, top, bottom)
    ov = (body_raw[..., 3] >= 0.5) & (cape_raw[..., 3] >= 0.5)
    dc = np.abs(both_raw[..., :3] - cape_raw[..., :3]).sum(-1)
    db = np.abs(both_raw[..., :3] - body_raw[..., :3]).sum(-1)
    cape_front = ov & (dc < db) & (both_raw[..., 3] >= 0.5)
    limb = (limbs_raw[..., 3] >= 0.5) & (np.abs(limbs_raw[..., :3] - body_raw[..., :3]).sum(-1) < 0.03) & ov
    if back_view:
        rev = limb & ~cape_front
        rev = _grow(rev, body[..., 3] > 0)
        out[rev] = body[rev]
    else:
        rev = limb & cape_front
        rev = _grow(rev, cape[..., 3] > 0)
        out[rev] = cape[rev]
    conflito = int(np.count_nonzero(limb & (cape_front != back_view)))
    return out, {"revelados": int(np.count_nonzero(rev)), "conflito_regra": conflito}


SEQ_V3 = (("repouso", 1), ("andar", 2), ("partida", 1), ("corrida", 2), ("parada", 1), ("repouso", 1),
          ("golpe_1", 1), ("golpe_2", 1), ("golpe_3", 1), ("esquiva", 1), ("repouso", 1))
CROP_V3 = (slice(30, 106), slice(22, 114))


def comparar_capa_v3_parte(fig, out_path):
    """Uma metade da comparação (capa atual = capa2 ou nova = capa3): células das 8 direções + diagnóstico."""
    import clips_extra as CE
    import figurino_capa as FA
    import figurino_capa3 as F3
    C.CLIPS = dict(C.CLIPS, andar=CE.COMUM["andar"])
    FA.PRED.update(CE.PRED)
    seq = []
    for name, reps in SEQ_V3:
        frames = [f for f in C.CLIPS[name]["frames"] if f[1] > 0]
        seq += [(name, f[0], f[1]) for f in frames] * reps
    scene, rig = R.reset_scene(fig)
    preparar_capa(scene, rig, {n: C.CLIPS[n] for n, _ in SEQ_V3})
    states = cape_mod().simular(seq, twist_of)
    cells = np.zeros((8, len(seq), CROP_V3[0].stop - CROP_V3[0].start, CROP_V3[1].stop - CROP_V3[1].start, 4), np.float32)
    diag = {"quadros": len(seq), "por_clipe": {}}
    started = time.time()
    for i, ((name, u, _), st) in enumerate(zip(seq, states)):
        R.face(rig, 0)
        pose_clip(scene, rig, C.CLIPS[name], u, ribbon_swing(st), st)
        geo, depth = F3.penetracao(rig)
        rec = diag["por_clipe"].setdefault(name, {"atravessa_pernas": 0, "atravessa_bracos": 0, "profundidade_max_cm": 0.0,
                                                   "quadros_com_atravessamento": 0, "conflito_px": [0] * 8})
        rec["atravessa_pernas"] += geo["pernas"]
        rec["atravessa_bracos"] += geo["bracos"]
        rec["profundidade_max_cm"] = max(rec["profundidade_max_cm"], round(depth * 100, 1))
        rec["quadros_com_atravessamento"] += int(geo["pernas"] + geo["bracos"] > 0)
        for d in range(8):
            R.face(rig, d)
            raw = camadas_brutas(scene, d)
            img, stats = compor_profundidade(raw, d)
            if fig != "capa3":
                img = render_layers(scene, d)[0]        # imagem exatamente como no atlas atual
            rec["conflito_px"][d] += stats["conflito_regra"]
            cells[d, i] = img[CROP_V3]
        if i % 10 == 0:
            print(f"PARTE {fig} {i}/{len(seq)} ({time.time() - started:.0f}s)")
    np.save(str(out_path) + ".npy", cells)
    Path(str(out_path) + ".json").write_text(json.dumps({"seq": seq, "diag": diag}, ensure_ascii=False), encoding="utf-8")
    print(f"PARTE_OK {fig} {len(seq)} quadros")


def montar_capa_v3(tmp_dir, out_dir):
    """GIF atual x nova (8 direções lado a lado, atual em cima) + folha de quadros-chave + diagnóstico."""
    sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    tmp_dir, out_dir = Path(tmp_dir), Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    a = np.load(str(tmp_dir / "capa2.npy"))
    b = np.load(str(tmp_dir / "capa3.npy"))
    meta_a = json.loads((tmp_dir / "capa2.json").read_text(encoding="utf-8"))
    meta_b = json.loads((tmp_dir / "capa3.json").read_text(encoding="utf-8"))
    seq = meta_b["seq"]
    stone = (0.47, 0.45, 0.39)
    order = (2, 1, 0, 7, 6, 5, 4, 3)
    sep_v = np.zeros((a.shape[2], 2, 4), np.float32)
    sep_v[..., :3] = 0.30; sep_v[..., 3] = 1
    frames = []
    for i in range(len(seq)):
        rows = []
        for src in (a, b):
            cells = []
            for d in order:
                cells += [src[d, i], sep_v]
            rows.append(np.concatenate(cells, axis=1))
        sep_h = np.zeros((2, rows[0].shape[1], 4), np.float32)
        sep_h[..., :3] = 0.82; sep_h[..., 3] = 1
        frame = np.concatenate([rows[0], sep_h, rows[1]], axis=0)
        frames.append(_gif_rgb(frame.repeat(2, 0).repeat(2, 1), stone))
    delays = [max(2, round(t * 100 / 24)) for _, _, t in seq]
    G.write_gif(frames, out_dir / "capa_atual_x_nova_8_direcoes.gif", delays)
    # costas e diagonais de costas maiores (onde a capa aparece mais)
    big = []
    for i in range(len(seq)):
        rows = [np.concatenate([src[d, i] for d in (5, 6, 7, 0)], axis=1) for src in (a, b)]
        big.append(_gif_rgb(np.concatenate(rows, axis=0).repeat(3, 0).repeat(3, 1), stone))
    G.write_gif(big, out_dir / "capa_atual_x_nova_costas_lado_3x.gif", delays)
    picks = []
    for clip in ("repouso", "andar", "corrida", "golpe_2", "esquiva"):
        idx = [k for k, f in enumerate(seq) if f[0] == clip]
        picks += [idx[len(idx) // 4], idx[(3 * len(idx)) // 4]]
    rows = []
    for d in order:
        rows.append(np.concatenate([a[d, k] for k in picks], axis=1))
        rows.append(np.concatenate([b[d, k] for k in picks], axis=1))
    R.save_png(_sheet(rows, stone, 2), out_dir / "capa_atual_x_nova_quadros.png")
    rel = {"sequencia": [f"{n}" for n, _ in SEQ_V3], "ordem_colunas": list(order),
           "atual_capa2": meta_a["diag"], "nova_capa3": meta_b["diag"]}
    (out_dir / "diagnostico_capa.json").write_text(json.dumps(rel, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"MONTAR_OK {len(seq)} quadros")


def diagonal_gif():
    """Vista diagonal frente-direita (direção 1): parado, arrancando, correndo e parando, com o Senu atual ao lado."""
    sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    fig = sys.argv[sys.argv.index("--figurino") + 1] if "--figurino" in sys.argv else "capa"
    scene, rig = R.reset_scene(fig)
    FCap = cape_mod()
    seq = []
    for name, reps in (("repouso", 2), ("partida", 1), ("corrida", 3), ("parada", 1), ("repouso", 1)):
        frames = [f for f in C.CLIPS[name]["frames"] if f[1] > 0]
        seq += [(name, f[0], f[1]) for f in frames] * reps
    states = FCap.simular(seq, twist_of)
    crop = (slice(20, 124), slice(16, 120))
    cells = []
    for (name, u, _), st in zip(seq, states):
        R.face(rig, 1)
        pose_clip(scene, rig, C.CLIPS[name], u, ribbon_swing(st), st)
        cells.append(render_layers(scene, 1)[0][crop])
    stone = (0.47, 0.45, 0.39)
    frames = [_gif_rgb(c.repeat(4, 0).repeat(4, 1), stone) for c in cells]
    delays = [max(2, round(t * 100 / 24)) for _, _, t in seq]
    G.write_gif(frames, QA_DIR / "diagonal_frente_direita_4x.gif", delays)
    keys = [0, 6, len(seq) // 3, len(seq) // 2, 2 * len(seq) // 3, len(seq) - 4]
    R.save_png(_sheet([np.concatenate([cells[i] for i in keys], axis=1)], stone, 4), QA_DIR / "diagonal_frente_direita.png")
    print(f"DIAGONAL_OK {len(seq)} quadros")


def verify_all_cape():
    """Todas as animações x 8 direções: conta pixels da capa sobre o corpo fora da regra."""
    scene, rig = R.reset_scene("capa")
    import figurino_capa as FCap
    total = {"erros": 0, "corrigidos": 0, "quadros": 0}
    for name in C.ORDER:
        clip = C.CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        states = FCap.simular_clipe(name, clip, twist_of)
        for d in range(8):
            for fr, st in zip(frames, states):
                R.face(rig, d)
                pose_clip(scene, rig, clip, fr[0], ribbon_swing(st), st)
                stats = render_layers(scene, d, check=True)[1]
                total["erros"] += stats["erros"]
                total["corrigidos"] += stats["corrigidos"]
                total["quadros"] += 1
        print(f"VERIFICA {name}: {total}")
    (QA_DIR / "design" / "previa_4").mkdir(parents=True, exist_ok=True)
    (QA_DIR / "design" / "previa_4" / "verificacao_capa_todas.json").write_text(json.dumps(total, indent=1), encoding="utf-8")
    print(f"VERIFICA_CAPA_OK {total}")


def setup_lanca():
    """Senu com a Chave-Lança: clipes clips_lanca (mesmos nomes/tempos/eventos), atlas senu_3d2d_v1_lanca."""
    global LANCA, ATLAS_NAME
    sys.path.insert(0, str(ROOT / "tools/blender/personagens_3d2d"))
    import clips_lanca
    import figurino_capa as FA
    LANCA = True
    ATLAS_NAME = "senu_3d2d_v1_lanca"
    R.TILE, R.PIVOT = (224, 224), (112, 128)   # cabe a lança erguida e a estocada para baixo
    C.CLIPS = clips_lanca.CLIPS
    C.ORDER = clips_lanca.ORDER
    FA.ARM_PREFIXES = FA.ARM_PREFIXES + ("Chave_Lanca",)
    global QA_DIR
    QA_DIR = ROOT / "qa/senu_3d2d_v1/lanca"
    QA_DIR.mkdir(parents=True, exist_ok=True)


def equip_lanca(rig):
    import bpy
    import figurino_porteiro as FP
    for obj in list(bpy.data.objects):
        if obj.name.startswith("Weapon_Khopesh"):
            bpy.data.objects.remove(obj, do_unlink=True)
    FP._GLOW_NODES.clear()
    spear = FP._key_spear(rig)
    R._toon_materials({})   # materiais novos da Chave-Lança viram toon (o brilho fica de emissão)
    return spear


CONJUNTO = None


def setup_conjunto(name):
    """Clipes extras da campanha (clips_extra.py): troca CLIPS/ORDER e o nome do atlas antes de montar a cena."""
    global CONJUNTO, ATLAS_NAME, QA_DIR
    import clips_extra as CE
    import figurino_capa as FA
    # Conjuntos do totem (fase 2): mesma arma/figurino do conjunto-base, só o clipe tocar_totem.
    base = CE.TOTEM_BASE.get(name, name)
    CONJUNTO = base
    FA.PRED.update(CE.PRED)
    if base != "lanca_comum":
        R.TILE, R.PIVOT = (176, 176), (88, 112)   # cabe o corpo deitado (morte, mergulho) em qualquer direção
    if base == "lanca_comum":
        setup_lanca()
        sys.path.insert(0, str(ROOT / "tools/blender/personagens_3d2d"))
        import clips_lanca
        if name == base:
            C.CLIPS = CE.comuns(clips_lanca.GL, walk_src="spear_walk", extra={"grip": 0.30, "glow": 0.45})
            C.ORDER = list(CE.COMUM_ORDER)
        else:
            C.CLIPS = CE.toque(clips_lanca.GL, extra={"grip": 0.30, "glow": 0.45})
            C.ORDER = list(CE.TOTEM_ORDER)
    else:
        clips, order = CE.SETS[name]
        C.CLIPS, C.ORDER = clips, list(order)
    if base == "adagas":
        R.KEEP_WEAPONS = ("Weapon_Daggers_",)
        FA.ARM_PREFIXES = FA.ARM_PREFIXES + ("Weapon_Daggers",)
    ATLAS_NAME = "senu_3d2d_v1_" + name
    QA_DIR = ROOT / "qa/senu_3d2d_v1" / name
    QA_DIR.mkdir(parents=True, exist_ok=True)


def equip_conjunto(rig):
    import bpy
    if CONJUNTO in ("adagas", "mar"):
        for obj in list(bpy.data.objects):
            if obj.name.startswith("Weapon_Khopesh"):
                bpy.data.objects.remove(obj, do_unlink=True)
    if CONJUNTO == "lanca_comum":
        equip_lanca(rig)


def ligar_golpes(rig, argv):
    """--golpes: golpes dos presets CC0 (golpes_presets.py), os que estão no jogo desde 21/12/2026."""
    if "--golpes" in argv and CONJUNTO in (None, "adagas"):
        import golpes_presets
        golpes_presets.ligar(C, rig, "lanca" if LANCA else CONJUNTO or "espada")
        R._toon_materials({})


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--paleta" in argv and argv[argv.index("--paleta") + 1] == "v2":
        import figurino_classico as FCl
        FCl.paleta_v2()      # roupas mais escuras e terrosas (combina com moradores/inimigos 3D+2D)
    if "--skin" in argv:
        global SKIN
        import skins
        SKIN = argv[argv.index("--skin") + 1]
        skins.vestir(sys.modules[__name__], SKIN)
    if "--conjunto" in argv:
        setup_conjunto(argv[argv.index("--conjunto") + 1])
    SCRATCH.parent.mkdir(parents=True, exist_ok=True)
    if "--capa" in argv:
        cape_preview()
        return
    if "--comparar-capa" in argv:
        compare_cape_gif()
        return
    if "--comparar-capa3" in argv:
        compare_cape3_gif()
        return
    if "--comparar-capa-v3" in argv:
        comparar_capa_v3_parte(argv[argv.index("--comparar-capa-v3") + 1], ROOT / "tmp/capa_v3" / argv[argv.index("--comparar-capa-v3") + 1])
        return
    if "--remo" in argv:
        import remo_3d2d
        dirs = [int(v) for v in argv[argv.index("--dirs") + 1].split(",")] if "--dirs" in argv else None
        remo_3d2d.build(sys.modules[__name__], dirs, preview="--previa" in argv, rapido="--rapido" in argv)
        return
    if "--passos" in argv:
        import passos_3d2d
        passos_3d2d.build(sys.modules[__name__], argv[argv.index("--passos") + 1], argv[argv.index("--figurino") + 1],
                          previa="--previa" in argv, cycles="--rapido" in argv)
        return
    if "--montar-capa-v3" in argv:
        montar_capa_v3(ROOT / "tmp/capa_v3", ROOT / "qa/senu_campanha/capa_v3")
        return
    if "--diagonal" in argv:
        diagonal_gif()
        return
    if "--smears" in argv:
        _, rig = R.reset_scene(argv[argv.index("--figurino") + 1] if "--figurino" in argv else "capa")
        ligar_golpes(rig, argv)
        import smear_lamina
        smear_lamina.build(R, C, pose_clip, OUT_DIR / "efeitos")
        return
    if "--debug" in argv:
        # --debug repouso:0:1,corrida:0.3:1  -> tmp/senu_debug.png (6x), linha de baixo = só a capa
        if "--lanca" in argv:
            setup_lanca()
        scene, rig = R.reset_scene(argv[argv.index("--figurino") + 1] if "--figurino" in argv else "capa")
        if "--lanca" in argv:
            equip_lanca(rig)
        if CONJUNTO:
            equip_conjunto(rig)
        top, bottom = [], []
        for spec in argv[argv.index("--debug") + 1].split(","):
            name, u, d = spec.split(":")
            img = render_cel(scene, rig, C.CLIPS[name], float(u), int(d))
            top.append(img[16:124, 16:120])
            if R.FIGURINO in ("capa",):
                import figurino_capa as FCap
                FCap.set_layer("capa")
                bottom.append(R.pixel_pass(R.render_rgba(scene, SCRATCH))[16:124, 16:120])
                FCap.set_layer("tudo")
        rows = [np.concatenate(top, axis=1)] + ([np.concatenate(bottom, axis=1)] if bottom else [])
        R.save_png(_sheet(rows, (0.60, 0.56, 0.48), 5), ROOT / "tmp/senu_debug.png")
        if "--cel-png" in argv:
            # Cada célula com alfa, no tamanho real do jogo (comparações de paleta).
            out = Path(argv[argv.index("--cel-png") + 1])
            out.mkdir(parents=True, exist_ok=True)
            for spec, img in zip(argv[argv.index("--debug") + 1].split(","), top):
                R.save_png(img, out / (spec.replace(":", "_") + ".png"))
        print("DEBUG_OK")
        return
    if "--verificar-capa" in argv:
        verify_all_cape()
        return
    if "--design" in argv:
        SCRATCH.parent.mkdir(parents=True, exist_ok=True)
        design()
        print("DESIGN_OK")
        return
    fig = argv[argv.index("--figurino") + 1] if "--figurino" in argv else None
    if "--lanca" in argv:
        setup_lanca()
        scene, rig = R.reset_scene(fig or "capa2")
        equip_lanca(rig)
        ligar_golpes(rig, argv)
        if "--rapido" in argv:
            import passos_3d2d
            passos_3d2d.rapido(scene)
        build_all(scene, rig)
        if SKIN:
            return   # o rastro da lança é um só, não muda com a roupa
        import efeitos_porteiro as EP
        EP.build_senu_trails(sys.modules[__name__], scene, rig)
        return
    scene, rig = R.reset_scene(fig)
    if CONJUNTO:
        equip_conjunto(rig)
    ligar_golpes(rig, argv)
    if "--rapido" in argv:
        import passos_3d2d
        passos_3d2d.rapido(scene)      # Cycles, para máquina sem placa de vídeo
    if "--preview" in argv:
        names = argv[argv.index("--preview") + 1].split(",")
        dirs = [int(v) for v in argv[argv.index("--dirs") + 1].split(",")] if "--dirs" in argv else [0, 1, 2]
        preview(scene, rig, names, dirs)
        print("PREVIEW_OK")
    else:
        build_all(scene, rig)


if __name__ == "__main__":
    main()
