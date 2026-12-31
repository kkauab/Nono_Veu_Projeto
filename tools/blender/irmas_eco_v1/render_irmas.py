"""Irmãs do Eco 3D+2D: render em índices, voto de pixel, atlas, manifesto e paletas. LABORATÓRIO: fora da campanha.

Uso (na raiz do projeto; BLENDER = executável do Blender 5.2):
  BLENDER --background --factory-startup --python tools/blender/irmas_eco_v1/render_irmas.py -- <opção>
  --debug idle:0:1,lash:15:0   quadros soltos clipe:tique:direção (com --cor ouro,violeta --zoom 6 --saida arq.png)
  --atlas [--so idle,walk]     folha e manifesto novos (todos os clipes de clips_irmas.ORDEM: ~3 min; ou só os pedidos)
  --acrescentar nome1,nome2    renderiza só esses clipes e soma embaixo da folha; os antigos ficam pixel a pixel
  --paleta                     repinta a folha com paleta.py, sem renderizar
  --previa                     GIF e folha de poses em qa/irmas_eco_v1/
"""
import json
import os
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(HERE.parent / "senu_3d2d_v1"))
sys.path.insert(2, str(HERE.parents[1] / "senu_3d2d_v1"))
sys.dont_write_bytecode = True

import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import senu_rig as R  # noqa: E402
import pose_ops as P  # noqa: E402
import figurino_irmas as F  # noqa: E402
import clips_irmas as C  # noqa: E402
import panos  # noqa: E402
import paleta  # noqa: E402

ROOT = R.ROOT
OUT = ROOT / "assets/sprites/irmas_eco_v1"
QA = ROOT / "qa/irmas_eco_v1"
SCRATCH = Path(os.environ.get("TEMP", "/tmp")) / ("irmas_render_%d.png" % os.getpid())
NOME = "irmas_eco_v1"
R.TILE, R.PIVOT = (256, 256), (128, 160)
AMOSTRA = 3                                   # render 3x: rosto, dedos e fitas não somem entre pixels
PESO = {"olho": 2.2, "boca": 2.0, "faixa": 1.3, "fita": 1.2}
FUNDO = (0.105, 0.125, 0.185)                 # piso da Tumba
DIRECOES = "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita"


# ------------------------------------------------------------------ pose

def _braco(rig, k, mao, cot, dedos):
    """IK de dois ossos: pulso no alvo, cotovelo para o lado pedido, dedos na direção pedida."""
    s = -1 if k == "r" else 1

    def v(t):
        return Vector((s * t[0], -t[1], t[2]))
    pb = rig.pose.bones
    up, low, hand = pb["upperarm_" + k], pb["lowerarm_" + k], pb["hand_" + k]
    om, l1, l2 = up.head.copy(), (low.head - up.head).length, (hand.head - low.head).length
    alvo = v(mao)
    d = min(max(alvo.length, abs(l1 - l2) + .02), (l1 + l2) * .998)
    eixo = alvo.normalized()
    polo = v(cot) - eixo * v(cot).dot(eixo)
    polo.normalize()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    P.aim(rig, "upperarm_" + k, low.head.copy(), om + eixo * a + polo * max(l1 * l1 - a * a, 0) ** .5)
    P.aim(rig, "lowerarm_" + k, hand.head.copy(), om + eixo * d)
    ponta = F.ponto_do_osso(rig, "hand_" + k, (s * .85, .060, 1.456))
    P.aim(rig, "hand_" + k, ponta, hand.head + v(dedos))


def posar(rig, p):
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location, pb.rotation_quaternion, pb.scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)
    P.update()
    pernas = P.capture_legs(rig)
    lado, frente, desce = p["pelvis"]
    P.translate(rig, "pelvis", (lado, -frente, -desce))
    for eixo, v in zip(("pitch", "twist", "roll"), p["quadril"]):
        P.rotate_axis(rig, "pelvis", eixo, v)
    for eixo, v in zip(("pitch", "roll", "twist"), (p["tronco"][0], p["tronco"][2], p["tronco"][1])):
        for osso in P.SPINE:
            P.rotate_axis(rig, osso, eixo, v / 3)
    for osso, parte in (("neck_01", .4), ("Head", .6)):
        for eixo, v in zip(("pitch", "roll", "twist"), (p["cabeca"][0], p["cabeca"][2], p["cabeca"][1])):
            P.rotate_axis(rig, osso, eixo, v * parte)
    rig.pose.bones["Head"].scale = (F.CABECA,) * 3
    P.update()
    pb = rig.pose.bones
    eixo = (pb["upperarm_l"].head - pb["upperarm_r"].head).normalized()
    P.translate(rig, "upperarm_l", -eixo * F.OMBRO_DENTRO)
    P.translate(rig, "upperarm_r", eixo * F.OMBRO_DENTRO)
    for k in ("r", "l"):
        _braco(rig, k, p["mao_" + k], p["cot_" + k], p["dedos_" + k])
    P.solve_legs(rig, pernas, {k: ((-1 if k == "r" else 1) * p["pe_" + k][0], -p["pe_" + k][1], p["pe_" + k][2]) for k in ("r", "l")})
    for k in ("r", "l"):
        P.rotate_axis(rig, "foot_" + k, "pitch", p["pe_" + k][3])
    F.abrir_boca(p["boca"])


