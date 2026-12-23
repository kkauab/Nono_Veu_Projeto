"""Amostra: moradores carregando com as duas mãos à frente (andar, pegar do chão, colocar no chão).

Uso (na raiz):  D:\\blender.exe --background --factory-startup --python tools/blender/personagens_3d2d/carga_v1.py -- marinheiro [--teste]
Grava só em qa/personagens_3d2d/moradores/carga_v1/. Não toca nos atlas do jogo. O GIF é do montar_carga_gif.py.
As pernas do andar são as do andar atual (fonte `walk`); braços por IK até o ponto da carga.
"""
import json
import math
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

import render_porto as RP
import figurino_morador as FM

R, P, CM, K = RP.R, RP.P, RP.CM, RP.CM.K
OUT = R.ROOT / "qa/personagens_3d2d/moradores/carga_v1"
FM.BURLAP = (0.30, 0.150, 0.055)        # o material do saco antigo (que fica escondido) serve à caixa de exemplo
CAIXA = (0.46, 0.34, 0.32)              # largura, fundo, altura em metros do rig
MEIA = 0.235                            # meia distância entre as mãos

# alvo = (frente, altura, peso do IK) do ponto entre as mãos
PEGA = 0.27       # altura das mãos na carga, acima da base dela
ALTO, CHAO = (0.25, 1.06, 1.0), (0.39, PEGA, 1.0)
# em pé: quadro do passo com os pés juntos, os dois no chão, o direito um pouco atrás
DE_PE = K(src=("walk", 0.25), pitch=1, narrow=0.1, lift={"l": (0.03, 0.0, 0.0), "r": (-0.03, 0.10, -0.06)})
FUNDO = K(DE_PE, drop=0.58, fwd=-0.10, pitch=88, bones={"neck_01": ("pitch", -26), "Head": ("pitch", -20)})
MEIO = K(DE_PE, drop=0.26, fwd=-0.08, pitch=42, bones={"neck_01": ("pitch", -10), "Head": ("pitch", -6)})
SEGURA = K(DE_PE, pitch=1, drop=0.0)
SOLTO = (0.20, 0.95, 0.0)

CLIPES = {
    "carga_andar": {"loop": True, "keys": [K(src=("walk", 0.0), pitch=1, narrow=0.1, ease="lin"), K(src=("walk", 1.0), pitch=1, narrow=0.1)],
                    "alvos": [ALTO, ALTO], "frames": [(i / 8.0, 3) for i in range(8)]},
    "carga_pegar": {"loop": False, "keys": [K(DE_PE), K(MEIO), K(FUNDO), K(FUNDO, drop=0.55, pitch=80), K(MEIO, pitch=26), K(SEGURA)],
                    "alvos": [SOLTO, (0.32, 0.72, 0.8), CHAO, CHAO, (0.31, 0.80, 1.0), ALTO],
                    "frames": [(0.0, 3), (0.6, 3), (1.25, 3), (2.0, 6, "contato"), (3.35, 3), (4.0, 3), (4.55, 3), (5.0, 6)]},
    "carga_colocar": {"loop": False, "keys": [K(SEGURA), K(MEIO, pitch=26), K(FUNDO), K(FUNDO, drop=0.55, pitch=80), K(MEIO), K(DE_PE)],
                      "alvos": [ALTO, (0.31, 0.80, 1.0), CHAO, (0.33, 0.38, 1.0), (0.28, 0.80, 0.6), SOLTO],
                      "frames": [(0.0, 3), (0.6, 3), (1.3, 3), (2.0, 6, "contato"), (3.0, 3), (3.6, 3), (4.3, 3), (5.0, 6)]},
}
PASSO_TELA = 34.0       # px por ciclo de 24 ticks do andar atual
FALTA = []


_extras_do_jogo = FM._extras


def _extras(rig):
    """Escondido como os outros extras, um fardo largo de exemplo (origem na altura das mãos)."""
    _extras_do_jogo(rig)
    m = FM._Mesh(lambda p: Vector((p[0], p[1], p[2] + 0.18 - PEGA)))
    m.tube(-0.46, 0.46, 0.19, 0.19, 0, sides=12, axis="x")
    for x in (-0.27, 0.27):
        m.tube(x - 0.03, x + 0.03, 0.205, 0.205, 1, sides=12, axis="x")
    FM._skinned(FM.EXTRA_PREFIX + "Fardo", m.v, m.f, [{"root": 1.0}] * len(m.v), rig,
                [FM._material("Morador_fardo", (0.50, 0.40, 0.25)), FM._material("Morador_corda", (0.15, 0.075, 0.03))], m.mi)


