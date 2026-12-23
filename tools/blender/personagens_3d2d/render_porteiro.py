"""Porteiro Sem Nome 3D+2D: renderiza o chefe no mesmo pipeline do Senu 3D+2D v1 (laboratório isolado).

Uso (na raiz do projeto):
  D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/render_porteiro.py -- --debug spear_idle:0:1,...
  ... -- --previa      (turnaround antigo × novo, folha dos golpes e GIFs em qa/personagens_3d2d/porteiro/)
Não altera o atlas do jogo (porteiro_live_v9) nem a campanha.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SENU = HERE.parent / "senu_3d2d_v1"
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(SENU))
import importlib  # noqa: E402

import numpy as np  # noqa: E402

import pose_ops as P  # noqa: E402
import senu_rig as R  # noqa: E402
import figurino_porteiro as F  # noqa: E402
import clips_porteiro as C  # noqa: E402

for mod in (R, P, F, C):
    importlib.reload(mod)

ROOT = R.ROOT
QA = ROOT / "qa/personagens_3d2d/porteiro"
SCRATCH = ROOT / "tmp/porteiro_3d2d_render.png"
# Célula 256² (pés em 128,160): cabe a Chave-Lança erguida e a estocada para baixo.
R.TILE = (256, 256)
R.PIVOT = (128, 160)
NUMERIC = ("narrow", "yaw", "drop", "fwd", "side", "hip_twist", "pitch", "twist", "roll", "stretch", "head_level",
           "glow", "mostra")
STONE = (0.47, 0.45, 0.39)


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
    ga, gb = a.get("grip"), b.get("grip")
    off["has_grip"] = ga is not None and gb is not None
    off["grip"] = (ga + (gb - ga) * e) if off["has_grip"] else None
    return a, b, e, off


def pose_src(scene, rig, a, b, e):
    if a["src"][0] == b["src"][0]:
        t = a["src"][1] + (b["src"][1] - a["src"][1]) * e
        return R.sample_clip(scene, rig, a["src"][0], t)
    return R.blend(R.sample_clip(scene, rig, *a["src"]), R.sample_clip(scene, rig, *b["src"]), e)


def pose_clip(scene, rig, clip, u, cape=None):
    a, b, e, off = keyed(clip, u)
    R.apply_pose(rig, pose_src(scene, rig, a, b, e))
    P.update()
    P.apply_offsets(rig, off)
    if off.get("mostra"):
        import golpes_presets
        golpes_presets.mostrar_arma(rig, off["mostra"])
    F.pose(rig, off.get("glow", 0.5), off["grip"] if off["has_grip"] else None, off.get("narrow", 0.0))
    F.pose_cape(rig, cape)


STATS = {}


def render_layers(scene, direction):
    """Capa em camada própria (igual ao Senu): atrás do corpo nas vistas de frente/lado; nas de costas
    fica na frente, menos braços/Chave-Lança que estejam de fato na frente dela."""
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


def setup():
    scene, rig = R.reset_scene("porteiro")
    if "--golpes" in sys.argv:      # dois golpes dos presets CC0 (no jogo desde 21/12/2026)
        import golpes_porteiro
        golpes_porteiro.ligar(C, rig)
    return scene, rig


def _comp(px, bg=STONE):
    a = px[..., 3:4]
    out = px.copy()
    out[..., :3] = px[..., :3] * a + np.array(bg)[None, None, :] * (1 - a)
    out[..., 3] = 1
    return out


def debug(spec):
    scene, rig = setup()
    cells = []
    for item in spec.split(","):
        src, t, d = item.split(":")
        if src in C.CLIPS:
            img = render_cel(scene, rig, C.CLIPS[src], float(t), int(d))
        else:
            clip = {"keys": [C.K(src=(src, float(t)), drop=-0.07, narrow=0.3, pitch=-14)], "frames": []}
            img = render_cel(scene, rig, clip, 0.0, int(d))
        cells.append(img)
    sys.path.insert(0, str(HERE))
    from sprite_antigo import Antigo
    old = Antigo("assets/sprites/porteiro_live_v9_manifest.json", "assets/sprites/porteiro_live_v9.png")
    cells.insert(0, old.frame("idle", "down_right", 0, R.TILE, R.PIVOT))
    crop = (slice(50, 180), slice(30, 162)) if "--zoom" not in sys.argv else (slice(96, 146), slice(66, 126))
    sheet = _comp(np.concatenate([c[crop] for c in cells], axis=1))
    z = 4 if "--zoom" not in sys.argv else 8
    R.save_png(sheet.repeat(z, 0).repeat(z, 1), ROOT / "tmp/porteiro_debug.png")
    print("DEBUG_OK", [R.used_rect(c) for c in cells])


OUT_DIR = ROOT / "assets/sprites/porteiro_3d2d_v1"


def twist_of(name, u):
    _, _, _, off = keyed(C.CLIPS[name], u)
    return off.get("twist", 0.0) + off.get("yaw", 0.0)


def cape_states():
    import figurino_capa as FA
    import figurino_capa2 as F2
    FA._speed = C.cape_speed
    F2._inflate = C.cape_inflate
    F2.PRED = FA.PRED = C.PRED
    states, finals = F2.simular_todos({n: C.CLIPS[n] for n in C.ORDER}, twist_of)
    return states, finals


def build_all(scene, rig):
    import time
    STATS.clear()
    cels = []
    manifest = {
        "versao": "porteiro_3d2d_v1", "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT),
        "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
        "fonte": "rig v12 (assets/models/senu_quaternius_v12/senu.glb) + tools/blender/personagens_3d2d/",
        "clipes": {},
    }
    started = time.time()
    states, _ = cape_states()
    only = sys.argv[sys.argv.index("--so") + 1].split(",") if "--so" in sys.argv else C.ORDER
    for name in only:      # --so a,b: renderiza só esses clipes (a capa ainda é simulada com todos)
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
        if "seconds" in clip:
            info["contato_jogo"] = round(sum(clip["seconds"][:5]), 4)
            info["duracao_jogo"] = round(sum(clip["seconds"]), 4)
        st = states.get(name, [None] * len(frames))
        for d in range(8):
            rects = []
            for fr, cs in zip(frames, st):
                px = render_cel(scene, rig, clip, fr[0], d, cs)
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
        print(f"CLIP {name}: {len(frames)} x 8, {info['duracao']} s, {info['eventos']} ({time.time() - started:.0f}s)", flush=True)
    width, cursor, shelf, places = 2048, [1, 1], 0, []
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
            info["direcoes"][d] = [[places[i][0], places[i][1], w, h, x - R.PIVOT[0], y - R.PIVOT[1]]
                                   for i, x, y, w, h in rects]
    manifest["verificacao_manto"] = dict(STATS)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    R.save_png(atlas, OUT_DIR / "porteiro_3d2d_v1.png")
    (OUT_DIR / "porteiro_3d2d_v1.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    QA.mkdir(parents=True, exist_ok=True)
    (QA / "verificacao_manto.json").write_text(json.dumps(STATS, indent=1), encoding="utf-8")
    print(f"MANTO_VERIFICADO {STATS}")
    print(f"ATLAS_OK {len(cels)} quadros {width}x{height} em {time.time() - started:.0f}s")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--debug" in argv:
        debug(argv[argv.index("--debug") + 1])
    elif "--atlas" in argv:
        scene, rig = setup()
        build_all(scene, rig)
    elif "--efeitos" in argv:
        import efeitos_porteiro
        efeitos_porteiro.run(sys.modules[__name__])
    elif "--previa" in argv:
        import previa_porteiro
        previa_porteiro.run(sys.modules[__name__])


main()
