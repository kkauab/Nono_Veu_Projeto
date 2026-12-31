"""Retoque da folha irmas_eco_v2 (clips_irmas_v2b.py). Os nomes de arquivo e de clipe são os da v2: a pasta de saída substitui a dela.

Uso (na raiz do projeto; BLENDER = executável do Blender 5.2):
  BLENDER --background --factory-startup --python tools/blender/irmas_eco_v1/render_irmas_v2b.py -- <opção> --cache <pasta>
  --ver po:25:0,defeat:43:2     quadros soltos clipe:tique:direção (--cor --zoom --por --corte --saida, como na v2)
  --render po,coro:1-2          só as direções de REFEITOS (ou a faixa pedida dentro delas)
  --montar --fora <pasta>       folha nova: partes daqui e, no que não mudou, os pixels da folha v2; confere um por um
"""
import math
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
import render_irmas_v2 as V  # noqa: E402

import numpy as np  # noqa: E402

import clips_irmas_v2 as C  # noqa: E402
import clips_irmas_v2b as B  # noqa: E402
import figurino_irmas as F  # noqa: E402
import panos  # noqa: E402

R, PX, CACHE = V.R, V.PX, V.CACHE
V2 = V.OUT
_nuvem_v2, _rastro_v2, _saia_v2, _vestir_v2 = V._nuvem, V._escreve_rastro, V._saia, V._vestir


# ------------------------------------------------------------------ pó e riscos

def _nuvem(clipe, tq):
    """A nuvem da v2 e mais: "punhado" (preso nas mãos juntas) e "cascata" (cai das mãos por cima da cabeça)."""
    todos = list(clipe.get("po", ()))
    velho = _nuvem_v2({**clipe, "po": [p for p in todos if p[1] not in ("punhado", "cascata")]}, tq)
    presos = [p for p in todos if p[1] == "punhado"]
    graos = []
    for n, (t0, _, quantos, mat, forca) in enumerate(p for p in todos if p[1] == "cascata"):
        rng = np.random.RandomState(31 + n)
        maos = [b[2] for b in tq[min(t0 + 1, len(tq) - 1)]["medida"]["bracos"]]
        meio = (maos[0] + maos[1]) / 2
        for i in range(quantos):
            ang = rng.uniform(0, 2 * math.pi)
            sai = np.array([math.cos(ang), math.sin(ang), 0.0])
            p = meio + sai * rng.uniform(.02, .15) + np.array([0, .03, rng.uniform(0, .10)])
            v = sai * rng.uniform(.25, 1.15) + np.array([0, 0, rng.uniform(-.2, .7)]) * forca
            graos.append((t0 + i % 3, p, v, rng.uniform(.030, .058), rng.uniform(8, 14), mat))

    def em(t):
        out = velho(t)
        for t0, _, quantos, mat, ate in presos:
            if t0 <= t < ate:
                maos = [b[2] + (b[2] - b[1]) * .32 for b in tq[t]["medida"]["bracos"]]
                rng = np.random.RandomState(5)
                for _ in range(quantos):
                    d = rng.uniform(-1, 1, 3) * (.075, .075, .035)
                    out.append(((maos[0] + maos[1]) / 2 + d + np.array([0, 0, .055]), rng.uniform(.045, .065), mat))
        for nasce, p, v, r, vida, mat in graos:
            k = t - nasce + 1
            if t >= nasce and k <= vida:
                s = k / 24
                q = p + v * s * (1 - .35 * s) + np.array([0, 0, -2.9 * s * s])
                q[2] = max(q[2], .03)
                out.append((q, r * (1 - .5 * k / vida), mat))
        return out[:V.MAX_PO]
    return em


def _escreve_rastro(lista):
    _rastro_v2([r[:6] for r in lista])
    for r in lista:
        if r[2] == "reta" and len(r) > 6:
            for n, lado in ((0, -1), (1, 1)):
                me = V.bpy.data.objects["Irma_Rastro_%d" % n].data
                v = np.zeros(len(me.vertices) * 3, np.float32)
                me.vertices.foreach_get("co", v)
                v[0::3] += lado * r[6]
                me.vertices.foreach_set("co", v)
                me.update()


