"""Bichos do mar em 3D → pixel: crocodilo do Nilo e o crocodilo de Sobek (scripts/world/sea_beasts.gd).

Arte nova ao lado da do Gustavo (assets/world/sea_beasts_v1.png fica como está). Mesmos nomes de quadro do
manifesto antigo — <bicho>_<pose>_<direção> — para a troca ser só o nome da folha.

Direções como sea_beasts.gd: d = 0..7, ângulo de tela (sem o achatamento 2:1) d × 45°, 0 = leste, 2 = sul.
No mundo do Blender (+x sobe à direita na tela, +y sobe à esquerda), o rumo φ = -45° - d × 45°.

O bicho fica na linha d'água: o que está abaixo de z = 0 é cortado (o mar do jogo é desenhado por baixo).
nadar: costas, cabeça e rabo de fora, rabo ondulando (4 quadros); espreitar: só olhos, narinas e as placas mais
altas (2 quadros); morder: cabeça fora d'água e boca aberta (2 quadros).

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/crocodilos.py -- [nomes]
Saída: qa/objetos_3d/crocodilos_v2/<nome>_fora|_agua.png (acima e abaixo da linha d'água; crocodilos_folha.py junta)
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pecas_tex as P  # noqa: E402

M, T = P.M, P.T
tube = P.tube
OUT = M.ROOT / "qa/objetos_3d/crocodilos_v2"
CANVAS = ((96, 64), (48, 40))
POSES = {"swim": 6, "lurk": 2, "bite": 2}
KINDS = {
    # comprimento (m), cores
    "croc": {"len": 1.75, "body": (0.15, 0.18, 0.065), "belly": (0.36, 0.34, 0.16), "dark": (0.045, 0.055, 0.025),
             "ridge": (0.36, 0.38, 0.15),
             "gold": None},
    "sobek": {"len": 2.3, "body": (0.09, 0.22, 0.16), "belly": (0.20, 0.32, 0.24), "dark": (0.025, 0.07, 0.06),
              "ridge": (0.22, 0.38, 0.27),
              "gold": (0.80, 0.56, 0.12)},
}


def _mats(c):
    m = {k: T.liso(f"croc_{k}_{abs(hash(v)) % 9999}", v, 0.8, 7.0) for k, v in c.items() if isinstance(v, tuple)}
    m["eye"] = T.liso("croc_olho", (1.0, 0.62, 0.08), 0.98, 2.0)
    m["mouth"] = T.liso("croc_boca", (0.55, 0.22, 0.16), 0.9, 3.0)
    m["tooth"] = T.liso("croc_dente", (0.80, 0.76, 0.62), 0.95, 2.0)
    m["foam"] = T.liso("croc_espuma", (0.30, 0.46, 0.46), 0.95, 2.0)
    return m


def _ellipse(size, at, mat, name, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=at, segments=14, ring_count=8)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    obj.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def _box(size, at, mat, name, rot=(0.0, 0.0, 0.0)):
    return P.box(size, at, mat, name, rot)


def _cut_waterline():
    """Corta tudo abaixo de z = 0 (o mar do jogo cobre)."""
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.transform(obj.matrix_world)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
        if not bm.verts:
            bm.free()
            bpy.data.objects.remove(obj)
            continue
        # Tampa a borda cortada (vista de cima, senão o corpo fica oco).
        edges = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z) < 1e-4 for v in e.verts)]
        if edges:
            try:
                bmesh.ops.holes_fill(bm, edges=edges, sides=0)
            except Exception:
                pass
        bm.transform(obj.matrix_world.inverted())
        bm.to_mesh(obj.data)
        bm.free()


def _flatten(obj, zc, k):
    """Achata o tubo na vertical em volta de zc (corpo de crocodilo é largo e baixo)."""
    for v in obj.data.vertices:
        w = obj.matrix_world @ v.co
        w.z = zc + (w.z - zc) * k
        v.co = obj.matrix_world.inverted() @ w


def _spine(s, frame, nframes, pose):
    """Linha do corpo, do focinho (u=0) à ponta do rabo (u=1): (x, y) em metros. Nadando, curva em S que
    corre do tronco para a ponta do rabo; o tronco acompanha um pouco, ao contrário."""
    ph = frame / nframes * math.tau if pose == "swim" else 0.0
    amp = 0.25 * s if pose == "swim" else (0.05 * s if pose == "lurk" else 0.08 * s)

    def at(x):
        # x de +0.85 (focinho) a -0.95 (rabo); só do pescoço para trás ondula.
        if x > 0.42 * s:
            return 0.0
        t = (0.42 * s - x) / (1.37 * s)          # 0 no pescoço, 1 na ponta
        if pose != "swim":
            return amp * math.sin(t * math.pi * 1.1) * t        # repouso: rabo levemente curvo
        wave = math.sin(ph - t * math.pi * 1.6)
        return amp * wave * (t ** 1.4) - 0.035 * s * math.sin(ph) * (1 - t) * (t < 0.5)
    return at


def crocodilo(kind, pose, frame, d, layer):
    c = KINDS[kind]
    m = _mats(c)
    s = c["len"] / 1.75
    nfr = POSES[pose]
    at = _spine(s, frame, nfr, pose)
    # Altura do eixo do corpo: nadando, só o alto do dorso fica de fora; espreitando, quase tudo afunda.
    zc = {"swim": -0.03, "lurk": -0.13, "bite": -0.04}[pose] * s
    bob = 0.004 * math.sin(frame / nfr * math.tau) * s
    zc += bob
    # Tronco + rabo num tubo só (o S passa sem quebra); largura: tronco gordo, rabo grosso que afina.
    xs = [0.46 - k * 0.07 for k in range(21)]          # 0.46 → -0.94
    pts = [(x * s, at(x * s), zc - (0.02 * s if x < -0.3 else 0.0) * ((-0.3 - x) / 0.64 if x < -0.3 else 0)) for x in xs]

    def r_body(t):
        x = 0.46 - t * 1.4
        if x > 0.36:
            return 0.115 * s                          # pescoço
        if x > -0.30:
            k = (x + 0.30) / 0.66                     # 0 no quadril, 1 no ombro
            return (0.22 - 0.07 * (2 * k - 1) ** 2) * s
        k = (-0.30 - x) / 0.64                        # rabo
        return (0.15 * (1 - k) ** 1.1 + 0.018) * s
    body = tube("corpo", pts, r_body, m["body"], 12)
    _flatten(body, zc, 0.55)
    # Cabeça separada do pescoço: crânio largo, olhos saltados, focinho longo que alarga na ponta.
    hz = zc + (0.05 if pose == "lurk" else 0.02) * s   # espreitando, o crânio fica sob a água: só olhos de fora
    hx = 0.55 * s
    tilt = 0.0
    if pose == "bite":
        hz = zc + 0.13 * s
        tilt = 0.5 if frame == 0 else 0.32
        tube("pescoco", [(0.42 * s, 0, zc), (0.52 * s, 0, hz - 0.03 * s)], 0.11 * s, m["body"], 10)
    _ellipse((0.26 * s, 0.30 * s, 0.14 * s), (hx, 0, hz), m["body"], "cranio")
    jaws = [("maxila", 1)] + ([("mandibula", -1)] if pose == "bite" else [])
    for name, sign in jaws:
        a = tilt * (0.6 if sign > 0 else -0.4)
        R = Matrix.Rotation(-a, 4, "Y")
        base = Vector((hx + 0.08 * s, 0, hz + (0.0 if pose != "bite" else 0.01 * s * sign)))
        sn = [base + R @ Vector((t * 0.38 * s, 0, 0)) for t in (0.0, 0.35, 0.7, 1.0)]
        widths = (0.085, 0.06, 0.058, 0.07)          # estreita no meio, alarga na ponta
        tube(name, sn, lambda t: widths[min(3, int(t * 3.999))] * s, m["body"], 10)
        for o in bpy.data.objects:
            if o.name.startswith(name) and o.type == "MESH":
                _flatten(o, base.z, 0.55)
        if pose == "bite":
            inner = [base + R @ Vector((t * 0.36 * s, 0, -sign * 0.012 * s)) for t in (0.05, 0.95)]
            tube(name + "_boca", inner, 0.05 * s, m["mouth"], 8)
            for k in range(6):
                p = base + R @ Vector(((0.05 + k * 0.06) * s, 0, -sign * 0.02 * s))
                for side in (-1, 1):
                    _box((0.02 * s, 0.02 * s, 0.035 * s), (p.x, side * 0.055 * s, p.z), m["tooth"], "dente")
        if sign > 0:
            tip = sn[-1]
            for side in (-1, 1):
                nz = max(tip.z + 0.03 * s, 0.012) if pose == "lurk" else tip.z + 0.03 * s
                _ellipse((0.04 * s, 0.035 * s, 0.05 * s), (tip.x - 0.01 * s, side * 0.025 * s, nz),
                         m["dark"], "narina")
    ex = hx - 0.03 * s
    eye_y = 0.15 if pose == "lurk" else 0.10      # espreitando, olhos bem afastados (leem como dois)
    for side in (-1, 1):
        _ellipse((0.11 * s, 0.095 * s, 0.12 * s), (ex, side * eye_y * s, hz + 0.055 * s), m["body"], "olheira")
        _ellipse((0.07 * s, 0.065 * s, 0.06 * s), (ex + 0.03 * s, side * (eye_y + 0.01) * s, hz + 0.095 * s), m["eye"], "olho")
    # Placas: fileiras claras no meio e escuras de lado no tronco; no rabo, crista dupla que vira uma só,
    # serrilhada (alterna alta e baixa).
    for k in range(9):
        x = 0.38 * s - k * 0.085 * s
        y0 = at(x)
        if pose == "lurk":
            # Espreitando: só 4 placas do meio, separadas por água.
            # (passo de 3 placas: ao norte e ao sul ficam 1-2 px de água entre elas, não uma haste)
            if k in (0, 4, 8):
                _box((0.05 * s, 0.06 * s, 0.1 * s), (x, y0, zc + 0.13 * s), m["ridge"], "placa")
            continue
        for side in (-1, 1):
            _box((0.065 * s, 0.05 * s, 0.07 * s), (x, y0 + side * 0.045 * s, zc + 0.11 * s), m["ridge"], "placa")
            _box((0.06 * s, 0.045 * s, 0.06 * s), (x, y0 + side * 0.11 * s, zc + 0.09 * s), m["dark"], "placa_lado")
        if c["gold"] and k in (1, 3, 5, 7):
            _box((0.035 * s, 0.30 * s, 0.03 * s), (x - 0.04 * s, y0, zc + 0.105 * s), m["gold"], "faixa")
    for k in range(10 if pose != "lurk" else 0):
        x = -0.36 * s - k * 0.06 * s
        y0 = at(x)
        h = (0.075 if k % 2 == 0 else 0.05) * s * (1 - k * 0.06)
        top = zc + 0.075 * s * (1 - k * 0.06) + h * 0.5
        if k < 4:
            for side in (-1, 1):
                _box((0.05 * s, 0.035 * s, h), (x, y0 + side * 0.035 * s, top), m["ridge"], "crista")
        else:
            _box((0.05 * s, 0.04 * s, h), (x, y0, top), m["ridge"], "crista")
    # Patas: afundadas, abertas de lado (só aparecem tingidas, na camada de dentro d'água).
    sw = math.sin(frame / nfr * math.tau) if pose == "swim" else 0.0
    for (x, side, fwd) in ((0.3, 1, 1), (0.3, -1, 1), (-0.22, 1, -1), (-0.22, -1, -1)):
        kick = 0.06 * sw * side * fwd
        y0 = at(x * s)
        p0 = (x * s, y0 + side * 0.14 * s, zc - 0.03 * s)
        p1 = ((x - 0.12 + kick) * s, y0 + side * 0.3 * s, zc - 0.07 * s)
        tube("pata", [p0, p1], 0.045 * s, m["body"], 6)
        _ellipse((0.1 * s, 0.08 * s, 0.03 * s), (p1[0] - 0.04 * s, p1[1] + side * 0.02 * s, p1[2]), m["body"], "pe")
    if c["gold"]:
        # Sobek: colar largo de ouro na nuca.
        tube("colar", [(0.40 * s, 0, zc), (0.47 * s, 0, zc)], 0.135 * s, m["gold"], 14)
        _flatten([o for o in bpy.data.objects if o.name.startswith("colar")][0], zc, 0.7)
        _ellipse((0.09 * s, 0.09 * s, 0.05 * s), (hx - 0.1 * s, 0, hz + 0.07 * s), m["gold"], "disco")
    if layer == "fora":
        _cut_waterline()
    rot = Matrix.Rotation(math.radians(-45 - 45 * d), 4, "Z")
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.matrix_world = rot @ obj.matrix_world
    return (0.0, 0.0)


BUILDERS = {}
for _kind in KINDS:
    for _pose, _n in POSES.items():
        for _d in range(8):
            for _f in range(_n):
                for _layer in ("fora", "agua"):
                    BUILDERS[f"{_kind}_{_pose}_{_d}_{_f}_{_layer}"] = (
                        (lambda k, p, f, d, l: lambda: crocodilo(k, p, f, d, l))(_kind, _pose, _f, _d, _layer), CANVAS)


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    sel = []
    for n in names or list(BUILDERS):
        sel += [k for k in BUILDERS if k == n or (n.endswith("*") and k.startswith(n[:-1]))]
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    for name in sel:
        fn, canvas = BUILDERS[name]
        T.render(name, fn, ppm, OUT, canvas)
        print("PECA_OK", name, flush=True)


if __name__ == "__main__":
    main()