FM._extras = _extras


def pe_direito_no_chao(rig, peso):
    """Em pé, o pé de trás assenta inteiro: mesma altura do esquerdo e rotação de repouso."""
    pernas = P.capture_legs(rig)
    plano = rig.data.bones["foot_r"].matrix_local.to_quaternion()
    pernas["r"]["foot_rot"] = pernas["r"]["foot_rot"].slerp(plano, peso)
    dz = rig.data.bones["foot_r"].head_local.z - pernas["r"]["ankle"].z
    P.solve_legs(rig, pernas, {"r": (0.0, -0.07 * peso, dz * peso)})
    dedo = rig.pose.bones["ball_r"]
    dedo.rotation_quaternion = dedo.rotation_quaternion.slerp(rig.data.bones["ball_r"].matrix_local.to_quaternion().__class__(), peso)
    P.update()


def braco(rig, lado, alvo, peso):
    """IK de dois ossos; cotovelo para baixo e para fora."""
    pb = rig.pose.bones
    ombro, cot, mao = (pb[n + lado].head.copy() for n in ("upperarm_", "lowerarm_", "hand_"))
    alvo = mao.lerp(Vector(alvo), peso)
    l1, l2 = (cot - ombro).length, (mao - cot).length
    vao = alvo - ombro
    FALTA.append(max(0.0, vao.length - (l1 + l2)))
    d = min(vao.length, (l1 + l2) * 0.995)
    eixo = vao.normalized()
    sinal = 1 if lado == "l" else -1
    polo = Vector((0.45 * sinal, 0.35, -1.0)).lerp((cot - ombro).normalized(), 1 - peso)
    polo = (polo - eixo * polo.dot(eixo)).normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    P.aim(rig, "upperarm_" + lado, cot, ombro + eixo * a + polo * math.sqrt(max(l1 * l1 - a * a, 0)))
    P.aim(rig, "lowerarm_" + lado, pb["hand_" + lado].head.copy(), ombro + eixo * d)


def pose(cena, rig, clipe, u, d):
    R.face(rig, d)
    RP.pose_clip(cena, rig, clipe, u, None)
    a = clipe["alvos"]
    if not clipe["loop"]:       # calcanhar no chão nas pontas do movimento, levantado só no agachamento
        pe = max(0.0, 1.0 - min(u, len(a) - 1 - u) / 1.1)
        if pe > 0.01:
            pe_direito_no_chao(rig, pe)
    i = min(int(u), len(a) - 1)
    j, f = min(i + 1, len(a) - 1), u - int(u)
    f = RP.ease(clipe["keys"][i].get("ease", "io"), f)
    y, z, peso = (a[i][k] + (a[j][k] - a[i][k]) * f for k in range(3))
    if clipe["loop"]:       # a carga acompanha o sobe e desce do tronco
        z += (rig.pose.bones["pelvis"].head.z - rig.data.bones["pelvis"].head_local.z) * 0.8
    for lado, s in (("l", 1), ("r", -1)):
        if peso > 0.01:
            braco(rig, lado, (s * MEIA, -y, z), peso)
    P.update()
    m = rig.matrix_world
    return m @ ((rig.pose.bones["hand_l"].head + rig.pose.bones["hand_r"].head) / 2)


def tela(cena, p):
    c = world_to_camera_view(cena, cena.camera, p)
    return [round(c.x * R.TILE[0] - R.PIVOT[0], 1), round((1 - c.y) * R.TILE[1] - R.PIVOT[1], 1)]


