"""Capa v4 do Senu (30/12/2026): pano de verdade, que encosta no corpo em vez de entrar nele.

Pedido do Kauã: a capa ainda entrava no corpo ao bater e ao correr. Até a capa3 a malha atravessava tronco, braços e
pernas, e a composição por direção escondia isso trocando a ordem das camadas; sobravam buracos (tronco aparecendo
no meio da capa) e cortes secos na perna.

- As molas e os sinais da capa3 continuam e dão só a forma desejada de cada quadro (malha-guia, nunca renderizada).
- Um pano (`_tecido`) persegue essa guia em passos curtos entre os quadros: não estica, não dobra demais e é
  empurrado para fora do corpo (cápsulas de tronco, cabeça, braços, pernas e pés). Ele sempre começa atrás do corpo,
  então nunca fica do lado errado de um membro; a perna que sobe para trás levanta a capa.
- A capa cai pelas costas, atrás dos braços (WRAP menor): os braços não ficam mais presos dentro dela.
- Como a malha não entra no corpo, a imagem usa a profundidade real em todas as direções (sem regra por direção).
Tudo assado nos quadros; nada de física em tempo de jogo.
"""
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import figurino_capa as FA
import figurino_capa2 as F2
import figurino_capa3 as F3
import figurino_classico as FC
from figurino_nilo import _material

TINT = F3.TINT
CAPE_PREFIX = F3.CAPE_PREFIX
CAPE_IN_FRONT = F3.CAPE_IN_FRONT
PRED = F3.PRED
medir_saltos = F3.medir_saltos
WRAP = (82.0, 88.0)            # abertura em volta das costas (ombros, barra), em graus
GUIA = CAPE_PREFIX + "_Capa"
MALHA = CAPE_PREFIX + "_Pano"
SUB = 2                        # subdivisão da malha-guia
AMOSTRAS = 3                   # poses medidas por tick (1/24 s): giros rápidos precisam do caminho inteiro
PASSOS = 6                     # passos do pano por tick
ITER = 11
FOLGA = 0.022                  # espessura da capa + folga
# (parte, osso inicial, osso final, raio)
CAPSULAS = (
    ("tronco", "pelvis", "spine_02", 0.165), ("tronco", "spine_02", "spine_03", 0.175),
    ("tronco", "thigh_l", "thigh_r", 0.150),
    ("peito", "spine_03", "neck_01", 0.170),
    ("ombros", "upperarm_l", "upperarm_r", 0.135), ("ombros", "neck_01", "Head", 0.080),
    ("pernas", "thigh_l", "calf_l", 0.112), ("pernas", "thigh_r", "calf_r", 0.112),
    ("pernas", "calf_l", "foot_l", 0.092), ("pernas", "calf_r", "foot_r", 0.092),
    ("pernas", "foot_l", "ball_l", 0.075), ("pernas", "foot_r", "ball_r", 0.075),
    ("bracos", "upperarm_l", "lowerarm_l", 0.075), ("bracos", "upperarm_r", "lowerarm_r", 0.075),
    ("bracos", "lowerarm_l", "hand_l", 0.085), ("bracos", "lowerarm_r", "hand_r", 0.085),
)
BOLSA = "Senu_Bolsa_de_Escrita"      # presa à pélvis; entra como mais uma cápsula
RAIOS = np.array([c[3] for c in CAPSULAS] + [0.080])
# Peças que tocam a capa por natureza (gola, ombreiras, faixa da cabeça) ou que passam por trás dela (armas).
COSTURA = (CAPE_PREFIX, "Senu_Xale", "Senu_Ombreira", "Senu_Faixa", "Weapon_", "Chave_Lanca")
CORPO = ("Male_Ranger_Body", "Male_Ranger_Legs", "Male_Ranger_Feet", "Male_Ranger_Arms", "Senu_Bolsa")
_ctx = {}


