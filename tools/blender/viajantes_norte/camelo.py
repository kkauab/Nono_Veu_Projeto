"""Camelo dos viajantes do norte (docs/CONTINENTE_NORTE.md): anda no passo de camelo, com cavaleiro ou com carga.

Uso (na raiz):  D:\\blender.exe --background --factory-startup --python tools/blender/viajantes_norte/camelo.py -- [montado,deserto,carga] [--prova]
Corpo, pelo e escala vêm do camelo parado da caravana (_camelo, em tools/blender/objetos_3d/bairros.py), copiado aqui para poder
mexer as pernas; aquele arquivo não é alterado. Câmera, tons, linhas e paleta são os mesmos de textura.py.
Saída: assets/sprites/viajantes_norte_v1/camelo_<tipo>.png/.json, no formato dos moradores (8 direções, pés no pivô).
Passo: as duas patas do mesmo lado vão juntas. O pé apoiado recua em linha reta, por isso o JSON traz `passada` (px de chão por ciclo).
"""
import json, math, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "objetos_3d"))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import pecas_tex as P  # noqa: E402

M, T, R = P.M, P.T, P.M.R
box, tube = P.box, P.tube
ROOT = M.ROOT
SCALE = 0.9                       # igual a terra_camelo_pe_a/b
CANVAS, PIVOT = (208, 208), (104, 160)
WALK, IDLE = 12, 4                # quadros
STANCE = 0.62                     # parte do ciclo com o pé no chão
REACH = 0.38                      # m do modelo, para a frente e para trás do quadril
TICKS_WALK, TICKS_IDLE = 3, 9
KINDS = {"montado": dict(manta="manta", roupa="creme", pano="azul", carga=False),
         "deserto": dict(manta="manta_b", roupa="indigo", pano="ocre", carga=False),
         "carga": dict(manta="manta", roupa=None, pano=None, carga=True)}


