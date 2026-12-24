"""Animais do porto em 3D → pixel (cão tesem e gato Mau egípcio), com o contorno das peças dos bairros.

Arte nova, ao lado da do Gustavo (assets/world/animals_v1.png e tools/pixelorama/build_animals_v1.gd ficam como
estão). Cada quadro é uma peça renderizada por textura.render, com o pivô nos pés.

Raças (as mesmas de scripts/world/animal_catalog.gd): dog_tesem (fulvo, peito claro), dog_guard (preto de Anúbis,
coleira dourada), cat_mau (malhado prateado-bronze), cat_black (preto de Bastet, coleira dourada).

Vistas: "se" anda para baixo e para a direita da tela (de frente), "ne" para cima e para a direita (de costas); o
jogo espelha para sudoeste e noroeste. Sentado, deitado e alerta só na vista "se".

Andar: trote, patas em diagonal (dianteira esquerda com traseira direita). Para a pata não deslizar, o ciclo de 8
quadros percorre CICLO_M metros: no jogo, um quadro a cada CICLO_M × 22,5 / 8 px andados (ver o manifesto).

Uso: D:/blender.exe --background --factory-startup --python tools/blender/objetos_3d/animais.py -- [nomes]
Saída: qa/objetos_3d/animais_v1/<nome>.png e .json
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pecas_tex as P  # noqa: E402

M, T = P.M, P.T
tube = P.tube
OUT = M.ROOT / "qa/objetos_3d/animais_v1"
CANVAS = ((64, 48), (32, 40))
FRAMES = 8
STANCE = 0.55
PX_POR_M_CHAO = 53.67 / 2.39  # 1 m andado na diagonal do losango, em px de tela

# Proporções em metros antes da escala (1 m na vertical = 24,6 px; Senu = 44 px).
# r3: passo pela metade, joelho e cotovelo dobrados, patas sob o corpo (coordenador, 24/12).
DOG = {"leg": 0.42, "hip_x": -0.24, "sh_x": 0.21, "half_w": 0.065, "excursion": 0.4, "lift": 0.06, "r_leg": 0.03}
CAT = {"leg": 0.19, "hip_x": -0.2, "sh_x": 0.13, "half_w": 0.05, "excursion": 0.26, "lift": 0.045, "r_leg": 0.03}
# Escala final (altura andando: cão 24–27 px, gato 17–20 px).
ESCALA = {"dog": 1.0, "cat": 0.92}
# r4: cão 12% mais curto no comprimento (de costas, o corpo na diagonal somava altura e lia como veado).
CURTO_CAO = 0.88
CICLO_M = {k: v["excursion"] / STANCE * ESCALA[k] * (CURTO_CAO if k == "dog" else 1.0)
           for k, v in (("dog", DOG), ("cat", CAT))}
PASSO_PX = {k: round(v * PX_POR_M_CHAO / FRAMES, 2) for k, v in CICLO_M.items()}

BREEDS = {
    "dog_tesem": ("dog", {"fur": (0.42, 0.22, 0.08), "light": (0.62, 0.44, 0.24), "dark": (0.10, 0.06, 0.04),
                          "collar": (0.40, 0.17, 0.08), "rim": None, "muzzle": (0.66, 0.50, 0.30)}),
    "dog_guard": ("dog", {"fur": (0.045, 0.04, 0.045), "light": (0.10, 0.09, 0.10), "dark": (0.02, 0.018, 0.018),
                          "collar": (0.80, 0.56, 0.12), "rim": (0.20, 0.20, 0.26), "muzzle": (0.36, 0.22, 0.10)}),
    "cat_mau": ("cat", {"fur": (0.40, 0.25, 0.09), "light": (0.62, 0.46, 0.24), "dark": (0.07, 0.045, 0.025),
                        "collar": None, "rim": None, "eye": (0.30, 0.78, 0.28), "stripes": True,
                        "stripe": (0.025, 0.015, 0.008)}),
    "cat_black": ("cat", {"fur": (0.035, 0.035, 0.05), "light": (0.08, 0.08, 0.11), "dark": (0.02, 0.02, 0.03),
                          "collar": (0.80, 0.56, 0.12), "rim": (0.16, 0.22, 0.38), "eye": (0.95, 0.62, 0.10)}),
}
HEADING = {"se": -math.pi / 2, "ne": 0.0, "perfil": -math.pi / 4}


def _mats(c):
    m = {k: T.liso(f"animal_{k}_{abs(hash(v)) % 9999}", v, 0.85, 6.0) for k, v in c.items()
         if isinstance(v, tuple)}
    m.setdefault("eye", T.liso("animal_olho", (0.85, 0.6, 0.12), 0.95, 2.0))
    return m


def _ellipse(size, at, mat, name, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=at, segments=12, ring_count=7)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    obj.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def _leg(hip, foot, l1, l2, bend, r, mat, paw_mat, name):
    """Perna de dois ossos no plano xz; bend +1 dobra para a frente, -1 para trás."""
    h, f = Vector(hip), Vector(foot)
    d = f - h
    dist = min(d.length, l1 + l2 - 1e-4)
    a = math.acos(max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
    ang = math.atan2(d.z, d.x) + bend * a
    knee = h + Vector((math.cos(ang) * l1, 0, math.sin(ang) * l1))
    tube(name, [h, knee, f + Vector((0, 0, 0.015))], lambda t: r * (1.3 - 0.5 * t), mat, 5)
    tube("pata", [f + Vector((-0.01, 0, 0.012)), f + Vector((0.035, 0, 0.01))], r * 0.95, paw_mat, 5)


def _gait(phase, offset, sh):
    """Pé em relação ao ombro/quadril: (dx, altura). Apoio em linha reta, sem deslizar; balanço em arco."""
    q = (phase + offset) % 1.0
    E = sh["excursion"]
    if q < STANCE:
        return E / 2 - E * q / STANCE, 0.0
    t = (q - STANCE) / (1 - STANCE)
    return -E / 2 + E * (0.5 - 0.5 * math.cos(math.pi * t)), sh["lift"] * math.sin(math.pi * t)


def _legs_walk(sh, z_body, phase, m, front_mat, paw_mat):
    # Trote: dianteira esquerda (y+) com traseira direita (y-), depois o outro par.
    for (x, side, off, bend) in ((sh["sh_x"], 1, 0.0, 1), (sh["hip_x"], -1, 0.0, -1),
                                 (sh["sh_x"], -1, 0.5, 1), (sh["hip_x"], 1, 0.5, -1)):
        dx, lift = (0.0, 0.0) if phase is None else _gait(phase, off, sh)
        hip = (x, side * sh["half_w"], z_body)
        foot = (x + dx, side * sh["half_w"], lift)
        # Segmentos mais longos que a altura: o joelho da frente dobra para a frente e o jarrete para trás.
        seg = z_body * 0.56
        _leg(hip, foot, seg, seg, bend, sh["r_leg"], front_mat if x > 0 else m["fur"], paw_mat, "perna")


def _rim(points, r, m):
    """Luz de borda no dorso dos bichos pretos (senão viram mancha no chão)."""
    if "rim" in m:
        tube("borda", [Vector(p) + Vector((0, 0, r * 0.75)) for p in points], r * 0.45, m["rim"], 6)


def _rotate_all(angle, s=1.0, sx=1.0):
    rot = Matrix.Rotation(angle, 4, "Z") @ Matrix.Scale(s, 4) @ Matrix.Diagonal((sx, 1.0, 1.0, 1.0))
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.matrix_world = rot @ obj.matrix_world


# ----------------------------------------------------------------------------------------------- cão
def cao(c, pose, phase=None, view="se"):
    m = _mats(c)
    sh = DOG
    bob = 0.0 if phase is None else 0.01 * math.cos(phase * 4 * math.pi)
    head_nod = 0.0 if phase is None else 0.012 * math.sin(phase * 4 * math.pi)
    tail_sway = 0.0 if phase is None else 0.05 * math.sin(phase * 2 * math.pi)
    light_front = c["fur"][0] > 0.2
    front = m["light"] if light_front else m["fur"]
    paw = m["dark"] if light_front else m["light"]
    ear_fwd = 0.0
    if pose in ("stand", "walk", "idle1", "react"):
        z = sh["leg"] * 0.95 + bob
        back = [(-0.3, 0, z + 0.03), (-0.05, 0, z + 0.01), (0.24, 0, z + 0.04)]
        tube("tronco", back, lambda t: 0.075 + 0.04 * t, m["fur"], 8)
        _rim(back, 0.09, m)
        _ellipse((0.30, 0.15, 0.22), (0.16, 0, z - 0.02), front, "peito")
        _legs_walk(sh, z, phase, m, front, paw)
        # r4: pescoço curto e baixo, cabeça para a frente (de costas parecia veado).
        hx, hz = 0.35, z + 0.17 + head_nod
        if pose == "idle1":
            hz -= 0.02
        if pose == "react":
            # Alerta: quatro patas no chão, cabeça alta, orelhas para a frente; rabo só um pouco mais alto.
            hz += 0.03
            ear_fwd = 0.03
        tube("pescoco", [(0.2, 0, z + 0.06), (hx - 0.04, 0, hz - 0.03)], 0.055, m["fur"], 6)
        _rim([(0.2, 0, z + 0.06), (hx - 0.05, 0, hz - 0.02)], 0.055, m)
        # Rabo enrolado sobre o lombo.
        tail = [(-0.29, tail_sway * 0.3, z + 0.05), (-0.35, tail_sway, z + 0.13), (-0.32, tail_sway, z + 0.2),
                (-0.23, tail_sway * 0.7, z + 0.21), (-0.18, tail_sway * 0.4, z + 0.15)]
        if pose == "react":
            tail = [(-0.29, 0, z + 0.05), (-0.34, 0, z + 0.15), (-0.31, 0, z + 0.24), (-0.22, 0, z + 0.24),
                    (-0.18, 0, z + 0.17)]
    elif pose == "sit":
        z = 0.2
        back = [(-0.18, 0, z + 0.02), (0.0, 0, z + 0.18), (0.13, 0, z + 0.34)]
        tube("tronco", back, lambda t: 0.1 + 0.02 * t, m["fur"], 8)
        _rim(back, 0.1, m)
        _ellipse((0.2, 0.15, 0.25), (0.13, 0, z + 0.24), front, "peito")
        for side in (-1, 1):
            _ellipse((0.24, 0.07, 0.16), (-0.12, side * 0.08, 0.1), m["fur"], "coxa")
            tube("pe_tras", [(-0.04, side * 0.08, 0.02), (0.1, side * 0.08, 0.015)], 0.03, paw, 5)
            _leg((0.14, side * 0.06, z + 0.22), (0.2, side * 0.06, 0.0), 0.24, 0.24, 1, sh["r_leg"], front, paw, "perna")
        hx, hz = 0.24, z + 0.58
        tube("pescoco", [(0.14, 0, z + 0.38), (hx, 0, hz - 0.04)], 0.055, m["fur"], 6)
        tail = [(-0.2, 0, 0.06), (-0.12, 0.12, 0.03), (0.02, 0.16, 0.03), (0.12, 0.13, 0.03)]
    elif pose == "lie":
        z = 0.12
        back = [(-0.3, 0, z), (0.0, 0, z + 0.02), (0.2, 0, z + 0.02)]
        tube("tronco", back, 0.1, m["fur"], 8)
        _rim(back, 0.1, m)
        for side in (-1, 1):
            tube("perna_frente", [(0.2, side * 0.07, 0.05), (0.45, side * 0.07, 0.03)], 0.03, front, 5)
        _ellipse((0.22, 0.09, 0.14), (-0.22, 0.09, 0.08), m["fur"], "coxa")
        # Deitado como esfinge, cabeça erguida.
        hx, hz = 0.3, 0.3
        tube("pescoco", [(0.18, 0, z + 0.04), (hx - 0.02, 0, hz - 0.04)], 0.055, m["fur"], 6)
        tail = [(-0.38, 0, 0.06), (-0.34, -0.12, 0.03), (-0.18, -0.16, 0.03)]
    # Cabeça: crânio estreito, focinho longo; orelhas em pé 1,5× maiores e afastadas (é o que lê tesem/Anúbis).
    _ellipse((0.15, 0.11, 0.11), (hx, 0, hz), m["fur"], "cabeca")
    # Focinho claro, inclinado para baixo (cabeça para a frente).
    tube("focinho", [(hx + 0.05, 0, hz - 0.015), (hx + 0.18, 0, hz - 0.06)], lambda t: 0.042 - 0.018 * t,
         m["muzzle"], 6)
    _ellipse((0.03, 0.03, 0.03), (hx + 0.185, 0, hz - 0.062), m["dark"], "nariz")
    _rim([(hx - 0.05, 0, hz + 0.02), (hx + 0.15, 0, hz - 0.02)], 0.04, m)
    ear_back = 0.05 if pose == "lie" else 0.0
    for side in (-1, 1):
        # Duas pontas em pé com vão entre elas: base estreita, afastadas e saindo do alto da cabeça.
        M.frustum(0.042, 0.003, 0.2, hz + 0.04, m["rim"] if "rim" in m else m["fur"], 4, "orelha",
                  at=(hx - 0.02 - ear_back + ear_fwd, side * 0.085))
    if c.get("collar"):
        tube("coleira", [(hx - 0.14, 0, hz - 0.19), (hx - 0.1, 0, hz - 0.12)], 0.075 if pose != "lie" else 0.065,
             m["collar"], 8)
    tube("rabo", tail, lambda t: 0.022 - 0.01 * t, m.get("rim", m["fur"]), 5)
    _rotate_all(HEADING[view], ESCALA["dog"], CURTO_CAO)
    return (0.0, 0.0)


# ----------------------------------------------------------------------------------------------- gato
def _rabo_gato(points, m, ringed, ring_mat=None):
    """Rabo longo; no Mau, anelado (segmentos alternando cor)."""
    if not ringed:
        tube("rabo", points, lambda t: 0.024 - 0.008 * t, m["fur"], 6)
        return
    pts = [Vector(p) for p in points]
    dense = []
    for a, b in zip(pts, pts[1:]):
        for k in range(3):
            dense.append(a.lerp(b, k / 3))
    dense.append(pts[-1])
    for k, (a, b) in enumerate(zip(dense, dense[1:])):
        tube("rabo", [a, b], 0.024 - 0.008 * k / len(dense), (ring_mat or m["dark"]) if k % 2 else m["fur"], 6)


def _listras(m, xs, z, r, mat=None):
    for x in xs:
        _ellipse((0.05, r * 2.3, r * 1.4), (x, 0, z + r * 0.35), mat or m["dark"], "listra")


def gato(c, pose, phase=None, view="se"):
    m = _mats(c)
    sh = CAT
    mau = bool(c.get("stripes"))
    bob = 0.0 if phase is None else 0.006 * math.cos(phase * 4 * math.pi)
    head_nod = 0.0 if phase is None else 0.008 * math.sin(phase * 4 * math.pi)
    tail_sway = 0.0 if phase is None else 0.035 * math.sin(phase * 2 * math.pi)
    if pose in ("stand", "walk", "idle1", "react"):
        # Corpo comprido e baixo, pescoço visível, rabo longo erguido em curva.
        z = sh["leg"] * 0.96 + bob
        arch = 0.05 if pose == "react" else 0.0
        back = [(-0.22, 0, z + 0.02), (-0.04, 0, z + 0.03 + arch), (0.14, 0, z + 0.03)]
        tube("tronco", back, lambda t: 0.068 + 0.01 * math.sin(t * math.pi), m["fur"], 8)
        _rim(back, 0.075, m)
        if mau:
            _listras(m, (-0.15, -0.06, 0.03, 0.11), z + 0.02, 0.07, m["stripe"])
        _legs_walk(sh, z, phase, m, m["fur"], m["light"] if not mau else m["fur"])
        hx, hz = 0.25, z + 0.16 + head_nod
        if pose == "idle1":
            hz += 0.01
        tube("pescoco", [(0.13, 0, z + 0.04), (hx - 0.04, 0, hz - 0.04)], 0.042, m["fur"], 6)
        _rim([(0.13, 0, z + 0.04), (hx - 0.05, 0, hz - 0.03)], 0.042, m)
        # r4: rabo mais alto, em curva (de costas some se ficar baixo).
        tail = [(-0.23, 0, z + 0.03), (-0.32, tail_sway * 0.5, z + 0.08), (-0.37, tail_sway, z + 0.2),
                (-0.35, tail_sway * 1.2, z + 0.33), (-0.28, tail_sway * 1.4, z + 0.39)]
        if pose == "react":
            tail = [(-0.23, 0, z + 0.04), (-0.28, 0, z + 0.18), (-0.27, 0, z + 0.33), (-0.22, 0, z + 0.38)]
    elif pose == "sit":
        # Estátua de Bastet, de perfil: tronco reto, patas da frente retas juntas, rabo em volta das patas.
        back = [(-0.1, 0, 0.07), (-0.05, 0, 0.2), (0.01, 0, 0.34)]
        tube("tronco", back, lambda t: 0.1 - 0.035 * t, m["fur"], 8)
        _rim(back, 0.09, m)
        if mau:
            for zz in (0.13, 0.22):
                _ellipse((0.2, 0.18, 0.04), (-0.05, 0, zz), m["dark"], "listra")
        for side in (-1, 1):
            _ellipse((0.18, 0.07, 0.13), (-0.08, side * 0.06, 0.07), m["fur"], "coxa")
            tube("perna", [(0.04, side * 0.04, 0.3), (0.07, side * 0.04, 0.01)], sh["r_leg"], m["fur"], 5)
            tube("pata", [(0.06, side * 0.04, 0.012), (0.1, side * 0.04, 0.01)], sh["r_leg"], m["light"], 5)
        hx, hz = 0.07, 0.47
        tube("pescoco", [(0.01, 0, 0.33), (hx - 0.01, 0, hz - 0.05)], 0.045, m["fur"], 6)
        tail = [(-0.16, 0.0, 0.03), (-0.1, 0.11, 0.025), (0.04, 0.12, 0.025), (0.13, 0.07, 0.025),
                (0.15, 0.0, 0.025)]
    elif pose == "lie":
        # Esfinge: corpo baixo, patas da frente esticadas, cabeça e orelhas em pé.
        back = [(-0.22, 0, 0.08), (-0.05, 0, 0.09), (0.08, 0, 0.09)]
        tube("tronco", back, 0.08, m["fur"], 8)
        _rim(back, 0.08, m)
        if mau:
            _listras(m, (-0.15, -0.06, 0.03), 0.08, 0.075)
        for side in (-1, 1):
            tube("perna_frente", [(0.08, side * 0.05, 0.03), (0.24, side * 0.05, 0.022)], 0.028, m["fur"], 5)
        hx, hz = 0.14, 0.24
        tube("pescoco", [(0.06, 0, 0.12), (hx - 0.02, 0, hz - 0.05)], 0.045, m["fur"], 6)
        tail = [(-0.25, 0, 0.04), (-0.22, -0.11, 0.03), (-0.05, -0.13, 0.03), (0.08, -0.1, 0.03)]
    # Cabeça destacada, duas orelhas pontudas.
    _ellipse((0.2, 0.18, 0.16), (hx, 0, hz), m["fur"], "cabeca")
    _ellipse((0.07, 0.09, 0.065), (hx + 0.09, 0, hz - 0.035), m["light"], "focinho")
    _rim([(hx - 0.06, 0, hz + 0.03), (hx + 0.06, 0, hz + 0.03)], 0.06, m)
    big = pose not in ("sit", "lie")  # sentado e deitado aprovados na r3: não mudam
    for side in (-1, 1):
        if big:
            M.frustum(0.055, 0.004, 0.16, hz + 0.05, m["fur"], 4, "orelha", at=(hx - 0.03, side * 0.07))
        else:
            M.frustum(0.05, 0.004, 0.13, hz + 0.045, m["fur"], 4, "orelha", at=(hx - 0.02, side * 0.06))
        _ellipse((0.04, 0.04, 0.04), (hx + 0.08, side * 0.045, hz + 0.015), m["eye"], "olho")
    if c.get("collar"):
        tube("coleira", [(hx - 0.07, 0, hz - 0.1), (hx - 0.05, 0, hz - 0.07)], 0.055, m["collar"], 8)
    _rabo_gato(tail, m, mau, m["stripe"] if (mau and big) else None)
    _rotate_all(HEADING["perfil"] if pose in ("sit", "lie") else HEADING[view], ESCALA["cat"])
    return (0.0, 0.0)


BUILDERS = {}


def _add(name, fn):
    BUILDERS[name] = (fn, CANVAS)


for _breed, (_kind, _c) in BREEDS.items():
    _fn = cao if _kind == "dog" else gato
    for _view in ("se", "ne"):
        _add(f"{_breed}_{_view}_idle_0", (lambda f, c, v: lambda: f(c, "stand", None, v))(_fn, _c, _view))
        _add(f"{_breed}_{_view}_idle_1", (lambda f, c, v: lambda: f(c, "idle1", None, v))(_fn, _c, _view))
        for _k in range(FRAMES):
            _add(f"{_breed}_{_view}_walk_{_k}",
                 (lambda f, c, v, k: lambda: f(c, "walk", k / FRAMES, v))(_fn, _c, _view, _k))
    for _pose in ("sit", "lie", "react"):
        _add(f"{_breed}_se_{_pose}", (lambda f, c, p: lambda: f(c, p, None, "se"))(_fn, _c, _pose))


def main():
    names = [n for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not n.startswith("--")]
    sel = []
    for n in names or list(BUILDERS):
        sel += [k for k in BUILDERS if k == n or (n.endswith("*") and k.startswith(n[:-1]))]
    height = M.senu_height()
    ppm = (M.SENU_PX / height) / math.cos(M.ELEVATION)
    zoom = int(next((n[7:] for n in sys.argv if n.startswith("--zoom=")), "1"))  # só para conferir a forma
    for name in sel:
        fn, canvas = BUILDERS[name]
        if zoom > 1:
            canvas = ((canvas[0][0] * zoom, canvas[0][1] * zoom), (canvas[1][0] * zoom, canvas[1][1] * zoom))
        T.render(name + ("" if zoom == 1 else f"_zoom{zoom}"), fn, ppm * zoom, OUT, canvas)
        print("PECA_OK", name, flush=True)
    print("PASSO_PX", PASSO_PX, flush=True)


if __name__ == "__main__":
    main()