def assar(rig, clipe):
    """Mede a pose de cada tique e simula cabelo, fitas e barra. Devolve [(medida, estado)] por tique."""
    tiques = []
    for t in range(C.duracao(clipe)):
        p = C.pose_em(clipe, t)
        posar(rig, p)
        tiques.append({"medida": F.medir(rig), "fita_r": p["fita_r"], "fita_l": p["fita_l"], "vento": clipe["vento"]})
    estados = panos.simular(tiques, clipe["laco"])
    return [(t["medida"], e) for t, e in zip(tiques, estados)]


# ------------------------------------------------------------------ render -> índices

def _vizinhos(a, fora):
    p = np.pad(a, 1, constant_values=fora)
    return p[2:, 1:-1], p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:]          # baixo, cima, esquerda, direita


def _mat(*nomes):
    return [paleta.MATERIAIS.index(n) for n in nomes]


def indices(raw):
    """RGBA 3x -> índice por pixel (material * 4 + tom), -1 vazio."""
    h, w = R.TILE[1], R.TILE[0]
    b = np.round(raw * 255).reshape(h, AMOSTRA, w, AMOSTRA, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, AMOSTRA ** 2, 4)
    cheio = b[..., 3] > 127
    mat = np.clip(np.round((b[..., 0] - 20) / 20), 0, len(paleta.MATERIAIS) - 1).astype(int)
    tom = np.where(b[..., 1] < 70, 0, np.where(b[..., 1] < 170, 1, 2))
    parte = np.round((b[..., 2] - 20) / 20).astype(int)
    votos = np.stack([((mat == i) & cheio).sum(-1) * PESO.get(n, 1.0) for i, n in enumerate(paleta.MATERIAIS)], -1)
    venc = votos.argmax(-1)
    do_venc = (mat == venc[..., None]) & cheio
    tons = np.stack([(do_venc & (tom == t)).sum(-1) for t in range(3)], -1).argmax(-1)
    partes = np.stack([(do_venc & (parte == i)).sum(-1) for i in range(8)], -1).argmax(-1)
    n = cheio.sum(-1)
    ocupa = (n >= 4) | (np.isin(venc, _mat("fita")) & (n >= 3))
    partes[~ocupa] = 0
    # linha de contato: o linho escurece onde braço, fita ou cabelo passam na frente
    pano = np.isin(venc, _mat("linho", "barra")) & ocupa
    perto = np.zeros_like(pano)
    for v in _vizinhos(partes, 0):
        perto |= np.isin(v, [F.PARTES[x] for x in ("cabelo", "braco_r", "braco_l", "fita")])
    tons[pano & perto] = 0
    out = np.where(ocupa, venc * paleta.TONS + tons, -1)
    contorno = np.full_like(out, -1)
    for v in _vizinhos(out, -1):
        contorno = np.where((contorno < 0) & (v >= 0), v // paleta.TONS * paleta.TONS + 3, contorno)
    return np.where(out < 0, contorno, out)


def quadro(scene, rig, clipe, assado, t, d):
    posar(rig, C.pose_em(clipe, t))
    F.atualizar(rig, *assado[t])
    R.face(rig, d)
    return indices(R.render_rgba(scene, SCRATCH))


def cor(idx, nome="ouro"):
    tab = np.array(paleta.tabela(nome) + [(0, 0, 0)], np.float32) / 255
    out = np.zeros((*idx.shape, 4), np.float32)
    out[..., :3] = tab[idx]
    out[..., 3] = idx >= 0
    return out


def fundo(px):
    a = px[..., 3:4]
    out = px.copy()
    out[..., :3] = px[..., :3] * a + np.array(FUNDO, np.float32) * (1 - a)
    out[..., 3] = 1
    return out


def abrir():
    scene, rig = R.reset_scene("irmas")
    scene.render.resolution_percentage = AMOSTRA * 100
    scene.render.dither_intensity = 0
    scene.render.image_settings.compression = 0
    return scene, rig


def _opcao(nome, padrao=None):
    return sys.argv[sys.argv.index(nome) + 1] if nome in sys.argv else padrao


# ------------------------------------------------------------------ tarefas

def debug(spec):
    scene, rig = abrir()
    assados, cels = {}, []
    for item in spec.split(","):
        n, t, d = item.split(":")
        if n not in assados:
            assados[n] = assar(rig, C.CLIPES[n])
        cels.append(quadro(scene, rig, C.CLIPES[n], assados[n], int(t), int(d)))
    print("RETANGULOS", [(s, R.used_rect(cor(c))) for s, c in zip(spec.split(","), cels)])
    x0, y0, x1, y1 = (int(v) for v in _opcao("--corte", "78,84,178,184").split(","))
    por = min(int(_opcao("--por", "8")), len(cels))
    vazia = np.full((y1 - y0, x1 - x0), -1)
    linhas = []
    for nome in _opcao("--cor", "ouro").split(","):
        for i in range(0, len(cels), por):
            l = [c[y0:y1, x0:x1] for c in cels[i:i + por]]
            linhas.append(np.concatenate([cor(c, nome) for c in l + [vazia] * (por - len(l))], 1))
    img, z = fundo(np.concatenate(linhas, 0)), int(_opcao("--zoom", "3"))
    R.save_png(img.repeat(z, 0).repeat(z, 1), _opcao("--saida", str(SCRATCH.with_name("irmas_debug.png"))))


def _ler(path):
    import bpy
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    px = np.round(np.array(img.pixels[:], np.float32).reshape(h, w, 4)[::-1] * 255).astype(int)
    bpy.data.images.remove(img)
    return px


def _chave(a):
    return a[..., 0] << 16 | a[..., 1] << 8 | a[..., 2]


def _folha_em_indices():
    """Folha atual em índices, pela paleta gravada (linha 0), que pode diferir da paleta.py de agora."""
    px, pal = _ler(OUT / (NOME + ".png")), _ler(OUT / (NOME + "_paleta.png"))
    k, idx = _chave(px), np.full(px.shape[:2], -1)
    for i, c in enumerate(_chave(pal[0])):
        idx[(k == c) & (px[..., 3] > 127)] = i
    if ((idx < 0) & (px[..., 3] > 127)).any():
        raise RuntimeError("a folha tem cor fora da paleta gravada")
    return idx


def _gravar(idx, manifesto):
    OUT.mkdir(parents=True, exist_ok=True)
    R.save_png(cor(idx), OUT / (NOME + ".png"))
    linhas = np.array([paleta.tabela(n) for n in paleta.ORDEM], np.float32) / 255
    R.save_png(np.concatenate([linhas, np.ones((*linhas.shape[:2], 1), np.float32)], -1), OUT / (NOME + "_paleta.png"))
    if (_folha_em_indices() != idx).any():
        raise RuntimeError("a folha gravada não confere com os índices")
    if manifesto:
        (OUT / (NOME + ".json")).write_text(json.dumps(manifesto, ensure_ascii=False, indent=1), encoding="utf-8")


def _render_clipes(nomes):
    scene, rig = abrir()
    cels, clipes, t0 = [], {}, time.time()
    escala = R.PIXELS_PER_METER * F.ESCALA
    for n in nomes:
        clipe = C.CLIPES[n]
        assado = assar(rig, clipe)
        ini = [sum(clipe["quadros"][:i]) for i in range(len(clipe["quadros"]))]
        info = {"loop": clipe["laco"], "ticks": clipe["quadros"], "eventos": {k: round(v / 24, 4) for k, v in clipe["eventos"].items()},
                "duracao": round(C.duracao(clipe) / 24, 4), "direcoes": {str(d): [None] * len(ini) for d in range(8)}}
        info["eventos"].setdefault("fim", info["duracao"])
        if "passada" in clipe:
            info["passada_px"] = round(clipe["passada"] * escala, 2)
        contato = clipe["eventos"].get("contato")
        for k in ("r", "l"):
            if contato is not None and C.pose_em(clipe, contato)["fita_" + k]["w"] > .9:
                ponta = assado[contato][1][0][panos.FITA[k]][-1]
                info["alcance_px"] = round(float(np.hypot(ponta[0], ponta[1])) * escala, 1)
        for i, t in enumerate(ini):
            posar(rig, C.pose_em(clipe, t))
            F.atualizar(rig, *assado[t])
            for d in range(8):
                R.face(rig, d)
                idx = indices(R.render_rgba(scene, SCRATCH))
                x, y, w, h = R.used_rect(cor(idx))
                if x <= 0 or y <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError("quadro encostado na borda: %s tique %d direção %d %s" % (n, t, d, (x, y, w, h)))
                info["direcoes"][str(d)][i] = [len(cels), x, y]
                cels.append(idx[y:y + h, x:x + w])
        clipes[n] = info
        print("CLIPE %s: %d x 8, %.3f s, %s (%.0fs)" % (n, len(ini), info["duracao"], info["eventos"], time.time() - t0), flush=True)
    return cels, clipes


def _empacotar(cels, clipes, y0=0, largura=2048):
    """Prateleiras por altura, 1 px entre quadros, a partir da linha y0. Troca [índice, x, y] pelo retângulo do manifesto."""
    lugar, x, y, alto = [None] * len(cels), 1, y0 + 1, 0
    for i in sorted(range(len(cels)), key=lambda j: -cels[j].shape[0]):
        h, w = cels[i].shape
        if x + w + 1 > largura:
            x, y, alto = 1, y + alto + 1, 0
        lugar[i] = (x, y)
        x, alto = x + w + 1, max(alto, h)
    folha = np.full((y + alto + 1, largura), -1)
    for c, (cx, cy) in zip(cels, lugar):
        folha[cy:cy + c.shape[0], cx:cx + c.shape[1]] = c
    for info in clipes.values():
        for d, lista in info["direcoes"].items():
            info["direcoes"][d] = [[*lugar[i], cels[i].shape[1], cels[i].shape[0], x - R.PIVOT[0], y - R.PIVOT[1]] for i, x, y in lista]
    return folha


def atlas(nomes):
    cels, clipes = _render_clipes(nomes)
    folha = _empacotar(cels, clipes)
    _gravar(folha, {"versao": NOME, "tipo": "irma_do_eco", "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT), "direcoes": DIRECOES,
                    "fonte": "rig v12 + tools/blender/irmas_eco_v1/", "paletas": paleta.ORDEM, "clipes": clipes})
    print("ATLAS_OK %d quadros %dx%d" % (len(cels), folha.shape[1], folha.shape[0]))


def acrescentar(nomes):
    arq = OUT / (NOME + ".json")
    man, velha = json.loads(arq.read_text(encoding="utf-8")), _folha_em_indices()
    ja = [n for n in nomes if n in man["clipes"]]
    if ja:
        raise SystemExit("já estão na folha: %s (para refazer um clipe use --atlas)" % ja)
    cels, clipes = _render_clipes(nomes)
    folha = _empacotar(cels, clipes, velha.shape[0])
    folha[:velha.shape[0]] = velha
    man["clipes"].update(clipes)
    _gravar(folha, man)
    print("ACRESCENTADO %s: folha %dx%d" % (nomes, folha.shape[1], folha.shape[0]))


def previa():
    """GIF das duas irmãs (ouro à esquerda, violeta espelhada à direita) e folha de poses, lidos da folha pronta."""
    import montar_gif as G
    man, folha = json.loads((OUT / (NOME + ".json")).read_text(encoding="utf-8")), _folha_em_indices()

    def cel(n, d, i):
        x, y, w, h, ox, oy = man["clipes"][n]["direcoes"][str(d)][i]
        c = np.full((R.TILE[1], R.TILE[0]), -1)
        c[R.PIVOT[1] + oy:R.PIVOT[1] + oy + h, R.PIVOT[0] + ox:R.PIVOT[0] + ox + w] = folha[y:y + h, x:x + w]
        return c
    QA.mkdir(parents=True, exist_ok=True)
    linhas = []
    for nome, n, i in (("ouro", "idle", 0), ("violeta", "idle", 0), ("ouro", "walk", 3), ("ouro", "lament", 8), ("violeta", "lament", 8), ("ouro", "lash", 5)):
        linhas.append(np.concatenate([cor(cel(n, d, i)[64:232, 28:228], nome) for d in range(8)], 1))
    R.save_png(fundo(np.concatenate(linhas, 0)), QA / "irmas_poses_1x.png")
    seq = []
    for n, d, vezes in (("idle", 1, 2), ("walk", 1, 3), ("lament", 1, 1), ("lash", 1, 1), ("idle", 0, 1), ("lash", 0, 1)):
        for _ in range(vezes):
            seq += [(n, d, i, t) for i, t in enumerate(man["clipes"][n]["ticks"])]
    quadros, tempos = [], []
    for n, d, i, t in seq:
        c = cel(n, d, i)[56:226, 40:248]
        q = np.round(fundo(np.concatenate([cor(c), cor(c, "violeta")[:, ::-1]], 1))[..., :3] * 255).astype(int).repeat(2, 0).repeat(2, 1)
        quadros.append([[tuple(p) for p in l] for l in q.tolist()])
        tempos.append(round(t * 100 / 24))
    G.write_gif(quadros, QA / "irmas_previa_2x.gif", tempos)
    print("PREVIA_OK", len(quadros))


if "--debug" in sys.argv:
    debug(_opcao("--debug"))
elif "--atlas" in sys.argv:
    atlas(_opcao("--so", ",".join(C.ORDEM)).split(","))
elif "--acrescentar" in sys.argv:
    acrescentar(_opcao("--acrescentar").split(","))
elif "--paleta" in sys.argv:
    _gravar(_folha_em_indices(), None)
elif "--previa" in sys.argv:
    previa()
SCRATCH.unlink(missing_ok=True)