# ------------------------------------------------------------------ o linho que sobra: monte de pano com dobras, não disco

def _saia(m, barra, p):
    junta = V._suave((.80 - m["cintura"][2]) / .32)              # ajoelhando, as pernas recolhem para baixo dela sem salto na barra
    if junta > 0:
        x, y = m["cintura"][:2]
        m = {**m, "pernas": [[q + (np.array([x, y, q[2]]) - q) * junta for q in l] for l in m["pernas"]]}
    verts, monte = _saia_v2(m, barra, p)
    if monte is None:
        return verts, None
    topo, raio, dobra = monte
    k = min(1.0, max(0.0, (.50 - (m["cintura"][2] + .03)) / .5))
    v = np.array(verts).reshape(F.SAIA_NIVEIS, F.SAIA_SEG, 3)
    a = 2 * math.pi * np.arange(F.SAIA_SEG) / F.SAIA_SEG
    for r in range(1, F.SAIA_NIVEIS):
        t = r / (F.SAIA_NIVEIS - 1)
        torce = a + .55 * t
        largo = 1 + k * t * (.17 * np.sin(2 * a + .7) + .10 * np.sin(3 * a + 2.1) + .05 * np.sin(5 * a))
        v[r, :, :2] = topo[:2] + (v[r, :, :2] - topo[:2]) * largo[:, None]
        if r < F.SAIA_NIVEIS - 1:
            onda = np.abs(np.sin(2.5 * torce + .4)) * .6 + np.abs(np.sin(3.5 * torce + 1.3)) * .4
            v[r, :, 2] += k * .20 * (onda - .55) * math.sin(math.pi * min(1, t * 1.15)) ** .7 if t < .87 else 0
    v[..., 2] = np.maximum(v[..., 2], .012)
    return [tuple(q) for q in v.reshape(-1, 3)], (topo, v, k)


def _altura(v, topo, p):
    """Altura do pano embaixo de cada ponto p (0 fora dele)."""
    d = v[..., :2] - topo[:2]
    raios, ang = np.linalg.norm(d, axis=-1), np.arctan2(d[-1, :, 0], -d[-1, :, 1])
    out = []
    for q in p:
        e = q[:2] - topo[:2]
        i = int(np.argmin(np.abs((ang - math.atan2(e[0], -e[1]) + math.pi) % (2 * math.pi) - math.pi)))
        r = float(np.hypot(*e))
        ordem = np.maximum.accumulate(raios[:, i])
        out.append(max(float(np.interp(r, ordem, v[:, j, 2])) for j in (i - 1, i, (i + 1) % F.SAIA_SEG)) if r < ordem[-1] else 0.0)
    return np.array(out)


# Onde cada fita fica depois que as mãos somem: (azimute, fração do raio do monte) do começo à ponta.
DEITADA = {"fita_r": [(150, .30), (-150, .42), (-95, .50), (-50, .75), (-38, 1.10), (-58, 1.38)],
           "fita_l": [(-20, .18), (60, .34), (100, .62), (72, .95), (48, 1.12), (62, 1.42)]}


def _deitada(nome, topo, raio):
    q = np.array([[math.sin(math.radians(a)) * r * raio, -math.cos(math.radians(a)) * r * raio] for a, r in DEITADA[nome]])
    s, n = np.linspace(0, len(q) - 1, F.N), np.arange(len(q))
    fino = np.stack([np.interp(s, n, q[:, i]) for i in (0, 1)], 1)
    for _ in range(2):
        fino[1:-1] = (fino[:-2] + 2 * fino[1:-1] + fino[2:]) / 4
    return np.column_stack([topo[:2] + fino, np.zeros(F.N)])


