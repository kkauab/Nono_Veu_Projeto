"""Escriba sem rosto (Casa da Vida): corpo, roupa, pena e papiro no esqueleto do Senu v12.

Desenho: o rascunho do canvas "Três dungeons para o Porto" (Kauã): peruca negra curta, uma mancha de tinta
no lugar do rosto que escorre pelo peito, túnica de linho, faixa azul, papiro na esquerda e cálamo na direita.

A pena e o papiro não são presos ao osso da mão: `pose` os põe na palma com a direção pedida pelo clipe,
por isso nunca giram sozinhos quando o braço dobra.
"""
import math

import bpy
from mathutils import Matrix, Vector

import pose_ops as P
from figurino_porteiro import _Mesh, _material, _skinned

INK = (0.012, 0.010, 0.020)
WIG = (0.020, 0.018, 0.030)
WIG_LIGHT = (0.050, 0.046, 0.075)
LINEN = (0.60, 0.50, 0.33)
LINEN_D = (0.38, 0.30, 0.18)
BLUE = (0.035, 0.115, 0.260)
PAPYRUS = (0.72, 0.60, 0.36)
REED = (0.30, 0.13, 0.045)
GOLD = (0.78, 0.47, 0.11)
GOLD_D = (0.42, 0.21, 0.04)
RED = (0.34, 0.055, 0.035)
TEAL = (0.030, 0.240, 0.250)
LEATHER = (0.150, 0.070, 0.030)
LINEN_L = (0.74, 0.64, 0.45)
GLOW = ((0.030, 0.020, 0.030), (1.0, 0.62, 0.10))
STRIP = 9                      # dobras da folha comprida
SCALE = 1.17
HEAD = 1.20
SKIN = (1.0, 1.0, 0.95)
RIM = (0.66, 0.43, 0.25)
TINT = {"MI_Superhero_Male": SKIN, "MI_Regular_Male": SKIN}
# A roupa de Senu some: a mesma malha, em linho liso. A túnica vai ao chão: pernas e pés não aparecem.
PLAIN = {"Senu_linho_clavi": LINEN, "Senu_linho_mangas": LINEN}
POSTURE = (("spine_01", "pitch", -5), ("spine_02", "pitch", -6), ("spine_03", "pitch", -4), ("neck_01", "pitch", -10), ("Head", "pitch", -20))


def _rings(name, rig, rings, weight, mats, mi=None, seg=20, thick=0.014, pleat=None):
    """Anéis empilhados em volta do corpo: [(z, raio x, raio y, centro y)]. `pleat(r, i)` soma ao raio."""
    verts, weights, faces, index = [], [], [], []
    for r, (z, rx, ry, cy) in enumerate(rings):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            k = 1.0 + (pleat(r, i) if pleat else 0.0)
            x = math.sin(a) * rx * k
            verts.append(Vector((x, -math.cos(a) * ry * k + cy, z)))
            weights.append(weight(r, x, rx))
    for r in range(len(rings) - 1):
        for i in range(seg):
            a, b = r * seg + i, r * seg + (i + 1) % seg
            faces.append((a, a + seg, b + seg, b))
            index.append(mi(r, i) if mi else 0)
    obj = _skinned(name, verts, faces, weights, rig, mats, index)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = thick
    return obj