def elipse(size, at, mat, name, rot=(0.0, 0.0, 0.0), seg=14):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=at, segments=seg, ring_count=max(6, seg // 2))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    obj.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def mats():
    m = {}
    m["pelo"] = T.tecido("pelo_camelo_b1", (0.52, 0.36, 0.18), stripe=(0.44, 0.30, 0.14), along="z", period=0.09, stripe_width=0.4, folds=0.35)
    m["pelo_esc"] = T.liso("pelo_camelo_esc_b1", (0.34, 0.22, 0.11), 0.9, 6.0)
    m["pelo_med"] = T.tecido("pelo_camelo_med_b1", (0.38, 0.25, 0.12), stripe=(0.32, 0.20, 0.09), along="z", period=0.09, stripe_width=0.4, folds=0.35)
    m["pelo_longe"] = T.liso("pelo_camelo_longe", (0.27, 0.175, 0.09), 0.9, 6.0)
    m["manta"] = T.tecido("manta_caravana_b1", (0.40, 0.08, 0.05), stripe=(0.62, 0.45, 0.16), along="x", period=0.18, stripe_width=0.25, folds=0.3)
    m["manta_b"] = T.tecido("manta_caravana_b2", (0.05, 0.16, 0.20), stripe=(0.60, 0.50, 0.30), along="y", period=0.2, stripe_width=0.2, folds=0.3)
    m["linho"] = T.tecido("linho_cru_b1", (0.50, 0.41, 0.27), stripe=(0.38, 0.30, 0.18), along="xy", period=0.16, stripe_width=0.35, folds=0.3)
    m["corda"] = T.liso("corda_viaj", (0.17, 0.11, 0.06), 0.9)
    m["tinta"] = T.liso("tinta_viaj", (0.02, 0.016, 0.014), 0.9)
    m["barro"] = T.liso("barro_viaj", (0.42, 0.18, 0.08), 0.8, 4.0)
    m["creme"] = T.tecido("roupa_creme", (0.60, 0.50, 0.33), stripe=(0.47, 0.37, 0.22), along="z", period=0.24, stripe_width=0.22, folds=0.4)
    m["indigo"] = T.tecido("roupa_indigo", (0.05, 0.10, 0.17), stripe=(0.035, 0.07, 0.12), along="z", period=0.24, stripe_width=0.3, folds=0.4)
    m["azul"] = T.liso("pano_azul_viaj", (0.05, 0.20, 0.25), 0.8, 4.0)
    m["ocre"] = T.liso("pano_ocre_viaj", (0.58, 0.36, 0.11), 0.8, 4.0)
    m["pele"] = T.liso("pele_viaj", (0.36, 0.19, 0.10), 0.92, 3.0)
    m["sela"] = T.liso("sela_viaj", (0.22, 0.10, 0.045), 0.85, 4.0)
    return m


def junta(top, foot, f, dobra):
    """Joelho ou jarrete: quase na reta entre o quadril e a pata, fora dela só por `dobra` (negativo = para a cabeça).
    Não é cinemática de dois ossos: com ela, os 5% que a perna encurta no meio do apoio viravam um joelho muito dobrado."""
    return (top[0] + (foot[0] - top[0]) * f + dobra, top[1] + (foot[1] - top[1]) * f)


def passo(f):
    """Pé em função da fase: (avanço em u, altura, inclinação, quanto a perna está no ar). u negativo é para a frente."""
    f %= 1.0
    if f < STANCE:
        return -REACH + 2 * REACH * f / STANCE, 0.0, 0.0, 0.0
    s = (f - STANCE) / (1 - STANCE)
    e = s * s * (3 - 2 * s)
    return REACH - 2 * REACH * e, 0.13 * math.sin(math.pi * s), math.sin(math.pi * s) * 0.5, math.sin(math.pi * s)


def camelo(kind, clip, t):
    """Monta o camelo inteiro num instante. Origem no chão, no meio das patas; cabeça para -X (direção 3). Devolve âncoras."""
    spec, m = KINDS[kind], mats()
    andando = clip == "walk"
    ciclo = math.tau * t
    # Lado esquerdo com fase 0 e direito com 0,5; a pata de trás sai um tico antes da mão, como no camelo de verdade.
    fase = {(-1, "mao"): t, (-1, "pe"): t + 0.06, (1, "mao"): t + 0.5, (1, "pe"): t + 0.56}
    bob = 0.028 * math.cos(2 * ciclo - 0.6) - 0.02 if andando else 0.012 * math.sin(ciclo)
    rola = math.radians(3.2) * math.sin(ciclo + 0.4) if andando else 0.0
    arfa = math.radians(1.2) * math.sin(2 * ciclo) if andando else 0.0
    zb = 1.5
    eixo = Vector((0.0, 0.0, 1.25))
    tronco = Matrix.Translation(eixo + Vector((0, 0, bob))) @ Matrix.Rotation(rola, 4, "X") @ Matrix.Rotation(arfa, 4, "Y") @ Matrix.Translation(-eixo)
    corpo, solto = [], []

    def c(obj):
        corpo.append(obj)
        return obj

    pelo, esc, med = m["pelo"], m["pelo_esc"], m["pelo_med"]
    c(elipse((1.35, 0.64, 0.72), (0.0, 0.0, zb), pelo, "corpo"))
    c(elipse((1.0, 0.56, 0.4), (0.0, 0.0, zb - 0.22), med, "ventre"))
    # A sela fica na cernelha e a corcova sobe livre atrás dela, com a manta cobrindo só a metade de baixo.
    c(elipse((0.66, 0.50, 0.92), (0.22, 0.0, zb + 0.36), pelo, "corcova"))
    c(elipse((0.24, 0.26, 0.20), (0.24, 0.0, zb + 0.74), med, "topete"))
    c(elipse((0.55, 0.58, 0.85), (-0.45, 0.0, zb - 0.12), pelo, "peito"))
    c(elipse((0.6, 0.6, 0.75), (0.45, 0.0, zb - 0.08), pelo, "garupa"))
    for lado in (-1, 1):
        v = 0.17 * lado
        for qual in ("mao", "pe"):
            du, alto, inc, ar = passo(fase[(lado, qual)]) if andando else ({(-1, "mao"): -0.02, (1, "mao"): 0.03, (-1, "pe"): 0.05, (1, "pe"): -0.01}[(lado, qual)], 0.0, 0.0, 0.0)
            u0 = -0.45 if qual == "mao" else 0.45
            topo = tronco @ Vector((u0, v, 1.26))
            pe = (u0 + du, 0.10 + alto)
            # Apoiada, a perna fica esticada; no ar, o joelho da mão vai para a frente e o jarrete para trás.
            j = junta((topo.x, topo.z), pe, 0.47, -0.015 - 0.13 * ar) if qual == "mao" else junta((topo.x, topo.z), pe, 0.55, 0.05 + 0.09 * ar)
            if qual == "mao":
                tube("antebraco", [(topo.x, topo.y, topo.z), (j[0], v, j[1])], lambda f: 0.115 - 0.035 * f, med, 7)
                elipse((0.16, 0.14, 0.16), (j[0], v, j[1]), esc, "joelho")
                tube("canela", [(j[0], v, j[1]), (pe[0] + 0.01, v, pe[1])], 0.056, med, 6)
            else:
                meio = ((topo.x * 0.55 + j[0] * 0.45), (topo.z * 0.55 + j[1] * 0.45))
                ang = math.atan2(topo.x - j[0], topo.z - j[1])
                elipse((0.38, 0.23, 0.66), (meio[0], v * 1.1, meio[1]), pelo, "coxa", (0, ang, 0))
                tube("jarrete", [(meio[0], v, meio[1]), (j[0], v, j[1]), (pe[0] + 0.01, v, pe[1])], 0.064, med, 6)
            elipse((0.25, 0.17, 0.10), (pe[0] - 0.03 + 0.05 * inc, v, pe[1] - 0.05 + 0.03 * inc), esc, "pata", (0, inc, 0))
    # Pescoço em S: avança e recua duas vezes por ciclo, e a cabeça chega um pouco depois do corpo.
    vai = 0.055 * math.sin(2 * ciclo + 0.9) if andando else 0.02 * math.sin(ciclo)
    sobe = 0.045 * math.sin(2 * ciclo - 0.5) if andando else 0.018 * math.sin(ciclo + 1)
    lado_ = 0.03 * math.sin(ciclo - 0.3) if andando else 0.0
    curva = [(-0.62, 1.68, 0.22), (-0.82, 1.6, 0.19), (-1.0, 1.66, 0.17), (-1.1, 1.85, 0.15), (-1.1, 2.05, 0.13), (-1.14, 2.2, 0.12)]
    curva = [(u - vai * (i / 5) ** 1.3, z + sobe * (i / 5), r, lado_ * (i / 5)) for i, (u, z, r) in enumerate(curva)]
    for i in range(len(curva) - 1):
        for f in (0.0, 0.5):
            u, z, r, s = (a + (b - a) * f for a, b in zip(curva[i], curva[i + 1]))
            c(elipse((2 * r, 2 * r * 0.85, 2 * r), (u, s, z), pelo, "pescoco", seg=10))
            c(elipse((r * 0.9, r * 0.7, r * 0.9), (u + r * 0.55, s, z + r * 0.45), esc, "crina", seg=8))
    hu, hz, hs = curva[-1][0] - 0.16, curva[-1][1] + 0.05, curva[-1][3]
    c(elipse((0.48, 0.22, 0.24), (hu, hs, hz), pelo, "cabeca"))
    c(elipse((0.2, 0.18, 0.17), (hu - 0.24, hs, hz - 0.05), esc, "focinho"))
    for v in (-0.08, 0.08):
        c(elipse((0.05, 0.04, 0.1), (hu + 0.14, hs + v, hz + 0.14), esc, "orelha", seg=6))
        c(box((0.03, 0.02, 0.03), (hu - 0.06, hs + v * 1.3, hz + 0.05), m["tinta"], "olho"))
    rabo = 0.10 * math.sin(ciclo + 1.2) if andando else 0.05 * math.sin(ciclo)
    c(tube("cauda", [(0.70, 0.0, zb + 0.05), (0.82, rabo * 0.4, zb - 0.16), (0.80, rabo, zb - 0.38)], 0.035, esc, 4))
    c(elipse((0.08, 0.08, 0.14), (0.80, rabo, zb - 0.42), m["tinta"], "ponta_cauda", seg=6))
    c(tube("cabresto", [(hu - 0.2, hs + 0.11, hz - 0.02), (hu + 0.08, hs + 0.11, hz + 0.02), (curva[-3][0], 0.15, curva[-3][1])], 0.018, m["corda"], 3))
    zt, us = zb + 0.42, -0.22
    manta = m[spec["manta"]]
    c(elipse((0.78, 0.62, 0.72), (0.20, 0.0, zb + 0.30), manta, "manta_corcova", seg=16))
    c(box((0.84, 0.70, 0.05), (0.02, 0.0, zt - 0.04), manta, "manta"))
    for v in (-0.35, 0.35):
        c(box((0.84, 0.05, 0.42), (0.02, v, zt - 0.24), manta, "manta_lado", (math.radians(-6 if v > 0 else 6), 0, 0)))
    if spec["carga"]:
        for v in (-0.5, 0.5):
            c(elipse((0.62, 0.34, 0.50), (0.02, v, zt - 0.20), m["linho"], "fardo", seg=12))
            for u in (-0.14, 0.18):
                c(tube("corda", [(u, v * 0.50, zt + 0.10), (u, v * 1.33, zt - 0.10), (u, v * 1.30, zt - 0.32)], 0.024, m["corda"], 4))
        c(elipse((0.40, 0.50, 0.34), (us - 0.04, 0.0, zt + 0.12), m["linho"], "trouxa", seg=12))
        c(tube("tapete", [(us - 0.04, -0.36, zt + 0.32), (us - 0.04, 0.36, zt + 0.32)], 0.09, m["manta_b"], 8))
        for v in (-0.40, 0.40):
            c(elipse((0.20, 0.20, 0.34), (0.44, v, zt - 0.18), m["barro"], "anfora", seg=10))
    else:
        c(box((0.42, 0.36, 0.10), (us, 0.0, zt + 0.03), m["sela"], "assento"))
        for u in (us - 0.22, us + 0.20):
            c(box((0.06, 0.32, 0.22), (u, 0.0, zt + 0.09), m["sela"], "arco_sela"))
        for v in (-0.40, 0.40):
            c(box((0.24, 0.10, 0.28), (0.34, v, zt - 0.22), m["linho"], "alforje"))
    for o in corpo:
        o.matrix_world = tronco @ o.matrix_world
    focinho = tronco @ Vector((hu - 0.2, hs, hz - 0.06))
    if spec["roupa"]:
        # O cavaleiro senta na sela e responde ao balanço com um pequeno atraso: cede para o lado contrário e para a frente.
        roupa, pano, pele = m[spec["roupa"]], m[spec["pano"]], m["pele"]
        base = tronco @ Vector((us, 0.0, zt + 0.12))
        bal = -rola * 0.5 + (math.radians(2.4) * math.sin(ciclo - 0.5) if andando else 0.0)
        fre = math.radians(4.0) * math.sin(2 * ciclo - 0.9) if andando else math.radians(1.0) * math.sin(ciclo)
        eu = Matrix.Translation(base) @ Matrix.Rotation(bal, 4, "X") @ Matrix.Rotation(-fre, 4, "Y")
        gente = [elipse((0.44, 0.50, 0.34), (0.02, 0.0, 0.06), roupa, "quadril"), elipse((0.34, 0.44, 0.66), (0.0, 0.0, 0.34), roupa, "tronco"),
                 elipse((0.30, 0.54, 0.22), (0.0, 0.0, 0.56), roupa, "ombros"), elipse((0.36, 0.47, 0.10), (0.0, 0.0, 0.18), pano, "cinto"),
                 elipse((0.23, 0.22, 0.27), (-0.03, 0.0, 0.80), pele, "cabeca_c"), elipse((0.32, 0.32, 0.18), (0.0, 0.0, 0.90), pano, "turbante"),
                 elipse((0.20, 0.20, 0.12), (0.01, 0.0, 0.97), pano, "turbante_alto"), elipse((0.26, 0.27, 0.14), (0.0, 0.0, 0.68), pano, "lenco"),
                 tube("ponta_pano", [(0.13, 0.05, 0.84), (0.20, 0.07, 0.62), (0.22 + 0.03 * math.sin(2 * ciclo), 0.08, 0.40)], 0.05, pano, 5)]
        for v in (-0.055, 0.055):
            gente.append(box((0.03, 0.03, 0.03), (-0.14, v, 0.82), m["tinta"], "olho_c"))
        for v in (-1, 1):
            gente.append(tube("manga", [(0.0, 0.25 * v, 0.56), (-0.10, 0.31 * v, 0.34), (-0.30, 0.12 * v, 0.28)], lambda f: 0.095 - 0.03 * f, roupa, 7))
            gente.append(elipse((0.10, 0.09, 0.09), (-0.35, 0.10 * v, 0.28), pele, "mao_c", seg=8))
        for o in gente:
            o.matrix_world = eu @ o.matrix_world
        perna = [(us - 0.02, 0.17, zt + 0.10), (us - 0.24, 0.40, zt - 0.08), (us - 0.20, 0.46, zt - 0.42)]
        for v in (-1, 1):
            ps = [tronco @ Vector((a, b * v, z)) for a, b, z in perna]
            tube("perna_c", ps, lambda f: 0.135 - 0.03 * f, roupa, 8)
            elipse((0.22, 0.10, 0.09), tuple(ps[2] + Vector((-0.06, 0, -0.06))), pele, "pe_c", seg=8)
        mao = eu @ Vector((-0.36, 0.0, 0.28))
        meio = (mao + focinho) / 2 - Vector((0, 0, 0.16))
        tube("redea", [mao, meio, focinho], 0.017, m["corda"], 4)
    return {"focinho": focinho * SCALE, "sela": (tronco @ Vector((us, 0, zt))) * SCALE}


def limpar():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)


