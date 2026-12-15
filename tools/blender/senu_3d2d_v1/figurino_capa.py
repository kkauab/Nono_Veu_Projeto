"""Figurino "Senu clássico" com capa corrigida (prévia 4).

Diferenças para figurino_classico (prévia 3, preservada):
- A capa é uma malha simples presa a uma CADEIA PRÓPRIA de 4 ossos (manto_0..3) que sai das costas,
  à altura dos ombros, e termina na panturrilha. Nada de tecido simulado nem dos ossos cape_* do rig.
- O movimento secundário (atraso, balanço e assentamento) vem de molas amortecidas calculadas quadro a
  quadro (`simular`) e é ASSADO na pose; os ângulos têm limites para a capa nunca apontar para dentro do
  tronco nem das pernas (sempre atrás do corpo, mesmo com o tronco inclinado).
- A gola/xale verde que aparece na frente (como no Senu antigo) é uma peça rígida do tronco, separada
  da capa; ela pertence à camada do corpo.
- A capa é renderizada em uma CAMADA separada (objetos "Senu_Manto*"), composta por direção:
  atrás do corpo nas vistas de frente/lado, na frente nas vistas de costas. Assim ela nunca corta o corpo.
"""
import math

import bpy
from mathutils import Vector

import figurino_classico as FC
from figurino_nilo import _material, _skinned

TINT = FC.TINT
CAPE_RGB = FC.CAPE_RGB
TRIM_RGB = FC.TRIM_RGB
CAPE_PREFIX = "Senu_Manto"
# Direções em que a capa fica na frente do corpo (vistas de costas): 5 cima-esquerda, 6 cima, 7 cima-direita.
CAPE_IN_FRONT = {5, 6, 7}

# Cadeia da capa (espaço da armadura; frente = -Y, costas = +Y). Termina na panturrilha (~0,40 m).
CHAIN_Z = (1.44, 1.16, 0.90, 0.64, 0.40)
CHAIN_Y = 0.15
HALF_W = (0.17, 0.21, 0.24, 0.26, 0.27)     # meia-largura por linha
BASE_ANGLE = 7.0                             # graus para trás em repouso
MIN_CLEAR = 6.0                              # folga mínima atrás da linha do tronco
MAX_BACK = 72.0
MAX_SIDE = 24.0


# Seção da capa em volta das costas: ângulo 0 = meio das costas; ±WRAP = chega à frente dos ombros.
COLS = 15
WRAP_TOP = 118.0
WRAP_BOTTOM = 96.0
RADIUS = ((0.205, 0.155), (0.235, 0.20), (0.27, 0.23), (0.30, 0.25), (0.315, 0.26), (0.32, 0.265))  # (rx, ry) por linha
FOLD = (0.0, 0.010, 0.020, 0.028, 0.032, 0.032)  # profundidade das dobras (vira 3 tons na rampa toon)