def _wig(rig):
    """Peruca egípcia: calota em mechas, franja reta, queda até os ombros com pontas de ouro e a fita na testa."""
    seg, rows = 26, 9
    verts, faces, mi = [], [], []
    for r in range(rows):
        t = r / (rows - 1)
        if t <= 0.5:
            polar = math.radians(6 + 84 * t / 0.5)
            s, z = math.sin(polar), 1.700 + math.cos(polar) * 0.138
        else:
            s, z = 1.0 + 0.20 * (t - 0.5) / 0.5, 1.700 - 0.190 * (t - 0.5) / 0.5
        for i in range(seg + 1):
            opening = 180 if t <= 0.30 else 118
            a = math.radians(-opening + 2 * opening * i / seg)
            ridge = 1.0 + 0.035 * (i % 2)
            verts.append(Vector((math.sin(a) * 0.116 * s * ridge, math.cos(a) * 0.128 * s * ridge + 0.006, z)))
    for r in range(rows - 1):
        for i in range(seg):
            a = r * (seg + 1) + i
            faces.append((a, a + 1, a + seg + 2, a + seg + 1))
            mi.append(2 if r == rows - 2 else 1 if i % 3 == 1 and r >= 1 else 0)
    obj = _skinned("Escriba_Peruca", verts, faces, [{"Head": 1.0}] * len(verts), rig,
                   [_material("Escriba_peruca", WIG), _material("Escriba_peruca_luz", WIG_LIGHT), _material("Escriba_peruca_ponta", GOLD_D)], mi)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.020
    _rings("Escriba_Fita", rig, ((1.775, 0.116, 0.126, 0.006), (1.752, 0.126, 0.136, 0.006)), lambda r, x, rx: {"Head": 1.0}, [_material("Escriba_fita", GOLD)])


def _oval(name, rig, mat, rx, rz, depth, wavy):
    """Casca oval na frente da cabeça. `depth`: o quanto fica à frente do crânio."""
    seg, rows = 18, 4
    verts, faces = [Vector((0, -0.118 - depth, 1.668))], []
    for r in range(1, rows + 1):
        t = r / rows
        for i in range(seg):
            a = 2 * math.pi * i / seg
            wob = 1.0 + wavy * math.sin(a * 3 + 0.7) * t
            x = math.sin(a) * rx * t * wob
            verts.append(Vector((x, -0.118 - depth + 0.9 * x * x / 0.10 + 0.010 * t, 1.668 + math.cos(a) * rz * t * wob)))
    faces += [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)]
    for r in range(rows - 1):
        for i in range(seg):
            a, b = 1 + r * seg + i, 1 + r * seg + (i + 1) % seg
            faces.append((a, a + seg, b + seg, b))
    _skinned(name, verts, faces, [{"Head": 1.0}] * len(verts), rig, [mat])


def _ink_face(rig):
    """A tinta no lugar do rosto: a borda clara da pele, a mancha sem olhos nem boca e os fios que escorrem para o peito."""
    _oval("Escriba_Borda", rig, _material("Escriba_borda", RIM), 0.118, 0.128, 0.018, 0.0)
    ink = _material("Escriba_tinta", INK)
    _oval("Escriba_Rosto", rig, ink, 0.056, 0.086, 0.030, 0.08)
    for n, (x, bottom, half) in enumerate(((-0.046, 1.33, 0.013), (0.004, 1.20, 0.016), (0.050, 1.40, 0.013))):
        pts, w = [], []
        for z, y, k in ((1.60, -0.146, 1.2), (1.50, -0.176, 1.0), (bottom + 0.05, -0.196, 0.8), (bottom, -0.200, 1.4)):
            pts += [Vector((x - half * k, y, z)), Vector((x + half * k, y, z))]
            w += [{"Head": 1.0} if z > 1.55 else {"Head": 0.3, "spine_03": 0.7} if z > 1.45 else {"spine_03": 1.0} if z > 1.30 else {"spine_02": 1.0}] * 2
        ob = _skinned(f"Escriba_Fio_{n}", pts, [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6)], w, rig, [ink])
        ob.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.012


# Saia: (fração da cintura ao chão, raio x, raio y, peso da prega).
SKIRT = ((0.0, 0.178, 0.150, 0.0), (0.15, 0.194, 0.166, 0.5), (0.36, 0.208, 0.182, 1.0), (0.58, 0.222, 0.198, 1.0), (0.76, 0.238, 0.214, 1.0),
         (0.83, 0.246, 0.222, 1.0), (0.87, 0.249, 0.225, 1.0), (1.0, 0.256, 0.232, 1.0))
FOLDS = 28
TAIL = ((0.01, 0), (0.24, 0), (0.46, 0), (0.455, 1), (0.53, 1))     # a ponta da faixa e a franja, à frente da saia


