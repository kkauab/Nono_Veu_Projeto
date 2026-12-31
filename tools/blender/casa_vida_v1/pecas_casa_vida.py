"""Peças 3D+2D dos enigmas da Casa da Vida (entrega 2): espelhos, pano, Olho, frestas, estantes que
correm, trilhos, placas e alavanca; e da entrega 4: nomes, marcos, registro e nicho. Desenho em docs/CASA_DA_VIDA.md; modo de usar no LEIAME.md ao lado.

Mesmos materiais, câmera, luz, contorno e grão das peças dos bairros (objetos_3d/textura.py), só importados.
Aqui tudo é medido no mapa do jogo: `a` = tiles no eixo x (desce para a direita na tela), `b` = tiles no
eixo y (desce para a esquerda), e a altura em metros (PX = 1 px de altura). O pivô é o centro da base.

Uso: blender --background --factory-startup --python pecas_casa_vida.py -- [--saida=PASTA] [--montar] [nomes]
Sem nomes, gera todas. `--montar` recorta o que tem render para assets/world/casa_vida_v1/ e escreve pecas.json.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "objetos_3d"))
import bairros as B  # noqa: E402

M, T, P = B.M, B.T, B.P
tube = B.tube
ASSETS = M.ROOT / "assets/world/casa_vida_v1"

PX = 1 / 24.61                       # m de altura por pixel da tela
U = 32 * PX * math.cos(M.ELEVATION) / math.cos(math.radians(45))   # m por tile (64 × 32 px)
R_ = Vector((1, -1, 0)).normalized()     # direita da tela
F_ = Vector((-1, -1, 0)).normalized()    # para a câmera
Z_ = Vector((0, 0, 1))
CANVAS = ((320, 256), (160, 176))


# ---------------------------------------------------------------- materiais

LUZ = {"luz_sol": (0.96, 0.98, 0.95), "luz_meia": (0.62, 0.70, 0.72)}


def mats():
    m = B.arq_mats()
    m.update({
        "cedro": T.liso("cedro_vida_v1", (0.25, 0.13, 0.06), 0.8, 3.0),
        "cedro_y": T.madeira("cedro_vida_y_v1", (0.27, 0.14, 0.065), along="y", across="x", plank=0.26, length=1.7, gap=0.07, ground=False),
        "cedro_x": T.madeira("cedro_vida_x_v1", (0.27, 0.14, 0.065), along="x", across="y", plank=0.26, length=1.7, gap=0.07, ground=False),
        "cedro_claro": T.liso("cedro_vida_claro_v1", (0.44, 0.26, 0.12), 0.85, 3.0),
        "pedra": T.liso("calcario_vida_v1", (0.56, 0.50, 0.38), 0.86, 3.0),
        "pedra_escura": T.liso("calcario_vida_esc_v1", (0.36, 0.31, 0.23), 0.85, 3.0),
        "azul": T.liso("azul_vida_v1", (0.045, 0.19, 0.40), 0.78, 3.0),
        "azul_fundo": T.liso("azul_vida_fundo_v1", (0.025, 0.075, 0.17), 0.8, 3.0),
        "ouro": T.liso("ouro_velho_vida_v1", (0.72, 0.50, 0.17), 0.8, 3.0),
        "ouro_claro": T.liso("ouro_claro_vida_v1", (0.98, 0.84, 0.50), 0.9, 3.0),
        "bronze": T.liso("bronze_vida_v1", (0.52, 0.31, 0.11), 0.85, 2.0),
        "escuro": T.liso("bronze_vida_escuro_v1", (0.10, 0.065, 0.04), 0.8, 3.0),
        "polido": T.liso("bronze_polido_vida_v1", (0.80, 0.56, 0.27), 0.86, 1.6),
        "marfim": T.liso("marfim_vida_v1", (0.92, 0.88, 0.74), 0.95, 2.0),
        "rolo": T.liso("rolo_vida_v1", (0.72, 0.62, 0.42), 0.85, 4.0),
        "rolo_velho": T.liso("rolo_velho_vida_v1", (0.52, 0.40, 0.23), 0.85, 4.0),
        "vermelho": T.liso("ocre_vermelho_vida_v1", (0.50, 0.12, 0.05), 0.85, 3.0),
        "linho": T.liso("linho_vida_v1", (0.74, 0.68, 0.54), 0.9, 2.0),
    })
    for name, cor in LUZ.items():
        m[name] = T.liso(name + "_vida", cor, 1.0)
    return m


def toon_com_luz(original):
    """O toon comum escurece tudo pela face; o que é luz (luz_*) sai com a cor cheia."""
    def wrapper(*args, **kw):
        result = original(*args, **kw)
        for name, cor in LUZ.items():
            mat = bpy.data.materials.get(name + "_vida")
            for node in (mat.node_tree.nodes if mat else []):
                if node.type == "EMISSION":
                    for link in list(node.inputs["Color"].links):
                        mat.node_tree.links.remove(link)
                    node.inputs["Color"].default_value = (*cor, 1)
        return result
    return wrapper


# ---------------------------------------------------------------- formas no mapa

def pt(a, b, z=0.0):
    """Ponto do mapa (tiles a partir do pivô) → mundo do Blender."""
    return Vector((-b * U, -a * U, z))


def bloco(sa, sb, h, a, b, z0, mat, name):
    """Caixa alinhada ao mapa: sa × sb tiles, h metros, com o pé em z0."""
    return B.box((sb * U, sa * U, h), pt(a, b, z0 + h / 2), mat, name)


def cil(eixo, raio, comp, centro, mat, name, seg=14):
    """Cilindro com o eixo numa direção qualquer, centrado em `centro`."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=raio, radius2=raio, depth=comp)
    bm.transform(Matrix.Translation(centro) @ Vector(eixo).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return P.obj_from_bm(bm, name, mat)


def chapa(contorno, base, z0, z1, mat, name):
    """Chapa recortada: contorno em metros no plano (t, u) de `base` = (origem, t, u, n), de z0 a z1 em n."""
    o, t, u, n = base
    bm = bmesh.new()
    tras = [bm.verts.new(o + t * x + u * y + n * z0) for x, y in contorno]
    frente = [bm.verts.new(o + t * x + u * y + n * z1) for x, y in contorno]
    bm.faces.new(tras[::-1])
    bm.faces.new(frente)
    k = len(contorno)
    for i in range(k):
        bm.faces.new((tras[i], tras[(i + 1) % k], frente[(i + 1) % k], frente[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return P.obj_from_bm(bm, name, mat)


def oval(rx, ry, cx=0.0, cy=0.0, seg=24):
    return [(cx + math.cos(k * math.tau / seg) * rx, cy + math.sin(k * math.tau / seg) * ry) for k in range(seg)]


def ret(w, h, cx=0.0, cy=0.0):
    return [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2), (cx + w / 2, cy + h / 2), (cx - w / 2, cy + h / 2)]


def arco(pontos, larg):
    """Fita ao longo de uma linha: contorno para `chapa`. `larg` fixa ou função de 0 a 1."""
    lados = ([], [])
    for i, p in enumerate(pontos):
        d = (Vector(pontos[min(i + 1, len(pontos) - 1)]) - Vector(pontos[max(i - 1, 0)])).normalized()
        w = (larg(i / (len(pontos) - 1)) if callable(larg) else larg) / 2
        lados[0].append((p[0] - d.y * w, p[1] + d.x * w))
        lados[1].append((p[0] + d.y * w, p[1] - d.x * w))
    return lados[0] + lados[1][::-1]


def de_frente(origem, inclina=0.0):
    """Plano de frente para a câmera, deitado `inclina` graus para trás."""
    s, c = math.sin(math.radians(inclina)), math.cos(math.radians(inclina))
    return origem, R_, Z_ * c - F_ * s, F_ * c + Z_ * s


# ---------------------------------------------------------------- espelhos

LEAN = 32          # graus que o disco deita para trás: é o que mostra a face quando ele fica de quina
DISCO_Z = 1.14     # altura do centro do disco (28 px): é por ali que o feixe passa


def espelho(giro):
    """Disco de bronze polido num pé de papiro, sobre prato que gira em base redonda de pedra. `giro` 0 = `/`
    (de frente), 90 = `\\` (de quina). O rumo do espelho está gravado em marfim no prato, de borda a borda."""
    m = mats()
    f = math.radians(giro)
    normal = F_ * math.cos(f) - R_ * math.sin(f)
    ao_longo = R_ * math.cos(f) + F_ * math.sin(f)
    M.cylinder(0.60, 0.13, 0.0, m["pedra"], 28, name="base")
    M.cylinder(0.53, 0.04, 0.13, m["azul"], 28, name="aro_azul")
    M.cylinder(0.47, 0.06, 0.15, m["bronze"], 28, name="prato")
    chao = (Vector((0, 0, 0.21)), ao_longo, normal, Z_)
    chapa(ret(0.92, 0.24), chao, 0.0, 0.008, m["escuro"], "sulco")
    chapa(ret(0.88, 0.12), chao, 0.0, 0.016, m["marfim"], "rumo")
    # Pé: haste e umbela de papiro, que seguram o disco por baixo.
    M.cylinder(0.11, 0.07, 0.21, m["ouro"], 12, name="anel_pe")
    M.cylinder(0.06, 0.32, 0.21, m["azul"], 10, name="haste")
    M.frustum(0.07, 0.17, 0.13, 0.50, m["ouro"], 12, "umbela")
    s, c = math.sin(math.radians(LEAN)), math.cos(math.radians(LEAN))
    plano = (Vector((0, 0, DISCO_Z)), ao_longo, Z_ * c - normal * s, normal * c + Z_ * s)
    chapa(oval(0.56, 0.56), plano, -0.06, 0.06, m["ouro_claro"], "moldura")
    for lado in (-1, 1):
        def camada(i):
            return sorted((lado * (0.06 + 0.012 * i), lado * (0.072 + 0.012 * i)))
        chapa(oval(0.465, 0.465), plano, *camada(0), m["escuro"], "filete")
        chapa(oval(0.42, 0.42), plano, *camada(1), m["polido"], "face")
        e, g = Vector((math.cos(0.9), math.sin(0.9))), Vector((-math.sin(0.9), math.cos(0.9)))
        for x, comp, larg in ((-0.11, 0.56, 0.095), (0.07, 0.40, 0.05)):
            cantos = [Vector((x, -x * 0.6)) + e * (i * comp / 2) + g * (j * larg / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            chapa([(v.x, v.y) for v in cantos], plano, *camada(2), m["marfim"], "brilho")
    return (0.0, 0.0)


def tecido(perfil, mat, name, gomos=9, fundo=0.07, seg=72, at=(0.0, 0.0), fase=0.0, irregular=0.0):
    """Pano em volta de um eixo, com pregas: perfil de cima para baixo [(raio, z, quanto de prega)]."""
    bm = bmesh.new()
    aneis = []
    for raio, z, prega in perfil:
        anel = []
        for k in range(seg):
            a = math.tau * k / seg
            r = raio * (1 + prega * fundo * math.cos(gomos * a + fase + z * 0.8) + irregular * math.sin(3 * a + fase) + irregular * 0.6 * math.cos(5 * a))
            anel.append(bm.verts.new((at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, z)))
        aneis.append(anel)
    for c0, c1 in zip(aneis, aneis[1:]):
        for k in range(seg):
            bm.faces.new((c0[k], c1[k], c1[(k + 1) % seg], c0[(k + 1) % seg]))
    bm.faces.new(aneis[0])
    bm.faces.new(aneis[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return P.obj_from_bm(bm, name, mat)


def pano():
    """Pano de linho que cobre o espelho inteiro, nas duas posições: bojo do disco, amarra vermelha e saia
    com barra azul. A base de pedra continua à vista. Desenhe por cima do espelho, no mesmo ponto."""
    m = mats()
    tecido([(0.10, 1.80, 0.2), (0.30, 1.76, 0.6), (0.50, 1.61, 1.0), (0.58, 1.38, 1.3), (0.59, 1.08, 1.7),
            (0.55, 0.84, 1.9), (0.49, 0.66, 1.8), (0.46, 0.60, 1.4)], m["linho"], "bojo", 8)
    tecido([(0.48, 0.63, 0.8), (0.48, 0.55, 0.8)], m["vermelho"], "amarra", 8)
    tecido([(0.46, 0.57, 1.4), (0.51, 0.40, 1.9), (0.53, 0.27, 2.0)], m["linho"], "saia", 8)
    tecido([(0.54, 0.28, 2.0), (0.55, 0.20, 2.0)], m["azul"], "barra", 8)
    tecido([(0.55, 0.21, 2.0), (0.555, 0.15, 2.0)], m["linho"], "beira", 8)
    no = F_ * 0.53 + Z_ * 0.59
    cil(F_, 0.085, 0.10, no, m["vermelho"], "no", 8)
    for lado in (-1, 1):
        tube("ponta", [no + F_ * 0.05, no + F_ * 0.10 + R_ * lado * 0.09 - Z_ * 0.12, no + F_ * 0.12 + R_ * lado * 0.13 - Z_ * 0.27], 0.03, m["vermelho"], 5)
    return (0.0, 0.0)


def pano_caido():
    """O mesmo pano, cortado, amontoado no chão à frente da base do espelho."""
    m = mats()
    c = F_ * 0.92 - R_ * 0.30
    for dx, dy, r, h, fase in ((0.0, 0.0, 0.40, 0.17, 0.0), (0.30, 0.05, 0.27, 0.12, 1.3), (-0.26, 0.10, 0.25, 0.20, 2.1)):
        at = c + R_ * dx + F_ * dy
        tecido([(r * 0.25, h, 1), (r * 0.62, h * 0.8, 2.5), (r * 0.88, h * 0.35, 3), (r, 0.0, 3)], m["linho"], "monte", 7, 0.06, 56,
               (at.x, at.y), fase, 0.08)
    tube("barra", [c + R_ * x + F_ * y + Z_ * 0.05 for x, y in ((-0.52, 0.10), (-0.30, 0.34), (0.02, 0.42), (0.34, 0.32), (0.56, 0.12))], 0.045, m["azul"], 5)
    tube("corda", [c + R_ * x + F_ * y + Z_ * 0.03 for x, y in ((0.42, 0.10), (0.62, 0.20), (0.74, 0.08), (0.66, -0.04))], 0.035, m["vermelho"], 5)
    return (0.0, 0.0)


# ---------------------------------------------------------------- Olho de Thoth

def amendoa(w, h, seg=12):
    """Contorno de olho: dois arcos que se encontram nas pontas."""
    cima = [(-w / 2 + w * k / seg, h * 0.58 * math.sin(math.pi * k / seg) ** 0.8 if 0 < k < seg else 0.0) for k in range(seg + 1)]
    baixo = [(w / 2 - w * k / seg, -h * 0.42 * math.sin(math.pi * k / seg) ** 0.8) for k in range(1, seg)]
    return (cima + baixo)[::-1]


def olho(aceso):
    """Olho de Thoth recortado em bronze, com sobrancelha, lágrima e voluta, no pedestal de pedra com a faixa
    azul. Dormindo: pálpebra baixa, azul-escura. Aceso: olho aberto, branco de sol."""
    m = mats()
    bloco(0.46, 0.46, 0.10, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.38, 0.38, 0.40, 0, 0, 0.10, m["pedra"], "pedestal")
    bloco(0.40, 0.40, 0.07, 0, 0, 0.36, m["azul"], "faixa")
    bloco(0.45, 0.45, 0.08, 0, 0, 0.50, m["pedra"], "cornija")
    metal = m["ouro"] if aceso else m["bronze"]
    base = de_frente(Vector((0, 0, 1.12)), 12)
    e = 0.05
    # Lágrima e voluta: são elas que assentam o olho no pedestal.
    chapa(ret(0.15, 0.40, -0.12, -0.36), base, -e, e, metal, "lagrima")
    chapa(arco([(0.10, -0.18), (0.20, -0.32), (0.36, -0.42), (0.52, -0.40), (0.57, -0.29), (0.48, -0.24)], 0.10), base, -e, e, metal, "voluta")
    chapa(arco([(-0.62, 0.30), (-0.40, 0.44), (-0.08, 0.50), (0.28, 0.45), (0.66, 0.28)], lambda t: 0.13 - 0.05 * t), base, -e, e, metal, "sobrancelha")
    chapa(amendoa(1.30, 0.66), base, -e, e, m["ouro_claro"] if aceso else metal, "contorno")
    chapa(amendoa(1.10, 0.48), base, e, e + 0.012, m["escuro"], "vao")
    if aceso:
        chapa(amendoa(1.02, 0.42), base, e + 0.012, e + 0.024, m["luz_sol"], "branco")
        chapa(oval(0.15, 0.17, 0.0, 0.03), base, e + 0.024, e + 0.036, m["azul_fundo"], "iris")
        chapa(oval(0.06, 0.06, -0.04, 0.07, 8), base, e + 0.036, e + 0.05, m["luz_sol"], "ponto")
    else:
        chapa(amendoa(1.04, 0.44), base, e + 0.012, e + 0.024, m["azul_fundo"], "palpebra")
        chapa(arco([(-0.48, 0.0), (-0.25, -0.10), (0.0, -0.13), (0.25, -0.10), (0.48, 0.0)], 0.07), base, e + 0.024, e + 0.036, m["ouro"], "cilios")
    return (0.0, 0.0)


# ---------------------------------------------------------------- frestas

def fresta(eixo):
    """Vão de sol na parede do fundo, com o pivô no centro do tile de parede. A moldura desce até o chão e
    sobe mais que as janelas da ala; o corte claro fica na altura dos espelhos. `eixo` a = leste, b = sul."""
    m = mats()

    def peca(ao_longo, fundo, h, meio, frente, z0, mat, name):
        """frente = quanto sai da parede, que fica a meio tile do pivô (tudo em tiles)."""
        if eixo == "a":
            return bloco(fundo, ao_longo, h, 0.5 + frente - fundo / 2, meio, z0, m[mat], name)
        return bloco(ao_longo, fundo, h, meio, 0.5 + frente - fundo / 2, z0, m[mat], name)

    peca(0.84, 0.14, 0.14, 0, 0.14, 0.0, "pedra_escura", "soleira")
    peca(0.72, 0.08, 0.44, 0, 0.08, 0.14, "pedra", "peito")
    peca(0.74, 0.10, 0.10, 0, 0.10, 0.56, "azul", "faixa")
    for lado in (-1, 1):
        peca(0.21, 0.08, 1.12, lado * 0.255, 0.08, 0.66, "pedra", "ombreira")
        peca(0.05, 0.012, 1.12, lado * 0.17, 0.092, 0.66, "ouro", "filete")
    peca(0.72, 0.08, 0.26, 0, 0.08, 1.78, "pedra", "verga")
    peca(0.84, 0.15, 0.10, 0, 0.15, 2.04, "pedra", "cornija")
    peca(0.30, 0.01, 1.12, 0, 0.02, 0.66, "luz_meia", "ceu")
    peca(0.20, 0.012, 1.04, 0, 0.032, 0.70, "luz_sol", "sol")
    peca(0.30, 0.09, 0.03, 0, 0.10, 0.66, "marfim", "peitoril")
    centro = pt(0.67, 0, 2.02) if eixo == "a" else pt(0, 0.67, 2.02)
    para_fora = pt(1, 0) if eixo == "a" else pt(0, 1)
    cil(para_fora, 0.17, 0.06, centro, m["vermelho"], "aro_sol", 16)
    cil(para_fora, 0.115, 0.09, centro, m["ouro_claro"], "sol_verga", 14)
    return (0.0, 0.0)


# ---------------------------------------------------------------- estantes que correm

LARG = 0.74        # largura da estante, em tiles: sobra piso e trilho dos lados
TOPO = 28 * PX     # altura acima do chão
RODA = 0.17


def estante(n, eixo):
    """Estante baixa sobre rodas de bronze, comprida em x (`h`) ou em y (`v`), com `n` tiles. O que a separa
    das prateleiras fixas: rodas à mostra, faixa azul, cantoneiras e disco de bronze, rolos em pilha."""
    m = mats()
    comp = n - 0.10 if n > 1 else 0.84
    larg = LARG if n > 1 else 0.84

    def peca(sl, sw, h, l, w, z0, mat, name):
        """l = ao longo do trilho; w = de través."""
        return bloco(sl, sw, h, l, w, z0, m[mat], name) if eixo == "h" else bloco(sw, sl, h, w, l, z0, m[mat], name)

    def ponto(l, w, z):
        return pt(l, w, z) if eixo == "h" else pt(w, l, z)

    ao_longo, atraves = ponto(1, 0, 0).normalized(), ponto(0, 1, 0).normalized()
    z0, faixa = 0.17, 0.17
    base, teto = z0 + faixa, TOPO - 0.11
    vao_h = teto - base
    peca(comp - 0.16, larg - 0.20, z0, 0, 0, 0.0, "hole", "vazio")
    peca(comp, larg, faixa, 0, 0, z0, "azul", "faixa_azul")
    peca(comp + 0.012, larg + 0.012, 0.035, 0, 0, base - 0.035, "ouro", "filete")
    peca(comp - 0.04, larg - 0.04, vao_h, 0, 0, base, "hole", "miolo")
    peca(comp + 0.02, larg + 0.02, 0.11, 0, 0, teto, "cedro_y" if eixo == "h" else "cedro_x", "tampo")
    for lado in (-1, 1):
        peca(comp - 0.06, 0.07, 0.008, 0, lado * (larg / 2 - 0.09), TOPO, "azul", "borda")
        peca(0.07, larg - 0.11, 0.008, lado * (comp / 2 - 0.09), 0, TOPO, "azul", "borda")
    vaos = 2 * n
    passo = comp / vaos
    for k in range(vaos + 1):
        canto = k in (0, vaos)
        l = -comp / 2 + k * passo + (0.045 if k == 0 else (-0.045 if k == vaos else 0))
        peca(0.09 if canto else 0.05, 0.05, vao_h, l, larg / 2 - 0.02, base, "bronze" if canto else "cedro", "montante")

    def pilha(l, w, para_fora, de_lado, semente):
        """Rolos empilhados num nicho, com a ponta para fora."""
        rnd = np.random.default_rng(semente)
        r = 0.12
        cheio = int(passo * U / (2.05 * r))
        for linha in range(2):
            cabem = cheio - linha * int(rnd.random() < 0.6)
            for j in range(cabem):
                centro = ponto(l, w, 0) + de_lado * ((j - (cabem - 1) / 2) * r * 2.05) + Z_ * (base + r + linha * r * 1.9)
                cil(para_fora, r * 0.97, 0.10, centro, m["rolo" if (j + linha) % 2 else "rolo_velho"], "rolo", 10)
                selo = rnd.random()
                if selo < 0.3:
                    cil(para_fora, r * 0.5, 0.115, centro, m["vermelho" if selo < 0.18 else "azul"], "ponta_rolo", 6)

    semente = 11 * n + (40 if eixo == "v" else 0)
    for k in range(vaos):
        pilha(-comp / 2 + (k + 0.5) * passo, larg / 2 - 0.03, atraves, ao_longo, semente + k)
    # Cabeceira: cedro com o disco de bronze onde se empurra; na de um tile, rolos dos dois lados.
    for lado in (-1, 1):
        peca(0.05, 0.09, vao_h, comp / 2 - 0.02, lado * (larg / 2 - 0.045), base, "bronze", "cantoneira")
    if n > 1:
        peca(0.04, larg - 0.02, vao_h, comp / 2 - 0.02, 0, base, "cedro", "cabeceira")
        meio = ponto(comp / 2 + 0.01, 0, (base + teto) / 2)
        cil(ao_longo, 0.19, 0.05, meio, m["ouro"], "disco", 16)
        cil(ao_longo, 0.11, 0.07, meio, m["azul"], "disco_azul", 12)
    else:
        peca(0.05, 0.05, vao_h, comp / 2 - 0.02, 0, base, "cedro", "montante")
        for k in (-1, 1):
            pilha(comp / 2 - 0.03, k * passo / 2, ao_longo, atraves, semente + 70 + k)
    # Rodas de bronze, de fora do corpo, encostadas no chão.
    lugares = [-comp / 2 + 0.2 + k * (comp - 0.4) / n for k in range(n + 1)]
    for l in lugares:
        cil(atraves, RODA, 0.08, ponto(l, larg / 2 + 0.02, RODA), m["ouro"], "roda", 14)
        cil(atraves, 0.045, 0.11, ponto(l, larg / 2 + 0.02, RODA), m["escuro"], "eixo", 8)
        if n == 1:
            cil(ao_longo, RODA, 0.08, ponto(comp / 2 + 0.02, l, RODA), m["ouro"], "roda", 14)
            cil(ao_longo, 0.045, 0.11, ponto(comp / 2 + 0.02, l, RODA), m["escuro"], "eixo", 8)
    return (0.0, 0.0)


# ---------------------------------------------------------------- trilhos

BITOLA = 0.20      # distância de cada fio de bronze ao meio do tile


def trilho(eixo, fim=0):
    """Dois fios de bronze rentes ao chão, com uma travessa de cedro na emenda dos tiles. São três tiles; o
    recorte (`montar`) fica com o do meio, que emenda com o vizinho sem falha e cruza com o outro eixo.
    `fim` -1 ou 1: o trilho acaba neste tile, no lado de menor ou de maior coordenada, com um batente."""
    m = mats()

    def peca(sl, sw, h, l, w, z0, mat, name):
        return bloco(sl, sw, h, l, w, z0, m[mat], name) if eixo == "h" else bloco(sw, sl, h, w, l, z0, m[mat], name)

    ini, ate = (-0.44 if fim < 0 else -1.5), (0.44 if fim > 0 else 1.5)
    for l in (-1.5, -0.5, 0.5, 1.5):
        if ini <= l <= ate:
            peca(0.10, 0.62, 0.012, l, 0, 0.0, "cedro_claro", "travessa")
    for lado in (-1, 1):
        peca(ate - ini, 0.085, 0.03, (ini + ate) / 2, lado * BITOLA, 0.0, "bronze", "fio")
        peca(ate - ini, 0.035, 0.012, (ini + ate) / 2, lado * BITOLA, 0.03, "ouro", "gume")
    if fim:
        peca(0.11, 0.66, 0.07, fim * 0.43, 0, 0.0, "bronze", "batente")
        peca(0.05, 0.60, 0.012, fim * 0.43, 0, 0.07, "ouro", "gume_batente")
    return (0.0, 0.0)


def trilho_ponta():
    """Fim de trilho que serve aos quatro lados: chapa lisa de bronze, cravada nos cantos."""
    m = mats()
    bloco(0.60, 0.60, 0.03, 0, 0, 0.0, m["bronze"], "chapa")
    for a in (-1, 1):
        bloco(0.60, 0.05, 0.012, 0, a * 0.275, 0.03, m["ouro"], "borda")
        bloco(0.05, 0.60, 0.012, a * 0.275, 0, 0.03, m["ouro"], "borda")
        for b in (-1, 1):
            cil(Z_, 0.07, 0.05, pt(a * 0.17, b * 0.17, 0.03), m["escuro"], "cravo", 8)
    return (0.0, 0.0)


# ---------------------------------------------------------------- placas e alavanca

def placa(qual):
    """Placa de bronze em suporte baixo, com a forma do encaixe da porta do Registro: sol redondo, rolo
    deitado, nome em pé. Deitada para trás, como num atril."""
    m = mats()
    bloco(0.44, 0.44, 0.10, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.34, 0.34, 0.22, 0, 0, 0.10, m["pedra"], "pe")
    bloco(0.36, 0.36, 0.06, 0, 0, 0.20, m["azul"], "faixa")
    bloco(0.40, 0.40, 0.06, 0, 0, 0.32, m["pedra"], "cornija")
    alto = {"luz": 0.80, "estantes": 0.70, "nomes": 0.88}[qual]
    base = de_frente(Vector((0, 0, alto)), 20)
    if qual == "luz":
        chapa(oval(0.44, 0.44), base, -0.05, 0.04, m["bronze"], "placa")
        chapa(oval(0.37, 0.37), base, 0.04, 0.05, m["escuro"], "fundo")
        for k in range(8):
            d = (math.cos(math.tau * k / 8), math.sin(math.tau * k / 8))
            chapa(arco([(d[0] * 0.17, d[1] * 0.17), (d[0] * 0.35, d[1] * 0.35)], 0.085), base, 0.05, 0.062, m["ouro_claro"], "raio")
        chapa(oval(0.20, 0.20), base, 0.05, 0.066, m["ouro_claro"], "sol")
        chapa(oval(0.115, 0.115), base, 0.066, 0.078, m["vermelho"], "miolo")
    elif qual == "estantes":
        chapa(ret(1.02, 0.62), base, -0.05, 0.04, m["bronze"], "placa")
        chapa(ret(0.90, 0.50), base, 0.04, 0.05, m["escuro"], "fundo")
        chapa(ret(0.62, 0.32), base, 0.05, 0.062, m["marfim"], "folha")
        for lado in (-1, 1):
            chapa(ret(0.10, 0.44, lado * 0.33), base, 0.05, 0.08, m["ouro"], "vara")
        chapa(ret(0.09, 0.32), base, 0.062, 0.072, m["vermelho"], "cinta")
    else:
        chapa(ret(0.64, 0.98), base, -0.05, 0.04, m["bronze"], "placa")
        chapa(ret(0.52, 0.86), base, 0.04, 0.05, m["escuro"], "fundo")
        chapa(oval(0.20, 0.36, 0, 0.03), base, 0.05, 0.062, m["ouro_claro"], "anel")
        chapa(ret(0.36, 0.06, 0, -0.35), base, 0.05, 0.062, m["ouro_claro"], "no_anel")
        chapa(oval(0.135, 0.285, 0, 0.03), base, 0.062, 0.07, m["azul"], "nome")
        for y, w in ((0.17, 0.15), (0.03, 0.09), (-0.11, 0.15)):
            chapa(ret(w, 0.065, 0, y), base, 0.07, 0.08, m["marfim"], "traco")
    return (0.0, 0.0)


def alavanca(lado):
    """Alavanca da ala: soquete de pedra com faixa azul, fenda de bronze e cabo de cedro com pomo de marfim.
    `lado` -1 deita o cabo para a esquerda da tela (a), 1 para a direita (b)."""
    m = mats()
    bloco(0.42, 0.42, 0.09, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.34, 0.34, 0.20, 0, 0, 0.09, m["pedra"], "soquete")
    bloco(0.355, 0.355, 0.055, 0, 0, 0.14, m["azul"], "faixa")
    topo = (Vector((0, 0, 0.29)), R_, F_, Z_)
    chapa(ret(0.50, 0.16), topo, 0.0, 0.012, m["bronze"], "borda")
    chapa(ret(0.42, 0.07), topo, 0.012, 0.018, m["hole"], "fenda")
    pe, pomo = Z_ * 0.27, R_ * lado * 0.46 + Z_ * 1.02
    tube("cabo", [pe, pomo], 0.055, m["cedro_claro"], 6)
    tube("luva", [pe.lerp(pomo, 0.72), pe.lerp(pomo, 0.90)], 0.075, m["ouro"], 8)
    B.elipse((0.23, 0.23, 0.23), pomo, m["marfim"], "pomo")
    return (0.0, 0.0)


PECAS = {
    "espelho_a": lambda: espelho(0), "espelho_giro_1": lambda: espelho(30), "espelho_giro_2": lambda: espelho(60), "espelho_b": lambda: espelho(90),
    "pano": pano, "pano_caido": pano_caido,
    "olho_dorme": lambda: olho(False), "olho_aceso": lambda: olho(True),
    "fresta_leste": lambda: fresta("a"), "fresta_sul": lambda: fresta("b"),
    "estante_h3": lambda: estante(3, "h"), "estante_v3": lambda: estante(3, "v"), "estante_v2": lambda: estante(2, "v"), "estante_1": lambda: estante(1, "h"),
    "trilho_h": lambda: trilho("h"), "trilho_v": lambda: trilho("v"), "trilho_ponta": trilho_ponta,
    "trilho_h_ini": lambda: trilho("h", -1), "trilho_h_fim": lambda: trilho("h", 1), "trilho_v_ini": lambda: trilho("v", -1), "trilho_v_fim": lambda: trilho("v", 1),
    "placa_luz": lambda: placa("luz"), "placa_estantes": lambda: placa("estantes"), "placa_nomes": lambda: placa("nomes"),
    "alavanca_a": lambda: alavanca(-1), "alavanca_b": lambda: alavanca(1),
}
# Quadros da mesma peça saem na mesma folha, para trocar a textura sem mexer em mais nada.
FAMILIAS = [("espelho_a", "espelho_giro_1", "espelho_giro_2", "espelho_b", "pano"), ("olho_dorme", "olho_aceso"), ("alavanca_a", "alavanca_b")]


# ================================================================ entrega 4: Nomes, Registro e Nicho

SEN, COS = math.sin(M.ELEVATION), math.cos(M.ELEVATION)
Q = PX * COS                         # m por pixel num plano de frente para a câmera
CAMERA = F_ * COS + Z_ * SEN
CIMA = Z_ * COS - F_ * SEN


def mats4():
    m = mats()
    m.update({
        "bronze_fundo": T.liso("bronze_nome_v1", (0.20, 0.105, 0.045), 0.88, 3.0),
        "marfim_liso": T.liso("marfim_nome_v1", (0.95, 0.90, 0.76), 1.0, 2.0),
        "grafite": T.liso("pedra_apagada_v1", (0.40, 0.40, 0.39), 0.95, 3.0),
        "tinta": T.liso("tinta_vida_v1", (0.09, 0.06, 0.05), 1.0, 3.0),
        "papiro": T.liso("papiro_vida_v1", (0.74, 0.63, 0.40), 0.92, 2.0),
        "papiro_sombra": T.liso("papiro_sombra_vida_v1", (0.52, 0.42, 0.24), 0.92, 2.0),
        "esteira": T.liso("esteira_vida_v1", (0.22, 0.165, 0.095), 0.86, 4.0),
        "esteira_risco": T.liso("esteira_risco_vida_v1", (0.13, 0.095, 0.055), 0.9, 4.0),
        "madeira_gasta": T.liso("madeira_gasta_vida_v1", (0.60, 0.48, 0.32), 0.78, 3.0),
        "corda": T.liso("corda_vida_v1", (0.56, 0.46, 0.28), 0.72, 7.0),
        "ferro": T.liso("cobre_martelo_vida_v1", (0.36, 0.27, 0.22), 0.8, 3.0),
        "cobre": T.liso("cobre_vida_v1", (0.60, 0.27, 0.13), 0.8, 5.0),
        "barro": T.liso("barro_vida_v1", (0.50, 0.29, 0.18), 0.84, 3.0),
        "barro_escuro": T.liso("barro_escuro_vida_v1", (0.21, 0.11, 0.07), 0.9, 3.0),
        "grao": T.liso("grao_vida_v1", (0.55, 0.43, 0.24), 0.8, 9.0),
    })
    return m


def no_ar(dx, dy, frente=0.0):
    """Ponto que cai `dx` px à direita e `dy` px acima do pivô, a `frente` metros do eixo, para a câmera."""
    return R_ * (dx * Q) + F_ * frente + Z_ * ((dy * Q + frente * SEN) / COS)


def no_plano(dx, dy, z):
    """O mesmo, para um ponto a `z` metros de altura."""
    return R_ * (dx * Q) + F_ * ((z * COS - dy * Q) / SEN) + Z_ * z


def face(x0, y0, w, h, frente, n0, n1, mat, name):
    """Chapa de w × h pixels exatos, de frente para a câmera; (x0, y0) = pixel de baixo, à esquerda."""
    base = (no_ar(0, 0, frente), R_, CIMA, CAMERA)
    return chapa([((x0 - 0.5 + i * w) * Q, (y0 - 0.5 + j * h) * Q) for i, j in ((0, 0), (1, 0), (1, 1), (0, 1))], base, n0, n1, mat, name)


def desenho(linhas, x0, y0, frente, n, cores, name):
    """Relevo pixel a pixel, a partir de linhas de texto (a primeira é a de cima)."""
    for j, linha in enumerate(linhas):
        i = 0
        while i < len(linha):
            k = i
            while k < len(linha) and linha[k] == linha[i]:
                k += 1
            if linha[i] in cores:
                face(x0 + i, y0 + len(linhas) - 1 - j, k - i, 1, frente, n, n + 0.008, cores[linha[i]], name)
            i = k


# O ofício de cada nome, gravado nos marcos do Registro. 15 × 11 pixels.
EMBLEMAS = {
    "neferu": (      # pão redondo, com três cortes
        "...............",
        "....#######....",
        "..####..#####..",
        ".####..###..##.",
        ".###..###..###.",
        "####.###..###.#",
        "#######..###..#",
        "########.######",
        "###############",
        ".#############.",
        "..............."),
    "senbi": (      # dois remos cruzados, de pá larga
        "###.........###",
        "#####.....#####",
        "#####.....#####",
        ".#####...#####.",
        "..####...####..",
        "....###.###....",
        "......###......",
        ".....#####.....",
        "....##...##....",
        "...##.....##...",
        "..##.......##.."),
    "iahmes": (      # martelo: cabeça de boca chata e bico
        "...##########..",
        ".############..",
        "#############..",
        "...##########..",
        "......###......",
        "......###......",
        "......###......",
        "......###......",
        "......###......",
        "......###......",
        "......###......"),
    "taheret": (     # tear: travessa, montantes, fios esticados e o pano que sobe
        "###############",
        "###############",
        "..#.#.#.#.#.#..",
        "..#.#.#.#.#.#..",
        "..#.#.#.#.#.#..",
        "..#.#.#.#.#.#..",
        "..#.#.#.#.#.#..",
        "..#.#######.#..",
        "..#.#######.#..",
        "..#.........#..",
        ".###.......###."),
    "khaemu": (      # três ondas
        "..#.....#.....#",
        ".###...###...##",
        "##.##.##.##.##.",
        "#...###...###..",
        ".....#.....#...",
        "...............",
        "..#.....#.....#",
        ".###...###...##",
        "##.##.##.##.##.",
        "#...###...###..",
        ".....#.....#..."),
}


# A plaquinha traz só o nome, sem o ofício: quem liga um ao outro são as estelas. 10 × 7 pixels, dentro do cartucho.
# Cada nome tem uma disposição própria, para se reconhecer em 1x a que já foi tentada.
SINAIS = {
    "neferu": (      # laço da vida no meio, um ponto de cada lado do pé
        "...####...",
        "...#..#...",
        "...####...",
        ".########.",
        "....##....",
        "##..##..##",
        "##..##..##"),
    "senbi": (       # disco com ponto, dois traços à direita
        ".####...##",
        "##..##..##",
        "#....#..##",
        "#.##.#....",
        "#....#..##",
        "##..##..##",
        ".####...##"),
    "iahmes": (      # três pontos entre duas faixas
        "##########",
        "##########",
        "..........",
        "##..##..##",
        "##..##..##",
        "..........",
        "##########"),
    "taheret": (     # escada que sobe, um ponto no alto
        "##.....###",
        "##.....###",
        "....######",
        "....######",
        "##########",
        "##########",
        "##########"),
    "khaemu": (      # corda curva e pilar de três faixas
        ".##.######",
        "##....##..",
        "#...######",
        "#.....##..",
        "#...######",
        "##....##..",
        ".##...##.."),
}
CARTUCHO = (         # laço de corda oval, com o nó na ponta direita
    "..##########...",
    ".##........##.#",
    "##..........###",
    "#............##",
    "#............##",
    "#............##",
    "#............##",
    "#............##",
    "##..........###",
    ".##........##.#",
    "..##########...")


def cunha(x0, larg, frente, labio, alto, mat, name, fundo=0.02):
    """Bloco de face deitada para trás, virada para a câmera: `labio` px de frente reta e `alto` px de face."""
    z = labio * PX
    topo = (frente - alto * Q * SEN, z + alto * Q * COS)
    atras = topo[0] - fundo
    perfil = [(frente, 0), (frente, z), topo, (atras, topo[1]), (atras, 0)]
    return chapa(perfil, (R_ * ((x0 - 0.5) * Q), F_, Z_, R_), 0.0, larg * Q, mat, name)


def nome(quem):
    """Plaquinha de bronze solta: fica em pé sozinha, deitada para trás. 17 × 14 px, mais o contorno."""
    m = mats4()
    f = 2.5 * Q / SEN              # a frente da base cai na linha -2
    cunha(-8, 17, f, 1, 13, m["bronze"], "corpo")
    face(-8, -1, 17, 13, f, 0.0, 0.006, m["bronze_fundo"], "fundo")
    desenho(CARTUCHO, -7, 0, f, 0.006, {"#": m["ouro"]}, "cartucho")
    desenho(SINAIS[quem], -5, 2, f, 0.006, {"#": m["marfim_liso"]}, "sinais")
    return (0.0, 0.0)


def laje(meia, pe, ombro, alto, frente, mat):
    """Laje de topo redondo, de frente para a câmera; medidas em px na tela."""
    contorno = [(-meia * Q, pe * Q), (meia * Q, pe * Q)] + [(math.cos(t) * meia * Q, (ombro + math.sin(t) * (alto - ombro)) * Q) for t in np.linspace(0, math.pi, 15)]
    return chapa(contorno, (no_ar(0, 0, frente), R_, CIMA, CAMERA), -0.16, 0.0, mat, "laje")


def encaixe_nome():
    """Pedra baixa ao pé do sarcófago, com o vão cavado da plaquinha, a soleira de bronze e um sol gravado."""
    m = mats4()
    bloco(0.48, 0.48, 0.08, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.43, 0.43, 0.10, 0, 0, 0.08, m["pedra"], "degrau")
    laje(12.5, 1, 20, 28.5, 0.12, m["pedra"])
    face(-10, 4, 21, 2, 0.12, 0.0, 0.05, m["bronze"], "soleira")
    face(-9, 6, 19, 14, 0.12, 0.0, 0.006, m["escuro"], "vao")
    face(-9, 18, 19, 2, 0.12, 0.006, 0.012, m["tinta"], "sombra")
    face(-9, 6, 1, 14, 0.12, 0.006, 0.012, m["tinta"], "sombra")
    face(9, 6, 1, 12, 0.12, 0.006, 0.012, m["pedra_escura"], "quina")
    desenho((".###.", "#####", "#####", ".###."), -2, 22, 0.12, 0.006, {"#": m["pedra_escura"]}, "sol")
    return (0.0, 0.0)


MESA_H = 13        # altura da mesa dos nomes, em px
LUGARES = [tuple(round(v) for v in (32 * (a - b), 16 * (a + b) - MESA_H)) for a, b in ((-0.78, -0.27), (-0.38, 0.31), (0.02, -0.27), (0.42, 0.31), (0.80, -0.22))]


def mesa_nomes():
    """Mesa baixa de cedro, dois tiles em x por um em y, com o risco de cada plaquinha no tampo."""
    m = mats4()
    h = MESA_H * PX
    bloco(1.80, 0.78, 0.30, 0, 0, 0.0, m["hole"], "vazio")
    for a in (-0.86, 0.0, 0.86):
        for b in (-0.38, 0.38):
            bloco(0.13, 0.13, h - 0.10, a, b, 0.0, m["cedro"], "pe")
            bloco(0.15, 0.15, 0.06, a, b, 0.0, m["ouro"], "sapata")
    bloco(1.86, 0.86, 0.09, 0, 0, h - 0.22, m["azul"], "faixa")
    bloco(1.94, 0.96, 0.13, 0, 0, h - 0.13, m["cedro_y"], "tampo")
    for lado in (-1, 1):
        bloco(1.94, 0.035, 0.006, 0, lado * 0.462, h, m["cedro_claro"], "beira")
        bloco(0.035, 0.96, 0.006, lado * 0.952, 0, h, m["cedro_claro"], "beira")
    for dx, dy in LUGARES:
        cantos = [no_plano(dx + x * 8.5, -dy + y, h) for x, y in ((-1, -2.5), (1, -2.5), (1, 1.5), (-1, 1.5))]
        o = Vector((0, 0, h))
        chapa([((c - o).dot(R_), (c - o).dot(-F_)) for c in cantos], (o, R_, -F_, Z_), 0.0, 0.006, m["hole"], "lugar")
    return (0.0, 0.0)


# ---------------------------------------------------------------- pertences

def esteira(m):
    """Esteira de junco estendida: diz que aquilo foi posto ali para o morto."""
    bloco(0.90, 0.70, 0.012, 0, 0, 0.0, m["esteira"], "esteira")
    for k in range(-3, 4):
        bloco(0.03, 0.70, 0.006, k * 0.135, 0, 0.012, m["esteira_risco"], "risco")


def objeto_remador():
    """Pá de remo gasta, de ponta lascada e haste partida, e um rolo de corda."""
    m = mats4()
    esteira(m)
    base = (F_ * -0.16 + Z_ * 0.03, R_, -F_, Z_)
    pa = [(-0.74, -0.25), (-0.36, -0.28), (-0.10, -0.12), (-0.02, -0.055), (-0.02, 0.055), (-0.10, 0.12), (-0.36, 0.28), (-0.70, 0.25), (-0.66, 0.10), (-0.56, 0.04), (-0.72, -0.04)]
    chapa(pa, base, 0.0, 0.05, m["madeira_gasta"], "pa")
    chapa(ret(0.42, 0.07, -0.30, 0.0), base, 0.05, 0.056, m["cedro_claro"], "veio")
    chapa([(-0.06, -0.06), (0.70, -0.06), (0.78, -0.01), (0.68, 0.01), (0.74, 0.06), (-0.06, 0.06)], base, 0.0, 0.07, m["madeira_gasta"], "haste")
    c = F_ * 0.40 + R_ * 0.12 + Z_ * 0.05
    for r, z in ((0.23, 0.0), (0.20, 0.06)):       # duas voltas e o miolo à mostra
        tube("rolo", [c + Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in np.linspace(0, math.tau, 23)], 0.045, m["corda"], 6)
    chapa(oval(0.17, 0.17), (c + Z_ * 0.03, R_, -F_, Z_), 0.0, 0.01, m["barro_escuro"], "miolo")
    tube("solta", [c + R_ * -0.22 - Z_ * 0.01, c + R_ * -0.36 + F_ * 0.05 - Z_ * 0.02, c + R_ * -0.46 - F_ * 0.04 - Z_ * 0.02], 0.036, m["corda"], 6)
    return (0.0, 0.0)


def objeto_ferreiro():
    """Martelo deitado, em T como na plaquinha, e lascas de cobre."""
    m = mats4()
    esteira(m)
    eixo, lado = pt(1, 0).normalized(), pt(0, 1).normalized()
    base = (pt(-0.20, -0.04, 0.02), eixo, lado, Z_)
    chapa(ret(0.86, 0.10, 0.46, 0.0), base, 0.02, 0.11, m["madeira_gasta"], "cabo")
    chapa([(-0.13, -0.34), (0.13, -0.34), (0.13, 0.22), (0.04, 0.38), (-0.04, 0.38), (-0.13, 0.22)], base, 0.0, 0.17, m["ferro"], "cabeca")
    chapa(ret(0.26, 0.06, 0.0, -0.31), base, 0.17, 0.176, m["cobre"], "boca")
    rnd = np.random.default_rng(5)
    for a, b, s in ((0.06, 0.22, 0.13), (0.24, 0.14, 0.10), (0.30, 0.26, 0.09), (0.12, -0.24, 0.10), (0.28, -0.20, 0.07), (-0.36, 0.14, 0.07), (0.18, 0.28, 0.06)):
        g = rnd.random() * math.tau
        t = Vector((math.cos(g), math.sin(g), 0))
        chapa([(-s, -s * 0.5), (s * 0.7, -s * 0.7), (s, s * 0.4), (-s * 0.3, s * 0.7)], (pt(a, b, 0.018), t, Z_.cross(t), Z_), 0.0, 0.035, m["cobre"], "lasca")
    return (0.0, 0.0)


def objeto_padeira():
    """Fôrma de barro com o pão da oferenda, o mesmo dos três cortes, e grãos derramados."""
    m = mats4()
    esteira(m)
    c = pt(-0.13, -0.07, 0.0)
    chao = (c, R_, -F_, Z_)
    chapa(oval(0.44, 0.40), chao, 0.012, 0.15, m["barro"], "forma")
    chapa(oval(0.38, 0.34), chao, 0.15, 0.156, m["barro_escuro"], "vao")
    B.elipse((0.66, 0.56, 0.40), c + Z_ * 0.13, m["madeira_gasta"], "pao", rot=(0, 0, math.radians(-45)), seg=20)
    for k in (-1, 0, 1):
        pontos = []
        for t in (-0.6, -0.2, 0.2, 0.6):
            x, y = k * 0.15 + t * 0.09, t * 0.24 - 0.12
            z = 0.20 * math.sqrt(max(0.05, 1 - (x / 0.33) ** 2 - (y / 0.28) ** 2))
            pontos.append(c + R_ * x - F_ * y + Z_ * (0.135 + z))
        tube("corte", pontos, 0.042, m["barro_escuro"], 5)
    g = pt(0.22, 0.14, 0.0)
    B.elipse((0.44, 0.34, 0.12), g + Z_ * 0.01, m["barro_escuro"], "sombra")
    rnd = np.random.default_rng(3)
    for k in range(26):
        t, d = rnd.random() * math.tau, math.sqrt(rnd.random())
        a, b = math.cos(t) * d * 0.135, math.sin(t) * d * 0.105
        B.elipse((0.085, 0.065, 0.06), g + pt(a, b, 0.03 + 0.10 * (1 - d)), m["grao" if k % 3 else "papiro_sombra"], "grao", seg=8)
    for a, b in ((0.02, 0.26), (0.38, 0.22), (0.38, 0.02), (0.10, 0.30), (0.28, -0.12), (-0.12, 0.27), (0.38, -0.16), (0.18, -0.06), (0.26, 0.30)):
        B.elipse((0.085, 0.065, 0.06), pt(a, b, 0.03), m["grao"], "grao", seg=8)
    return (0.0, 0.0)


# ---------------------------------------------------------------- Sala do Registro

def marco(quem, aceso):
    """Marco baixo de pedra: o desenho da plaquinha no fundo azul-escuro e, na altura do feixe, um disco."""
    m = mats4()
    bloco(0.42, 0.42, 0.08, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.37, 0.37, 0.11, 0, 0, 0.08, m["pedra"], "degrau")
    bloco(0.38, 0.38, 0.05, 0, 0, 0.11, m["azul"], "faixa")
    luz = m["luz_sol"] if aceso else m["grafite"]
    laje(10.5, 1, 22, 31.5, 0.12, m["pedra"])
    face(-9, 5, 19, 15, 0.12, 0.0, 0.006, m["luz_meia"] if aceso else m["pedra_escura"], "aro")
    face(-8, 6, 17, 13, 0.12, 0.006, 0.012, m["azul_fundo"], "fundo")
    desenho(EMBLEMAS[quem], -7, 7, 0.12, 0.012, {"#": luz}, "emblema")
    if aceso:
        desenho(("..#####..", ".#######.", "#########", "#########", "#########", ".#######.", "..#####.."), -4, 23, 0.12, 0.006, {"#": m["luz_meia"]}, "halo")
    desenho((".#####.", "#######", "#######", "#######", ".#####."), -3, 24, 0.12, 0.016, {"#": luz if aceso else m["azul_fundo"]}, "disco")
    return (0.0, 0.0)


def painel_volta():
    """Painel baixo com a seta em círculo, em ocre vermelho, a tinta da pauta do chão: recomeçar."""
    m = mats4()
    f = 0.10
    bloco(0.52, 0.52, 0.09, 0, 0, 0.0, m["pedra_escura"], "soco")
    bloco(0.45, 0.45, 0.10, 0, 0, 0.09, m["pedra"], "degrau")
    # Pedra lascada nos cantos e a seta direto nela: sem moldura, para não parecer quadro nem tela.
    contorno = [(-11.5, 1), (11.5, 1), (11.5, 17), (10.5, 20.5), (7.5, 23.5), (4, 24.5), (-6, 24.5), (-9.5, 22.5), (-11.5, 19)]
    chapa([(x * Q, y * Q) for x, y in contorno], (no_ar(0, 0, f), R_, CIMA, CAMERA), -0.22, 0.0, m["pedra"], "laje")
    desenho(("....#####..#.",
             "..########.##",
             ".###...######",
             "##.......####",
             "##......#####",
             "##...........",
             "##...........",
             "##.........##",
             "##.........##",
             "###.......###",
             ".###.....###.",
             "..#########..",
             "....#####...."), -6, 7, f, 0.0, {"#": m["vermelho"]}, "seta")
    return (0.0, 0.0)


def registro(aberto):
    """O registro verdadeiro num suporte de cedro. Fechado: um rolo só, atado e selado. Aberto: a folha
    inteira, com as linhas de tinta e, ao lado, a marca vermelha de correção."""
    m = mats4()
    for lado in (-1, 1):
        c = R_ * lado * 0.52
        B.box((0.10, 0.10, 0.62), c + F_ * 0.10 + Z_ * 0.31, m["cedro"], "perna")
        B.box((0.10, 0.10, 0.80), c - F_ * 0.22 + Z_ * 0.40, m["cedro"], "perna")
        tube("pe", [c + F_ * 0.30 + Z_ * 0.05, c - F_ * 0.36 + Z_ * 0.05], 0.06, m["cedro_claro"], 4)
        tube("braco", [c + F_ * 0.24 + Z_ * 0.55, c - F_ * 0.28 + Z_ * 0.86], 0.055, m["cedro_claro"], 4)
    tube("trava", [R_ * -0.52 + F_ * 0.10 + Z_ * 0.24, R_ * 0.52 + F_ * 0.10 + Z_ * 0.24], 0.05, m["azul"], 4)
    tube("calha", [R_ * -0.60 + F_ * 0.24 + Z_ * 0.58, R_ * 0.60 + F_ * 0.24 + Z_ * 0.58], 0.05, m["cedro_claro"], 6)
    if not aberto:
        c = F_ * 0.02 + Z_ * 0.90
        cil(R_, 0.20, 1.20, c, m["papiro"], "rolo", 18)
        cil(R_, 0.09, 1.38, c, m["cedro"], "vara", 10)
        for lado in (-1, 1):
            cil(R_, 0.10, 0.07, c + R_ * lado * 0.70, m["ouro"], "pomo", 10)
            cil(R_, 0.212, 0.06, c + R_ * lado * 0.42, m["azul"], "fita", 18)
        cil(R_, 0.215, 0.13, c, m["vermelho"], "atilho", 18)
        cil(F_ + Z_ * 0.4, 0.105, 0.10, c + (F_ + Z_ * 0.4).normalized() * 0.20, m["barro"], "selo", 12)
        return (0.0, 0.0)
    f = 0.42
    face(-19, 15, 39, 19, f, -0.03, 0.0, m["cedro"], "tabua")
    face(-17, 14, 35, 21, f, 0.0, 0.03, m["papiro"], "folha")
    desenho(("##.####.##.###.###......",
             "........................",
             "###.##.####.##.###......",
             "........................",
             "#.oooooooooooooo.#.....v",
             "#.o#.##.#.##.##o.#...v.v",
             "#.o##.#.##.#.##o.#...vv.",
             "#.oooooooooooooo.#...v..",
             "........................",
             "##.###.##.####.###......",
             "........................",
             "###.##.###.##.##........"), -13, 19, f, 0.03, {"#": m["tinta"], "o": m["azul"], "v": m["vermelho"]}, "texto")
    for lado in (-1, 1):
        c = no_ar(lado * 18, 24.5, f) + CAMERA * 0.06
        cil(CIMA, 0.095, 0.74, c, m["rolo"], "rolo", 14)
        cil(CIMA, 0.045, 0.90, c, m["cedro"], "vara", 8)
        for ponta in (-1, 1):
            cil(CIMA, 0.065, 0.06, c + CIMA * ponta * 0.45, m["ouro"], "pomo", 8)
    return (0.0, 0.0)


# ---------------------------------------------------------------- Nicho

def encolher(k):
    """Reduz a cena montada, sem tirar os pés do chão."""
    for obj in bpy.data.objects:
        obj.scale *= k
        obj.location *= k
    return (0.0, 0.0)


def pagina_iri():
    """Folha de papiro dobrada em três, meio aberta, para cima da mesa do Nicho."""
    m = mats4()
    base = (Vector((0, 0, 0)), pt(1, 0).normalized(), pt(0, 1).normalized(), Z_)
    perfil = [(-0.42, 0.10), (-0.14, 0.015), (0.14, 0.13), (0.40, 0.02)]
    for k, ((x0, z0), (x1, z1)) in enumerate(zip(perfil, perfil[1:])):
        o = base[0] + base[1] * x0 + Z_ * z0
        t = (base[1] * (x1 - x0) + Z_ * (z1 - z0))
        comp = t.length
        t.normalize()
        n = t.cross(base[2])
        n = n if n.z > 0 else -n
        chapa([(0, -0.30), (comp, -0.30), (comp, 0.30), (0, 0.30)], (o, t, base[2], n), 0.0, 0.018, m["papiro_sombra" if k == 1 else "papiro"], "dobra")
        for x in (0.07, 0.19):
            for y0, y1 in ((-0.23, -0.03), (0.02, 0.20 if k != 2 else 0.10)):
                chapa(ret(0.046, y1 - y0, x, (y0 + y1) / 2), (o, t, base[2], n), 0.018, 0.022, m["tinta"], "linha")
    return encolher(0.76)


def cofre_nicho(aberto):
    """Caixinha de cedro com cantos de bronze; aberta, mostra os óbolos."""
    m = mats4()
    bloco(0.52, 0.34, 0.05, 0, 0, 0.0, m["bronze"], "pe")
    bloco(0.48, 0.30, 0.30, 0, 0, 0.04, m["cedro_claro"], "caixa")
    bloco(0.49, 0.31, 0.05, 0, 0, 0.10, m["azul"], "faixa")
    for a in (-1, 1):
        for b in (-1, 1):
            bloco(0.05, 0.05, 0.31, a * 0.23, b * 0.14, 0.04, m["bronze"], "canto")
    if aberto:
        bloco(0.42, 0.24, 0.01, 0, 0, 0.34, m["tinta"], "vao")
        for a, b, z in ((-0.13, -0.05, 0), (-0.03, 0.05, 0), (0.08, -0.04, 0), (0.15, 0.05, 0), (-0.13, 0.06, 0), (0.01, -0.03, 0.03), (0.10, 0.03, 0.03)):
            cil(Z_, 0.075, 0.03, pt(a, b, 0.365 + z), m["ouro"], "obolo", 10)
            cil(Z_, 0.03, 0.035, pt(a, b, 0.365 + z), m["bronze"], "furo", 6)
        # Tampa aberta, de pé atrás da caixa.
        bloco(0.52, 0.05, 0.34, 0, -0.19, 0.34, m["cedro"], "tampa")
        bloco(0.40, 0.01, 0.22, 0, -0.158, 0.40, m["azul"], "forro")
    else:
        bloco(0.52, 0.34, 0.07, 0, 0, 0.34, m["cedro"], "tampa")
        bloco(0.40, 0.22, 0.05, 0, 0, 0.41, m["cedro_claro"], "tampa_alta")
        bloco(0.08, 0.02, 0.13, 0, 0.175, 0.26, m["ouro"], "fecho")
    return encolher(0.74)


NOMES = ("neferu", "senbi", "iahmes", "taheret", "khaemu")
PECAS4 = {
    **{f"nome_{n}": (lambda n=n: nome(n)) for n in NOMES},
    "encaixe_nome": encaixe_nome, "mesa_nomes": mesa_nomes,
    "objeto_remador": objeto_remador, "objeto_ferreiro": objeto_ferreiro, "objeto_padeira": objeto_padeira,
    **{f"marco_{n}{s}": (lambda n=n, s=s: marco(n, bool(s))) for n in NOMES if n != "taheret" for s in ("", "_aceso")},
    "painel_volta": painel_volta,
    "registro_fechado": lambda: registro(False), "registro_aberto": lambda: registro(True),
    "pagina_iri": pagina_iri, "cofre_nicho": lambda: cofre_nicho(False), "cofre_nicho_aberto": lambda: cofre_nicho(True),
}
PECAS.update(PECAS4)
FAMILIAS += [tuple(f"nome_{n}" for n in NOMES), ("registro_fechado", "registro_aberto"), ("cofre_nicho", "cofre_nicho_aberto")]
FAMILIAS += [(f"marco_{n}", f"marco_{n}_aceso") for n in NOMES if n != "taheret"]
# Onde pousar uma peça sobre a outra: pivô da de cima = pivô da de baixo + [x, y], em pixels.
LUGARES_DE = {"mesa_nomes": [list(p) for p in LUGARES], "encaixe_nome": [[0, -8]]}


# ---------------------------------------------------------------- recorte

def ler(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)[::-1].copy()


def gravar(px, path):
    h, w = px.shape[:2]
    img = bpy.data.images.new("folha", w, h, alpha=True)
    img.pixels.foreach_set(px[::-1].astype(np.float32).ravel())
    img.filepath_raw, img.file_format = str(path), "PNG"
    img.save()
    bpy.data.images.remove(img)


def um_tile(px, pivo, eixo):
    """Só os pixels do tile do meio: passo exato de 1 tile, então o vizinho encaixa pixel com pixel."""
    ys, xs = np.mgrid[0:px.shape[0], 0:px.shape[1]]
    dx, dy = xs - pivo[0], ys - pivo[1]
    u = (dx / 32 + dy / 16) / 2 if eixo == "h" else (dy / 16 - dx / 32) / 2
    px[(u < -0.5) | (u >= 0.5)] = 0
    return px


def montar(saida):
    ASSETS.mkdir(parents=True, exist_ok=True)
    pivo = CANVAS[1]
    folhas = {}
    # Só recorta o que tem render na pasta (famílias, inteiras); o resto fica como está.
    tem = [n for n in PECAS if (saida / f"{n}.png").exists()]
    tem = [n for n in tem if all(p in tem for f in FAMILIAS if n in f for p in f)]
    for name in tem:
        px = ler(saida / f"{name}.png")
        folhas[name] = um_tile(px, pivo, name.split("_")[1]) if name.startswith(("trilho_h", "trilho_v")) else px
    ficha_atual = ASSETS / "pecas.json"
    fichas = json.loads(ficha_atual.read_text(encoding="utf-8")) if ficha_atual.exists() else {}
    for name, px in folhas.items():
        grupo = next((f for f in FAMILIAS if name in f), (name,))
        alfa = np.any([folhas[n][..., 3] > 0.5 for n in grupo], axis=0)
        alfa[pivo[1], pivo[0]] = True     # o pivô cai sempre dentro da imagem
        ys, xs = np.where(alfa)
        x0, x1, y0, y1 = xs.min() - 1, xs.max() + 2, ys.min() - 1, ys.max() + 2
        gravar(px[y0:y1, x0:x1], ASSETS / f"{name}.png")
        fichas[name] = {"png": f"{name}.png", "tamanho": [int(x1 - x0), int(y1 - y0)], "pivo": [int(pivo[0] - x0), int(pivo[1] - y0)]}
        if name in LUGARES_DE:
            fichas[name]["lugares"] = LUGARES_DE[name]
        print("MONTADA", name, fichas[name]["tamanho"], fichas[name]["pivo"], flush=True)
    linhas = ",\n".join(f'\t"{n}": {json.dumps(f)}' for n, f in fichas.items())
    ficha_atual.write_text("{\n" + linhas + "\n}\n", encoding="utf-8")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    saida = Path(next((a.split("=", 1)[1] for a in args if a.startswith("--saida=")), str(M.ROOT / "qa/casa_vida_v1")))
    saida.mkdir(parents=True, exist_ok=True)
    M.SCRATCH = saida / "_render.png"
    names = [a for a in args if not a.startswith("--")] or ([] if "--montar" in args else list(PECAS))
    T.toon5 = toon_com_luz(T.toon5)
    contorno = T.OUTLINE.copy()
    ppm = 1 / (PX * math.cos(M.ELEVATION))
    for name in names:
        # Rente ao chão, o contorno quase preto pesaria como um degrau: ali ele é marrom.
        T.OUTLINE = np.array([0.20, 0.13, 0.08], dtype=np.float32) if name.startswith(("trilho", "objeto")) else contorno
        T.render(name, PECAS[name], ppm, saida, CANVAS)
        print("PECA_OK", name, flush=True)
    if "--montar" in args:
        montar(saida)


if __name__ == "__main__":
    main()
