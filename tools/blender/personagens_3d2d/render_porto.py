"""Inimigos comuns do porto 3D+2D (guarda, corredor, lanceiro, guardião) no pipeline do Senu/Porteiro.

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/render_porto.py -- --debug guard:idle:0:1,...
  ... -- --previa   turnaround antigo × novo e GIF curto dos 4 (qa/personagens_3d2d/porto/)
Não altera o atlas do jogo (port_enemies_v12) nem a campanha.
"""
import importlib
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SENU = HERE.parent / "senu_3d2d_v1"
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(SENU))
sys.path.insert(2, str(HERE.parents[2] / "tools/senu_3d2d_v1"))

import numpy as np  # noqa: E402

import pose_ops as P  # noqa: E402
import senu_rig as R  # noqa: E402
import figurino_porto as F  # noqa: E402
import clips_porto as C  # noqa: E402

for mod in (R, P, F, C):
    importlib.reload(mod)

ROOT = R.ROOT
QA = ROOT / "qa/personagens_3d2d/porto"
SCRATCH = ROOT / f"tmp/porto_3d2d_render_{__import__('os').getpid()}.png"   # um por processo (renders em paralelo)
R.TILE = (224, 224)
R.PIVOT = (112, 140)
NUMERIC = ("narrow", "yaw", "drop", "fwd", "side", "hip_twist", "pitch", "twist", "roll", "stretch", "head_level", "glow", "flip", "mostra")
STONE = (0.47, 0.45, 0.39)
KINDS = ["guard", "runner", "lancer", "keeper"]
NAMES = {"guard": "Guarda", "runner": "Corredor", "lancer": "Lanceiro", "keeper": "Guardião"}
STATS = {}
CLIPS = {}
EXTRAS = "--extras" in sys.argv      # moradores: só as poses extras (carga, curvar, pescar, alaúde) -> <nome>_extra.png/.json


VIDA = "--vida" in sys.argv          # moradores: sentar, acenar, trabalhar, martelar (clips_vida.py) -> <nome>_vida.png/.json
VIDA_ORDER = []


def ease(kind, f):
    return f * f if kind == "in" else 1 - (1 - f) ** 2 if kind == "out" else f * f * (3 - 2 * f) if kind == "io" else f


def keyed(clip, u):
    keys = clip["keys"]
    i = min(int(math.floor(u)), len(keys) - 1)
    f = u - i
    a, b = keys[i], keys[min(i + 1, len(keys) - 1)]
    e = ease(a.get("ease", "io"), f) if b is not a else 0.0
    off = {n: a.get(n, 0.0) + (b.get(n, 0.0) - a.get(n, 0.0)) * e for n in NUMERIC}
    names = set(a["bones"]) | set(b["bones"])
    off["bones"] = {n: a["bones"].get(n, 0.0) + (b["bones"].get(n, 0.0) - a["bones"].get(n, 0.0)) * e for n in names}
    off["lift"] = {s: tuple(a.get("lift", {}).get(s, (0, 0, 0))[j] + (b.get("lift", {}).get(s, (0, 0, 0))[j]
                                                                         - a.get("lift", {}).get(s, (0, 0, 0))[j]) * e for j in range(3))
                   for s in ("l", "r")}
    ga, gb = a.get("grip"), b.get("grip")
    off["grip"] = (ga + (gb - ga) * e) if ga is not None and gb is not None else None
    return a, b, e, off


def pose_clip(scene, rig, clip, u, cape=None):
    a, b, e, off = keyed(clip, u)
    if a["src"][0] == b["src"][0]:
        src = R.sample_clip(scene, rig, a["src"][0], a["src"][1] + (b["src"][1] - a["src"][1]) * e)
    else:
        src = R.blend(R.sample_clip(scene, rig, *a["src"]), R.sample_clip(scene, rig, *b["src"]), e)
    R.apply_pose(rig, src)
    P.update()
    P.apply_offsets(rig, off)
    if off.get("mostra"):
        import golpes_presets
        golpes_presets.mostrar_arma(rig, off["mostra"])
    F.pose(rig, off.get("glow", 0.5), off["grip"], off.get("narrow", 0.0), off.get("flip", 0.0))
    F.pose_cape(rig, cape)