def _cape(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    parent = eb["spine_03"]
    for i in range(4):
        bone = eb.new(f"manto_{i}")
        bone.head = Vector((0.0, CHAIN_Y, CHAIN_Z[i]))
        bone.tail = Vector((0.0, CHAIN_Y, CHAIN_Z[i + 1]))
        bone.parent = parent
        bone.use_connect = i > 0
        parent = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    # Linhas: juntas da cadeia + linha extra perto da barra (debrum fino).
    rows_z = list(CHAIN_Z[:-1]) + [CHAIN_Z[-1] + 0.05, CHAIN_Z[-1]]
    row_bone = [None, 0, 1, 2, 3, 3]
    center_y = 0.0  # eixo do tronco
    verts, weights = [], []
    for r, z in enumerate(rows_z):
        t = r / (len(rows_z) - 1)
        wrap = math.radians(WRAP_TOP + (WRAP_BOTTOM - WRAP_TOP) * t)
        rx, ry = RADIUS[r]
        for k in range(COLS):
            s = -1.0 + 2.0 * k / (COLS - 1)
            a = s * wrap
            fold = FOLD[r] * (1 if k % 2 else -1) * (1 - 0.4 * abs(s))
            x = math.sin(a) * (rx + fold)
            y = center_y + math.cos(a) * (ry + fold)
            zz = z
            if r == 0:
                zz -= 0.05 * s * s          # cai sobre os ombros
            if r == len(rows_z) - 1:
                zz += 0.03 * (k % 2) + 0.04 * s * s   # barra recortada, laterais mais curtas
            elif r == len(rows_z) - 2:
                zz += 0.04 * s * s
            verts.append(Vector((x, y, zz)))
            if r == 0:
                side = "clavicle_l" if s > 0.25 else "clavicle_r" if s < -0.25 else None
                weights.append({"spine_03": 0.6, side: 0.4} if side else {"spine_03": 1.0})
            elif r == 1:
                # ombros: parte presa ao tronco para a capa não descolar das costas
                weights.append({"manto_0": 0.55, "spine_03": 0.45})
            else:
                weights.append({f"manto_{row_bone[r]}": 1.0})
    faces, trim = [], []
    for r in range(len(rows_z) - 1):
        for k in range(COLS - 1):
            a = r * COLS + k
            faces.append((a, a + 1, a + 1 + COLS, a + COLS))
            trim.append(r == len(rows_z) - 2)
    obj = _skinned(CAPE_PREFIX + "_Capa", verts, faces, weights, rig, _material("Senu_manto_petroleo", FC.CAPE_RGB))
    obj.data.materials.append(_material("Senu_manto_debrum", FC.TRIM_RGB))
    for poly, is_trim in zip(obj.data.polygons, trim):
        poly.material_index = 1 if is_trim else 0
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.016


def _collar(rig):
    """Xale/gola rígida em volta do pescoço (vista de frente do Senu antigo). Camada do corpo."""
    seg = 14
    rings = ((0.115, 0.10, 1.53, 1.53), (0.215, 0.17, 1.40, 1.33))  # (rx, ry, z costas, z frente)
    verts, weights = [], []
    for rx, ry, zb, zf in rings:
        for i in range(seg):
            a = 2 * math.pi * i / seg
            x, y = math.sin(a) * rx, -math.cos(a) * ry + 0.02
            front = max(0.0, -math.cos(a))
            verts.append(Vector((x, y, zb + (zf - zb) * front)))
            side = "clavicle_l" if x > 0.06 else "clavicle_r" if x < -0.06 else None
            weights.append({"spine_03": 0.75, side: 0.25} if side else {"spine_03": 0.85, "neck_01": 0.15})
    faces = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)]
    obj = _skinned("Senu_Xale", verts, faces, weights, rig, _material("Senu_xale_petroleo", FC.CAPE_RGB))
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.02


# Pontas da faixa: mais finas e curtas que na prévia 3 (não viram uma placa branca na cabeça).
RIBBONS = {"a": (Vector((-0.05, 0.11, 1.765)), Vector((-0.09, 0.31, 1.57)), 0.020),
           "b": (Vector((0.0, 0.11, 1.76)), Vector((0.04, 0.29, 1.55)), 0.017)}


def build(rig):
    FC.RIBBONS = RIBBONS
    _cape(rig)
    _collar(rig)
    FC._pauldrons(rig)
    FC._ribbons(rig)


# ------------------------------------------------------------------ movimento secundário (molas)

def _speed(name, u):
    """Quanto o corpo 'puxa' a capa em cada momento do clipe (0 parado, 1 corrida)."""
    if name == "corrida":
        return 1.0
    if name == "partida":
        return min(1.0, max(0.0, (u - 0.8) / 2.2))
    if name == "parada":
        return max(0.0, 1.0 - u / 1.0)
    if name == "esquiva":
        return 1.5 if u < 0.84 else 0.0
    if name in ("golpe_1", "golpe_2", "golpe_3"):
        return 0.4 if 1.4 <= u <= 2.6 else 0.0
    if name == "pesado":
        return 0.5 if 1.4 <= u <= 2.8 else 0.0
    if name == "poder":
        return 0.9 if 2.6 <= u <= 3.6 else (0.3 if 3.6 < u <= 4.2 else 0.0)
    return 0.0


class _Spring:
    def __init__(self, freq, zeta, x):
        self.k = (2 * math.pi * freq) ** 2
        self.c = 2 * zeta * math.sqrt(self.k)
        self.x, self.v = x, 0.0

    def step(self, target, dt):
        n = max(1, int(dt * 240))
        h = dt / n
        for _ in range(n):
            self.v += (self.k * (target - self.x) - self.c * self.v) * h
            self.x += self.v * h
        return self.x