def quadro(kind, clip, t, dirs, ppm):
    """Os pixels de um instante nas direções pedidas, ainda sem paleta, e as âncoras em px a partir do pivô."""
    limpar()
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    scene = bpy.context.scene
    anc = camelo(kind, clip, t)
    pai = bpy.data.objects.new("pai", None)
    scene.collection.objects.link(pai)
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            mw = o.matrix_world.copy()
            o.parent = pai
            o.matrix_world = mw
    T.toon5()
    big = (CANVAS[0] * T.SS, CANVAS[1] * T.SS)
    R.TILE = big
    R._render_settings(scene)
    scene.eevee.taa_render_samples = 1
    M.camera(scene, big, ppm * T.SS, (PIVOT[0] * T.SS + (T.SS - 1) / 2, PIVOT[1] * T.SS + (T.SS - 1) / 2))
    out = {}
    for d in dirs:
        # Direção 3 (baixo-esquerda) olha para -X; cada passo da convenção do jogo gira -45 graus no chão.
        giro = Matrix.Rotation(math.radians(135 - 45 * d), 4, "Z")
        pai.matrix_world = giro @ Matrix.Scale(SCALE, 4)
        bpy.context.view_layer.update()
        px = R.render_rgba(scene, M.SCRATCH)
        depth = T.profundidade(scene)
        px = T.quinas(T.marcar_linhas(T.reduzir(px), T.reduzir_profundidade(depth), width=1))
        tela = {}
        for nome, p in anc.items():
            w = giro @ p
            tela[nome] = [round((w.x - w.y) / math.sqrt(2) * ppm, 1), round((-(w.x + w.y) / math.sqrt(2) * -math.sin(M.ELEVATION) * -1 - w.z * math.cos(M.ELEVATION)) * ppm, 1)]
        out[d] = (px, tela)
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    kinds = argv[0].split(",") if argv and not argv[0].startswith("--") else list(KINDS)
    prova = "--prova" in argv
    M.SCRATCH = ROOT / "tmp/viajantes/render.png"
    M.SCRATCH.parent.mkdir(parents=True, exist_ok=True)
    ppm = (M.SENU_PX / M.senu_height()) / math.cos(M.ELEVATION)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    dest = ROOT / ("tmp/viajantes" if prova else "assets/sprites/viajantes_norte_v1")
    dest.mkdir(parents=True, exist_ok=True)
    passada = 2 * REACH / STANCE * SCALE * ppm
    for kind in kinds:
        t0 = time.time()
        dirs = (3, 1, 7, 0) if prova else range(8)
        plano = [("walk", i / WALK) for i in range(0, WALK, 3 if prova else 1)] + [("idle", i / IDLE) for i in range(1 if prova else IDLE)]
        cels = {}
        for clip, t in plano:
            for d, item in quadro(kind, clip, t, dirs, ppm).items():
                cels.setdefault((clip, d), []).append(item)
        # Uma paleta só para todos os quadros do mesmo camelo: sem isso a cor treme de um quadro para o outro.
        chaves = [(k, i) for k in cels for i in range(len(cels[k]))]
        folha = np.concatenate([cels[k][i][0] for k, i in chaves], axis=1)
        h, w = folha.shape[:2]
        folha = paleta(folha)
        pronta = {c: folha[:, n * CANVAS[0]:(n + 1) * CANVAS[0]] for n, c in enumerate(chaves)}
        salvar(kind, dest, cels, pronta, dirs, passada)
        print("CAMELO", kind, len(chaves), "quadros", round(time.time() - t0), "s passada", round(passada, 1), flush=True)


