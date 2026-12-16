"""Capa v3 do Senu (13/12/2026): a capa solta de 3 cadeias (figurino_capa2) sem a parte de cima "dura".

Pedido do Kauã: nas costas, a parte de cima e o meio da capa quase não se mexiam. Mudanças sobre a capa2
(que continua intacta, porque moradores, inimigos e Porteiro a usam):
- Cada cadeia (esquerda, centro, direita) tem molas próprias. O topo de cada lado segue o ombro daquele lado
  (avanço/recuo e subida da respiração), medido no próprio rig quadro a quadro, e a onda desce com atraso.
- Ossos do meio mais macios e com mais atraso (cada osso persegue o de cima com peso maior).
- Dobras verticais que abrem e fecham: duas shape keys (metade esquerda/direita) dirigidas pelo passo
  da perna do mesmo lado e pela respiração, com mola. A capa "respira" com os ombros, não só a barra.
- Vento suave também no corpo da capa (topo e meio), não só na barra.
- Linha logo abaixo dos ombros menos presa ao tronco (spine_03 0,45 → 0,22).
- Mesmos limites de ângulo da capa2 (fora do tronco e das pernas) e camada própria: 0 atravessamentos.
Tudo assado nos quadros; nada de física em tempo de jogo.

Revisão de 14/12/2026 (capa v3 final):
- Colisão com as PERNAS: cada osso da capa testa as coxas/canelas (cápsulas medidas na malha) e abre o ângulo
  até ficar fora delas; o piso medido entra também como meta das molas (a perna "chuta" a capa e ela volta
  com atraso). Antes a capa só respeitava a linha do tronco e a perna de trás passava por dentro dela.
- Balanço lateral e quique: a pélvis anda de um lado para o outro e sobe/desce a cada passo; a capa segue com
  atraso (velocidade medida no rig). O giro real da linha dos ombros (não só o "twist" das poses) puxa as laterais.
- Andar também puxa a capa para trás (antes só corrida/golpes); limites suaves (sem "travar" no piso).
- `penetracao()`: conta vértices da capa dentro das pernas/braços (geometria, sem depender da ordem de camadas).
- Camada "membros" (braços, pernas, botas, armas, ombreiras, faixa) para a composição por profundidade.
"""
import math

import bpy
from mathutils import Vector

import figurino_capa as FA
import figurino_capa2 as F2
from figurino_nilo import _material, _skinned
import figurino_classico as FC

TINT = FA.TINT
CAPE_PREFIX = FA.CAPE_PREFIX
CAPE_IN_FRONT = FA.CAPE_IN_FRONT

N_BONES = F2.N_BONES
JOINT_Z = F2.JOINT_Z
CHAIN_ANGLE = F2.CHAIN_ANGLE
CHAINS = F2.CHAINS
COLS = F2.COLS
WRAP_TOP, WRAP_BOTTOM = F2.WRAP_TOP, F2.WRAP_BOTTOM
BASE_ANGLE = FA.BASE_ANGLE
MIN_CLEAR, MAX_BACK, MAX_SIDE = FA.MIN_CLEAR, F2.MAX_BACK, F2.MAX_SIDE
FREQ = (2.7, 2.1, 1.65, 1.35, 1.15, 1.0)
ZETA = (0.44, 0.34, 0.27, 0.23, 0.21, 0.20)
FOLLOW = 0.74                  # quanto cada osso persegue o de cima (capa2: 0,65): mais atraso descendo
SHOULDER_BACK = 260.0          # graus por metro de recuo do ombro (topo da cadeia daquele lado)
SHOULDER_UP = 140.0            # graus por metro de subida do ombro (respiração: o topo abre)
SHOULDER_SIDE = 160.0          # graus por metro de ombro para fora/dentro (cadeia lateral abre)
FOLD_GAIN = 2.2                # passo (fração da perna para trás) → abertura da dobra daquele lado
LAT_GAIN = 34.0                # graus por m/s de pélvis para o lado: a capa fica para trás no balanço do passo
YAW_GAIN = 0.11                # graus por grau/s de giro da linha dos ombros (laterais abrem/fecham)
BOB_GAIN = 16.0                # graus por m/s de descida da pélvis: a barra "flutua" quando o corpo desce
SOFT = 3.0                     # largura (graus) do limite suave no piso
# Cápsulas do corpo (raio em metros, medidos na malha do Quaternius: 95% dos vértices dentro)
LEG_R = {"thigh": 0.112, "calf": 0.092}
ARM_R = {"upperarm": 0.075, "lowerarm": 0.10}
MARGIN = 0.03                  # folga além do raio (espessura da capa + 1 px)

