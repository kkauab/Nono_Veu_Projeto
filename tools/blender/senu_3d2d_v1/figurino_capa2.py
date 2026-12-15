"""Capa solta (proposta): 3 cadeias paralelas (esquerda, centro, direita) de 6 ossos cada.

Mesmo figurino de figurino_capa (corpo, gola, ombreiras, faixa); só a capa muda:
- 3 cadeias deixam a capa torcer e dobrar na largura (as laterais abrem/fecham separadas do meio).
- Molas progressivas: cada osso abaixo é mais macio e mais lento que o de cima, então o movimento desce
  pela capa como uma onda (overlap) e a barra passa do ponto e volta com 1-2 rebotes amortecidos.
- Ondulação na barra: vento suave no repouso, mais forte na corrida, com ruído determinístico.
- Abre/infla na esquiva e no poder (Q); limites de ângulo mantêm a capa fora do tronco e das pernas,
  e a camada própria da capa continua garantindo 0 atravessamentos na imagem.
Tudo assado nos quadros; nada de física em tempo de jogo.
"""
import math

import bpy
from mathutils import Vector

import figurino_capa as FA
from figurino_nilo import _material, _skinned
import figurino_classico as FC

TINT = FA.TINT
CAPE_PREFIX = FA.CAPE_PREFIX
CAPE_IN_FRONT = FA.CAPE_IN_FRONT
set_layer = FA.set_layer

N_BONES = 6
JOINT_Z = [1.44 - (1.44 - 0.40) * i / N_BONES for i in range(N_BONES + 1)]
CHAIN_ANGLE = 52.0                      # graus: posição das cadeias laterais em volta das costas
CHAINS = (("e", -1), ("c", 0), ("d", 1))  # e = lado direito do corpo (x<0), d = lado esquerdo (x>0)
COLS = 15
WRAP_TOP, WRAP_BOTTOM = 118.0, 98.0
BASE_ANGLE = FA.BASE_ANGLE
MIN_CLEAR, MAX_BACK, MAX_SIDE = FA.MIN_CLEAR, 78.0, 30.0
# Rigidez por osso (do ombro para a barra): cada vez mais macio e mais lento.
FREQ = (3.0, 2.4, 1.9, 1.55, 1.3, 1.1)
ZETA = (0.55, 0.45, 0.36, 0.30, 0.26, 0.24)


def _radius(t):
    """(rx, ry) da seção da capa na altura relativa t (0 ombro, 1 barra)."""
    return 0.205 + 0.115 * min(1, t * 1.4), 0.155 + 0.11 * min(1, t * 1.4)


