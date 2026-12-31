"""Corpo e figurino das Irmãs do Eco (carpideiras) no rig v12 do Senu.

Só o esqueleto vem do glb; todas as malhas do Senu saem e entram as daqui:
  corpo     vestido de linho até o chão (barra suja de cinza), alças, colar e faixa na cintura, braços nus,
            antebraços enfaixados, mãos grandes, rosto coberto de cinza com o rastro das lágrimas
  cabelo    calota + mechas soltas até o quadril (cordas simuladas)
  fitas     uma em cada mão, mais as pontas da cintura e da faixa da testa (cordas simuladas)
Peças presas a osso usam peso; saia, mechas e fitas são refeitas a cada quadro (`atualizar`), em vez de ossos extras.

Medidas em unidades da armadura: frente = -Y, direita dela = -X, cima = +Z; repouso em T.
Cada material emite um ÍNDICE (R = material, G = tom, B = parte), lido por render_irmas.py.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector

import paleta

ESCALA = 1.34                 # Senu usa 1,1236: a Irmã fica cerca de 1/3 mais alta na tela
OMBRO_DENTRO = 0.045          # o rig é masculino: aproxima os ombros
CABECA = 1.20
PARTES = {"cabeca": 1, "cabelo": 2, "vestido": 3, "braco_r": 4, "braco_l": 5, "fita": 6, "faixa": 7}
N = 12                        # pontos por corda
LADOS = 6

# Cordas: osso de prende, ponto no repouso, comprimento, raio (largura, espessura), material, parte.
CORDAS = []


def _corda(nome, osso, ponto, compr, raio, mat, parte, tipo):
    CORDAS.append({"nome": nome, "osso": osso, "ponto": Vector(ponto), "compr": compr, "raio": raio, "mat": mat,
                   "parte": parte, "tipo": tipo})


_corda("fita_r", "hand_r", (-0.735, 0.065, 1.45), 1.55, (0.062, 0.026), "fita", "fita", "fita")
_corda("fita_l", "hand_l", (0.735, 0.065, 1.45), 1.25, (0.062, 0.026), "fita", "fita", "fita")
for _i, _g in enumerate((-88, -62, -38, -14, 14, 38, 62, 88)):
    _a = math.radians(_g)
    _corda("mecha_%d" % _i, "Head", (math.sin(_a) * 0.098, 0.012 + math.cos(_a) * 0.108, 1.70),
           0.94 - 0.34 * (_g / 100) ** 2 + 0.06 * (_i % 2), (0.052, 0.046), "cabelo", "cabelo", "cabelo")
for _s, _n in ((-1, "r"), (1, "l")):
    _corda("franja_" + _n, "Head", (_s * 0.116, -0.022, 1.71), 0.40 + 0.05 * (_s > 0), (0.030, 0.034), "cabelo", "cabelo", "cabelo")
    _corda("cinto_" + _n, "pelvis", (0.035 + _s * 0.030, -0.135, 1.03), 0.60 + 0.08 * (_s > 0), (0.040, 0.018), "faixa", "faixa", "pano")
    _corda("testa_" + _n, "Head", (_s * 0.030, 0.142, 1.755), 0.50 + 0.06 * (_s > 0), (0.036, 0.018), "faixa", "faixa", "cabelo")


# ------------------------------------------------------------------ materiais por índice

def _lin(nivel):
    c = nivel / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _material(nome, parte):
    """Emissão do índice; o tom (G) sai do mesmo N.L e dos mesmos limiares do Senu (senu_rig)."""
    import senu_rig as R
    chave = "Irma_%s_%s" % (nome, parte)
    if chave in bpy.data.materials:
        return bpy.data.materials[chave]
    mat = bpy.data.materials.new(chave)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out, emit = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    geo, dot = nt.nodes.new("ShaderNodeNewGeometry"), nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = R.LIGHT
    remap, ramp = nt.nodes.new("ShaderNodeMapRange"), nt.nodes.new("ShaderNodeValToRGB")
    remap.inputs["From Min"].default_value, remap.inputs["From Max"].default_value = -1, 1
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    r, b = _lin(20 + 20 * paleta.MATERIAIS.index(nome)), _lin(20 + 20 * PARTES[parte])
    els[0].position, els[0].color = 0.0, (r, _lin(20), b, 1)
    els[1].position, els[1].color = (R.THRESHOLDS[0] + 1) / 2, (r, _lin(120), b, 1)
    e3 = els.new((R.THRESHOLDS[1] + 1) / 2)
    e3.color = (r, _lin(220), b, 1)
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    nt.links.new(dot.outputs["Value"], remap.inputs["Value"])
    nt.links.new(remap.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


# ------------------------------------------------------------------ malhas presas aos ossos

class Peca:
    """Acumula anéis e remendos com peso por osso e material; vira uma malha só."""

    def __init__(self, nome, parte):
        self.nome, self.parte, self.v, self.w, self.f, self.mi, self.mats = nome, parte, [], [], [], [], []

    def _m(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def aneis(self, lista, mat, seg=14, eixo="z", fecha=(True, True), falta=None):
        """lista: (pos no eixo, centro a, centro b, raio a, raio b, pesos). eixo z -> a=x,b=y; eixo x -> a=y,b=z."""
        base, m = len(self.v), self._m(mat)
        for p, ca, cb, ra, rb, w in lista:
            for i in range(seg):
                t = 2 * math.pi * i / seg
                a, b = ca + math.sin(t) * ra, cb - math.cos(t) * rb
                self.v.append(Vector((a, b, p)) if eixo == "z" else Vector((p, a, b)))
                self.w.append(w)
        for r in range(len(lista) - 1):
            for i in range(seg):
                a, b = base + r * seg + i, base + r * seg + (i + 1) % seg
                face = (a, b, b + seg, a + seg)
                if falta and falta(sum((self.v[j] for j in face), Vector((0, 0, 0))) / 4):
                    continue
                self.f.append(face)
                self.mi.append(m)
        for k, r in ((0, 0), (1, len(lista) - 1)):
            if fecha[k]:
                self.f.append(tuple(base + r * seg + i for i in range(seg)))
                self.mi.append(m)

    def elipse(self, c, ra, rb, mat, w, normal=(0, -1, 0), seg=8):
        """Remendo chato (olho, boca, lágrima) virado para `normal`."""
        n = Vector(normal).normalized()
        u = Vector((0, 0, 1)).cross(n).normalized()
        k = n.cross(u)
        base, m = len(self.v), self._m(mat)
        for i in range(seg):
            t = 2 * math.pi * i / seg
            self.v.append(Vector(c) + u * math.cos(t) * ra + k * math.sin(t) * rb)
            self.w.append(w)
        self.f.append(tuple(base + i for i in range(seg)))
        self.mi.append(m)

    def esfera(self, c, r, mat, w, seg=10, voltas=6, falta=None):
        lista = []
        for j in range(voltas + 1):
            t = math.pi * j / voltas
            s = max(math.sin(t), 0.02)
            lista.append((c[2] + math.cos(t) * r[2], c[0], c[1], r[0] * s, r[1] * s, w))
        self.aneis(lista, mat, seg, falta=falta)

    def objeto(self, rig, liso=True, orienta=True):
        mesh = bpy.data.meshes.new(self.nome)
        mesh.from_pydata([tuple(v) for v in self.v], [], self.f)
        for m in self.mats:
            mesh.materials.append(_material(m, self.parte))
        mesh.polygons.foreach_set("material_index", self.mi)
        mesh.polygons.foreach_set("use_smooth", [liso] * len(self.f))
        mesh.update()
        if orienta:
            _normais_para_fora(mesh)
        obj = bpy.data.objects.new(self.nome, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent, obj.matrix_parent_inverse = rig, Matrix.Identity(4)
        for i, ws in enumerate(self.w):
            for osso, w in ws.items():
                (obj.vertex_groups.get(osso) or obj.vertex_groups.new(name=osso)).add([i], w, "REPLACE")
        obj.modifiers.new("Armature", "ARMATURE").object = rig
        return obj


def _normais_para_fora(mesh):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()


def _tronco(rig):
    p = Peca("Irma_Tronco", "vestido")
    s3, s2, s1, pv = {"spine_03": 1.0}, {"spine_02": 1.0}, {"spine_01": 1.0}, {"pelvis": 1.0}
    # pele do colo e do pescoço
    p.aneis([(1.36, 0, 0.005, .128, .098, s3), (1.44, 0, 0.018, .145, .085, s3), (1.485, 0, 0.026, .105, .066, s3),
             (1.52, 0, 0.026, .050, .048, {"neck_01": .5, "spine_03": .5}), (1.62, 0, 0.012, .046, .046, {"neck_01": 1.0})], "pele")
    # vestido justo do busto à cintura
    p.aneis([(0.97, 0, 0.025, .152, .128, pv), (1.06, 0, 0.012, .118, .100, {"pelvis": .4, "spine_01": .6}),
             (1.15, 0, 0.0, .110, .094, s1), (1.26, 0, -0.006, .126, .108, s2), (1.34, 0, -0.008, .144, .120, s3),
             (1.405, 0, 0.004, .146, .106, s3)], "linho", seg=16)
    p.objeto(rig)
    c = Peca("Irma_Colar", "faixa")
    c.aneis([(1.505, 0, 0.022, .076, .070, s3), (1.475, 0, 0.016, .128, .104, s3), (1.435, 0, 0.008, .150, .118, s3),
             (1.428, 0, 0.008, .140, .108, s3)], "faixa", seg=16, fecha=(False, False))
    c.aneis([(1.105, 0, 0.008, .124, .108, s1), (1.075, 0, 0.010, .134, .117, {"pelvis": .5, "spine_01": .5}),
             (1.015, 0, 0.016, .150, .130, pv)], "faixa", seg=16, fecha=(False, False))
    c.objeto(rig)


def _bracos(rig):
    for s, k in ((-1, "r"), (1, "l")):
        p = Peca("Irma_Braco_" + k, "braco_" + k)
        U, L, H = {"upperarm_" + k: 1.0}, {"lowerarm_" + k: 1.0}, {"hand_" + k: 1.0}
        J = {"upperarm_" + k: .5, "lowerarm_" + k: .5}
        # manga curta de linho sobre o ombro: fecha o vestido e apaga o ombro largo do rig
        p.aneis([(s * .150, .060, 1.450, .056, .062, U), (s * .205, .068, 1.456, .064, .066, U), (s * .265, .071, 1.456, .060, .060, U)],
                "linho", seg=10, eixo="x")
        p.aneis([(s * .24, .068, 1.456, .046, .048, U), (s * .33, .072, 1.456, .042, .043, U),
                 (s * .425, .073, 1.456, .036, .037, J), (s * .462, .073, 1.456, .037, .038, J), (s * .52, .070, 1.456, .037, .038, L),
                 (s * .60, .067, 1.456, .030, .031, L), (s * .690, .065, 1.456, .024, .026, L)], "pele", seg=10, eixo="x")
        # antebraço enfaixado: duas voltas largas de fita
        for a, b in ((.545, .592), (.632, .688)):
            p.aneis([(s * a, .067, 1.456, .043, .044, L), (s * b, .066, 1.456, .040, .041, L)], "fita", seg=10, eixo="x")
        # mão grande: palma, dedos juntos e polegar
        p.aneis([(s * .683, .065, 1.456, .026, .024, H), (s * .725, .062, 1.456, .046, .026, H), (s * .765, .060, 1.456, .050, .022, H),
                 (s * .815, .060, 1.456, .044, .016, H), (s * .850, .060, 1.456, .022, .010, H)], "pele", seg=8, eixo="x")
        p.aneis([(s * .705, .030, 1.456, .016, .016, H), (s * .745, .002, 1.456, .017, .015, H), (s * .780, -.010, 1.456, .010, .010, H)],
                "pele", seg=6, eixo="x")
        p.objeto(rig)


def _cabeca(rig):
    H = {"Head": 1.0}
    p = Peca("Irma_Cabeca", "cabeca")
    p.aneis([(1.555, 0, -0.052, .024, .026, H), (1.578, 0, -0.040, .050, .052, H), (1.625, 0, -0.020, .078, .084, H),
             (1.69, 0, -0.004, .092, .106, H), (1.75, 0, 0.004, .094, .108, H), (1.81, 0, 0.008, .072, .084, H),
             (1.835, 0, 0.010, .030, .040, H)], "cinza", seg=16)
    p.objeto(rig)
    f = Peca("Irma_Rosto", "cabeca")
    for s in (-1, 1):
        n = (s * .34, -1, 0)
        f.elipse((s * .043, -.118, 1.692), .027, .021, "olho", H, n)
        f.elipse((s * .046, -.110, 1.640), .012, .044, "lagrima", H, n)
    f.objeto(rig, orienta=False)
    b = Peca("Irma_Boca", "cabeca")
    b.elipse((0, -.1085, 1.612), .024, .010, "boca", H, (0, -1, -.25))
    boca = b.objeto(rig, orienta=False)
    boca.shape_key_add(name="Basis")
    aberta = boca.shape_key_add(name="aberta")
    for i, v in enumerate(boca.data.vertices):
        aberta.data[i].co = Vector((v.co.x * 1.15, v.co.y - .004, 1.606 + (v.co.z - 1.612) * 3.4))
    c = Peca("Irma_Calota", "cabelo")
    c.esfera((0, .014, 1.722), (.116, .130, .140), "cabelo", H, seg=22, voltas=12,
             falta=lambda q: (q.y < -.020 and q.z < 1.775 and abs(q.x) < .112) or q.z < 1.64)
    for i, v in enumerate(c.v):         # gomos: a luz quebra em mechas e a calota não vira capacete
        v.x, v.y = v.x * (1.05 if i % 2 else .94), .014 + (v.y - .014) * (1.05 if i % 2 else .94)
    c.objeto(rig, liso=False)
    t = Peca("Irma_Testa", "faixa")
    t.aneis([(1.756, 0, .010, .126, .142, H), (1.786, 0, .012, .124, .138, H)], "faixa", seg=20, fecha=(False, False))
    t.objeto(rig)


def _pes(rig):
    for s, k in ((-1, "r"), (1, "l")):
        p = Peca("Irma_Pe_" + k, "vestido")
        F, B = {"foot_" + k: 1.0}, {"ball_" + k: 1.0}
        x = s * .091
        p.aneis([(.150, x, .085, .036, .040, F), (.085, x, .070, .040, .052, F), (.050, x, .020, .044, .100, F),
                 (.022, x, -.045, .046, .125, F), (.004, x, -.050, .044, .120, B)], "pele", seg=10)
        p.objeto(rig)


# ------------------------------------------------------------------ malhas refeitas a cada quadro

SAIA_SEG, SAIA_NIVEIS = 28, 9


def _malha_livre(rig, nome, nv, faces, mats, mi, parte, liso):
    mesh = bpy.data.meshes.new(nome)
    mesh.from_pydata([(i * 1e-4, 0, 0) for i in range(nv)], [], faces)
    for m in mats:
        mesh.materials.append(_material(m, parte))
    mesh.polygons.foreach_set("material_index", mi)
    mesh.polygons.foreach_set("use_smooth", [liso] * len(faces))
    obj = bpy.data.objects.new(nome, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent, obj.matrix_parent_inverse = rig, Matrix.Identity(4)
    return obj


def _livres(rig):
    faces, mi = [], []
    for r in range(SAIA_NIVEIS - 1):
        for i in range(SAIA_SEG):
            a, b = r * SAIA_SEG + i, r * SAIA_SEG + (i + 1) % SAIA_SEG
            faces.append((a, a + SAIA_SEG, b + SAIA_SEG, b))
            mi.append(1 if r == SAIA_NIVEIS - 2 or (r == SAIA_NIVEIS - 3 and i % 5 in (0, 1)) else 0)
    _malha_livre(rig, "Irma_Saia", SAIA_SEG * SAIA_NIVEIS, faces, ["linho", "barra"], mi, "vestido", False)
    for c in CORDAS:
        faces = []
        for r in range(N - 1):
            for i in range(LADOS):
                a, b = r * LADOS + i, r * LADOS + (i + 1) % LADOS
                faces.append((a, b, b + LADOS, a + LADOS))
        faces += [tuple(range(LADOS))[::-1], tuple(range((N - 1) * LADOS, N * LADOS))]
        _malha_livre(rig, "Irma_Corda_" + c["nome"], N * LADOS, faces, [c["mat"]], [0] * len(faces), c["parte"], c["mat"] == "cabelo")


TINT = {}


def build(rig):
    for obj in list(bpy.data.objects):
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
    _tronco(rig)
    _bracos(rig)
    _cabeca(rig)
    _pes(rig)
    _livres(rig)
    rig.scale = (ESCALA,) * 3


# ------------------------------------------------------------------ corpo -> dados da simulação e da saia

def ponto_do_osso(rig, osso, repouso):
    return rig.pose.bones[osso].matrix @ (rig.data.bones[osso].matrix_local.inverted() @ Vector(repouso))


def medir(rig):
    """Tudo o que panos e saia precisam da pose atual (espaço da armadura)."""
    pb = rig.pose.bones
    giro = (pb["pelvis"].matrix.to_quaternion() @ rig.data.bones["pelvis"].matrix_local.to_quaternion().inverted()) @ Vector((0, -1, 0))
    return {
        "ancoras": np.array([ponto_do_osso(rig, c["osso"], c["ponto"]) for c in CORDAS]),
        "cintura": np.array(ponto_do_osso(rig, "pelvis", (0, 0.016, 1.03))),
        "pernas": [[np.array(pb[o + s].head) for o in ("thigh_", "calf_", "foot_")] for s in ("l", "r")],
        "frente": math.atan2(giro.x, -giro.y),
        "peito": np.array(ponto_do_osso(rig, "spine_03", (0, 0.0, 1.40))),
        "cabeca": np.array(ponto_do_osso(rig, "Head", (0, 0.008, 1.71))),
        "bracos": [tuple(np.array(pb[o + s].head) for o in ("upperarm_", "lowerarm_", "hand_")) for s in ("l", "r")],
    }


def raio_da_saia(t):
    """Raios (x, y) da saia parada na altura relativa t (0 cintura, 1 barra)."""
    quadril = min(1.0, t / .16)
    return .118 + .052 * quadril + .085 * max(0, t - .16), .100 + .044 * quadril + .065 * max(0, t - .16)


def saia(m, barra):
    """Anéis da saia: envolvem as duas pernas (função de apoio) e a barra atrasa em relação ao corpo."""
    topo = m["cintura"] + np.array([0, 0, .03])
    dobra = max(0.0, 1.0 - (topo[2] - .02) / 1.04)       # ajoelhada: o linho que sobra abre no chão
    cf, sf = math.cos(m["frente"]), math.sin(m["frente"])
    verts = []
    for r in range(SAIA_NIVEIS):
        t = r / (SAIA_NIVEIS - 1)
        z = topo[2] + (.018 - topo[2]) * t
        rx, ry = raio_da_saia(t)
        rx, ry = rx + .34 * dobra * t, ry + .34 * dobra * t
        pts = []
        for hip, knee, ankle in m["pernas"]:
            if z >= knee[2]:
                k = (hip[2] - z) / max(hip[2] - knee[2], 1e-3)
                pts.append(hip + (knee - hip) * min(max(k, 0), 1))
            else:
                k = (knee[2] - z) / max(knee[2] - ankle[2], 1e-3)
                pts.append(knee + (ankle - knee) * min(max(k, 0), 1))
        meio = (pts[0] + pts[1]) / 2
        k = min(1.0, t * 1.6)
        c = [topo[j] + (meio[j] - topo[j]) * k + barra[j] * t * t for j in (0, 1)]
        for i in range(SAIA_SEG):
            a = 2 * math.pi * i / SAIA_SEG
            lx, ly = math.sin(a), -math.cos(a)                          # local: 0 = frente dela
            dx, dy = lx * cf - ly * sf, lx * sf + ly * cf
            rr = 1.0 / math.sqrt((lx / rx) ** 2 + (ly / ry) ** 2)
            if t > .15:
                rr = max(rr, max((p[0] - c[0]) * dx + (p[1] - c[1]) * dy for p in pts) + .062 + .02 * t)
            rr *= 1 + (.075 * min(1, t * 2)) * (1 if i % 2 else -1)       # pregas
            cauda = max(0.0, ly) ** 2 * .06 * max(0, t - .55) / .45       # o linho arrasta atrás
            zz = z + (.030 * max(0.0, -ly) + .018 * (i % 3 == 0) if r == SAIA_NIVEIS - 1 else 0)
            verts.append((c[0] + dx * (rr + cauda), c[1] + dy * (rr + cauda), zz))
    return verts


def _tubo(pts, raio, torce, cabelo):
    """Fita ou mecha: seção elíptica transportada ao longo da corda, sem virar do avesso."""
    verts = []
    tang = np.gradient(pts, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-6)
    ref = np.array([1.0, 0.0, 0.0]) if abs(tang[0][0]) < .8 else np.array([0, 1.0, 0])
    for r in range(len(pts)):
        s = r / (len(pts) - 1)
        ref = ref - tang[r] * ref.dot(tang[r])
        ref = ref / max(np.linalg.norm(ref), 1e-6)
        lado = np.cross(tang[r], ref)
        a0 = torce * s
        u, k = ref * math.cos(a0) + lado * math.sin(a0), lado * math.cos(a0) - ref * math.sin(a0)
        if cabelo:
            g = .85 + .35 * math.sin(math.pi * min(1, s / .67)) if s < .67 else .85 * (1 - (s - .67) / .33) ** .7 + .10
        else:
            g = .55 if r == 0 else 1.0 if r < len(pts) - 1 else .75
        for i in range(LADOS):
            b = 2 * math.pi * i / LADOS
            verts.append(tuple(pts[r] + u * math.cos(b) * raio[0] * g + k * math.sin(b) * raio[1] * g))
    return verts


def _escreve(nome, verts):
    mesh = bpy.data.objects[nome].data
    mesh.vertices.foreach_set("co", np.array(verts, np.float32).ravel())
    mesh.update()


def atualizar(rig, m, estado):
    """Refaz saia, mechas e fitas para o quadro. estado = (pontos das cordas, desvio da barra)."""
    pontos, barra = estado
    _escreve("Irma_Saia", saia(m, barra))
    for c, pts in zip(CORDAS, pontos):
        torce = 3.4 if c["tipo"] == "fita" else .6 if c["mat"] == "faixa" else 0.0
        _escreve("Irma_Corda_" + c["nome"], _tubo(pts, c["raio"], torce, c["mat"] == "cabelo"))


def abrir_boca(quanto):
    bpy.data.objects["Irma_Boca"].data.shape_keys.key_blocks["aberta"].value = max(0.0, min(1.0, quanto))