def _vestir(rig, q):
    if not q["piso"]:
        return _vestir_v2(rig, q)
    pontos, barra = q["estado"]
    pontos, p, solta = pontos.copy(), q["pose"], 0.0
    verts, monte = _saia(q["corpo"], barra, p)
    F._escreve("Irma_Saia", verts)
    if monte:
        topo, v, k = monte
        raio = float(np.linalg.norm(v[-1, :, :2] - topo[:2], axis=1).mean())
        solta = V._suave((p["pelvis"][2] - 1.02) / .80)          # a mão já afundou: a fita fica por cima do pano
        for i, c in enumerate(F.CORDAS):
            fita = c["tipo"] == "fita"
            if fita and solta > 0:
                pontos[i] += (_deitada(c["nome"], topo, raio) - pontos[i]) * solta
            if c["mat"] == "faixa":                               # pontas da cintura e da testa afundam com o corpo
                pontos[i, :, 2] -= solta
                continue
            chao = _altura(v, topo, pontos[i])
            acima = (pontos[i, :, 2] > -.02) | fita
            subiu = np.maximum(pontos[i, :, 2], np.where(chao > 0, chao + .035, panos.CHAO))
            pontos[i, :, 2] = np.where(acima, subiu - (0 if fita else (1 - p["cab"]) * .8), pontos[i, :, 2])
    for c, pts in zip(F.CORDAS, pontos):
        torce = 3.4 - 1.9 * solta if c["tipo"] == "fita" else .6 if c["mat"] == "faixa" else 0.0
        F._escreve("Irma_Corda_" + c["nome"], F._tubo(pts, c["raio"], torce, c["mat"] == "cabelo"))
    V._escreve_po(q["po"])
    V._escreve_rastro(q["rastro"])
    V.bpy.data.objects["Irma_Piso"].hide_render = False


V._nuvem, V._escreve_rastro, V._vestir = _nuvem, _escreve_rastro, _vestir


# ------------------------------------------------------------------ tarefas

_ORIGINAIS = dict(C.CLIPES)
_feitos = {}


def assar(rig, n, d):
    """Direções com a mesma pose usam a mesma simulação."""
    novo = d in B.REFEITOS.get(n, ())
    chave = (n, d if n in ("nome", "po", "pranto") else novo)
    if chave not in _feitos:
        if novo:
            C.CLIPES.update({k: B.clipe(k, d) for k in B.REFEITOS})
        feito = _feitos[chave] = V.assar(rig, n, d)
        if n in ("coro", "intro") and novo:
            _assenta_cabelo(feito, V.parado(rig), n == "intro")
        C.CLIPES.update(_ORIGINAIS)
    return _feitos[chave]


def _assenta_cabelo(feito, rep, desde_o_chao):
    """No coro de frente ela cai depressa e o cabelo subiria como um chapéu; na subida ele se espalharia no chão antes
    dela. Nos dois casos ele fica pendurado como no repouso."""
    preto = [i for i, c in enumerate(F.CORDAS) if c["osso"] == "Head"]
    for t, q in enumerate(feito):
        w = 1.0 if desde_o_chao else .85 * V._suave(t / 11) * V._suave((len(feito) - t) / 8)
        cordas = q["estado"][0].copy()
        raiz = cordas[preto, :1]
        cordas[preto] += (raiz + rep[0][preto] - rep[0][preto, :1] - cordas[preto]) * w
        if not desde_o_chao:
            cordas[preto, 1:, 2] = np.maximum(cordas[preto, 1:, 2], panos.CHAO)
        q["estado"] = (cordas, q["estado"][1])


def ver(spec):
    """tique "todos" = o primeiro tique de cada desenho do clipe."""
    scene, rig = V.abrir()
    V.parado(rig)
    cels, t0 = [], time.time()
    for item in spec.split(","):
        n, t, d = item.split(":")
        for x in C.inicios(C.CLIPES[n]) if t == "todos" else [int(t)]:
            cels.append(V.quadro(scene, rig, assar(rig, n, int(d))[x], int(d)))
    print("VER_OK %.0fs" % (time.time() - t0))
    V._colar(cels, min(int(V._opcao("--por", "8")), len(cels)), V._corte("60,78,196,212"), int(V._opcao("--zoom", "3")), V._opcao("--saida"), V._opcao("--cor", "ouro").split(","))