def simular(seq, twist_of, init=None, final=None):
    """seq: lista de (nome_clipe, u, ticks). Devolve [(trás_alto, lado_alto, trás_baixo, lado_baixo)] por quadro.

    Duas molas por eixo: a de cima (mais firme) segue o corpo; a de baixo (mais solta) atrasa e passa do ponto.
    O lado vem da velocidade de giro do tronco. Resultado assado nos quadros, sem física em tempo de jogo.
    init: estado interno inicial [(x, v)] x 4 (herdado do clipe anterior). final: lista que recebe o estado ao fim.
    """
    def targets(name, u, prev_tw, dt):
        tw = twist_of(name, u)
        rate = 0.0 if prev_tw is None or dt <= 0 else (tw - prev_tw) / dt
        breath = 1.5 * math.sin(u * math.pi) if name == "repouso" else 0.0
        return BASE_ANGLE + 36.0 * _speed(name, u) + breath, max(-MAX_SIDE, min(MAX_SIDE, -rate * 0.045)), tw

    b0, s0, tw = targets(*seq[0][:2], None, 0)
    springs = [_Spring(2.6, 0.55, b0), _Spring(2.6, 0.55, s0), _Spring(1.6, 0.38, b0), _Spring(1.6, 0.38, s0)]
    if init:
        for sp, (x, v) in zip(springs, init):
            sp.x, sp.v = x, v
    out, dt = [], 0.0
    for i, (name, u, ticks) in enumerate(seq):
        tb, ts, tw = targets(name, u, tw, dt)
        if i == 0 and init:
            dt = 0.0  # o primeiro quadro mostra exatamente o estado herdado
        out.append(tuple(sp.step(tg, dt) if dt > 0 else sp.x for sp, tg in zip(springs, (tb, ts, tb, ts))))
        dt = ticks / 24.0
    if final is not None:
        # avança o último quadro até o fim da sua duração (é o estado que o próximo clipe herda)
        tb, ts, tw = targets(*seq[-1][:2], tw, 0)
        for sp, tg in zip(springs, (tb, ts, tb, ts)):
            sp.step(tg, dt)
        final[:] = [(sp.x, sp.v) for sp in springs]
    return out


# De onde cada clipe costuma vir (transições do ator). O balanço da capa de cada clipe começa na média
# dos estados finais desses clipes, para continuar o movimento em vez de pular.
PRED = {
    "repouso": ["parada", "golpe_1", "golpe_2", "golpe_3", "pesado", "esquiva", "poder"],
    "partida": ["repouso", "golpe_1", "esquiva"],
    "corrida": ["partida"],
    "parada": ["corrida"],
    "golpe_1": ["repouso", "corrida", "parada"],
    "golpe_2": ["golpe_1"],
    "golpe_3": ["golpe_2"],
    "pesado": ["repouso", "corrida", "golpe_1", "golpe_2"],
    "esquiva": ["repouso", "corrida", "golpe_1", "golpe_2", "golpe_3"],
    "poder": ["repouso", "corrida", "golpe_3"],
}


def simular_todos(clips, twist_of, herdar=True):
    """Simula todos os clipes; com herdar=True, itera até o início de cada um casar com o fim dos anteriores."""
    names = list(clips)
    seqs = {n: [(n, f[0], f[1]) for f in clips[n]["frames"] if f[1] > 0] for n in names}
    finals, states, inits = {}, {}, {n: None for n in names}
    for _ in range(5 if herdar else 1):
        for n in names:
            fin = []
            if clips[n]["loop"]:
                # ciclo: duas voltas, fica a segunda (emenda o fim com o começo do próprio ciclo)
                states[n] = simular(seqs[n] * 2, twist_of, inits[n], fin)[len(seqs[n]):]
            else:
                states[n] = simular(seqs[n], twist_of, inits[n], fin)
            finals[n] = fin
        if herdar:
            for n in names:
                preds = [p for p in PRED.get(n, []) if p in finals]
                if preds and not clips[n]["loop"]:
                    inits[n] = [tuple(sum(finals[p][j][c] for p in preds) / len(preds) for c in range(2)) for j in range(4)]
    return states, finals


CAPE_PX = (CHAIN_Z[0] - CHAIN_Z[-1]) * 25.5 * 1.1236   # comprimento da capa em pixels (~30)


def salto_px(a, b):
    """Deslocamento aproximado da barra da capa entre dois estados (px)."""
    db = math.radians(a[2] - b[2])
    ds = math.radians(a[3] - b[3])
    du = math.radians(a[0] - b[0])
    return CAPE_PX * math.sqrt((0.5 * du + db) ** 2 + ds ** 2)


def medir_saltos(states, finals):
    """Para cada transição do grafo: salto entre o estado no fim do anterior e o primeiro quadro do seguinte."""
    out = {}
    for n, preds in PRED.items():
        if n not in states:
            continue
        for p in preds:
            if p in finals:
                end = tuple(x for x, _ in finals[p])
                out[f"{p}->{n}"] = round(salto_px(end, states[n][0]), 2)
    return out


