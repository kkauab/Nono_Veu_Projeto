"""Folha irmas_eco_v2: todos os clipes da luta. Modelo, cabelo, fitas e paletas são os do piloto; aqui entram os clipes
novos (clips_irmas_v2.py), o pó, o rastro da fita, o chão que esconde quem afunda e a montagem por partes.

Uso (na raiz do projeto; BLENDER = executável do Blender 5.2):
  BLENDER --background --factory-startup --python tools/blender/irmas_eco_v1/render_irmas_v2.py -- <opção> --cache <pasta>
  --ver linho:19:1,po:25:2     quadros soltos clipe:tique:direção (com --cor ouro,violeta --zoom 3 --por 8 --saida arq.png)
  --render linho,po,nome:0-3   renderiza clipes (ou só algumas direções) para a pasta de partes
  --montar                     junta as partes numa folha, com manifesto, paleta e shader em assets/sprites/irmas_eco_v2/
  --poses / --gifs [a,b]       folha de poses e GIFs em qa/irmas_eco_v2/, lidos da folha pronta
"""
import json
import math
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
_argv, sys.argv = sys.argv, sys.argv[:1]      # o piloto roda opções ao ser importado: aqui ele entra mudo
import render_irmas as V1  # noqa: E402
sys.argv = _argv

import bpy  # noqa: E402
import numpy as np  # noqa: E402

import clips_irmas_v2 as C  # noqa: E402
import figurino_irmas as F  # noqa: E402
import paleta  # noqa: E402
import panos  # noqa: E402

R, NOME, PX = V1.R, "irmas_eco_v2", C.PX
OUT, QA = R.ROOT / "assets/sprites" / NOME, R.ROOT / "qa" / NOME
V1.OUT, V1.QA, V1.NOME = OUT, QA, NOME
F.PARTES.update({"po": 8, "rastro": 9})
EFEITOS = (8, 9)
_opcao = V1._opcao
CACHE = Path(_opcao("--cache", str(V1.SCRATCH.parent / "irmas_eco_v2_partes")))
MAX_PO, SEG = 72, 22
_estado_parado = []


# ------------------------------------------------------------------ guia da fita com ponta no lugar

def _polar(az, r, z):
    a = math.radians(az)
    return np.array([math.sin(a) * r / PX, -math.cos(a) * r / PX, z])


def _bezier(mao, g):
    s = np.linspace(0, 1, 60)[:, None]
    p = (1 - s) ** 2 * np.array(mao, float) + 2 * s * (1 - s) * _polar(g["caz"], g["cr"], g["cz"]) + s * s * _polar(g["az"], g["r"], g["z"])
    p[:, 2] = np.maximum(p[:, 2], panos.CHAO)
    ao_longo = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    alvo = np.linspace(0, ao_longo[-1], F.N)
    return np.stack([np.interp(alvo, ao_longo, p[:, i]) for i in range(3)], 1), ao_longo[-1]


_curva_v1 = panos.curva_guia


def _curva(mao, g, compr):
    al = g.get("al", 0.0)
    if al <= 0:
        return _curva_v1(mao, g, compr)
    alvo = _bezier(mao, g)[0]
    return alvo if al >= 1 else _curva_v1(mao, g, compr) * (1 - al) + alvo * al


panos.curva_guia = _curva


# ------------------------------------------------------------------ pose e simulação

def _gira(p, graus):
    a = math.radians(graus)
    c, s = math.cos(a), math.sin(a)
    q = np.array(p, float)
    return np.stack([q[..., 0] * c - q[..., 1] * s, q[..., 0] * s + q[..., 1] * c, *([q[..., 2]] if q.shape[-1] == 3 else [])], -1)