def paleta(px):
    """T.paleta com as cores escolhidas numa amostra: a folha inteira não cabe na conta de distâncias."""
    alpha = px[..., 3] > 0.5
    ys, xs = np.nonzero(alpha)
    pega = np.random.default_rng(5).choice(len(ys), min(len(ys), 16000), replace=False)
    lado = int(math.ceil(math.sqrt(len(pega))))
    am = np.zeros((lado, lado, 4), np.float32)
    am.reshape(-1, 4)[:len(pega)] = px[ys[pega], xs[pega]]
    q = T.paleta(am).reshape(-1, 4)[:len(pega), :3]
    cores = np.unique(np.round(q * 255).astype(int), axis=0).astype(np.float32) / 255
    # As cores mais usadas bastam; o contorno e a linha entram sempre.
    conta = np.array([(np.abs(q - c).sum(-1) < 0.01).sum() for c in cores])
    cores = np.concatenate([cores[np.argsort(-conta)[:T.COLORS]], np.array([T.LINE], np.float32)]).astype(np.float32)
    lab, clab = T._lab(px[alpha, :3]), T._lab(cores)
    idx = np.concatenate([((lab[i:i + 20000, None] - clab[None]) ** 2).sum(-1).argmin(1) for i in range(0, len(lab), 20000)])
    out = px.copy()
    out[alpha, :3] = cores[idx]
    rgb, a = out[..., :3], np.pad(alpha, 1)
    viz = [np.roll(rgb, s, ax) for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1))]
    cheio = alpha & a[:-2, 1:-1] & a[2:, 1:-1] & a[1:-1, :-2] & a[1:-1, 2:]
    ig = lambda p, q: np.abs(p - q).sum(-1) < 0.004
    so = cheio & ~ig(viz[0], rgb) & ig(viz[0], viz[1]) & ig(viz[0], viz[2]) & ig(viz[0], viz[3])
    out[so, :3] = viz[0][so]
    anel = (a[:-2, 1:-1] | a[2:, 1:-1] | a[1:-1, :-2] | a[1:-1, 2:]) & ~alpha
    out[anel, :3] = T.OUTLINE
    out[anel, 3] = 1.0
    return out