def _skirt(name, rings, mi, mats, thick=0.012):
    """Malha vazia de uma saia, `rings` anéis de FOLDS pontos; quem lhe dá forma é `_drape`."""
    m = _Mesh(lambda p: Vector(p))
    m.v = [Vector((0, 0, 0))] * (rings * FOLDS)
    for r in range(rings - 1):
        for i in range(FOLDS):
            a, b = r * FOLDS + i, r * FOLDS + (i + 1) % FOLDS
            m.f.append((a, a + FOLDS, b + FOLDS, b))
            m.mi.append(mi(r, i))
    _loose(name, m, mats).modifiers.new("Espessura", "SOLIDIFY").thickness = thick


def _ribbon(name, faces, mi, mats, thick=0.016):
    """Malha vazia de uma tira pendurada à frente da saia: dois pontos por linha."""
    m = _Mesh(lambda p: Vector(p))
    m.v = [Vector((0, 0, 0))] * (max(max(f) for f in faces) + 1)
    m.f, m.mi = faces, mi
    _loose(name, m, mats).modifiers.new("Espessura", "SOLIDIFY").thickness = thick


def _robe(rig):
    """Túnica plissada até o chão, com barra azul e fio de ouro. Não é presa aos ossos: `_drape` a refaz a cada
    pose, pendurada da cintura e esticada pelos joelhos e pés que estão dentro dela."""
    _skirt("Escriba_Tunica", len(SKIRT), lambda r, i: 4 if r == 5 else 3 if r >= 6 else (2, 0, 1, 0)[i % 4],
           [_material("Escriba_linho", LINEN), _material("Escriba_linho_luz", LINEN_L), _material("Escriba_linho_prega", LINEN_D),
            _material("Escriba_barra", BLUE), _material("Escriba_barra_ouro", GOLD)])
    _ribbon("Escriba_Faixa_Ponta", [(0, 1, 3, 2), (2, 3, 5, 4), (6, 7, 9, 8)], [0, 0, 1], [_material("Escriba_faixa_cai", BLUE), _material("Escriba_franja", GOLD)])