def posar(rig, p):
    V1.posar(rig, p)
    lados = [k for k in ("r", "l") if p["toca_" + k][0] > .01]
    if not lados:
        return
    q = dict(p)
    for k in lados:
        s = -1 if k == "r" else 1
        w, x, y, z = p["toca_" + k]
        v = F.ponto_do_osso(rig, "Head", (s * x, y, z)) - rig.pose.bones["upperarm_" + k].head
        q["mao_" + k] = tuple(a + (b - a) * w for a, b in zip(p["mao_" + k], (s * v.x, -v.y, v.z)))
    V1.posar(rig, q)


def _girada(m, graus):
    if not graus:
        return m
    return {"ancoras": _gira(m["ancoras"], graus), "cintura": _gira(m["cintura"], graus), "frente": m["frente"] + math.radians(graus),
            "pernas": [[_gira(q, graus) for q in l] for l in m["pernas"]], "peito": _gira(m["peito"], graus),
            "cabeca": _gira(m["cabeca"], graus), "bracos": [tuple(_gira(q, graus) for q in l) for l in m["bracos"]]}


def _tique(rig, p, vento):
    """Medidas do corpo e do mundo dos panos (onde o giro do coro é contínuo)."""
    posar(rig, p)
    corpo, graus = F.medir(rig), -p["giro"]
    m, fitas = _girada(corpo, graus), {}
    for lado, i in panos.FITA.items():
        g = dict(p["fita_" + lado])
        for a in ("a", "az", "caz"):
            g[a] += graus
        if g["al"] > 0:
            compr = _bezier(m["ancoras"][i], g)[1] / F.CORDAS[i]["compr"]
            g["compr"] += (min(1.7, compr) - g["compr"]) * g["al"]
        fitas["fita_" + lado] = g
    return {"corpo": corpo, "medida": m, "vento": vento, "pose": p, **fitas}


def _no_corpo(estado, giro):
    return _gira(estado[0], giro), _gira(estado[1], giro)


def _ajustada(clipe):
    """A última chave chega no começo do último desenho: o golpe acaba exatamente na pose do repouso."""
    if "chaves" in clipe and not clipe["laco"] and not clipe.get("solto"):
        t, p, c = clipe["chaves"][-1]
        clipe = {**clipe, "chaves": clipe["chaves"][:-1] + [(C.inicios(clipe)[-1], p, c)]}
    return clipe


def pose_em(clipe, t, d):
    if "func_d" in clipe:
        ult = C.inicios(clipe)[-1]
        dur = C.duracao(clipe)
        if t > 59:                                   # mesma regra de _ajustada para o clipe por função
            t = 59 + (t - 59) * (dur - 59) / (ult - 59)
        return clipe["func_d"](min(t, dur), d)
    return C.pose_em(_ajustada(clipe), t, d)


def parado(rig):
    """Estado dos panos no primeiro quadro do idle: é nele que todo clipe começa e termina."""
    if not _estado_parado:
        c = C.CLIPES["idle"]
        tq = [_tique(rig, C.pose_em(c, t), (0, 0, 0)) for t in range(C.duracao(c))]
        _estado_parado.append(panos.simular(tq, True)[0])
    return _estado_parado[0]