_rows_z = JOINT_Z + [JOINT_Z[-1]]
_rows_z[-2] = JOINT_Z[-1] + 0.05
_rows_z[-1] = JOINT_Z[-1]
ROWS_Z = _rows_z


def _cape(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for key, side in CHAINS:
        parent = eb["spine_03"]
        a = math.radians(CHAIN_ANGLE * side)
        for i in range(N_BONES):
            r0, r1 = F2._radius(i / N_BONES), F2._radius((i + 1) / N_BONES)
            bone = eb.new(f"manto_{key}_{i}")
            bone.head = Vector((math.sin(a) * r0[0], math.cos(a) * r0[1], JOINT_Z[i]))
            bone.tail = Vector((math.sin(a) * r1[0], math.cos(a) * r1[1], JOINT_Z[i + 1]))
            bone.parent = parent
            bone.use_connect = i > 0
            parent = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    n_rows = len(ROWS_Z)
    verts, weights, folds = [], [], []
    for r, z in enumerate(ROWS_Z):
        t = min(1.0, (1.44 - z) / (1.44 - 0.40))
        wrap = WRAP_TOP + (WRAP_BOTTOM - WRAP_TOP) * t
        rx, ry = F2._radius(t)
        fold_depth = 0.034 * min(1.0, t * 1.6)
        bone_i = min(N_BONES - 1, max(0, r - 1)) if r < n_rows - 1 else N_BONES - 1
        for k in range(COLS):
            s = -1.0 + 2.0 * k / (COLS - 1)
            a_deg = s * wrap
            a = math.radians(a_deg)
            sign = 1 if k % 2 else -1
            fold = fold_depth * sign * (1 - 0.35 * abs(s))
            x, y = math.sin(a) * (rx + fold), math.cos(a) * (ry + fold)
            zz = z
            if r == 0:
                zz -= 0.05 * s * s
            if r == n_rows - 1:
                zz += 0.03 * (k % 2) + 0.04 * s * s
            elif r == n_rows - 2:
                zz += 0.04 * s * s
            verts.append(Vector((x, y, zz)))
            # dobra que abre: o mesmo vinco, mais fundo, começando logo abaixo dos ombros
            extra = 0.030 * sign * min(1.0, 0.25 + t * 1.5) * (1 - 0.25 * abs(s)) if r > 0 else 0.0
            folds.append((s, Vector((math.sin(a), math.cos(a), 0.0)) * extra))
            if r == 0:
                side = "clavicle_l" if s > 0.25 else "clavicle_r" if s < -0.25 else None
                weights.append({"spine_03": 0.5, side: 0.5} if side else {"spine_03": 1.0})
                continue
            wc = max(0.0, 1.0 - abs(a_deg) / CHAIN_ANGLE)
            edge = "d" if a_deg > 0 else "e"
            w = {f"manto_c_{bone_i}": wc}
            if wc < 1.0:
                w[f"manto_{edge}_{bone_i}"] = 1.0 - wc
            if r == 1:
                w = {b: v * 0.78 for b, v in w.items()}
                w["spine_03"] = 0.22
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
    # shape keys das dobras: metade "e" (x<0, lado direito do corpo) e "d" (x>0); o centro entra nas duas
    obj.shape_key_add(name="Basis", from_mix=False)
    for key, want in (("e", -1), ("d", 1)):
        sk = obj.shape_key_add(name="Dobra_" + key, from_mix=False)
        sk.slider_min, sk.slider_max = -0.7, 1.3
        for i, (s, off) in enumerate(folds):
            share = max(0.0, min(1.0, 0.5 + 1.6 * s * want))
            sk.data[i].co = verts[i] + off * share
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.016


def build(rig):
    FC.RIBBONS = FA.RIBBONS
    _cape(rig)
    FA._collar(rig)
    FC._pauldrons(rig)
    FC._ribbons(rig)


# ------------------------------------------------------------------ sinais do corpo (medidos no rig)

SINAIS = {}          # (clipe, u) -> dict; preenchido por preparar_sinais
_BASE = None


def _medir(rig):
    pb = rig.pose.bones
    lr = pb["thigh_l"].head - pb["thigh_r"].head
    lr.z = 0.0
    lr = lr.normalized() if lr.length > 1e-4 else Vector((1, 0, 0))
    back = Vector((0, 0, 1)).cross(lr)
    spine = pb["spine_03"].head
    pelvis = pb["pelvis"].head
    out = {}
    for s, key in (("l", "d"), ("r", "e")):
        v = pb["upperarm_" + s].head - spine
        out["sb_" + key] = v.dot(back)
        out["su_" + key] = v.z
        out["ss_" + key] = v.dot(lr) * (1 if s == "l" else -1)
        out["leg_" + key] = (pb["foot_" + s].head - pelvis).dot(back)
    out["px"] = pelvis.dot(lr)
    out["pz"] = pelvis.z
    sh = pb["upperarm_l"].head - pb["upperarm_r"].head
    out["yaw"] = math.degrees(math.atan2(sh.y, sh.x))
    return out


def preparar_sinais(clips, pose_fn, rig, rest=("repouso", 0.0)):
    """Mede ombros e pés em cada quadro de cada clipe (pose_fn(nome, u) posa o rig)."""
    global _BASE
    if _BASE is None:
        pose_fn(*rest)
        _BASE = _medir(rig)
    for name, clip in clips.items():
        for f in clip["frames"]:
            if f[1] > 0 and (name, f[0]) not in SINAIS:
                pose_fn(name, f[0])
                m = _medir(rig)
                d = {k: m[k] - _BASE[k] for k in m}
                d["piso"] = dict(ULTIMO_PISO)      # ângulo mínimo por osso que as pernas exigem
                SINAIS[(name, f[0])] = d


def _clamp(v, a):
    return max(-a, min(a, v))


def _speed(name, u):
    """Quanto o corpo puxa a capa para trás: as capas antigas não puxavam no andar."""
    if name == "andar":
        return 0.42
    return FA._speed(name, u)


def _extras(name, u):
    s = SINAIS.get((name, u))
    if s is None:
        return 0.0, 0.0, 0.0, {}
    return s.get("px", 0.0), s.get("pz", 0.0), s.get("yaw", 0.0), s.get("piso", {})


def _sinal(name, u):
    s = SINAIS.get((name, u))
    if s is None:
        return {"e": (0.0, 0.0, 0.0), "d": (0.0, 0.0, 0.0)}, {"e": 0.0, "d": 0.0}
    sh, legs = {}, {}
    for key in ("e", "d"):
        sh[key] = (_clamp(s["sb_" + key] * SHOULDER_BACK - s["su_" + key] * SHOULDER_UP, 14.0),
                   _clamp(s["ss_" + key] * SHOULDER_SIDE, 10.0), s["su_" + key])
        legs[key] = _clamp(s["leg_" + key] * FOLD_GAIN, 1.0)
    return sh, legs


# ------------------------------------------------------------------ molas

class _Spring(FA._Spring):
    pass


def simular(seq, twist_of, init=None, final=None):
    """Por quadro: (b0, s0, b5, s5, {cadeia: (bs, ss)}, tempo, vento, inflar, dobras{e,d}).

    Os 4 primeiros valores são da cadeia do centro (topo/barra), no formato das capas anteriores.
    """
    prev = {}

    def targets(name, u, prev_tw, dt):
        tw = twist_of(name, u)
        px, pz, yaw, piso = _extras(name, u)
        rate = 0.0 if prev_tw is None or dt <= 0 else (tw - prev_tw) / dt
        if dt > 0 and prev:
            lat_v, bob_v = (px - prev["px"]) / dt, (pz - prev["pz"]) / dt
            dy = (yaw - prev["yaw"] + 180.0) % 360.0 - 180.0
            yaw_rate = dy / dt
        else:
            lat_v = bob_v = yaw_rate = 0.0
        prev.update(px=px, pz=pz, yaw=yaw)
        sh, legs = _sinal(name, u)
        side = -rate * 0.05 - yaw_rate * YAW_GAIN - lat_v * LAT_GAIN
        back = BASE_ANGLE + 38.0 * _speed(name, u) - max(-0.6, min(0.6, bob_v)) * BOB_GAIN
        return (back, max(-MAX_SIDE, min(MAX_SIDE, side)), tw, _speed(name, u), F2._inflate(name, u), sh, legs, piso)

    tb, ts, tw, sp0, inf0, sh, legs, piso = targets(*seq[0][:2], None, 0)
    keys = [k for k, _ in CHAINS]
    springs = []
    for key in keys:
        springs += [_Spring(f, z, tb) for f, z in zip(FREQ, ZETA)] + [_Spring(f, z, ts) for f, z in zip(FREQ, ZETA)]
    springs += [_Spring(2.0, 0.35, inf0), _Spring(1.2, 0.6, sp0), _Spring(2.2, 0.4, 0.0), _Spring(2.2, 0.4, 0.0)]
    per = 2 * N_BONES
    if init:
        for sp, (x, v) in zip(springs, init):
            sp.x, sp.v = x, v
    out, dt, clock = [], 0.0, 0.0
    for i, (name, u, ticks) in enumerate(seq):
        tb, ts, tw, spd, inf, sh, legs, piso = targets(name, u, tw, dt)
        if i == 0 and init:
            dt = 0.0
        clock += dt
        breath = math.sin(clock * 2 * math.pi / 2.6)
        chains = {}
        for ci, (key, side) in enumerate(CHAINS):
            if key == "c":
                sb = 0.5 * (sh["e"][0] + sh["d"][0])
                ss_ = 0.0
            else:
                sb, ss_ = sh[key][0], sh[key][1] * side
            base = ci * per
            bvals, svals = [], []
            for j in range(N_BONES):
                gb = tb + (sb if j == 0 else 0.0)
                gs = ts + (ss_ if j == 0 else 0.0)
                spb, sps = springs[base + j], springs[base + N_BONES + j]
                if dt <= 0:
                    bvals.append(spb.x)
                    svals.append(sps.x)
                    continue
                if j > 0:
                    gb = (1 - FOLLOW) * gb + FOLLOW * springs[base + j - 1].x
                    gs = (1 - FOLLOW) * gs + FOLLOW * springs[base + N_BONES + j - 1].x
                need = piso.get(f"{key}_{j}", 0.0)
                if need > gb:
                    gb = need + 2.0          # a perna empurra: a mola vai além e volta com atraso
                bvals.append(spb.step(gb, dt))
                svals.append(sps.step(gs, dt))
            chains[key] = (tuple(bvals), tuple(svals))
        extra = springs[3 * per:]
        goals = [inf, spd,
                 0.35 + 0.65 * legs["e"] + 0.18 * breath,
                 0.35 + 0.65 * legs["d"] - 0.18 * breath]
        vals = [sp.step(g, dt) if dt > 0 else sp.x for sp, g in zip(extra, goals)]
        wind = 1.0 + 3.0 * max(0.0, vals[1])
        c = chains["c"]
        out.append((c[0][0], c[1][0], c[0][-1], c[1][-1], chains, clock, wind, max(0.0, vals[0]),
                    {"e": vals[2], "d": vals[3]}))
        dt = ticks / 24.0
    if final is not None:
        tb, ts, tw, spd, inf, sh, legs, piso = targets(*seq[-1][:2], tw, 0)
        for ci, key in enumerate(keys):
            for j in range(N_BONES):
                springs[ci * per + j].step(tb, dt)
                springs[ci * per + N_BONES + j].step(ts, dt)
        for sp, g in zip(springs[3 * per:], (inf, spd, 0.35, 0.35)):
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
    per = 2 * N_BONES          # cadeia do centro = índice 1
    finals4 = {n: [finals[n][per], finals[n][per + N_BONES], finals[n][per + N_BONES - 1],
                   finals[n][2 * per - 1]] for n in names}
    return states, finals4


def simular_clipe(name, clip, twist_of):
    frames = [f for f in clip["frames"] if f[1] > 0]
    seq = [(name, f[0], f[1]) for f in frames]
    if clip["loop"]:
        return simular(seq * 2, twist_of)[len(seq):]
    return simular(seq, twist_of)


ULTIMO_PISO = {}
PISO_Z = None        # altura (armadura) do assento/chão onde a capa pousa (remo: banco do barco); None = sem piso


def _soft_max(x, lo):
    """max(x, lo) suave: perto do piso a capa ainda se move um pouco em vez de travar."""
    z = (x - lo) / SOFT
    return lo + SOFT * (math.log1p(math.exp(z)) if z < 30 else z)


def _dir(back, lr, bb, sv):
    d = Vector((0, 0, -1)) + back * math.tan(math.radians(bb)) + lr * math.tan(math.radians(sv))
    return d.normalized()


def _ray(head, back, lr, bb, sv, length):
    d = _dir(back, lr, bb, sv)
    return [head + d * (length * f) for f in (0.5, 1.0)]


def _segs(rig, arms=False):
    pb = rig.pose.bones
    out = []
    for s in ("l", "r"):
        out.append(("pernas", pb["thigh_" + s].head.copy(), pb["calf_" + s].head.copy(), LEG_R["thigh"]))
        out.append(("pernas", pb["calf_" + s].head.copy(), pb["foot_" + s].head.copy(), LEG_R["calf"]))
        if arms:
            out.append(("bracos", pb["upperarm_" + s].head.copy(), pb["lowerarm_" + s].head.copy(), ARM_R["upperarm"]))
            out.append(("bracos", pb["lowerarm_" + s].head.copy(), pb["hand_" + s].head.copy(), ARM_R["lowerarm"]))
    return out


def _dseg(p, a, b):
    ab = b - a
    t = 0.0 if ab.length_squared < 1e-9 else max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def _penetra(points, segs, margin=0.0):
    worst = 0.0
    for p in points:
        for _, a, b, r in segs:
            worst = max(worst, r + margin - _dseg(p, a, b))
    return worst


def penetracao(rig, limiar=0.01):
    """Vértices da capa (abaixo dos ombros) dentro das pernas/braços: {parte: n}, profundidade máxima (m).

    Medida geométrica no espaço da armadura, independente da direção e da ordem das camadas.
    """
    obj = bpy.data.objects.get(CAPE_PREFIX + "_Capa")
    if obj is None:
        return {"pernas": 0, "bracos": 0}, 0.0
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    mesh = ev.to_mesh()
    to_arm = rig.matrix_world.inverted() @ obj.matrix_world
    segs = _segs(rig, arms=True)
    n_base = len(ROWS_Z) * COLS
    count, worst = {"pernas": 0, "bracos": 0}, 0.0
    for idx, v in enumerate(mesh.vertices):
        if (idx % n_base) // COLS < 2:
            continue
        p = to_arm @ v.co
        for part, a, b, r in segs:
            depth = r - _dseg(p, a, b)
            if depth > limiar:
                count[part] += 1
                worst = max(worst, depth)
                break
    ev.to_mesh_clear()
    return count, round(worst, 4)


LIMB_PREFIXES = ("Male_Ranger_Arms", "Male_Ranger_Legs", "Male_Ranger_Feet", "Weapon_", "Senu_Ombreira", "Senu_Faixa",
                 "Chave_Lanca")


def set_layer(layer):
    """Como figurino_capa.set_layer, mais 'membros': braços, pernas, botas, armas, ombreiras e pontas da faixa."""
    if layer != "membros":
        FA.set_layer(layer)
        return
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.hide_render = not obj.name.startswith(LIMB_PREFIXES + tuple(FA.ARM_PREFIXES))


def pose_cape(rig, state):
    import pose_ops as P
    if state is None or len(state) < 9 or not isinstance(state[4], dict):
        flat = ((BASE_ANGLE,) * N_BONES, (0.0,) * N_BONES)
        state = (BASE_ANGLE, 0.0, BASE_ANGLE, 0.0, {k: flat for k, _ in CHAINS}, 0.0, 1.0, 0.0, {"e": 0.35, "d": 0.35})
    chains, clock, wind, infl, folds = state[4], state[5], state[6], state[7], state[8]
    lr, back, lean = FA._body_axes(rig)
    floor = max(3.0, lean + MIN_CLEAR)
    legs = _segs(rig) if abs(math.degrees(rig.rotation_euler.x)) < 20 else []
    ULTIMO_PISO.clear()
    for key, side in CHAINS:
        bs, ss = chains[key]
        for i in range(N_BONES):
            t = i / (N_BONES - 1)
            # vento no corpo todo da capa: o topo também ondula (pouco), o meio ondula mais
            ripple = wind * (2.0 + 2.4 * t) * F2._noise(clock * (1.8 + 0.6 * wind) - i * 0.8, 1.3 + side * 2.1)
            bb = bs[i] * (0.82 + 0.28 * t) + ripple + infl * (10 + 8 * t) * (1.0 if side == 0 else 0.7)
            bb = min(MAX_BACK, _soft_max(bb, floor))
            spread = side * (4.0 + infl * 20.0 * (0.5 + t))
            flap = side * wind * (1.0 + 1.4 * t) * F2._noise(clock * 2.4 - i * 0.9, 4.0 + side)
            sv = max(-MAX_SIDE, min(MAX_SIDE, ss[i] * (0.75 + 0.5 * t) + spread + flap))
            name = f"manto_{key}_{i}"
            pb = rig.pose.bones[name]
            length = (pb.tail - pb.head).length
            need = bb
            while legs and need < MAX_BACK and _penetra(_ray(pb.head, back, lr, need, sv, length), legs, MARGIN) > 0:
                need += 2.0
            while PISO_Z is not None and need < 88.0 and _ray(pb.head, back, lr, need, sv, length)[-1].z < PISO_Z:
                need += 3.0
            ULTIMO_PISO[f"{key}_{i}"] = need if need > bb else 0.0
            d = _dir(back, lr, need, sv)
            P.aim(rig, name, pb.tail.copy(), pb.head + d * length)
    cape = bpy.data.objects.get(CAPE_PREFIX + "_Capa")
    if cape is not None and cape.data.shape_keys:
        kb = cape.data.shape_keys.key_blocks
        gust = 0.12 * wind * F2._noise(clock * 2.1, 7.0)
        for key in ("e", "d"):
            kb["Dobra_" + key].value = max(-0.7, min(1.3, folds[key] + gust))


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
