"""Passos de lado e de costas do Senu, para o corpo ficar virado para a mira enquanto anda (28/12/2026).

Uso: render_senu_3d2d.py -- --paleta v2 --figurino capa3 --passos comum|adagas|lanca [--previa]
Gera senu_3d2d_v1_passos_<arma>.png/.json; os outros atlas não mudam.

Cada clipe parte da caminhada do próprio rig: o tronco continua virado para a frente e só o caminho dos pés gira
para a direção do passo (IK de perna de pose_ops), então o pé que apoia anda junto com o chão. Para trás, a
caminhada toca ao contrário. `passada` no manifesto é o chão percorrido por ciclo, em px do jogo; é menor que a da
caminhada porque ninguém dá passo largo de lado.

O nome diz para onde ele anda em relação ao olhar; esquerda e direita são as do Senu.
"""
import math
import os

import numpy as np

import clips as C
from clips import K

PASSADA = 36.5                      # caminhada do glb (provenance.json)
# nome: (ângulo do passo em graus, + para a direita do Senu; tamanho do passo em relação à caminhada)
PASSOS = {
    "passo_frente_direita": (45, 0.90), "passo_direita": (90, 0.78), "passo_costas_direita": (135, 0.80),
    "passo_costas": (180, 0.85),
    "passo_costas_esquerda": (-135, 0.80), "passo_esquerda": (-90, 0.78), "passo_frente_esquerda": (-45, 0.90),
}
QUADROS = 8
GIRO_QUADRIL = 26.0                 # a bacia acompanha um pouco o passo; o tronco devolve
CRUZAR = 0.07                       # de lado, um pé passa à frente do outro em vez de atravessar


def _tornozelos(M, scene, rig, fonte, fase):
    M.R.apply_pose(rig, M.R.sample_clip(scene, rig, fonte, fase))
    M.P.update()
    return {s: rig.pose.bones["foot_" + s].head.copy() for s in "lr"}


def montar(M, scene, rig, fonte, extra):
    """Clipes prontos para build_all: uma chave por quadro, com o caminho dos pés já girado."""
    fases = [i / QUADROS for i in range(QUADROS)]
    pes = [_tornozelos(M, scene, rig, fonte, f) for f in fases]
    meio = sum(p[s].y for p in pes for s in "lr") / (2 * QUADROS)
    clipes = {}
    for nome, (angulo, tamanho) in PASSOS.items():
        tras = abs(angulo) > 90
        giro = math.radians(angulo - math.copysign(180, angulo) if tras else angulo)
        lado = abs(math.sin(giro))
        chaves = []
        for i in range(QUADROS + 1):
            j = (-i if tras else i) % QUADROS
            lift = {}
            for s in "lr":
                a = -(pes[j][s].y - meio)                     # avanço do pé na caminhada
                frente = a * tamanho * math.cos(giro) + (CRUZAR if s == "l" else -CRUZAR) * lado
                direita = a * tamanho * math.sin(giro)
                lift[s] = (-direita, a - frente, 0.0)
            quadril = -math.sin(giro) * GIRO_QUADRIL
            chaves.append(K(src=(fonte, fases[j]), pitch=-2 if tras else 3, drop=0.02 + 0.015 * lado,
                            hip_twist=quadril, twist=-quadril, lift=lift, ease="lin", **extra))
        clipes[nome] = {"loop": True, "keys": chaves, "frames": [(float(i), 3) for i in range(QUADROS)] + [(float(QUADROS), 0)]}
    return clipes