def _suave(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def assar(rig, nome, d=2):
    """Por tique: dict com pose, corpo (medidas), estado dos panos no corpo, giro, pó e rastro."""
    clipe = C.CLIPES[nome]
    total, vento = C.duracao(clipe), clipe.get("vento", (0, 0, 0))
    tq = [_tique(rig, pose_em(clipe, t, d), vento) for t in range(total)]
    antes = []
    if "antes" in clipe:
        ant = C.CLIPES[clipe["antes"]]
        antes = [_tique(rig, C.R0, vento)] + [_tique(rig, pose_em(ant, t, d), vento) for t in range(C.duracao(ant))]
    elif not clipe["laco"] and nome != "intro":
        antes = [_tique(rig, C.R0, vento)]
    est = panos.simular(antes + tq, clipe["laco"])[len(antes):]
    est = [_no_corpo(e, t["pose"]["giro"]) for e, t in zip(est, tq)]
    rep, ini = parado(rig), C.inicios(clipe)
    if nome == "idle":
        est[0] = rep
    elif not clipe["laco"]:
        for t in range(total):
            w = 0.0
            if tq[t]["pose"]["pelvis"][2] < .4 and nome not in ("hurt", "stagger", "intro", "dead"):
                w = 1 - _suave(t / 11)
            if not clipe.get("solto"):
                w = max(w, _suave((t - ini[-1] + 8) / 8) if total > 12 else _suave((t - 2) / (ini[-1] - 2)))
            if w > 0:
                raiz, raiz_rep = est[t][0][:, :1], rep[0][:, :1]          # mistura a forma da corda; a raiz fica na mão
                cordas = raiz + (est[t][0] - raiz) * (1 - w) + (rep[0] - raiz_rep) * w
                cordas[:, 1:, 2] = np.maximum(cordas[:, 1:, 2], panos.CHAO)
                est[t] = (cordas, est[t][1] + (rep[1] - est[t][1]) * w)
    po = _nuvem(clipe, tq)
    out = []
    for t in range(total):
        giro = tq[t]["pose"]["giro"]
        base = max([tq[z]["pose"]["giro"] for z in clipe.get("zera", ()) if t >= z], default=0.0)
        out.append({"pose": tq[t]["pose"], "corpo": tq[t]["corpo"], "estado": est[t], "vira": -(giro - base),
                    "po": [(_gira(p, giro), r, m) for p, r, m in po(t)], "rastro": [r for r in clipe.get("rastro", ()) if r[0] <= t < r[0] + r[1]],
                    "piso": clipe.get("piso", False)})
    return out


def _nuvem(clipe, tq):
    """Pó sem sorteio solto: a mesma semente dá sempre a mesma nuvem. Devolve função(tique) -> [(ponto, raio, material)]."""
    graos = []
    for n, (t0, origem, quantos, mat, forca) in enumerate(clipe.get("po", ())):
        rng = np.random.RandomState(97 + n)
        m = tq[t0]["medida"]
        maos = [b[2] for b in m["bracos"]]
        for i in range(quantos):
            nasce, ang = t0 + (i % 3 if t0 else 0), rng.uniform(0, 2 * math.pi)
            sai = np.array([math.cos(ang), math.sin(ang), 0.0])
            if origem == "cabeca":
                p = m["cabeca"] + sai * rng.uniform(.02, .22) + np.array([0, 0, rng.uniform(.08, .30)])
                v = sai * rng.uniform(.3, 1.2) + np.array([0, 0, rng.uniform(.1, 1.0)])
            elif origem == "maos":
                p = maos[i % 2] + np.array([0, 0, .02]) + sai * rng.uniform(0, .10)
                v = sai * rng.uniform(.3, 1.2) + np.array([0, 0, rng.uniform(.3, 1.4) * forca])
            else:
                p = np.array([m["cintura"][0], m["cintura"][1], .04]) + sai * rng.uniform(.22, .40)
                v = sai * rng.uniform(.4, 1.1) + np.array([0, 0, rng.uniform(.3, 1.0)])
            graos.append((nasce, p, v * (.5 + .5 * forca), rng.uniform(.034, .070), rng.uniform(7, 13), mat))

    def em(t):
        out = []
        for nasce, p, v, r, vida, mat in graos:
            k = t - nasce + 1
            if k < 0 or k > vida or t < nasce:
                continue
            s = k / 24
            q = p + v * s * (1 - .35 * s) + np.array([0, 0, -2.6 * s * s])
            q[2] = max(q[2], .03)
            out.append((q, r * (1 - .55 * k / vida), mat))
        return out[:MAX_PO]
    return em


# ------------------------------------------------------------------ malhas da v2

def _malhas(rig):
    oito = [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)]
    for mat in ("cinza", "barra", "fita"):
        faces = [tuple(6 * i + j for j in f) for i in range(MAX_PO) for f in oito]
        F._malha_livre(rig, "Irma_Po_" + mat, 6 * MAX_PO, faces, [mat], [0] * len(faces), "po", False)
    faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(SEG)]
    for n in (0, 1):
        F._malha_livre(rig, "Irma_Rastro_%d" % n, 2 * SEG + 2, faces, ["fita", "faixa"], [1 if i < SEG * .4 else 0 for i in range(SEG)], "rastro", False)
    mat = bpy.data.materials.new("Irma_Piso")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    sai, em = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0, 0, 0, 1)
    nt.links.new(em.outputs[0], sai.inputs["Surface"])
    mesh = bpy.data.meshes.new("Irma_Piso")
    mesh.from_pydata([(-6, -6, 0), (6, -6, 0), (6, 6, 0), (-6, 6, 0)], [], [(0, 1, 2, 3)])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("Irma_Piso", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig


def _escreve_po(graos):
    eixo = np.array([(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)], float)
    for mat in ("cinza", "barra", "fita"):
        v = np.zeros((MAX_PO, 6, 3))
        for i, (p, r, _) in enumerate([x for x in graos if x[2] == mat]):
            v[i] = p + eixo * r
        F._escreve("Irma_Po_" + mat, v.reshape(-1, 3))


def _escreve_rastro(lista):
    s = np.linspace(0, 1, SEG + 1)
    fitas = [np.zeros((2 * SEG + 2, 3)), np.zeros((2 * SEG + 2, 3))]
    for r in lista:
        largo = np.minimum(.12 + .88 * s ** .8, np.sqrt(np.maximum(1 - ((s - .88) / .12).clip(0, 1) ** 2, 0)) + .05)
        if r[2] == "reta":
            for n, x in ((0, -.11), (1, .13)):
                y, meia = (r[4] + (r[3] - r[4]) * s) / PX * (1 if n == 0 else .86), r[5] * .5 * largo
                fitas[n] = np.stack([np.stack([x + k * meia, y, np.full_like(y, .04)], 1) for k in (-1, 1)], 1).reshape(-1, 3)
        else:
            _, _, a0, a1, raio, larg = r
            for n, (dr, corta, grosso) in enumerate(((0, 0, 1.0), (-9, .42, .45))):
                a = np.radians(a0 + (a1 - a0) * (corta + (1 - corta) * s) - 5 * n)
                fitas[n] = np.stack([np.stack([np.sin(a) * q, -np.cos(a) * q, np.full_like(a, .06)], 1)
                                     for q in ((raio + dr) / PX - larg * grosso * largo, np.full_like(a, (raio + dr) / PX))], 1).reshape(-1, 3)
    for n in (0, 1):
        F._escreve("Irma_Rastro_%d" % n, fitas[n])


def _saia(m, barra, p):
    """A saia do piloto; perto do chão o linho sobra, fecha por cima e vira um monte."""
    alto = m["cintura"][2] + .03
    dobra = min(1.0, max(0.0, 1.0 - (alto - .02) / 1.04))
    frente = np.array([math.sin(m["frente"]), -math.cos(m["frente"])])
    pernas, adiante = [], [float(l[2][:2] @ frente) for l in m["pernas"]]
    for (hip, knee, ankle), a, b in zip(m["pernas"], adiante, adiante[::-1]):      # a barra cobre o peito do pé que avança
        pernas.append([hip, knee, ankle + np.array([*(frente * .16 * min(1.0, max(0.0, (a - b) / .16))), 0])])
    m = {**m, "pernas": pernas}
    if dobra < .03 and p["poca"] == 0 and p["some"] == 0:
        return F.saia(m, barra), None
    fundo = min(1.0, max(0.0, alto / .30))                       # 1 corpo ainda por cima do linho, 0 já embaixo
    topo = np.array([m["cintura"][0], m["cintura"][1], max(alto, .13 - .03 * min(1, max(0, -alto)))])
    m2 = {**m, "cintura": topo - np.array([0, 0, .03])}
    if alto < .45:
        m2["pernas"] = [[np.array([topo[0], topo[1], z]) for z in (topo[2], .06, .02)] for _ in (0, 1)]
    v = np.array(F.saia(m2, barra)).reshape(F.SAIA_NIVEIS, F.SAIA_SEG, 3)
    extra = p["poca"] - .16 * dobra * min(1.0, alto / .4 if alto > 0 else 0)     # menos roda que no piloto: monte, não disco
    for r in range(F.SAIA_NIVEIS):
        t = r / (F.SAIA_NIVEIS - 1)
        d = v[r, :, :2] - topo[:2]
        raio = np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-5)
        fecha = (fundo + (1 - fundo) * min(1, t * 1.5 + .06)) * (1 - .9 * p["some"])
        v[r, :, :2] = topo[:2] + d * (1 + extra * t / raio) * fecha
        if t < 1:
            cheia = .16 * dobra * min(1.0, topo[2] / .4) * math.sin(math.pi * t)
            v[r, :, 2] = topo[2] * (1 - t) + cheia + .018 * t + (.022 + .055 * (1 - fundo)) * dobra * (np.arange(F.SAIA_SEG) % 4 < 2) * min(1, t * 3) * (1 - t)
    return [tuple(q) for q in v.reshape(-1, 3)], (topo, float(np.linalg.norm(v[-1, :, :2] - topo[:2], axis=1).mean()), dobra)


