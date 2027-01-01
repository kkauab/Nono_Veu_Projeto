"""Personagens da Casa da Vida: prova de poses, folha e manifesto (mesmo formato de porto_3d2d_v1).

Na raiz do projeto, com B = Blender 5.x (`B --background --factory-startup --python ...`) ou o módulo bpy:
  ... render_casa.py -- --ver idle:0:1,attack:3:0 [--saida arquivo.png]     (clipe:chave:direção)
  ... render_casa.py -- --render attack:0-3 --cache <pasta>                 (um clipe, algumas direções)
  ... render_casa.py -- --montar --cache <pasta>                            (junta tudo na folha do jogo)
`--render` aceita partes em processos separados. Só o Escriba existe por enquanto (`--quem escriba`).
"""
import importlib
import json
import math
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "personagens_3d2d"), str(HERE.parent / "senu_3d2d_v1")]

import numpy as np  # noqa: E402

import pose_ops as P  # noqa: E402
import senu_rig as R  # noqa: E402

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def option(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


WHO = option("--quem", "escriba")
F = importlib.import_module("figurino_" + WHO)
C = importlib.import_module("clips_" + WHO)
OUT = R.ROOT / "assets/sprites/casa_vida_personagens_v1"
SCRATCH = R.ROOT / f"tmp/casa_{os.getpid()}.png"
R.TILE, R.PIVOT = (224, 224), (112, 140)
NUMERIC = ("narrow", "yaw", "drop", "fwd", "side", "hip_twist", "pitch", "twist", "roll", "stretch", "head_level")
VECTORS = getattr(F, "VECTORS", ("r", "l", "pena", "folha"))
LOOSE = getattr(F, "LOOSE", ("livre", "solta", "queda", "brilho"))


def ease(kind, f):
    return f * f if kind == "in" else 1 - (1 - f) ** 2 if kind == "out" else f * f * (3 - 2 * f) if kind == "io" else f


def pose_clip(scene, rig, clip, u):
    keys = clip["keys"]
    i = min(int(math.floor(u)), len(keys) - 1)
    a, b = keys[i], keys[min(i + 1, len(keys) - 1)]
    e = ease(a.get("ease", "io"), u - i) if b is not a else 0.0
    mix = lambda x, y: x + (y - x) * e  # noqa: E731
    k = {n: mix(a.get(n, 0.0), b.get(n, 0.0)) for n in NUMERIC + LOOSE}
    k.update({n: tuple(mix(x, y) for x, y in zip(a[n], b[n])) for n in VECTORS})
    k["bones"] = {n: mix(a["bones"].get(n, 0.0), b["bones"].get(n, 0.0)) for n in set(a["bones"]) | set(b["bones"])}
    if a["src"][0] == b["src"][0]:
        src = R.sample_clip(scene, rig, a["src"][0], mix(a["src"][1], b["src"][1]))
    else:
        src = R.blend(R.sample_clip(scene, rig, *a["src"]), R.sample_clip(scene, rig, *b["src"]), e)
    R.apply_pose(rig, src)
    P.update()
    P.apply_offsets(rig, k)
    if k["narrow"]:
        legs = P.capture_legs(rig)
        hips = rig.pose.bones["pelvis"].head
        P.solve_legs(rig, legs, {s: ((hips.x - g["ankle"].x) * k["narrow"], (hips.y - g["ankle"].y) * k["narrow"] * 0.5, 0.0) for s, g in legs.items()})
    F.pose(rig, k)


def cel(scene, rig, clip, u, direction):
    R.face(rig, direction)
    pose_clip(scene, rig, clip, u)
    return R.pixel_pass(R.render_rgba(scene, SCRATCH))


def on_stone(px, stone=(0.47, 0.42, 0.36)):
    out = px.copy()
    out[..., :3] = px[..., :3] * px[..., 3:4] + np.array(stone) * (1 - px[..., 3:4])
    out[..., 3] = 1
    return out


def look(scene, rig, spec):
    cells = []
    for item in spec.split(","):
        name, u, d = item.split(":")
        cells.append(cel(scene, rig, CLIPS[name], float(u), int(d))[72:160, 68:156])
    rows = [np.concatenate(cells[i:i + 8], axis=1) for i in range(0, len(cells), 8)]
    rows[-1] = np.pad(rows[-1], ((0, 0), (0, rows[0].shape[1] - rows[-1].shape[1]), (0, 0)))
    R.save_png(on_stone(np.concatenate(rows, axis=0)).repeat(int(option("--zoom", "3")), 0).repeat(int(option("--zoom", "3")), 1), Path(option("--saida", str(R.ROOT / "tmp/casa_ver.png"))))


def render(scene, rig, spec, cache):
    name, part = (spec.split(":") + ["0-7"])[:2]
    first, last = (int(v) for v in part.split("-"))
    for d in range(first, last + 1):
        frames = np.stack([cel(scene, rig, CLIPS[name], f[0], d) for f in CLIPS[name]["frames"]])
        np.savez_compressed(cache / f"{WHO}_{name}_{d}.npz", px=np.round(frames * 255).astype(np.uint8))
    print("RENDER_OK", spec, flush=True)


def stride(scene, rig):
    """Chão coberto por um ciclo do passo, em pixels: duas vezes o que o pé de apoio recua."""
    R.face(rig, 2)
    tracks = {"l": [], "r": []}
    for i in range(24):
        pose_clip(scene, rig, CLIPS["walk"], i / 24.0)
        for s in tracks:
            tracks[s].append((rig.matrix_world @ rig.pose.bones["foot_" + s].head).y)
    return round(sum(max(t) - min(t) for t in tracks.values()) * R.PIXELS_PER_METER, 1)


def assemble(scene, rig, cache):
    cels, clips = [], {}
    for name in C.ORDER:
        clip = CLIPS[name]
        ticks = [f[1] for f in clip["frames"]]
        events, at = dict(clip.get("eventos", {})), 0
        for f in clip["frames"]:
            for tag in f[2:]:
                events[tag] = at / 24.0
            at += f[1]
        events.setdefault("fim", at / 24.0)
        info = {"loop": clip["loop"], "ticks": ticks, "duracao": round(at / 24.0, 4), "eventos": {k: round(v, 4) for k, v in events.items()}, "direcoes": {}}
        for d in range(8):
            rows = []
            for px in np.load(cache / f"{WHO}_{name}_{d}.npz")["px"].astype(np.float32) / 255:
                x, y, w, h = R.used_rect(px)
                assert x > 0 and y > 0 and x + w < R.TILE[0] and y + h < R.TILE[1], (name, d, "encostou na borda")
                cels.append(px[y:y + h, x:x + w])
                rows.append([len(cels) - 1, w, h, x - R.PIVOT[0], y - R.PIVOT[1]])
            info["direcoes"][str(d)] = rows
        clips[name] = info
    # Prateleiras por altura: a folha fica bem menor que na ordem dos clipes.
    width, x, y, shelf, places = 2048, 1, 1, 0, {}
    for i in sorted(range(len(cels)), key=lambda i: -cels[i].shape[0]):
        h, w = cels[i].shape[:2]
        if x + w + 1 > width:
            x, y, shelf = 1, y + shelf + 1, 0
        places[i] = (x, y)
        x, shelf = x + w + 1, max(shelf, h)
    atlas = np.zeros((y + shelf + 1, width, 4), np.float32)
    for i, (x, y) in places.items():
        atlas[y:y + cels[i].shape[0], x:x + cels[i].shape[1]] = cels[i]
    for info in clips.values():
        for d, rows in info["direcoes"].items():
            info["direcoes"][d] = [[*places[i], w, h, ox, oy] for i, w, h, ox, oy in rows]
    data = {"versao": "casa_vida_personagens_v1", "tipo": WHO, "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT), "passada": stride(scene, rig),
            "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
            "fonte": f"rig v12 + tools/blender/casa_vida_personagens_v1/figurino_{WHO}.py, clips_{WHO}.py", "clipes": clips}
    R.save_png(atlas, OUT / f"{WHO}.png")
    (OUT / f"{WHO}.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("FOLHA_OK", len(cels), atlas.shape, "passada", data["passada"])


CLIPS = C.clips()
if ARGV:
    (R.ROOT / "tmp").mkdir(exist_ok=True)
    SCENE, RIG = R.reset_scene(WHO)
    CACHE = Path(option("--cache", str(R.ROOT / "tmp/casa_partes")))
    CACHE.mkdir(parents=True, exist_ok=True)
    if "--ver" in ARGV:
        look(SCENE, RIG, option("--ver"))
    if "--render" in ARGV:
        for part in option("--render").split(","):
            render(SCENE, RIG, part, CACHE)
    if "--montar" in ARGV:
        assemble(SCENE, RIG, CACHE)
    SCRATCH.unlink(missing_ok=True)