def _grade(p):
    """Sobe a malha-guia (linhas x colunas) para a malha do pano, por interpolação linear."""
    p = np.asarray(p, float).reshape(len(F3.ROWS_Z), F3.COLS, 3)
    for eixo in (0, 1):
        n = p.shape[eixo]
        pos = np.linspace(0, n - 1, (n - 1) * SUB + 1)
        i = np.minimum(pos.astype(int), n - 2)
        f = (pos - i).reshape((-1, 1, 1) if eixo == 0 else (1, -1, 1))
        p = np.take(p, i, eixo) * (1 - f) + np.take(p, i + 1, eixo) * f
    return p


def _raio_costas(t):
    """(rx, ry) da capa: nos ombros passa por fora das costas da túnica (na capa2/3 nascia dentro delas)."""
    return 0.215 + 0.105 * min(1, t * 1.4), 0.212 + 0.06 * min(1, t * 1.4)


def build(rig):
    F2._radius = _raio_costas
    F3.WRAP_TOP, F3.WRAP_BOTTOM = WRAP
    F3.build(rig)
    guia = bpy.data.objects[GUIA]
    guia.modifiers.remove(guia.modifiers["Espessura"])
    guia.hide_render = True
    base = _grade([v.co for v in guia.data.shape_keys.key_blocks["Basis"].data])
    nl, nc = base.shape[:2]
    faces = [(r * nc + k, r * nc + k + 1, (r + 1) * nc + k + 1, (r + 1) * nc + k) for r in range(nl - 1) for k in range(nc - 1)]
    mesh = bpy.data.meshes.new(MALHA)
    mesh.from_pydata([tuple(v) for v in base.reshape(-1, 3)], [], faces)
    obj = bpy.data.objects.new(MALHA, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig
    mesh.materials.append(_material("Senu_manto_petroleo", FC.CAPE_RGB))
    mesh.materials.append(_material("Senu_manto_debrum", FC.TRIM_RGB))
    for i, poly in enumerate(mesh.polygons):
        poly.material_index = int(i // (nc - 1) >= nl - 1 - SUB)
    obj.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.016
    _ctx.clear()
    bolsa = bpy.data.objects[BOLSA]
    m = rig.matrix_world.inverted() @ bolsa.matrix_world
    pts = np.array([m @ v.co for v in bolsa.data.vertices])
    meio, alto = (pts.min(0) + pts.max(0)) / 2, (pts[:, 2].max() - pts[:, 2].min()) / 4
    _ctx.update(base=base, rig=rig, bolsa=[Vector(meio + [0, 0, s * alto]) for s in (1, -1)])


# ------------------------------------------------------------------ pano

def _segmentos(rig):
    pb = rig.pose.bones
    out = []
    for _, a, b, _r in CAPSULAS:
        out.append((tuple(pb[a].head), tuple(pb[b].head)))
    m = pb["pelvis"].matrix @ rig.data.bones["pelvis"].matrix_local.inverted()
    out.append(tuple(tuple(m @ v) for v in _ctx["bolsa"]))
    return np.array(out)


def _empurra(x, seg, raio, livre):
    """Tira das cápsulas os vértices que entraram; livre[v, c] desliga pares presos por natureza (ombro x gola)."""
    a, ab = seg[:, 0], seg[:, 1] - seg[:, 0]
    q = x[:, None] - a[None]
    t = np.clip((q * ab).sum(-1) / np.maximum((ab * ab).sum(-1), 1e-9), 0, 1)
    d = q - t[..., None] * ab
    dist = np.sqrt((d * d).sum(-1)) + 1e-9
    fundo = np.where(livre, 0.0, raio - dist)
    c = fundo.argmax(1)
    v = np.arange(len(x))
    f = np.maximum(fundo[v, c], 0.0)
    return x + d[v, c] / dist[v, c][:, None] * f[:, None]


class _Pano:
    def __init__(self, base):
        self.nl, self.nc = base.shape[:2]
        self.lig = []
        idx = np.arange(self.nl * self.nc).reshape(self.nl, self.nc)
        b = base.reshape(-1, 3)

        def par(i, j, puxa, solta):
            for cor in (0, 1):                 # vizinhos em duas cores: nenhum vértice repete no lote
                sel = np.zeros(i.shape, bool)
                (sel[cor::2] if puxa_eixo == 0 else sel[:, cor::2])[...] = True
                a, c = i[sel], j[sel]
                if len(a):
                    self.lig.append((a, c, np.linalg.norm(b[a] - b[c], axis=1), puxa, solta))
        puxa_eixo = 0
        par(idx[:-1], idx[1:], 1.0, 0.6)
        puxa_eixo = 1
        par(idx[:, :-1], idx[:, 1:], 1.0, 0.25)
        # vizinho a dois passos: só impede dobra fechada
        for a, c, forca in ((idx[:-2], idx[2:], 0.20), (idx[:, :-2], idx[:, 2:], 0.06)):
            eixo = 0 if a.shape[0] != self.nl else 1
            for cor in range(4):
                sel = np.zeros(a.shape, bool)
                (sel if eixo == 0 else sel.T)[cor::4] = True
                i, j = a[sel], c[sel]
                if len(i):
                    self.lig.append((i, j, np.linalg.norm(b[i] - b[j], axis=1) * 0.8, 0.0, forca))
        # nenhum ponto se afasta da costura mais que o próprio comprimento (a capa não vira elástico na cambalhota)
        g3 = base[1:] - base[:-1]
        arco = np.vstack([np.zeros((1, self.nc)), np.cumsum(np.linalg.norm(g3, axis=2), 0)])
        costura = SUB // 2
        self.topo = np.tile(idx[costura], self.nl)
        self.alcance = np.maximum(arco - arco[costura], 0.0).ravel() * 1.03
        linha = np.repeat(np.arange(self.nl), self.nc) / SUB
        self.preso = linha < 0.99              # primeira faixa: costurada nos ombros
        self.guia = np.where(self.preso, 1.0, np.interp(linha, [1, 3, 7], [0.22, 0.12, 0.08]))[:, None]
        self.livre = np.zeros((self.nl * self.nc, len(RAIOS)), bool)
        for k, c in enumerate(CAPSULAS):
            if c[0] in ("ombros", "bracos"):
                self.livre[linha < 1.01, k] = True
        self.livre[self.preso] = True

    def passo(self, x, v, alvo, seg, raio):
        y = x + v
        # guia que caiu dentro do corpo (cambalhota, giro) quase não puxa: quem manda ali é o contato
        dentro = np.abs(_empurra(alvo, seg, raio, self.livre) - alvo).sum(1) > 0.03
        y += (alvo - y) * np.where(dentro[:, None] & ~self.preso[:, None], self.guia * 0.15, self.guia)
        w = np.where(self.preso, 0.0, 1.0)
        for _ in range(ITER):
            for i, j, l0, puxa, solta in self.lig:
                d = y[j] - y[i]
                n = np.sqrt((d * d).sum(1)) + 1e-9
                e = n - l0
                e *= np.where(e > 0, puxa, solta)
                wi, wj = w[i], w[j]
                s = (e / n / np.maximum(wi + wj, 1e-9))[:, None] * d
                y[i] += s * wi[:, None]
                y[j] -= s * wj[:, None]
            d = y - y[self.topo]
            n = np.sqrt((d * d).sum(1)) + 1e-9
            y = np.where(self.preso[:, None], y, y[self.topo] + d * np.minimum(1.0, self.alcance / n)[:, None])
            y = _empurra(y, seg, raio, self.livre)
        return y, (y - x) * 0.90


OMBROS = next(i for i, c in enumerate(CAPSULAS) if c[1] == "upperarm_l")
ACOMPANHA = 0.85               # parte do giro do corpo que o pano faz junto (o resto vira atraso)


def _gira(x, v, antes, depois):
    """Giro rápido do corpo leva a capa junto; sem isso, meia-volta em dois quadros enrola o pano no tronco."""
    a, b = antes[OMBROS, 0] - antes[OMBROS, 1], depois[OMBROS, 0] - depois[OMBROS, 1]
    if min(np.hypot(*a[:2]), np.hypot(*b[:2])) < 0.12:
        return x, v
    g = math.atan2(b[1], b[0]) - math.atan2(a[1], a[0])
    g = ((g + math.pi) % (2 * math.pi) - math.pi) * ACOMPANHA
    c, s = math.cos(g), math.sin(g)
    m = np.array([[c, s, 0], [-s, c, 0], [0, 0, 1.0]])
    eixo = antes[OMBROS].mean(0)
    return (x - eixo) @ m + eixo, v @ m


def _tecido(quadros):
    """quadros: [(alvo, segmentos de cada amostra, ticks)]; devolve a malha no início de cada quadro."""
    pano = _ctx.setdefault("pano", None) or _Pano(_ctx["base"])
    _ctx["pano"] = pano
    raio = RAIOS + FOLGA
    alvo, seg = quadros[0][0], quadros[0][1][0]
    # começa bem atrás do corpo e pousa: nenhum vértice nasce do lado errado
    recuo = np.clip(np.repeat(np.arange(pano.nl), pano.nc) / SUB - 1, 0, 3)[:, None] * np.array([0, 0.16, 0])
    x, v = alvo + recuo, np.zeros_like(alvo)
    for _ in range(50):
        x, v = pano.passo(x, v * 0.8, alvo, seg, raio)
    out, ultimo = [], seg
    for i, (alvo, segs, ticks) in enumerate(quadros):
        out.append(x.copy())
        prox = quadros[min(i + 1, len(quadros) - 1)]
        segs = segs + [prox[1][0]]
        n = ticks * PASSOS
        for k in range(1, n + 1):
            f = k / n
            j, r = divmod(k * AMOSTRAS, PASSOS)
            seg = segs[j] if r == 0 else segs[j] + (segs[j + 1] - segs[j]) * (r / PASSOS)
            x, v = _gira(x, v, ultimo, seg)
            ultimo = seg
            x, v = pano.passo(x, v, alvo + (prox[0] - alvo) * f, seg, raio)
    return out


def preparar_sinais(clips, pose_fn, rig, rest=("repouso", 0.0)):
    F3.preparar_sinais(clips, pose_fn, rig, rest)
    _ctx["pose_fn"] = pose_fn


def _ler_guia(rig):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = bpy.data.objects[GUIA].evaluated_get(dg)
    m = ev.to_mesh()
    p = np.empty(len(m.vertices) * 3)
    m.vertices.foreach_get("co", p)
    ev.to_mesh_clear()
    return _grade(p.reshape(-1, 3)).reshape(-1, 3)


def _encosta(rig, x, folga=0.018, alcance=0.07):
    """Acerto fino contra a malha real do corpo: vértice que ainda ficou por dentro sai pela superfície mais próxima."""
    dg = bpy.context.evaluated_depsgraph_get()
    inv = rig.matrix_world.inverted()
    corpo = _bvh([o for o in bpy.data.objects if o.name.startswith(CORPO)], inv, dg)
    pano = _ctx["pano"]
    solto = np.nonzero(~pano.preso)[0]
    x = x.copy()
    for _ in range(4):
        mexeu = np.zeros(len(x))
        for i in solto:
            p, n, _f, d = corpo.find_nearest(x[i], alcance)
            if p is None:
                continue
            dentro = (Vector(x[i]) - p).dot(n)
            if dentro < 0 or d < folga * 0.8:
                novo = np.array(p + n * folga)
                mexeu[i] = 1
                x[i] = novo
        if not mexeu.any():
            break
    return x


def simular_todos(clips, twist_of, herdar=True):
    states, finals = F3.simular_todos(clips, twist_of, herdar)
    if not herdar:                      # só usado para medir saltos das molas
        return states, finals
    rig, quadros = _ctx["rig"], {}
    for n, clip in clips.items():
        quadros[n] = []
        validos = [f for f in clip["frames"] if f[1] > 0]
        for i, (f, st) in enumerate(zip(validos, states[n])):
            _ctx["pose_fn"](n, f[0])
            F3.pose_cape(rig, st)
            bpy.context.view_layer.update()
            guia, segs = _ler_guia(rig), [_segmentos(rig)]
            # poses entre um quadro e outro (o jogo não mostra, mas o pano precisa sentir o caminho dos membros)
            fim = validos[i + 1][0] if i + 1 < len(validos) else f[0]
            for k in range(1, f[1] * AMOSTRAS):
                _ctx["pose_fn"](n, f[0] + (fim - f[0]) * k / (f[1] * AMOSTRAS))
                segs.append(_segmentos(rig))
            quadros[n].append((guia, segs, f[1]))
    for n, clip in clips.items():
        if clip["loop"]:
            antes = quadros[n] * 2
        else:
            p = next((p for p in PRED.get(n, []) if p in quadros and p != n), None)
            antes = quadros[p] if p else quadros[n][:1] * 2
        panos = _tecido(antes + quadros[n] + (quadros[n][:1] if clip["loop"] else []))
        panos = panos[len(antes):len(antes) + len(quadros[n])]
        prontos = []
        for f, x in zip([f for f in clip["frames"] if f[1] > 0], panos):
            _ctx["pose_fn"](n, f[0])
            bpy.context.view_layer.update()
            prontos.append(_encosta(rig, x))
        states[n] = [tuple(st[:9]) + (x,) for st, x in zip(states[n], prontos)]
    return states, finals


def pose(rig, swing=(0.0, 0.0, 0.0), narrow=0.0, cape=None):
    F3.pose(rig, swing, narrow, cape)
    if cape is not None and len(cape) > 9:
        mesh = bpy.data.objects[MALHA].data
        mesh.vertices.foreach_set("co", cape[9].astype(np.float32).ravel())
        mesh.update()


# ------------------------------------------------------------------ medida e camadas

def _bvh(objs, inv, dg, pula=0):
    verts, faces = [], []
    for obj in objs:
        ev = obj.evaluated_get(dg)
        m = ev.to_mesh()
        k = len(verts)
        mat = inv @ obj.matrix_world
        verts += [mat @ v.co for v in m.vertices]
        faces += [tuple(k + i for i in p.vertices) for p in m.polygons][pula:]
        ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, faces)


def cruzamentos(rig, nome=MALHA, linhas_fora=1):
    """Faces da capa que cortam a malha do corpo (sem a linha costurada nos ombros), por parte do corpo.

    Medida direta nas malhas, independente das cápsulas usadas na simulação. Serve para a capa3 (nome=GUIA) e a capa4.
    """
    dg = bpy.context.evaluated_depsgraph_get()
    inv = rig.matrix_world.inverted()
    capa = bpy.data.objects[nome]
    esp = capa.modifiers.get("Espessura")
    if esp:
        esp.show_viewport = False
        dg = bpy.context.evaluated_depsgraph_get()
    passo = (F3.COLS - 1) * (SUB * SUB if nome == MALHA else 1)
    t_capa = _bvh([capa], inv, dg, linhas_fora * passo)      # passo = faces por linha da malha-guia
    out = {}
    partes = {"bracos": "Male_Ranger_Arms", "pernas": "Male_Ranger_Legs", "pes": "Male_Ranger_Feet"}
    corpo = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith(COSTURA)]
    partes = {k: [o for o in corpo if o.name.startswith(v)] for k, v in partes.items()}
    partes["bolsa"] = [o for o in corpo if o.name == BOLSA]
    partes["tronco"] = [o for o in corpo if not any(o in v for v in partes.values())]      # tronco, cinto, cabeça
    for parte, objs in partes.items():
        out[parte] = len({a for a, _ in t_capa.overlap(_bvh(objs, inv, dg))}) if objs else 0
    if esp:
        esp.show_viewport = True
    return out


def bolsa_embaixo(rig):
    """A bolsinha do quadril é menor que a malha do pano; se os dois se cruzam, ela fica embaixo da capa."""
    dg = bpy.context.evaluated_depsgraph_get()
    inv = rig.matrix_world.inverted()
    return bool(_bvh([bpy.data.objects[MALHA]], inv, dg).overlap(_bvh([bpy.data.objects[BOLSA]], inv, dg)))


def set_layer(layer, sem_bolsa=False):
    """'corpo', 'capa', 'tudo', e com profundidade real: 'corpo_visivel' e 'capa_visivel' (o resto só recorta)."""
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        capa = obj.name.startswith(CAPE_PREFIX)
        obj.hide_render = obj.name == GUIA or (layer == "corpo" and capa) or (layer == "capa" and not capa)
        if sem_bolsa and obj.name == BOLSA:
            obj.hide_render = True
        obj.is_holdout = (layer == "corpo_visivel" and capa) or (layer == "capa_visivel" and not capa)