def _vestir(rig, q):
    pontos, barra = q["estado"]
    p, saida = q["pose"], q["corpo"]
    verts, monte = _saia(saida, barra, p)
    F._escreve("Irma_Saia", verts)
    pontos = pontos.copy()
    if monte and q["piso"]:
        topo, raio, dobra = monte
        for i, c in enumerate(F.CORDAS):
            r = np.linalg.norm(pontos[i, :, :2] - topo[:2], axis=1)
            casca = np.where(r < raio, topo[2] * np.maximum(1 - r / max(raio, .01), 0) + .06, 0)
            fica = 1.0 if c["tipo"] == "fita" else p["cab"]
            subiu = np.maximum(pontos[i, :, 2], casca)
            acima = pontos[i, :, 2] > -.02
            pontos[i, :, 2] = np.where(acima, subiu - (1 - fica) * .8, pontos[i, :, 2])
    for c, pts in zip(F.CORDAS, pontos):
        torce = 3.4 if c["tipo"] == "fita" else .6 if c["mat"] == "faixa" else 0.0
        F._escreve("Irma_Corda_" + c["nome"], F._tubo(pts, c["raio"], torce, c["mat"] == "cabelo"))
    _escreve_po(q["po"])
    _escreve_rastro(q["rastro"])
    bpy.data.objects["Irma_Piso"].hide_render = not q["piso"]