def _drape(rig, skirt=None, tail=None, name="Escriba", centre_z=1.08):
    """`skirt` e `tail` como SKIRT e TAIL; a malha é a que `_robe` criou, com FOLDS pontos por anel."""
    skirt, tail = skirt or SKIRT, TAIL if tail is None else tail
    bone = rig.pose.bones["pelvis"]
    turn = bone.matrix @ bone.bone.matrix_local.inverted()
    top = turn @ Vector((0, 0.025, centre_z))
    legs = []
    for s in "lr":
        hip, knee, ankle = (rig.pose.bones[n + s].head.copy() for n in ("thigh_", "calf_", "foot_"))
        toe = ankle + (rig.pose.bones["foot_" + s].tail - ankle) * 0.6
        legs.append((hip, knee, ankle, toe))
    feet = (legs[0][2] + legs[1][2]) / 2
    upright = abs((feet - top).normalized().z) ** 4
    hang = Vector((top.x, top.y, feet.z))
    end = feet.lerp(hang, 0.5 * upright)
    down = (end - top).normalized()
    end += down * 0.07
    side = turn.to_3x3() @ Vector((1, 0, 0))
    side = (side - down * side.dot(down)).normalized()
    front = side.cross(down).normalized()
    if front.dot(turn.to_3x3() @ Vector((0, -1, 0))) < 0:
        front = -front
    length = (end - top).length
    points = []
    for hip, knee, ankle, toe in legs:
        for a, b, wide in ((hip, knee, 0.095), (knee, ankle, 0.075), (ankle, toe, 0.055)):
            points += [(a.lerp(b, f / 5), wide) for f in range(6)]

    def spot(t, angle, rx, ry, lift):
        way = side * math.sin(angle) + front * math.cos(angle)
        centre = top + down * length * t
        reach = 1.0 / math.sqrt((math.sin(angle) / rx) ** 2 + (math.cos(angle) / ry) ** 2)
        for p, wide in points:
            # O pano estica sobre a perna e continua aberto dali para baixo.
            at = (p - top).dot(down) / length
            near = 1.0 - min(1.0, max(0.0, abs(at - t) - 0.04) / (0.45 if t > at else 0.22))
            if near > 0 and t > 0.05:
                reach = max(reach, reach + ((p - centre).dot(way) + wide - reach) * near)
        base = 1.0 / math.sqrt((math.sin(angle) / rx) ** 2 + (math.cos(angle) / ry) ** 2)
        reach = min(reach, base * (1.10 + (0.12 + 0.50 * upright) * t))      # o pano cede, não infla
        at = centre + way * (reach * lift[0] + lift[1])
        at.z = max(at.z, 0.03)
        return at

    def write(name, verts):
        obj = bpy.data.objects[name]
        for vert, v in zip(obj.data.vertices, verts):
            vert.co = v
        obj.data.update()
        obj.matrix_world = rig.matrix_world

    write(name + "_Tunica", [spot(t, 2 * math.pi * i / FOLDS, rx, ry, (1.0 + (-0.045, 0.0, 0.045, 0.0)[i % 4] * k, 0.0)) for t, rx, ry, k in skirt for i in range(FOLDS)])
    if tail:
        def girth(t):
            a, b = next(((a, b) for a, b in zip(skirt, skirt[1:]) if t <= b[0]), (skirt[-2], skirt[-1]))
            f = (t - a[0]) / (b[0] - a[0])
            return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f

        write(name + "_Faixa_Ponta", [spot(t, x / girth(t)[0], *girth(t), (1.03, 0.022 + (more[0] if more else 0.0))) for t, span, *more in tail
                                      for x in (((-0.042, 0.042), (-0.046, 0.046))[span] if isinstance(span, int) else (-span, span))])


def _collar(rig):
    """Colar largo de contas (usekh): ouro, azul, vermelho, turquesa e as gotas de ouro na beira."""
    rings = ((1.535, 0.085, 0.085, 0.02), (1.515, 0.120, 0.108, 0.01), (1.490, 0.152, 0.130, 0.0), (1.455, 0.182, 0.150, -0.005),
             (1.415, 0.205, 0.166, -0.008), (1.375, 0.218, 0.176, -0.010))
    _rings("Escriba_Colar", rig, rings, lambda r, x, rx: {"spine_03": 1.0},
           [_material("Escriba_conta_ouro", GOLD), _material("Escriba_conta_azul", BLUE), _material("Escriba_conta_vermelha", RED), _material("Escriba_conta_turquesa", TEAL)],
           mi=lambda r, i: (0, 1, 2, 3, 0)[r] if r != 3 or i % 2 else 1, seg=24)