def salvar(kind, dest, cels, pronta, dirs, passada):
    info = {"versao": "viajantes_norte_v1", "tipo": "camelo_" + kind, "fps": 24, "tile": list(CANVAS), "pivo": list(PIVOT), "passada": round(passada, 2),
            "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
            "fonte": "tools/blender/viajantes_norte/camelo.py", "clipes": {}}
    W, x, y, alto, lugares = 1536, 1, 1, 0, {}
    for (k, i), px in pronta.items():
        ux, uy, uw, uh = R.used_rect(px)
        assert ux > 0 and uy > 0 and ux + uw < CANVAS[0] and uy + uh < CANVAS[1], ("quadro na borda", kind, k, i)
        if x + uw + 1 > W:
            x, y, alto = 1, y + alto + 1, 0
        lugares[(k, i)] = (x, y, ux, uy, uw, uh)
        x += uw + 1
        alto = max(alto, uh)
    atlas = np.zeros((y + alto + 1, W, 4), np.float32)
    for c, (ax, ay, ux, uy, uw, uh) in lugares.items():
        atlas[ay:ay + uh, ax:ax + uw] = pronta[c][uy:uy + uh, ux:ux + uw]
    for clip, ticks in (("walk", TICKS_WALK), ("idle", TICKS_IDLE)):
        n = len(cels[(clip, list(dirs)[0])])
        info["clipes"][clip] = {"loop": True, "ticks": [ticks] * n, "eventos": {}, "duracao": round(n * ticks / 24, 4), "direcoes": {}, "ancoras": {}}
        for d in dirs:
            info["clipes"][clip]["direcoes"][str(d)] = [[lugares[((clip, d), i)][0], lugares[((clip, d), i)][1], lugares[((clip, d), i)][4], lugares[((clip, d), i)][5],
                                                        lugares[((clip, d), i)][2] - PIVOT[0], lugares[((clip, d), i)][3] - PIVOT[1]] for i in range(n)]
            info["clipes"][clip]["ancoras"][str(d)] = [cels[(clip, d)][i][1] for i in range(n)]
    R.save_png(atlas, dest / f"camelo_{kind}.png")
    (dest / f"camelo_{kind}.json").write_text(json.dumps(info, ensure_ascii=False), encoding="utf-8")


main()