# ------------------------------------------------------------------ pixels

def indices(raw):
    """Como no piloto, mais: o chão que esconde não conta, e pó e rastro não ganham contorno."""
    raw = raw.copy()
    raw[raw[..., 0] < .04] = 0
    h, w, a = R.TILE[1], R.TILE[0], V1.AMOSTRA
    b = np.round(raw * 255).reshape(h, a, w, a, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, a * a, 4)
    efeito = np.isin(np.round((b[..., 2] - 20) / 20).astype(int), EFEITOS) & (b[..., 3] > 127)
    corpo = b.copy()
    corpo[efeito] = 0
    solido = V1.indices(corpo.reshape(h, w, a, a, 4).transpose(0, 2, 1, 3, 4).reshape(h * a, w * a, 4) / 255)
    n = efeito.sum(-1)
    cheio_corpo = ((corpo[..., 3] > 127).sum(-1) >= 4)
    usa = (n >= 3) & (~cheio_corpo | (n >= 5))
    mat = np.clip(np.round((b[..., 0] - 20) / 20), 0, len(paleta.MATERIAIS) - 1).astype(int)
    tom = np.where(b[..., 1] < 70, 0, np.where(b[..., 1] < 170, 1, 2))
    votos = np.stack([((mat * paleta.TONS + tom == i) & efeito).sum(-1) for i in range(len(paleta.MATERIAIS) * paleta.TONS)], -1).argmax(-1)
    return np.where(usa, votos, solido)