def render_layers(scene, direction):
    if not F.has_cape():
        STATS["quadros"] = STATS.get("quadros", 0) + 1
        return R.pixel_pass(R.render_rgba(scene, SCRATCH))
    F.set_layer("corpo")
    body_raw = R.render_rgba(scene, SCRATCH)
    F.set_layer("capa")
    cape_raw = R.render_rgba(scene, SCRATCH)
    body, cape = R.pixel_pass(body_raw), R.pixel_pass(cape_raw)
    front = direction in F.CAPE_IN_FRONT
    top, bottom = (cape, body) if front else (body, cape)
    out = np.where(top[..., 3:4] > 0, top, bottom)
    if front and cape[..., 3].any():
        F.set_layer("bracos")
        arms_raw = R.render_rgba(scene, SCRATCH)
        F.set_layer("tudo")
        both_raw = R.render_rgba(scene, SCRATCH)
        aa = arms_raw[..., 3] >= 0.5
        same_body = np.abs(body_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03
        same_both = np.abs(both_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03
        arm_px = aa & same_body & same_both & (body[..., 3] > 0) & (cape[..., 3] > 0)
        grow = arm_px.copy()
        grow[1:] |= arm_px[:-1]; grow[:-1] |= arm_px[1:]; grow[:, 1:] |= arm_px[:, :-1]; grow[:, :-1] |= arm_px[:, 1:]
        arm_px = grow & (body[..., 3] > 0)
        out[arm_px] = body[arm_px]
        STATS["bracos"] = STATS.get("bracos", 0) + int(np.count_nonzero(arm_px))
    F.set_layer("tudo")
    guard = top[..., 3] > 0
    if front:
        guard &= ~((body[..., 3] > 0) & np.all(np.abs(out - body) < 1e-6, axis=-1))
    STATS["erros"] = STATS.get("erros", 0) + int(np.count_nonzero(guard & np.any(np.abs(out - top) > 1e-6, axis=-1)))
    STATS["quadros"] = STATS.get("quadros", 0) + 1
    return out


def render_cel(scene, rig, clip, u, direction, cape=None):
    R.face(rig, direction)
    pose_clip(scene, rig, clip, u, cape)
    return render_layers(scene, direction)


import figurino_morador as FM  # noqa: E402
import clips_morador as CM  # noqa: E402
FPORTO, CPORTO = F, C


def setup(kind):
    """Inimigo do porto (guard/runner/lancer/keeper) ou morador/NPC (figurino_morador.PEOPLE)."""
    global CLIPS, F, C
    if kind in FM.PEOPLE:
        F, C = FM, CM
        FM.WHO = kind
        R.KEEP_WEAPONS = ("__nenhuma__",)
        person = FM.PEOPLE[kind]
        CLIPS = CM.clips(person.get("prop"))
        CLIPS.update(CM.extra_clips(person.get("prop"), person.get("fish", False), person.get("oud", False)))
        cena = R.reset_scene("morador")
        if VIDA:
            import clips_vida
            VIDA_ORDER[:] = clips_vida.ligar(CM, cena[1], kind, person.get("prop"), CLIPS)
        return cena
    F, C = FPORTO, CPORTO
    F.KIND = kind
    R.KEEP_WEAPONS = ("Weapon_Daggers_",) if kind == "runner" else ("__nenhuma__",)
    CLIPS = C.clips(kind)
    cena = R.reset_scene("porto")
    if "--golpes" in sys.argv:      # golpes, danos e repouso extra dos presets CC0 (no jogo desde 21/12/2026)
        import golpes_porto
        golpes_porto.ligar(C, cena[1], kind, CLIPS)
    return cena


def order():
    if VIDA and C is CM:
        return VIDA_ORDER
    if EXTRAS and C is CM:
        return [n for n in CM.EXTRA_ORDER if n in CLIPS]
    return C.ORDER


def twist_of(name, u):
    off = keyed(CLIPS[name], u)[3]
    return off.get("twist", 0.0) + off.get("yaw", 0.0)


def cape_states():
    if not F.has_cape():
        return {}
    import figurino_capa as FA
    import figurino_capa2 as F2
    FA._speed = C.cape_speed
    F2._inflate = C.cape_inflate
    F2.PRED = FA.PRED = C.PRED
    states, _ = F2.simular_todos({n: CLIPS[n] for n in order()}, twist_of)
    return states


def comp(px, bg=STONE):
    a = px[..., 3:4]
    out = px.copy()
    out[..., :3] = px[..., :3] * a + np.array(bg)[None, None, :] * (1 - a)
    out[..., 3] = 1
    return out


TOWN_ROWS = ["estivador", "carregador", "peixeira", "mercador", "marinheiro", "remador", "escriba", "peregrina", "velho",
             "aguadeira", "padeira", "caravaneiro"]
EXTRA_ROWS = ["sacerdote", "alquimista", "sentinela", "mercadora"]
NAMED_FRAMES = {"hori": 3, "sabu": 7, "merit": 11, "nakht": 15, "adiam": 19, "tarek": 23}


def _place(src, sx, sy):
    """Recoloca um quadro antigo com pés em (sx, sy) na célula nova (pés em PIVOT)."""
    cel = np.zeros((R.TILE[1], R.TILE[0], 4), np.float32)
    h, w = src.shape[:2]
    ox, oy = R.PIVOT[0] - sx, R.PIVOT[1] - sy
    x0, y0, x1, y1 = max(ox, 0), max(oy, 0), min(ox + w, R.TILE[0]), min(oy + h, R.TILE[1])
    cel[y0:y1, x0:x1] = src[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    return cel


def old_npc(kind, pose=0, flip=False):
    from sprite_antigo import _atlas
    if kind in TOWN_ROWS or kind in EXTRA_ROWS:
        sheet = "townsfolk_v3.png" if kind in TOWN_ROWS else "townsfolk_v3_extra.png"
        r = (TOWN_ROWS if kind in TOWN_ROWS else EXTRA_ROWS).index(kind)
        src = _atlas(ROOT / "assets/world" / sheet)[r * 64:(r + 1) * 64, pose * 64:(pose + 1) * 64]
        return _place(src[:, ::-1] if flip else src, 32, 58)
    sheet, f = ("ankhet_v3.png", 0) if kind == "ankhet" else ("interiors_v4.png", NAMED_FRAMES[kind])
    r, c = divmod(f, 8)
    src = _atlas(ROOT / "assets/world" / sheet)[r * 144:(r + 1) * 144, c * 128:(c + 1) * 128]
    return _place(src[:, ::-1] if flip else src, 64, 112)


def old_frame(kind, pose=0, flip=False):
    """Quadro do atlas antigo (128², pés em 64,112) recolocado na célula nova (pés em PIVOT)."""
    from sprite_antigo import _atlas
    if kind in FM.PEOPLE:
        return old_npc(kind, pose, flip)
    px = _atlas(ROOT / "assets/sprites/port_enemies_v12.png")
    row = KINDS.index(kind)
    src = px[row * 128:(row + 1) * 128, pose * 128:(pose + 1) * 128]
    if flip:
        src = src[:, ::-1]
    cel = np.zeros((R.TILE[1], R.TILE[0], 4), np.float32)
    ox, oy = R.PIVOT[0] - 64, R.PIVOT[1] - 112
    cel[oy:oy + 128, ox:ox + 128] = src
    return cel


def debug(spec):
    cells, current = [], None
    for item in spec.split(","):
        kind, clip, u, d = item.split(":")
        if kind != current:
            scene, rig = setup(kind)
            current = kind
        cells.append(old_frame(kind))
        if clip not in CLIPS:      # "acao@tempo": testa uma pose-fonte do glb com os ajustes da guarda do tipo
            src, at = clip.split("@")
            base = CM.STAND if kind in FM.PEOPLE else CPORTO.BASE[kind]
            test = {"keys": [CM.K(base, src=(src, float(at)))], "frames": []}
            cells.append(render_cel(scene, rig, test, 0.0, int(d)))
            continue
        cells.append(render_cel(scene, rig, CLIPS[clip], float(u), int(d)))
    per = 8
    rows = [np.concatenate([c[68:158, 67:157] for c in cells[i:i + per]], axis=1) for i in range(0, len(cells), per)]
    rows[-1] = np.pad(rows[-1], ((0, 0), (0, rows[0].shape[1] - rows[-1].shape[1]), (0, 0)))
    sheet = comp(np.concatenate(rows, axis=0))
    if "--zoom" in sys.argv:
        rows = [np.concatenate([c[85:145, 92:132] for c in cells], axis=1)]
        sheet = comp(rows[0])
    z = 10 if "--zoom" in sys.argv else 4
    R.save_png(sheet.repeat(z, 0).repeat(z, 1), ROOT / "tmp/porto_debug.png")
    print("DEBUG_OK", [R.used_rect(c) for c in cells])


def timeline(scene, rig, names, d, states):
    """Quadros (imagem, ticks) de uma sequência de clipes numa direção."""
    out = []
    for name in names:
        clip = CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        st = states.get(name, [None] * len(frames))
        reps = 2 if name in ("idle", "walk") else 1
        for _ in range(reps):
            for fr, cs in zip(frames, st):
                out.append((render_cel(scene, rig, clip, fr[0], d, cs), fr[1]))
    return out


def previa():
    import montar_gif as G
    QA.mkdir(parents=True, exist_ok=True)
    rows, seqs = [], {}
    for kind in KINDS:
        scene, rig = setup(kind)
        states = cape_states()
        turn = [old_frame(kind, 0), old_frame(kind, 0, flip=True)]
        turn += [render_cel(scene, rig, CLIPS["idle"], 0.0, d, (states.get("idle") or [None])[0]) for d in range(8)]
        rows.append(np.concatenate([c[38:168, 42:182] for c in turn], axis=1))
        seq = timeline(scene, rig, ["idle", "walk", "attack", "hurt", "death"], 1, states)
        seq += timeline(scene, rig, ["attack"], 7, states)
        seqs[kind] = seq
        print("PREVIA", kind, len(seq), dict(STATS), flush=True)
    sheet = comp(np.concatenate(rows, axis=0))
    R.save_png(sheet.repeat(3, 0).repeat(3, 1), QA / "turnaround_antigo_x_novo_3x.png")
    # GIF: os 4 lado a lado a 12 qps (cada quadro = 2 ticks de 24 qps), 2×
    ticks = {k: [img for img, t in s for _ in range(t)] for k, s in seqs.items()}
    n = max(len(v) for v in ticks.values())
    frames = []
    for i in range(0, n, 2):
        cells = [ticks[k][min(i, len(ticks[k]) - 1)][44:164, 52:172] for k in KINDS]
        img = comp(np.concatenate(cells, axis=1))
        q = np.clip(np.round(img[..., :3] * 255), 0, 255).astype(np.uint8).repeat(2, 0).repeat(2, 1)
        frames.append([[tuple(int(v) for v in p) for p in row] for row in q])
    G.write_gif(frames, QA / "inimigos_previa_2x.gif", [8] * len(frames))
    print("PREVIA_OK", len(frames), dict(STATS))


OUT_DIR = ROOT / "assets/sprites/porto_3d2d_v1"


def build_kind(kind):
    """Atlas + manifesto de um tipo (mesmo formato do Senu/Porteiro: clipes/ticks/eventos/direcoes)."""
    import json
    import time
    STATS.clear()
    scene, rig = setup(kind)
    states = cape_states()
    started = time.time()
    cels = []
    manifest = {"versao": "porto_3d2d_v1", "tipo": kind, "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT),
                "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
                "fonte": "rig v12 + tools/blender/personagens_3d2d/figurino_porto.py, clips_porto.py", "clipes": {}}
    if kind in FM.PEOPLE:
        manifest["versao"] = "moradores_3d2d_v1"
        manifest["fonte"] = "rig v12 + tools/blender/personagens_3d2d/figurino_morador.py, clips_morador.py"
        manifest["figurino"] = {k: v for k, v in FM.PEOPLE[kind].items() if k in ("head", "prop", "female")}
    else:
        manifest["jogo"] = {"preparacao": C.WINDUP[kind], "golpe": C.STRIKES[kind], "recuperacao": C.RECOVERS[kind], "atordoamento": C.STAGGER}
    for name in order():
        clip = CLIPS[name]
        frames = [f for f in clip["frames"] if f[1] > 0]
        info = {"loop": clip["loop"], "ticks": [f[1] for f in frames], "eventos": {}, "direcoes": {}}
        elapsed = 0
        for fr in frames:
            for tag in fr[2:]:
                info["eventos"].setdefault(tag, round(elapsed / 24.0, 4))
            elapsed += fr[1]
        info["duracao"] = round(elapsed / 24.0, 4)
        info["eventos"].setdefault("fim", info["duracao"])
        st = states.get(name, [None] * len(frames))
        for d in range(8):
            rects = []
            for fr, cs in zip(frames, st):
                px = render_cel(scene, rig, clip, fr[0], d, cs)
                rect = R.used_rect(px)
                if rect is None:
                    raise RuntimeError(f"quadro vazio {kind} {name} {d} {fr}")
                x, y, w, h = rect
                if x <= 0 or y <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError(f"quadro encostado na borda {kind} {name} {d} {fr} {rect}")
                cels.append(px[y:y + h, x:x + w])
                rects.append([len(cels) - 1, x, y, w, h])
            info["direcoes"][str(d)] = rects
        manifest["clipes"][name] = info
        print(f"CLIP {kind}/{name}: {len(frames)} x 8, {info['duracao']} s, {info['eventos']} ({time.time() - started:.0f}s)", flush=True)
    width, cursor, shelf, places = 2048, [1, 1], 0, []
    for cel in cels:
        h, w = cel.shape[:2]
        if cursor[0] + w + 1 > width:
            cursor, shelf = [1, cursor[1] + shelf + 1], 0
        places.append(tuple(cursor))
        cursor[0] += w + 1
        shelf = max(shelf, h)
    height = cursor[1] + shelf + 1
    atlas = np.zeros((height, width, 4), np.float32)
    for cel, (x, y) in zip(cels, places):
        atlas[y:y + cel.shape[0], x:x + cel.shape[1]] = cel
    for info in manifest["clipes"].values():
        for d, rects in info["direcoes"].items():
            info["direcoes"][d] = [[places[i][0], places[i][1], w, h, x - R.PIVOT[0], y - R.PIVOT[1]] for i, x, y, w, h in rects]
    manifest["verificacao_manto"] = dict(STATS)
    out = ROOT / "assets/sprites/moradores_3d2d_v1" if kind in FM.PEOPLE else OUT_DIR
    out.mkdir(parents=True, exist_ok=True)
    stem = kind + ("_vida" if VIDA else "_extra" if EXTRAS else "") if kind in FM.PEOPLE else kind
    R.save_png(atlas, out / f"{stem}.png")
    (out / f"{stem}.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"MANTO_VERIFICADO {kind} {STATS}")
    print(f"ATLAS_OK {kind} {len(cels)} quadros {width}x{height} em {time.time() - started:.0f}s", flush=True)


def previa_moradores():
    """Turnaround antigo × novo de todos os moradores/NPCs e GIF curto (andar + conversa) de 8 deles."""
    import montar_gif as G
    out_dir = ROOT / "qa/personagens_3d2d/moradores"
    out_dir.mkdir(parents=True, exist_ok=True)
    rows, seqs = [], {}
    gif_people = ["estivador", "peixeira", "escriba", "velho", "padeira", "sentinela", "hori", "ankhet"]
    for who in FM.PEOPLE:
        scene, rig = setup(who)
        states = cape_states()
        turn = [old_frame(who, 0), old_frame(who, 0, flip=True)]
        turn += [render_cel(scene, rig, CLIPS["idle"], 0.0, d, (states.get("idle") or [None])[0]) for d in range(8)]
        rows.append(np.concatenate([c[70:160, 62:162] for c in turn], axis=1))
        if who in gif_people:
            seqs[who] = timeline(scene, rig, ["idle", "walk"], 1, states) + timeline(scene, rig, ["talk"], 3, states)
        print("MORADOR", who, dict(STATS), flush=True)
    half = (len(rows) + 1) // 2
    left, right = rows[:half], rows[half:]
    right += [np.zeros_like(rows[0])] * (len(left) - len(right))
    sheet = comp(np.concatenate([np.concatenate(left, 0), np.concatenate(right, 0)], axis=1))
    R.save_png(sheet.repeat(2, 0).repeat(2, 1), out_dir / "turnaround_antigo_x_novo_2x.png")
    ticks = {k: [img for img, t in s for _ in range(t)] for k, s in seqs.items()}
    n = max(len(v) for v in ticks.values())
    frames = []
    for i in range(0, n, 2):
        cells = [ticks[k][min(i, len(ticks[k]) - 1)][80:160, 82:142] for k in gif_people]
        img = comp(np.concatenate(cells, axis=1))
        q = np.clip(np.round(img[..., :3] * 255), 0, 255).astype(np.uint8).repeat(3, 0).repeat(3, 1)
        frames.append([[tuple(int(v) for v in p) for p in row] for row in q])
    G.write_gif(frames, out_dir / "moradores_previa_3x.gif", [8] * len(frames))
    print("PREVIA_MORADORES_OK", len(frames), dict(STATS))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    R.ROOT.joinpath("tmp").mkdir(exist_ok=True)
    if "--debug" in argv:
        debug(argv[argv.index("--debug") + 1])
    elif "--atlas" in argv:
        for kind in (argv[argv.index("--atlas") + 1].split(",") if len(argv) > argv.index("--atlas") + 1 else KINDS):
            build_kind(kind)
    elif "--previa-moradores" in argv:
        previa_moradores()
    elif "--previa" in argv:
        previa()


main()