def _back(rig):
    """Às costas, o estojo de couro com três rolos e a correia que cruza o peito; no quadril, a paleta de tinta."""
    lean = Vector((0.42, 0.0, 1.0)).normalized()
    side = Vector((1.0, 0.0, -0.42)).normalized()
    at = Vector((0.0, 0.235, 1.26))
    m = _Mesh(lambda p: at + lean * p[0] + side * p[1] + Vector((0, 1, 0)) * p[2])
    m.tube(-0.26, 0.20, 0.070, 0.078, 0, sides=10)
    for x in (-0.25, 0.02, 0.18):
        m.tube(x, x + 0.035, 0.084, 0.084, 1, sides=10)
    for y, z, top in ((-0.032, 0.014, 0.36), (0.030, 0.024, 0.31), (0.004, -0.030, 0.41)):
        m.tube(0.18, top, 0.027, 0.027, 2, sides=7, y=y, z=z)
        m.tube(top - 0.035, top - 0.012, 0.031, 0.031, 3, sides=7, y=y, z=z)
    _skinned("Escriba_Estojo", m.v, m.f, [{"spine_03": 0.7, "spine_02": 0.3}] * len(m.v), rig,
             [_material("Escriba_couro", LEATHER), _material("Escriba_couro_ouro", GOLD_D), _material("Escriba_rolos", PAPYRUS), _material("Escriba_lacre", RED)], m.mi)
    path = ((-0.155, -0.045, 1.50), (-0.085, -0.168, 1.37), (0.030, -0.178, 1.24), (0.150, -0.118, 1.12), (0.200, 0.030, 1.07))
    verts = [Vector((x + dx, y, z + dz)) for x, y, z in path for dx, dz in ((-0.018, -0.022), (0.018, 0.022))]
    w = [w for b in ("spine_03", "spine_03", "spine_02", "spine_01", "spine_01") for w in [{b: 1.0}] * 2]
    _skinned("Escriba_Correia", verts, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(4)], w, rig,
             [_material("Escriba_correia", LEATHER)]).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.014
    m = _Mesh(lambda p: Vector((-0.222 + 0.10 * (1.0 - p[2]) * 0.0, p[0] - 0.03, p[1])))
    m.box((0, 0.90, 0), (0.040, 0.130, 0.014), 0)
    for z, mat in ((0.97, 1), (0.89, 2)):
        m.box((0, z, 0), (0.022, 0.022, 0.018), mat)
    m.v = [Vector((v.x - 0.012, v.y, v.z)) for v in m.v]
    _skinned("Escriba_Paleta", m.v, m.f, [{"pelvis": 0.75, "thigh_r": 0.25}] * len(m.v), rig,
             [_material("Escriba_paleta", REED), _material("Escriba_poco_preto", INK), _material("Escriba_poco_vermelho", RED)], m.mi)


def _belt(rig):
    """Faixa azul na cintura com a ponta caída na frente."""
    seg, verts, weights, faces = 18, [], [], []
    for r, (z, rx, ry) in enumerate(((1.13, 0.190, 0.160), (1.01, 0.202, 0.174))):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            verts.append(Vector((math.sin(a) * rx, -math.cos(a) * ry + 0.025, z)))
            weights.append({"spine_01": 0.5, "pelvis": 0.5} if r == 0 else {"pelvis": 1.0})
    for i in range(seg):
        faces.append((i, (i + 1) % seg, seg + (i + 1) % seg, seg + i))
    blue = _material("Escriba_faixa", BLUE)
    _skinned("Escriba_Faixa", verts, faces, weights, rig, [blue]).modifiers.new("Espessura", "SOLIDIFY").thickness = 0.016
    _rings("Escriba_Faixa_Fio", rig, ((1.145, 0.193, 0.163, 0.025), (1.122, 0.195, 0.165, 0.025)), lambda r, x, rx: {"spine_01": 0.5, "pelvis": 0.5},
           [_material("Escriba_faixa_ouro", GOLD)], seg=18)


def _loose(name, mesh, mats):
    data = bpy.data.meshes.new(name)
    data.from_pydata([tuple(v) for v in mesh.v], [], mesh.f)
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        data.materials.append(m)
    data.polygons.foreach_set("material_index", mesh.mi)
    data.update()
    return obj


def _props():
    # Cálamo: eixo +X, a mão em x = 0, a ponta com tinta em x > 0.
    m = _Mesh(lambda p: Vector(p))
    m.tube(-0.17, 0.25, 0.017, 0.019, 0, sides=6)
    m.tube(0.25, 0.36, 0.036, 0.014, 1, sides=6)
    _loose("Escriba_Calamo", m, [_material("Escriba_junco", REED), _material("Escriba_tinta_ponta", INK)])
    # A folha comprida: uma tira que `_hang` refaz a cada pose, com linhas escritas que acendem quando ele escreve.
    _loose("Escriba_Folha", _strip([0.0] * STRIP, Vector((0, 0, 1)), 1.0), [_material("Escriba_papiro", PAPYRUS), _letters(), _material("Escriba_papiro_verso", LINEN_D)])
    m = _Mesh(lambda p: Vector(p))
    m.tube(-0.150, 0.150, 0.030, 0.030, 0, sides=8)
    for x in (-0.165, 0.150):
        m.tube(x, x + 0.015, 0.038, 0.038, 1, sides=8)
    _loose("Escriba_Rolo", m, [_material("Escriba_rolo", LINEN_L), _material("Escriba_rolo_ouro", GOLD)])