def abrir():
    scene, rig = V1.abrir()
    _malhas(rig)
    return scene, rig


def quadro(scene, rig, q, d):
    posar(rig, q["pose"])
    _vestir(rig, q)
    R.face(rig, d)
    rig.rotation_euler.z += math.radians(q["vira"])
    return indices(R.render_rgba(scene, V1.SCRATCH))


# ------------------------------------------------------------------ tarefas

def _colar(cels, por, corte, zoom, saida, nomes=("ouro",)):
    x0, y0, x1, y1 = corte
    vazia, linhas = np.full((y1 - y0, x1 - x0), -1), []
    for nome in nomes:
        for i in range(0, len(cels), por):
            l = [c[y0:y1, x0:x1] for c in cels[i:i + por]]
            linhas.append(np.concatenate([V1.cor(c, nome) for c in l + [vazia] * (por - len(l))], 1))
    R.save_png(V1.fundo(np.concatenate(linhas, 0)).repeat(zoom, 0).repeat(zoom, 1), saida)


def _corte(padrao):
    return tuple(int(v) for v in _opcao("--corte", padrao).split(","))


def ver(spec):
    scene, rig = abrir()
    feitos, cels, t0 = {}, [], time.time()
    for item in spec.split(","):
        n, t, d = item.split(":")
        chave = (n, int(d) if "func_d" in C.CLIPES[n] else 2)
        if chave not in feitos:
            feitos[chave] = assar(rig, *chave)
        cels.append(quadro(scene, rig, feitos[chave][int(t)], int(d)))
    print("VER_OK %.0fs" % (time.time() - t0), [R.used_rect(V1.cor(c)) for c in cels])
    _colar(cels, min(int(_opcao("--por", "8")), len(cels)), _corte("60,78,196,212"), int(_opcao("--zoom", "2")), _opcao("--saida"), _opcao("--cor", "ouro").split(","))


def _alcance(q):
    pontas = {}
    for lado, i in panos.FITA.items():
        p = q["estado"][0][i]
        pontas[lado] = round(float(np.hypot(p[-1, 0], p[-1, 1])) * PX, 1)
    return pontas


def _salto(a, b):
    """Maior passo, em px de tela, de um ponto de fita ou cabelo entre dois estados."""
    d = (a[0] - b[0]) * PX
    return round(float(np.hypot(d[..., 0], d[..., 1] * .707 + d[..., 2] * .707).max()), 1)


def render(pedidos):
    scene, rig = abrir()
    CACHE.mkdir(parents=True, exist_ok=True)
    for pedido in pedidos.split(","):
        n, _, faixa = pedido.partition(":")
        clipe, t0 = C.CLIPES[n], time.time()
        unica = clipe.get("direcoes", 8) == 1
        a, b = (int(v) for v in faixa.split("-")) if faixa else (0, 7)
        dirs = [2] if unica else range(a, b + 1)
        ini, feito = C.inicios(clipe), None
        for d in dirs:
            if feito is None or "func_d" in clipe:
                feito = assar(rig, n, d)
            partes = {}
            for i, t in enumerate(ini):
                idx = quadro(scene, rig, feito[t], d)
                x, y, w, h = R.used_rect(V1.cor(idx))
                if x <= 0 or y <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError("quadro encostado na borda: %s tique %d direção %d %s" % (n, t, d, (x, y, w, h)))
                partes["c%d" % i], partes["p%d" % i] = idx[y:y + h, x:x + w].astype(np.int16), np.array([x, y])
            np.savez(CACHE / ("%s_%d.npz" % (n, d)), **partes)
        rep = parado(rig)
        medida = {"alcance": {str(t): _alcance(feito[t]) for t in C.CONTATOS.get(n, ())},
                  "salto_inicio": _salto(feito[0]["estado"], rep), "salto_fim": _salto(feito[ini[-1]]["estado"], rep)}
        (CACHE / (n + ".json")).write_text(json.dumps(medida), encoding="utf-8")
        print("PARTE %s dirs %s, %d desenhos, %.0fs, %s" % (n, list(dirs), len(ini), time.time() - t0, medida), flush=True)