def caixas(cena, rig, fardo=False):
    """Carga de exemplo vista das 8 direções, com o ponto das mãos no pivô (só para o GIF)."""
    if fardo:
        me = bpy.data.objects[FM.EXTRA_PREFIX + "Fardo"].data
        return _vistas(cena, rig, bpy.data.objects.new("FardoExemplo", me))
    x, y, z = (c / 2 for c in CAIXA)
    v = [(sx * x, sy * y, sz * z + z - PEGA) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    me = bpy.data.meshes.new("CaixaExemplo")
    me.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    me.materials.append(bpy.data.objects[FM.EXTRA_PREFIX + "Carga"].data.materials[0])
    return _vistas(cena, rig, bpy.data.objects.new("CaixaExemplo", me))


def _vistas(cena, rig, ob):
    cena.collection.objects.link(ob)
    ob.scale = rig.scale
    antes = {o: o.hide_render for o in bpy.data.objects if o.type == "MESH"}
    for o in antes:
        o.hide_render = o is not ob
    out = []
    for d in range(8):
        ob.rotation_euler = (0, 0, math.radians((2 - d) * 45))
        out.append(R.pixel_pass(R.render_rgba(cena, RP.SCRATCH)))
    for o, h in antes.items():
        o.hide_render = h
    ob.hide_render = True
    return out


def compor(fig, caixa, pt, frente):
    """Figura e caixa no mesmo quadro, com a caixa deslocada até o ponto entre as mãos."""
    cx = np.roll(caixa, (round(pt[1]), round(pt[0])), (0, 1))
    a, b = (cx, fig) if frente else (fig, cx)
    return np.where(a[..., 3:4] > 0, a, b)


def testar(cena, rig, caixa):
    linhas = []
    for nome, us in (("carga_andar", (0.0, 0.25, 0.5, 0.75)), ("carga_pegar", (0.0, 0.6, 2.0, 3.35, 4.55, 5.0)), ("carga_colocar", (3.0, 4.3, 5.0))):
        for d in (0, 1, 2, 6):
            for u in us if d < 2 else us[1:3]:
                FALTA.clear()
                p = pose(cena, rig, CLIPES[nome], u, d)
                if d == 0:
                    o, m = rig.pose.bones["upperarm_l"].head, rig.pose.bones["hand_l"].head
                    print("POSE", nome, u, "ombro", [round(c, 2) for c in o], "dir", [round(c, 2) for c in rig.pose.bones["upperarm_r"].head], "quadril", [round(c, 2) for n in ("thigh_l", "thigh_r", "foot_l", "foot_r") for c in rig.pose.bones[n].head[1:]], "mao", [round(c, 2) for c in m], "falta", round(max(FALTA, default=0), 3))
                solta = nome == "carga_colocar"
                q = RP.render_layers(cena, d) if solta else compor(RP.render_layers(cena, d), caixa[d], tela(cena, p), d in (1, 2, 3))
                linhas.append(q[86:154, 74:150])
    while len(linhas) % 9:
        linhas.append(np.zeros_like(linhas[0]))
    f = RP.comp(np.concatenate([np.concatenate(linhas[i:i + 9], 1) for i in range(0, len(linhas), 9)], 0))
    R.save_png(f.repeat(3, 0).repeat(3, 1), R.ROOT / "tmp/carga_teste.png")
    print("TESTE ok")


def gerar(quem, teste):
    t0 = time.time()
    cena, rig = RP.setup(quem)
    if teste:
        caixa = caixas(cena, rig, quem == "carregador")
        return testar(cena, rig, caixa)
    caixa = caixas(cena, rig)
    if quem == "carregador":        # o fardo fica em arquivo próprio: o JSON da figura não muda de formato
        fd = caixas(cena, rig, True)
        ret, pecas, x = {}, np.zeros((64, 8 * 64, 4), np.float32), 0
        for d in range(8):
            rx, ry, w, h = R.used_rect(fd[d])
            pecas[:h, x:x + w] = fd[d][ry:ry + h, rx:rx + w]
            ret[str(d)] = [x, 0, w, h, rx - R.PIVOT[0], ry - R.PIVOT[1]]
            x += 64
        R.save_png(pecas, OUT / "exemplo_fardo.png")
        (OUT / "exemplo_fardo.json").write_text(json.dumps(ret), encoding="utf-8")
    cels, man = [], {"versao": "carga_v1", "tipo": quem, "fps": 24, "tile": list(R.TILE), "pivo": list(R.PIVOT),
                     "direcoes": "0 direita, 1 baixo-direita, 2 baixo, 3 baixo-esquerda, 4 esquerda, 5 cima-esquerda, 6 cima, 7 cima-direita",
                     "leia": "carga[direcao][quadro] = [x, y] do ponto entre as mãos, em px a partir do pivô (pés). `carga_na_frente[direcao]`: "
                             "desenhar a carga depois (true) ou antes (false) da figura. `quadro_contato`: em pegar, primeiro quadro em que a "
                             "carga segue as mãos (antes dele fica parada em carga_no_chao); em colocar, primeiro quadro em que ela fica parada "
                             "em carga_no_chao. `chao` é o ponto do piso embaixo da carga: a base da arte vai nele.",
                     "passo_px_por_ciclo": PASSO_TELA, "caixa_exemplo_m": CAIXA, "clipes": {}}
    pes = 0.0
    for nome, cl in CLIPES.items():
        info = {"loop": cl["loop"], "ticks": [f[1] for f in cl["frames"]], "direcoes": {}, "carga": {}, "carga_na_frente": {}}
        info["duracao"] = round(sum(info["ticks"]) / 24, 4)
        qc = next((i for i, f in enumerate(cl["frames"]) if len(f) > 2), None)
        if qc is not None:
            info.update(quadro_contato=qc, tempo_contato=round(sum(info["ticks"][:qc]) / 24, 4), carga_no_chao={}, chao={})
        for d in range(8):
            rets, pts = [], []
            for i, fr in enumerate(cl["frames"]):
                p = pose(cena, rig, cl, fr[0], d)
                pts.append(tela(cena, p))
                if i == qc:
                    info["carga_no_chao"][str(d)] = pts[-1]
                    info["chao"][str(d)] = tela(cena, Vector((p.x, p.y, 0)))
                if cl["loop"] and d == 0:      # confere que os tornozelos são os do andar atual
                    novo = [rig.pose.bones["foot_" + s].head.copy() for s in "lr"]
                    RP.pose_clip(cena, rig, RP.CLIPS["walk"], fr[0], None)
                    pes = max([pes] + [(rig.pose.bones["foot_" + s].head - n).length for s, n in zip("lr", novo)])
                    pose(cena, rig, cl, fr[0], d)
                px = RP.render_layers(cena, d)
                x, y, w, h = R.used_rect(px)
                if min(x, y) <= 0 or x + w >= R.TILE[0] or y + h >= R.TILE[1]:
                    raise RuntimeError(f"quadro encostado na borda {nome} {d} {i}")
                cels.append(px[y:y + h, x:x + w])
                rets.append([len(cels) - 1, x, y, w, h])
            info["direcoes"][str(d)], info["carga"][str(d)] = rets, pts
            info["carga_na_frente"][str(d)] = d in (1, 2, 3)
        man["clipes"][nome] = info
        print("CLIPE", quem, nome, f"{time.time() - t0:.0f}s falta do braço {max(FALTA):.3f} m", flush=True)
    for d in range(8):
        x, y, w, h = R.used_rect(caixa[d])
        cels.append(caixa[d][y:y + h, x:x + w])
        man.setdefault("caixa_exemplo", {})[str(d)] = [len(cels) - 1, x, y, w, h]
    larg, cur, fila, lug = 1024, [1, 1], 0, []
    for c in cels:
        h, w = c.shape[:2]
        if cur[0] + w + 1 > larg:
            cur, fila = [1, cur[1] + fila + 1], 0
        lug.append(tuple(cur))
        cur[0] += w + 1
        fila = max(fila, h)
    atlas = np.zeros((cur[1] + fila + 1, larg, 4), np.float32)
    for c, (x, y) in zip(cels, lug):
        atlas[y:y + c.shape[0], x:x + c.shape[1]] = c
    ret = lambda r: [lug[r[0]][0], lug[r[0]][1], r[3], r[4], r[1] - R.PIVOT[0], r[2] - R.PIVOT[1]]
    for info in man["clipes"].values():
        info["direcoes"] = {d: [ret(r) for r in rs] for d, rs in info["direcoes"].items()}
    man["caixa_exemplo"] = {d: ret(r) for d, r in man["caixa_exemplo"].items()}
    OUT.mkdir(parents=True, exist_ok=True)
    R.save_png(atlas, OUT / f"{quem}_carga.png")
    (OUT / f"{quem}_carga.json").write_text(json.dumps(man, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"CARGA ok {quem} {len(cels)} quadros {atlas.shape[1]}x{atlas.shape[0]} tornozelos diferem {pes:.4f} m do andar atual, {time.time() - t0:.0f}s")


if __name__ == "__main__":
    for q in [a for a in sys.argv[sys.argv.index("--") + 1:] if not a.startswith("--")]:
        gerar(q, "--teste" in sys.argv)