def simular_clipe(name, clip, twist_of):
    frames = [f for f in clip["frames"] if f[1] > 0]
    seq = [(name, f[0], f[1]) for f in frames]
    if clip["loop"]:
        return simular(seq * 2, twist_of)[len(seq):]
    return simular(seq, twist_of)


def _body_axes(rig):
    pb = rig.pose.bones
    lr = pb["upperarm_l"].head - pb["upperarm_r"].head
    lr.z = 0.0
    if lr.length < 1e-4:
        lr = Vector((1, 0, 0))
    lr.normalize()
    up = Vector((0, 0, 1))
    back = up.cross(lr)  # frente = lr x up = -Y em repouso; costas = +Y
    # Inclinação do tronco para a frente (graus): a capa nunca pode ficar à frente dessa linha.
    spine = pb["neck_01"].head - pb["pelvis"].head
    lean = math.degrees(math.atan2(-spine.dot(back), max(1e-4, spine.z))) if spine.length > 1e-4 else 0.0
    return lr, back, lean


def pose_cape(rig, state):
    import pose_ops as P
    up_b, up_s, lo_b, lo_s = state
    lr, back, lean = _body_axes(rig)
    floor = max(3.0, lean + MIN_CLEAR)
    for i in range(4):
        t = i / 3.0
        bb = max(floor, min(MAX_BACK, up_b + (lo_b - up_b) * t)) * (0.75 + 0.35 * t)
        bb = max(floor, min(MAX_BACK, bb))
        ss = max(-MAX_SIDE, min(MAX_SIDE, (up_s + (lo_s - up_s) * t) * (0.6 + 0.5 * t)))
        d = Vector((0, 0, -1)) + back * math.tan(math.radians(bb)) + lr * math.tan(math.radians(ss))
        d.normalize()
        pb = rig.pose.bones[f"manto_{i}"]
        length = (pb.tail - pb.head).length
        P.aim(rig, f"manto_{i}", pb.tail.copy(), pb.head + d * length)


# Postura curvada (base de luta da v1): só abre um pouco os ombros; sem endireitar a coluna.
POSTURE = {"clavicle_l": ("twist", 5), "clavicle_r": ("twist", -5)}
RIBBON_BASE = 38.0   # graus para trás das pontas da faixa em repouso


def pose_ribbons(rig, state):
    import pose_ops as P
    up_b, up_s, lo_b, lo_s = state
    lr, back, _ = _body_axes(rig)
    for key, side_bias in (("a", 6.0), ("b", -5.0)):
        for i in range(3):
            t = i / 2.0
            bb = min(85.0, RIBBON_BASE + (up_b - BASE_ANGLE) * (0.8 + 0.6 * t) + 6 * t)
            ss = max(-35.0, min(35.0, side_bias + (up_s + (lo_s - up_s) * t) * 1.2))
            d = Vector((0, 0, -1)) + back * math.tan(math.radians(bb)) + lr * math.tan(math.radians(ss))
            d.normalize()
            pb = rig.pose.bones[f"faixa_{key}_{i}"]
            length = (pb.tail - pb.head).length
            P.aim(rig, f"faixa_{key}_{i}", pb.tail.copy(), pb.head + d * length)


def pose(rig, swing=(0.0, 0.0, 0.0), narrow=0.0, cape=None):
    import pose_ops as P
    rig.pose.bones["Head"].scale = (FC.HEAD_SCALE,) * 3
    P.update()
    for bone, (axis, value) in POSTURE.items():
        P.rotate_axis(rig, bone, axis, value)
    P.translate(rig, "upperarm_l", (FC.SHOULDER_OUT, 0, 0.005))
    P.translate(rig, "upperarm_r", (-FC.SHOULDER_OUT, 0, 0.005))
    if narrow > 0.0:
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {s: ((pelvis.x - leg["ankle"].x) * narrow, (pelvis.y - leg["ankle"].y) * narrow * 0.5, 0.0)
                for s, leg in legs.items()}
        P.solve_legs(rig, legs, lift)
    state = cape or (BASE_ANGLE, 0.0, BASE_ANGLE, 0.0)
    pose_cape(rig, state)
    pose_ribbons(rig, state)


ARM_PREFIXES = ("Male_Ranger_Arms", "Weapon_Khopesh", "Senu_Ombreira")


def set_layer(layer):
    """'corpo', 'capa', 'bracos' (braços, ombreiras e Khopesh) ou 'tudo': o que entra no próximo render."""
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        is_cape = obj.name.startswith(CAPE_PREFIX)
        is_arm = obj.name.startswith(ARM_PREFIXES)
        obj.hide_render = ((layer == "corpo" and is_cape) or (layer == "capa" and not is_cape)
                           or (layer == "bracos" and not is_arm))