_LETTERS = []


def _letters():
    """Tinta que vira luz: emissão pura, fora da rampa de três tons."""
    mat = bpy.data.materials.new("Escriba_letras")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out, emit = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeEmission")
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    _LETTERS[:] = [emit]
    return mat


def _strip(angles, first, half_scale):
    """Tira no plano YZ: a 1ª dobra segue `first`; as seguintes caem, cada uma com o seu ângulo (graus)."""
    half, step = 0.118 * half_scale, 0.098
    at, pts, ways = Vector((0, 0, 0)), [], []
    for n, turn in enumerate(angles):
        way = first if n < 2 else Vector((0, -math.sin(math.radians(turn)), -math.cos(math.radians(turn))))
        pts.append(at.copy())
        ways.append(way)
        at = at + way * step
    pts.append(at.copy())
    m = _Mesh(lambda p: Vector(p))
    m.end = at
    for n in range(len(angles)):
        a, b = pts[n], pts[n + 1]
        out = ways[n].cross(Vector((1, 0, 0))).normalized()
        if out.y > 0 or (abs(out.y) < 0.2 and out.z < 0):
            out = -out
        quad = lambda x0, x1, t0, t1, lift, mat: m._add(  # noqa: E731
            [tuple(a.lerp(b, t) + Vector((x, 0, 0)) + out * lift) for x, t in ((x0, t0), (x1, t0), (x1, t1), (x0, t1))], [(0, 1, 2, 3)], mat)
        quad(-half, half, 0, 1, 0.006, 0)
        quad(-half, half, 0, 1, -0.006, 2)
        # Uma linha por dobra, quebrada em palavras: a folha lê como escrita, não como mancha.
        for x0, x1 in (((-0.090, -0.020), (0.015, 0.085)), ((-0.090, 0.030),), ((-0.090, -0.050), (-0.015, 0.085)), ((-0.090, 0.060),))[n % 4]:
            quad(x0, x1, 0.34, 0.66, 0.012, 1)
    return m


def _hang(rig, at, way, sway, glow):
    """Refaz a folha presa à mão esquerda. `sway`: o quanto a queda abre para a frente, em graus."""
    obj = bpy.data.objects["Escriba_Folha"]
    mesh = _strip([sway * (0.5 + 0.5 * n / STRIP) + 9 * math.sin(n * 1.1) for n in range(STRIP)], Vector(way).normalized(), 1.0)
    low = 0.05 - at.z
    for v in mesh.v:                       # quem chegaria ao chão se deita nele
        if v.z < low:
            v.y -= (low - v.z) * 0.9
            v.z = low
    for vert, v in zip(obj.data.vertices, mesh.v):
        vert.co = v
    obj.data.update()
    obj.matrix_world = rig.matrix_world @ Matrix.Translation(at)
    end = mesh.end.copy()
    if end.z < low:
        end.y -= (low - end.z) * 0.9
        end.z = low
    _place(rig, "Escriba_Rolo", at + end, (1, 0, 0), (0, 0, 1))
    dim, lit = (Vector(c) for c in GLOW)
    _LETTERS[0].inputs["Color"].default_value = (*dim.lerp(lit, glow), 1)


def build(rig):
    for obj in list(bpy.data.objects):
        if obj.name.startswith(("Senu_Amuleto", "Senu_Bolsa", "Senu_Headband", "Senu_Hair", "Weapon_", "Ranger_Head_Eye", "Male_Ranger_Feet", "Male_Ranger_Legs", "Male_Ranger_Body_Belt")):
            bpy.data.objects.remove(obj, do_unlink=True)
    for mat in bpy.data.materials:
        node = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if mat.use_nodes else None
        if node and mat.name in PLAIN:
            for link in list(node.inputs["Base Color"].links):
                mat.node_tree.links.remove(link)
            node.inputs["Base Color"].default_value = (*PLAIN[mat.name], 1)
    _wig(rig)
    _ink_face(rig)
    _robe(rig)
    _collar(rig)
    _belt(rig)
    _back(rig)
    _props()
    rig.scale = (SCALE,) * 3