def montar():
    cels, clipes, vistos, medidas = [], {}, {}, {}
    escala, total = R.PIXELS_PER_METER * F.ESCALA, 0
    for n in C.ORDEM:
        clipe = C.CLIPES[n]
        dur = C.duracao(clipe)
        info = {"loop": clipe["laco"], "ticks": clipe["quadros"], "eventos": {k: round(v / 24, 4) for k, v in clipe["eventos"].items()},
                "duracao": round(dur / 24, 4), "direcoes": {}}
        info["eventos"].setdefault("fim", info["duracao"])
        if "passada" in clipe:
            info["passada_px"] = round(clipe["passada"] * escala, 2)
        medidas[n] = json.loads((CACHE / (n + ".json")).read_text(encoding="utf-8"))
        if n == "linho":
            info["alcance_px"] = medidas[n]["alcance"]["19"]["r"]
        for d in range(8):
            unica = clipe.get("direcoes", 8) == 1
            arq, linha = np.load(CACHE / ("%s_%d.npz" % (n, 2 if unica else d))), []
            for i in range(len(clipe["quadros"])):
                c, (x, y) = arq["c%d" % i].astype(int), arq["p%d" % i]
                chave = (c.shape, c.tobytes())
                if chave not in vistos:
                    vistos[chave] = len(cels)
                    cels.append(c)
                linha.append([vistos[chave], int(x), int(y)])
                total += 0 if unica and d else 1
            info["direcoes"][str(d)] = linha
        clipes[n] = info
    folha = V1._empacotar(cels, clipes)
    if max(folha.shape) > 4096:
        raise RuntimeError("folha grande demais: %s" % (folha.shape,))
    V1._gravar(folha, {"versao": NOME, "tipo": "irma_do_eco", "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT), "direcoes": V1.DIRECOES,
                       "uma_direcao": [n for n in C.ORDEM if C.CLIPES[n].get("direcoes", 8) == 1],
                       "fonte": "rig v12 + tools/blender/irmas_eco_v1/render_irmas_v2.py", "paletas": paleta.ORDEM, "clipes": clipes})
    # O shader da paleta é escrito à mão e mora nesta mesma pasta: aqui só se confere que ele está lá.
    if not (OUT / (NOME + "_paleta.gdshader")).exists():
        raise RuntimeError("falta %s_paleta.gdshader em %s" % (NOME, OUT))
    print("MONTAR_OK %d quadros, %d células distintas, folha %dx%d, %.1f MB na memória" % (total, len(cels), folha.shape[1], folha.shape[0], folha.size * 4 / 1048576))
    print("SALTOS", {n: (m["salto_inicio"], m["salto_fim"]) for n, m in medidas.items()})
    print("ALCANCES", {n: m["alcance"] for n, m in medidas.items() if m["alcance"]})


def _leitor():
    man, folha = json.loads((OUT / (NOME + ".json")).read_text(encoding="utf-8")), V1._folha_em_indices()

    def cel(n, d, i):
        x, y, w, h, ox, oy = man["clipes"][n]["direcoes"][str(d)][i]
        c = np.full((R.TILE[1], R.TILE[0]), -1)
        c[R.PIVOT[1] + oy:R.PIVOT[1] + oy + h, R.PIVOT[0] + ox:R.PIVOT[0] + ox + w] = folha[y:y + h, x:x + w]
        return c
    return man, cel