def render(pedidos):
    scene, rig = V.abrir()
    rep = V.parado(rig)
    CACHE.mkdir(parents=True, exist_ok=True)
    for pedido in pedidos.split(","):
        n, _, faixa = pedido.partition(":")
        a, b = (int(v) for v in faixa.split("-")) if faixa else (0, 7)
        dirs, ini, t0 = [d for d in B.REFEITOS[n] if a <= d <= b], C.inicios(C.CLIPES[n]), time.time()
        for d in dirs:
            feito, partes = assar(rig, n, d), {}
            for i, t in enumerate(ini):
                idx = V.quadro(scene, rig, feito[t], d)
                x, y, w, h = R.used_rect(V.V1.cor(idx))
                if x <= 0 or y <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError("quadro encostado na borda: %s tique %d direção %d %s" % (n, t, d, (x, y, w, h)))
                partes["c%d" % i], partes["p%d" % i] = idx[y:y + h, x:x + w].astype(np.int16), np.array([x, y])
            np.savez(CACHE / ("%s_%d.npz" % (n, d)), **partes)
        print("PARTE %s dirs %s, %d desenhos, %.0fs, salto no começo %s e no fim %s" % (
            n, dirs, len(ini), time.time() - t0, V._salto(feito[0]["estado"], rep), V._salto(feito[ini[-1]]["estado"], rep)), flush=True)


def _aparar(c):
    y, x = np.where(c >= 0)
    return c[y.min():y.max() + 1, x.min():x.max() + 1], int(x.min()), int(y.min())


def montar(fora):
    man, cel = V._leitor()                                        # a folha v2 pronta
    cels, vistos, clipes = [], {}, {}
    for n in C.ORDEM:
        info = {**man["clipes"][n], "direcoes": {}}
        for d in range(8):
            novo, linha = d in B.REFEITOS.get(n, ()), []
            arq = np.load(CACHE / ("%s_%d.npz" % (n, d))) if novo else None
            for i in range(len(info["ticks"])):
                c, x, y = (arq["c%d" % i].astype(int), *map(int, arq["p%d" % i])) if novo else _aparar(cel(n, d, i))
                chave = (c.shape, c.tobytes())
                if chave not in vistos:
                    vistos[chave] = len(cels)
                    cels.append(c)
                linha.append([vistos[chave], x, y])
            info["direcoes"][str(d)] = linha
        clipes[n] = info
    folha = V.V1._empacotar(cels, clipes)
    if max(folha.shape) > 4096:
        raise RuntimeError("folha grande demais: %s" % (folha.shape,))
    V.OUT = V.V1.OUT = Path(fora)
    V.V1._gravar(folha, {**man, "uma_direcao": [], "fonte": "rig v12 + tools/blender/irmas_eco_v1/render_irmas_v2b.py", "clipes": clipes})
    nome = V.NOME + "_paleta.gdshader"
    (V.OUT / nome).write_bytes((V2 / nome).read_bytes())
    _, cel2 = V._leitor()
    iguais, mudou, erros = 0, 0, []
    for n in C.ORDEM:
        a, b = man["clipes"][n], clipes[n]
        if any(a[k] != b[k] for k in a if k != "direcoes"):
            erros.append(n + " (tempos)")
        for d in range(8):
            for i in range(len(a["ticks"])):
                igual = bool((cel(n, d, i) == cel2(n, d, i)).all())
                iguais, mudou = iguais + igual, mudou + (not igual)
                if not igual and d not in B.REFEITOS.get(n, ()):
                    erros.append("%s dir %d desenho %d" % (n, d, i))
    print("MONTAR_OK %d quadros, %d células distintas, folha %dx%d, %.1f MB na memória" % (iguais + mudou, len(cels), folha.shape[1], folha.shape[0], folha.size * 4 / 1048576))
    print("COMPARA iguais à v2: %d; mudaram: %d; mudou fora da lista: %s" % (iguais, mudou, erros or "nada"))


if __name__ == "__main__":
    if "--ver" in sys.argv:
        ver(V._opcao("--ver"))
    if "--render" in sys.argv:
        render(V._opcao("--render"))
    if "--montar" in sys.argv:
        montar(V._opcao("--fora"))
    V.V1.SCRATCH.unlink(missing_ok=True)