def _arm(rig, side, target, pole):
    """Leva a palma a `target` (espaço da armadura), cotovelo puxado para `pole`."""
    upper, lower, hand = (rig.pose.bones[n + side] for n in ("upperarm_", "lowerarm_", "hand_"))
    a, b = (lower.head - upper.head).length, (hand.head - lower.head).length
    at = upper.head.copy()
    span = Vector(target) - at
    d = min(span.length, (a + b) * 0.995)
    way = span.normalized()
    side_way = Vector(pole) - way * way.dot(Vector(pole))
    side_way.normalize()
    k = (a * a - b * b + d * d) / (2 * d)
    elbow = at + way * k + side_way * math.sqrt(max(a * a - k * k, 0.0))
    P.aim(rig, upper.name, lower.head.copy(), elbow)
    P.aim(rig, lower.name, hand.head.copy(), at + way * d)
    P.aim(rig, hand.name, hand.tail.copy(), hand.head + (hand.head - lower.head))


def _place(rig, name, at, x_axis, up):
    x = Vector(x_axis).normalized()
    z = Vector(up)
    z = (z - x * z.dot(x)).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = at
    bpy.data.objects[name].matrix_world = rig.matrix_world @ m


def _palm(rig, side):
    hand = rig.pose.bones["hand_" + side]
    return hand.head + (hand.tail - hand.head) * 0.75


def _gaze(rig, amount):
    """O tronco fica de três quartos; o vazio do rosto, não: ele encara sempre para onde o Escriba está virado."""
    bone = rig.pose.bones["Head"]
    way = (bone.matrix.to_3x3().normalized() @ bone.bone.matrix_local.to_3x3().inverted()) @ Vector((0, -1, 0))
    P.rotate_axis(rig, "Head", (0, 0, 1), -math.degrees(math.atan2(way.x, -way.y)) * amount)
    P.update()


def pose(rig, k):
    """k: {"r", "l": palma a partir do ombro (x para a esquerda dele, y para trás, z para cima); "pena": direção
    da ponta; "folha": para onde a folha sai da mão antes de cair; "queda": abertura dela, em graus;
    "brilho": 0 tinta, 1 luz; "solta": 0 a 1, a folha e a pena caem ao chão (morte)}."""
    rig.pose.bones["Head"].scale = (HEAD,) * 3
    P.update()
    for bone, axis, value in POSTURE:
        P.rotate_axis(rig, bone, axis, value)
    free = k.get("solta", 0.0)
    _gaze(rig, 1.0 - k.get("livre", 0.0))
    if k.get("livre", 0.0) < 0.5:
        for side, pole in (("r", (-0.55, 0.45, -0.7)), ("l", (0.55, 0.45, -0.7))):
            base = rig.pose.bones["upperarm_" + side].head
            _arm(rig, side, base + Vector(k[side]), pole)
    P.update()
    pen, leaf = _palm(rig, "r"), _palm(rig, "l") + Vector((0, -0.01, 0.03))
    if free > 0:
        pen = pen.lerp(Vector((-0.42, -0.22, 0.03)), free)
        leaf = leaf.lerp(Vector((0.40, -0.20, 0.03)), free)
    way = Vector(k["pena"]).lerp(Vector((-0.8, -0.6, 0.0)), free)
    face = Vector(k["folha"]).lerp(Vector((0, -1, 0)), free)
    _drape(rig)
    _place(rig, "Escriba_Calamo", pen, way, (0, 0, 1) if abs(way.normalized().z) < 0.95 else (0, 1, 0))
    _hang(rig, leaf, face, k.get("queda", 0.0), k.get("brilho", 0.0))
    P.update()
