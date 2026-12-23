"""Portão de Alexandria abrindo para os viajantes: meio aberto e aberto, mais a parte que fica na frente de quem passa (verga e torre da direita).

Uso (na raiz):  D:\\blender.exe --background --factory-startup --python tools/blender/viajantes_norte/portao.py
O portão fechado continua sendo assets/world/terra_norte_v1/terra_portao.png, de outra conversa: aqui só se lê. Fora do vão, cada pixel é o dele.
Saída: assets/sprites/viajantes_norte_v1/portao_1.png, portao_2.png e portao_frente.png, no mesmo quadro e pivô.
"""
import json, math, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "objetos_3d"))
sys.argv = sys.argv[:1] + ["--", "--nada"]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import bairros as B  # noqa: E402

M, T, R = B.M, B.T, B.M.R
M.SCRATCH = M.ROOT / "tmp/viajantes/portao.png"
PORTA = ("folha", "ferragem", "cravo", "prego", "tranca", "suporte_tranca")
DEST = M.ROOT / "assets/sprites/viajantes_norte_v1"
ppm = (M.SENU_PX / M.senu_height()) / math.cos(M.ELEVATION)
canvas, pivot = B.LARGE
gap, tw = 3.35, (6.2 - 3.35) / 2


def cena(abre, so_frente=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M.SOLID.clear()
    M.RNG = np.random.default_rng(7)
    ext = B.terra_portao()
    ext = ext if isinstance(ext, tuple) else (ext, ext)
    bpy.context.view_layer.update()
    nomes = sorted({o.name.split(".")[0] for o in bpy.data.objects})
    if abre is not None:
        for o in list(bpy.data.objects):
            base = o.name.split(".")[0]
            y = (o.matrix_world @ (sum((__import__("mathutils").Vector(c) for c in o.bound_box), __import__("mathutils").Vector()) / 8)).y
            x = (o.matrix_world @ (sum((__import__("mathutils").Vector(c) for c in o.bound_box), __import__("mathutils").Vector()) / 8)).x
            if x < 0.75 and tw - 0.02 < y < tw + gap + 0.02 and any(base.startswith(p) for p in PORTA) or base.startswith("tranca"):
                bpy.data.objects.remove(o, do_unlink=True)
        m = B.terra_mats()
        # Cada folha gira na dobradiça, para dentro (+X, o lado da estrada).
        for k in (0, 1):
            dobra = (0.55, tw + 0.03 if k == 0 else tw + gap - 0.03)
            sinal = 1 if k == 0 else -1
            larg = gap / 2 - 0.04
            ang = math.radians(abre)
            cx, cy = dobra[0] + math.sin(ang) * larg / 2, dobra[1] + sinal * math.cos(ang) * larg / 2
            B.box((0.12, larg, 2.2), (cx, cy, 1.15), m["wood"], "folha_aberta", (0, 0, -sinal * ang))
            for zz in (0.45, 1.95):
                B.box((0.16, larg * 0.96, 0.1), (cx, cy, zz), m["iron"], "cinta_aberta", (0, 0, -sinal * ang))
    if so_frente:
        for o in list(bpy.data.objects):
            base = o.name.split(".")[0]
            if o.type != "MESH":
                continue
            ys = [(o.matrix_world @ __import__("mathutils").Vector(c)).y for c in o.bound_box]
            alto = min((o.matrix_world @ __import__("mathutils").Vector(c)).z for c in o.bound_box) > 2.2
            if not (max(ys) < tw + 0.2 or (alto and base.startswith(("verga", "cornija_verga", "disco", "friso_verga")))):
                bpy.data.objects.remove(o, do_unlink=True)
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.location += __import__("mathutils").Vector((ext[0] / 2, ext[1] / 2, 0))
    bpy.context.view_layer.update()
    T.toon5()
    scene = bpy.context.scene
    big = (canvas[0] * T.SS, canvas[1] * T.SS)
    R.TILE = big
    R._render_settings(scene)
    scene.eevee.taa_render_samples = 1
    M.camera(scene, big, ppm * T.SS, (pivot[0] * T.SS + (T.SS - 1) / 2, pivot[1] * T.SS + (T.SS - 1) / 2))
    px = R.render_rgba(scene, M.SCRATCH)
    px = T.quinas(T.marcar_linhas(T.reduzir(px), T.reduzir_profundidade(T.profundidade(scene)), width=1))
    return px, nomes


img = bpy.data.images.load(str(M.ROOT / "assets/world/terra_norte_v1/terra_portao.png"))
w, h = img.size
fechado = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[::-1].copy()
cores = np.unique(np.round(fechado[fechado[..., 3] > .5][:, :3] * 255), axis=0).astype(np.float32) / 255
lab = T._lab(cores)


def prende(px):
    a = px[..., 3] > .5
    out = px.copy()
    out[a, :3] = cores[((T._lab(px[a, :3])[:, None] - lab[None]) ** 2).sum(-1).argmin(1)]
    return out


cru, nomes = cena(None)
print("PECAS", nomes, flush=True)
base = (cru[..., 3] > .5)
print("CONFERE silhueta igual", round(float((base == (fechado[..., 3] > .5))[base].mean()), 4), flush=True)
DEST.mkdir(parents=True, exist_ok=True)
for n, graus in ((1, 42), (2, 84)):
    px, _ = cena(graus)
    muda = (np.abs(px[..., :3] - cru[..., :3]).sum(-1) > .02) | ((px[..., 3] > .5) != base)
    novo = prende(px)
    out = fechado.copy()
    out[muda] = novo[muda]
    # contorno de 1 px onde o vão mostra o chão
    a = out[..., 3] > .5
    p = np.pad(a, 1)
    anel = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~a & muda
    out[anel, :3], out[anel, 3] = T.OUTLINE, 1.0
    R.save_png(out, DEST / f"portao_{n}.png")
    print("PORTAO", n, int(muda.sum()), "px mudam", flush=True)
    if n == 2:
        fr, _ = cena(graus, True)
        mask = (fr[..., 3] > .5) & (np.abs(fr[..., :3] - px[..., :3]).sum(-1) < .25)
        g = np.pad(mask, 1)
        mask |= (g[:-2, 1:-1] | g[2:, 1:-1] | g[1:-1, :-2] | g[1:-1, 2:]) & (np.abs(out[..., :3] - T.OUTLINE).sum(-1) < .02) & (out[..., 3] > .5)
        f = np.zeros_like(out)
        f[mask] = out[mask]
        R.save_png(f, DEST / "portao_frente.png")
        print("FRENTE", int(mask.sum()), flush=True)
(DEST / "portao.json").write_text(json.dumps({"canvas": list(canvas), "pivot": list(pivot)}), encoding="utf-8")