def medir_deslize(M, scene, rig, clipes):
    """Pior escorregão do pé de apoio por quadro, em px do jogo (0 = pé preso no chão)."""
    pior = {}
    for nome, clipe in clipes.items():
        angulo, tamanho = PASSOS[nome]
        a = math.radians(angulo)
        chao = PASSADA * tamanho / QUADROS / M.R.PIXELS_PER_METER
        passo = np.array([-math.sin(a), -math.cos(a)]) * chao
        pontos = []
        M.R.face(rig, 2)
        for i in range(QUADROS + 1):
            M.pose_clip(scene, rig, clipe, float(i % QUADROS), (0, 0, 0), None)
            pontos.append({s: rig.pose.bones["ball_" + s].head.copy() for s in "lr"})
        soma = []
        for i in range(QUADROS):
            s = min("lr", key=lambda q: pontos[i][q].z + pontos[i + 1][q].z)
            d = pontos[i + 1][s] - pontos[i][s]
            soma.append(float(np.hypot(d.x + passo[0], d.y + passo[1])) * M.R.PIXELS_PER_METER)
        pior[nome] = (round(float(np.mean(soma)), 2), round(max(soma), 2))
    return pior


def rapido(scene):
    """Cycles com 1 amostra: mesmo resultado chapado do EEVEE e serve em máquina sem placa de vídeo."""
    scene.render.engine = "CYCLES"
    scene.render.use_persistent_data = True
    c = scene.cycles
    c.samples, c.use_denoising, c.use_adaptive_sampling, c.max_bounces = 1, False, False, 0
    c.pixel_filter_type, c.filter_width = "BOX", 0.01
    if os.environ.get("SENU_NUCLEOS"):      # vários atlas ao mesmo tempo: cada um no seu núcleo
        scene.render.threads_mode, scene.render.threads = "FIXED", int(os.environ["SENU_NUCLEOS"])


def build(M, arma, figurino, previa=False, cycles=False):
    import figurino_capa3 as F3
    base = {"comum": "comum", "adagas": "adagas", "lanca": "lanca_comum"}[arma]
    M.setup_conjunto(base)
    scene, rig = M.R.reset_scene(figurino)
    M.equip_conjunto(rig)
    if cycles:
        rapido(scene)
    fonte, extra = ("spear_walk", {"grip": 0.30, "glow": 0.45}) if arma == "lanca" else ("walk", {})
    M.C.CLIPS = montar(M, scene, rig, fonte, extra)
    M.C.ORDER = list(PASSOS)
    M.ATLAS_NAME = "senu_3d2d_v1_passos_" + arma
    M.QA_DIR = M.ROOT / "qa/senu_3d2d_v1" / ("passos_" + arma)
    M.QA_DIR.mkdir(parents=True, exist_ok=True)
    # A capa é puxada para trás quando ele avança e solta quando recua.
    puxa = {n: 0.42 * max(0.0, math.cos(math.radians(a))) for n, (a, _) in PASSOS.items()}
    antes = F3._speed
    F3._speed = lambda nome, u: puxa[nome] if nome in puxa else antes(nome, u)
    print("DESLIZE media/pior px por quadro", medir_deslize(M, scene, rig, M.C.CLIPS))
    if previa:
        M.preparar_capa(scene, rig, M.C.CLIPS)
        estados, _ = M.cape_mod().simular_todos(M.C.CLIPS, M.twist_of)
        folhas = []
        for nome in ("passo_direita", "passo_esquerda", "passo_costas", "passo_frente_direita", "passo_costas_esquerda"):
            for d in (0, 1, 2, 6):
                folhas.append(np.concatenate([M.render_cel(scene, rig, M.C.CLIPS[nome], float(i), d, estados[nome][i])[44:124, 40:136]
                                              for i in range(QUADROS)], axis=1))
        M.R.save_png(M._sheet(folhas, (0.60, 0.56, 0.48), 2), M.ROOT / f"tmp/passos_{arma}.png")
        return
    M.build_all(scene, rig)
    import json
    alvo = M.OUT_DIR / (M.ATLAS_NAME + ".json")
    dados = json.loads(alvo.read_text(encoding="utf-8"))
    dados["fonte"] = dados["fonte"].replace("clips.py", "passos_3d2d.py")
    for nome, (_, tamanho) in PASSOS.items():
        dados["clipes"][nome]["passada"] = round(PASSADA * tamanho, 2)
    alvo.write_text(json.dumps(dados, ensure_ascii=False, indent=1), encoding="utf-8")