def _cape(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for key, side in CHAINS:
        parent = eb["spine_03"]
        a = math.radians(CHAIN_ANGLE * side)
        for i in range(N_BONES):
            t0, t1 = i / N_BONES, (i + 1) / N_BONES
            r0, r1 = _radius(t0), _radius(t1)
            bone = eb.new(f"manto_{key}_{i}")
            bone.head = Vector((math.sin(a) * r0[0], math.cos(a) * r0[1], JOINT_Z[i]))
            bone.tail = Vector((math.sin(a) * r1[0], math.cos(a) * r1[1], JOINT_Z[i + 1]))
            bone.parent = parent
            bone.use_connect = i > 0
            parent = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    rows_z = JOINT_Z + [JOINT_Z[-1]]
    rows_z[-2] = JOINT_Z[-1] + 0.05          # linha do debrum
    rows_z[-1] = JOINT_Z[-1]
    n_rows = len(rows_z)
    verts, weights = [], []
    for r, z in enumerate(rows_z):
        t = min(1.0, (1.44 - z) / (1.44 - 0.40))
        wrap = WRAP_TOP + (WRAP_BOTTOM - WRAP_TOP) * t
        rx, ry = _radius(t)
        fold_depth = 0.034 * min(1.0, t * 1.6)
        bone_i = min(N_BONES - 1, max(0, r - 1)) if r < n_rows - 1 else N_BONES - 1
        for k in range(COLS):
            s = -1.0 + 2.0 * k / (COLS - 1)
            a_deg = s * wrap
            a = math.radians(a_deg)
            fold = fold_depth * (1 if k % 2 else -1) * (1 - 0.35 * abs(s))
            x, y = math.sin(a) * (rx + fold), math.cos(a) * (ry + fold)
            zz = z
            if r == 0:
                zz -= 0.05 * s * s
            if r == n_rows - 1:
                zz += 0.03 * (k % 2) + 0.04 * s * s
            elif r == n_rows - 2:
                zz += 0.04 * s * s
            verts.append(Vector((x, y, zz)))
            if r == 0:
                side = "clavicle_l" if s > 0.25 else "clavicle_r" if s < -0.25 else None
                weights.append({"spine_03": 0.6, side: 0.4} if side else {"spine_03": 1.0})
                continue
            # Mistura entre cadeias pela posição angular da coluna.
            wc = max(0.0, 1.0 - abs(a_deg) / CHAIN_ANGLE)
            edge = "d" if a_deg > 0 else "e"
            w = {f"manto_c_{bone_i}": wc}
            if wc < 1.0:
                w[f"manto_{edge}_{bone_i}"] = 1.0 - wc
            if r == 1:
                w = {b: v * 0.55 for b, v in w.items()}
                w["spine_03"] = 0.45
            weights.append(w)
    faces, trim = [], []
    for r in range(n_rows - 1):
        for k in range(COLS - 1):
            a = r * COLS + k
            faces.append((a, a + 1, a + 1 + COLS, a + COLS))
            trim.append(r == n_rows - 2)
    obj = _skinned(CAPE_PREFIX + "_Capa", verts, faces, weights, rig, _material("Senu_manto_petroleo", FC.CAPE_RGB))
    obj.data.materials.append(_material("Senu_manto_debrum", FC.TRIM_RGB))
    for poly, is_trim in zip(obj.data.polygons, trim):
        poly.material_index = 1 if is_trim else 0
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.016


def build(rig):
    FC.RIBBONS = FA.RIBBONS
    _cape(rig)
    FA._collar(rig)
    FC._pauldrons(rig)
    FC._ribbons(rig)


# ------------------------------------------------------------------ molas

def _inflate(name, u):
    if name == "esquiva":
        return 1.0 if u < 0.84 else 0.0
    if name == "poder":
        return 1.0 if 2.6 <= u <= 3.9 else (0.5 if 3.9 < u <= 4.3 else 0.0)
    if name in ("golpe_3", "pesado"):
        return 0.4 if 1.4 <= u <= 2.4 else 0.0
    return 0.0


def _noise(t, seed):
    return (math.sin(t * 2.3 + seed) + 0.6 * math.sin(t * 3.7 + seed * 1.7) + 0.35 * math.sin(t * 6.1 + seed * 2.9)) / 1.95


class _Spring(FA._Spring):
    pass


def simular(seq, twist_of, init=None, final=None):
    """Devolve por quadro: (b0, s0, b5, s5, bs[6], ss[6], tempo, vento, inflar).

    Os 4 primeiros valores mantêm o formato da capa anterior (topo/barra) para fita, saltos e relatórios.
    """
    def targets(name, u, prev_tw, dt):
        tw = twist_of(name, u)
        rate = 0.0 if prev_tw is None or dt <= 0 else (tw - prev_tw) / dt
        return (BASE_ANGLE + 38.0 * FA._speed(name, u), max(-MAX_SIDE, min(MAX_SIDE, -rate * 0.05)), tw,
                FA._speed(name, u), _inflate(name, u))

    b0, s0, tw, sp0, inf0 = targets(*seq[0][:2], None, 0)
    springs = ([_Spring(f, z, b0) for f, z in zip(FREQ, ZETA)] + [_Spring(f, z, s0) for f, z in zip(FREQ, ZETA)]
               + [_Spring(2.0, 0.35, inf0), _Spring(1.2, 0.6, sp0)])
    if init:
        for sp, (x, v) in zip(springs, init):
            sp.x, sp.v = x, v
    out, dt, clock = [], 0.0, 0.0
    for i, (name, u, ticks) in enumerate(seq):
        tb, ts, tw, spd, inf = targets(name, u, tw, dt)
        if i == 0 and init:
            dt = 0.0
        clock += dt
        goals = [tb] * N_BONES + [ts] * N_BONES + [inf, spd]
        vals = []
        for k, (sp, g) in enumerate(zip(springs, goals)):
            if dt <= 0:
                vals.append(sp.x)
                continue
            # cada osso persegue o de cima (cadeia de molas): a onda desce pela capa
            if 0 < k < N_BONES:
                g = 0.35 * g + 0.65 * springs[k - 1].x
            elif N_BONES < k < 2 * N_BONES:
                g = 0.35 * g + 0.65 * springs[k - 1].x
            vals.append(sp.step(g, dt))
        bs, ss = tuple(vals[:N_BONES]), tuple(vals[N_BONES:2 * N_BONES])
        wind = 1.0 + 3.0 * max(0.0, vals[-1])
        out.append((bs[0], ss[0], bs[-1], ss[-1], bs, ss, clock, wind, max(0.0, vals[-2])))
        dt = ticks / 24.0
    if final is not None:
        tb, ts, tw, spd, inf = targets(*seq[-1][:2], tw, 0)
        goals = [tb] * N_BONES + [ts] * N_BONES + [inf, spd]
        for sp, g in zip(springs, goals):
            sp.step(g, dt)
        final[:] = [(sp.x, sp.v) for sp in springs]
    return out


PRED = FA.PRED
medir_saltos = FA.medir_saltos


def simular_todos(clips, twist_of, herdar=True):
    names = list(clips)
    seqs = {n: [(n, f[0], f[1]) for f in clips[n]["frames"] if f[1] > 0] for n in names}
    finals, states, inits = {}, {}, {n: None for n in names}
    for _ in range(5 if herdar else 1):
        for n in names:
            fin = []
            if clips[n]["loop"]:
                states[n] = simular(seqs[n] * 2, twist_of, inits[n], fin)[len(seqs[n]):]
            else:
                states[n] = simular(seqs[n], twist_of, inits[n], fin)
            finals[n] = fin
        if herdar:
            for n in names:
                preds = [p for p in PRED.get(n, []) if p in finals]
                if preds and not clips[n]["loop"]:
                    inits[n] = [tuple(sum(finals[p][j][c] for p in preds) / len(preds) for c in range(2))
                                for j in range(len(finals[preds[0]]))]
    # medir_saltos usa (b_topo, s_topo, b_barra, s_barra) do estado final
    finals4 = {n: [finals[n][0], finals[n][N_BONES], finals[n][N_BONES - 1], finals[n][2 * N_BONES - 1]] for n in names}
    return states, finals4


def pose_cape(rig, state):
    import pose_ops as P
    if state is None or len(state) < 9:
        state = (BASE_ANGLE, 0.0, BASE_ANGLE, 0.0, (BASE_ANGLE,) * N_BONES, (0.0,) * N_BONES, 0.0, 1.0, 0.0)
    bs, ss, clock, wind, infl = state[4], state[5], state[6], state[7], state[8]
    lr, back, lean = FA._body_axes(rig)
    floor = max(3.0, lean + MIN_CLEAR)
    for key, side in CHAINS:
        for i in range(N_BONES):
            t = i / (N_BONES - 1)
            ripple = wind * (1.2 + 2.6 * t) * _noise(clock * (2.0 + 0.6 * wind) - i * 0.7, 1.3 + side * 2.1)
            bb = bs[i] * (0.8 + 0.3 * t) + ripple + infl * (10 + 8 * t) * (1.0 if side == 0 else 0.7)
            bb = max(floor, min(MAX_BACK, bb))
            spread = side * (4.0 + infl * 20.0 * (0.5 + t))       # laterais abrem (infla) para fora
            flap = side * wind * 1.6 * _noise(clock * 2.6 - i * 0.9, 4.0 + side)
            sv = max(-MAX_SIDE, min(MAX_SIDE, ss[i] * (0.7 + 0.5 * t) + spread + flap))
            d = Vector((0, 0, -1)) + back * math.tan(math.radians(bb)) + lr * math.tan(math.radians(sv))
            d.normalize()
            name = f"manto_{key}_{i}"
            pb = rig.pose.bones[name]
            length = (pb.tail - pb.head).length
            P.aim(rig, name, pb.tail.copy(), pb.head + d * length)


def pose(rig, swing=(0.0, 0.0, 0.0), narrow=0.0, cape=None):
    import pose_ops as P
    rig.pose.bones["Head"].scale = (FC.HEAD_SCALE,) * 3
    P.update()
    for bone, (axis, value) in FA.POSTURE.items():
        P.rotate_axis(rig, bone, axis, value)
    P.translate(rig, "upperarm_l", (FC.SHOULDER_OUT, 0, 0.005))
    P.translate(rig, "upperarm_r", (-FC.SHOULDER_OUT, 0, 0.005))
    if narrow > 0.0:
        legs = P.capture_legs(rig)
        pelvis = rig.pose.bones["pelvis"].head
        lift = {s: ((pelvis.x - leg["ankle"].x) * narrow, (pelvis.y - leg["ankle"].y) * narrow * 0.5, 0.0)
                for s, leg in legs.items()}
        P.solve_legs(rig, legs, lift)
    pose_cape(rig, cape)
    st = cape[:4] if cape else (BASE_ANGLE, 0.0, BASE_ANGLE, 0.0)
    FA.pose_ribbons(rig, st)