def poses():
    """Quadro do contato de cada golpe nas 8 direções, em ouro e violeta (1x) e em ouro (3x)."""
    _, cel = _leitor()
    QA.mkdir(parents=True, exist_ok=True)
    cels = [cel(n, d, C.inicios(C.CLIPES[n]).index(C.CONTATOS[n][0])) for n in C.CONTATOS for d in range(8)]
    corte = _corte("46,72,210,220")
    _colar(cels, 8, corte, 1, QA / "irmas_contatos_1x.png", ("ouro", "violeta"))
    _colar(cels, 8, corte, 3, QA / "irmas_contatos_3x.png")
    batidas = [cel(n, d, C.inicios(C.CLIPES[n]).index(t)) for n, d in (("coro", 1), ("nome", 2), ("nome", 6), ("nome", 0)) for t in (C.CONTATOS[n] + (0, 0))[:5]]
    _colar(batidas, 5, corte, 3, QA / "irmas_batidas_3x.png")
    print("POSES_OK")


def gifs(nomes):
    """Um GIF por clipe: 8 direções em ouro (os de uma direção: ouro e violeta lado a lado)."""
    sys.path.insert(0, str(R.ROOT / "tools/senu_3d2d_v1"))
    import montar_gif as G
    man, cel = _leitor()
    QA.mkdir(parents=True, exist_ok=True)
    tab = {n: (np.array(paleta.tabela(n) + [tuple(round(v * 255) for v in V1.FUNDO)]) ) for n in paleta.ORDEM}
    x0, y0, x1, y1 = _corte("46,72,210,220")
    for n in nomes:
        info = man["clipes"][n]
        unica = n in man["uma_direcao"]
        quadros = []
        for i in range(len(info["ticks"])):
            if unica:
                c = cel(n, 2, i)[y0:y1, x0:x1]
                img = np.concatenate([tab["ouro"][c], tab["violeta"][c]], 1).repeat(2, 0).repeat(2, 1)
            else:
                l = [cel(n, d, i)[y0:y1, x0:x1] for d in range(8)]
                img = tab["ouro"][np.concatenate([np.concatenate(l[:4], 1), np.concatenate(l[4:], 1)], 0)].repeat(2, 0).repeat(2, 1)
            quadros.append(img)
        cores = np.unique(np.concatenate([(q[..., 0] << 16 | q[..., 1] << 8 | q[..., 2]).ravel() for q in quadros]))
        h, w = quadros[0].shape[:2]
        import struct
        out = bytearray(b"GIF89a" + struct.pack("<HHBBB", w, h, 0xF7, 0, 0))
        out += b"".join(bytes([c >> 16, c >> 8 & 255, c & 255]) for c in [int(c) for c in cores] + [0] * (256 - len(cores)))
        out += b"\x21\xFF\x0BNETSCAPE2.0\x03\x01\x00\x00\x00"
        for i, q in enumerate(quadros):
            pausa = 60 if i == len(quadros) - 1 and not info["loop"] else 0
            idx = np.searchsorted(cores, q[..., 0] << 16 | q[..., 1] << 8 | q[..., 2]).astype(np.uint8).ravel().tolist()
            out += b"\x21\xF9\x04\x00" + struct.pack("<H", round(info["ticks"][i] * 100 / 24) + pausa) + b"\x00\x00"
            out += b"\x2C" + struct.pack("<HHHHB", 0, 0, w, h, 0) + b"\x08"
            data = G.lzw(idx)
            for k in range(0, len(data), 255):
                out += bytes([len(data[k:k + 255])]) + data[k:k + 255]
            out += b"\x00"
        (QA / ("irmas_%s_2x.gif" % n)).write_bytes(bytes(out) + b"\x3B")
        print("GIF", n, len(quadros), flush=True)


if __name__ == "__main__":
    if "--ver" in sys.argv:
        ver(_opcao("--ver"))
    if "--render" in sys.argv:
        render(_opcao("--render"))
    if "--montar" in sys.argv:
        montar()
    if "--poses" in sys.argv:
        poses()
    if "--gifs" in sys.argv:
        seguinte = sys.argv[sys.argv.index("--gifs") + 1:][:1]
        gifs(seguinte[0].split(",") if seguinte and not seguinte[0].startswith("--") else C.ORDEM)
    V1.SCRATCH.unlink(missing_ok=True)
