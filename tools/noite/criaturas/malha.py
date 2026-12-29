"""Malhas de verdade para as criaturas da noite: tubos e panos montados quadro a quadro e
iluminados no Blender (Cycles). O resultado entra em escultor.desenha, que pinta em pixels.
Precisa do Blender como módulo do Python (pip install bpy) e de OpenEXR, numpy, scipy e Pillow."""
import math
import os
import tempfile

import numpy as np

from escultor import ALTURA, CHAO, K, LADO, PIVO


def curva(pontos, n):
    """Catmull-Rom com n amostras igualmente espaçadas no parâmetro; aceita qualquer número de colunas."""
    p = np.array(pontos, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    x = np.linspace(0, len(p) - 1, n)
    i = np.minimum(x.astype(int), len(p) - 2)
    t = (x - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (-a + 3 * b - 3 * c + d) * t ** 3)


class Malha:
    def __init__(self):
        self.v, self.f, self.m, self.n = [], [], [], 0

    def grade(self, pontos, peca, vale=None, fecha=False):
        """pontos[i, j] = (x, y, z). `peca`: número ou matriz por face; `vale`: matriz de faces que existem."""
        a, b = pontos.shape[:2]
        ids = np.arange(a * b).reshape(a, b) + self.n
        if fecha:
            ids = np.hstack([ids, ids[:, :1]])
        faces = np.stack([ids[:-1, :-1], ids[:-1, 1:], ids[1:, 1:], ids[1:, :-1]], -1)
        pecas = np.broadcast_to(np.asarray(peca), faces.shape[:2])
        usa = np.ones(faces.shape[:2], bool) if vale is None else vale
        self.v.append(pontos.reshape(-1, 3))
        self.f.append(faces[usa])
        self.m.append(pecas[usa])
        self.n += a * b

    def tubo(self, pontos, peca, lados=10, n=None, chato=None, listras=None):
        """Tubo por (x, y, z, raio). `chato`: (eixo, fator) achata a seção; `listras`: (outra peça, quantas)."""
        n = n or 4 * len(pontos)
        c = curva(pontos, n)
        eixo = np.gradient(c[:, :3], axis=0)
        eixo /= np.linalg.norm(eixo, axis=1)[:, None] + 1e-9
        ref = np.array(chato[0], float) if chato else np.array((.31, .17, .93))
        lado = ref - (eixo @ ref)[:, None] * eixo
        ruim = np.linalg.norm(lado, axis=1) < .15
        lado[ruim] = np.cross(eixo[ruim], (0, 1, 0))
        lado /= np.linalg.norm(lado, axis=1)[:, None] + 1e-9
        outro = np.cross(eixo, lado)
        a = np.arange(lados) / lados * math.tau
        r = np.maximum(c[:, 3], .02)[:, None, None]
        anel = lado[:, None] * np.cos(a)[None, :, None] * (chato[1] if chato else 1) + outro[:, None] * np.sin(a)[None, :, None]
        pts = c[:, None, :3] + anel * r
        # Tampa as pontas.
        pts = np.concatenate([np.repeat(c[:1, None, :3], lados, 1), pts, np.repeat(c[-1:, None, :3], lados, 1)])
        if listras:
            faixa = (np.arange(n + 1)[:, None] * listras[1] // (n + 1)) % 2
            peca = np.where(faixa == 1, listras[0], peca) * np.ones((1, lados), int)
        self.grade(pts, peca, fecha=True)

    def bola(self, centro, raios, peca, molda=None, n=20):
        t, a = np.meshgrid(np.linspace(0, math.pi, n), np.arange(n) / n * math.tau, indexing='ij')
        p = np.stack([np.sin(t) * np.cos(a), np.sin(t) * np.sin(a), np.cos(t)], -1)
        if molda:
            p = molda(p)
        self.grade(p * np.array(raios) + np.array(centro), peca, fecha=True)


_cena = None


def _prepara(pecas):
    global _cena
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = _cena = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = 6
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 2
    s.cycles.filter_width = .01
    s.cycles.use_adaptive_sampling = False
    s.render.threads_mode = 'FIXED'
    s.render.threads = 1
    s.render.resolution_x = s.render.resolution_y = LADO * K
    s.render.film_transparent = True
    camada = s.view_layers[0]
    camada.use_pass_material_index = True
    camada.use_pass_position = True
    s.render.image_settings.media_type = 'MULTI_LAYER_IMAGE'
    s.render.image_settings.file_format = 'OPEN_EXR_MULTILAYER'
    s.render.image_settings.color_depth = '32'
    s.render.filepath = os.path.join(tempfile.gettempdir(), f'criatura_{os.getpid()}.exr')
    mundo = s.world = bpy.data.worlds.new('noite')
    mundo.use_nodes = True
    mundo.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
    mundo.node_tree.nodes['Background'].inputs[1].default_value = .16
    s.cycles.use_fast_gi = False
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = LADO
    cam.data.clip_end = 1000
    sobe = math.asin(CHAO)
    alvo = np.array((0, 0, (PIVO[1] - LADO / 2) / ALTURA))
    cam.location = alvo + np.array((0, -math.cos(sobe), math.sin(sobe))) * 300
    cam.rotation_euler = (math.pi / 2 - sobe, 0, 0)
    s.collection.objects.link(cam)
    s.camera = cam
    import mathutils
    for direcao, forca, tamanho in (((-.62, -.55, .75), 2.7, .15), ((.85, .45, .35), .55, .5)):
        luz = bpy.data.objects.new('sol', bpy.data.lights.new('sol', 'SUN'))
        luz.data.energy, luz.data.angle = forca, tamanho
        luz.rotation_euler = mathutils.Vector(direcao).to_track_quat('Z', 'Y').to_euler()
        s.collection.objects.link(luz)
    for i in range(pecas):
        mat = bpy.data.materials.new(f'p{i}')
        mat.use_nodes = True
        nos = mat.node_tree
        nos.nodes.clear()
        difuso, fim = nos.nodes.new('ShaderNodeBsdfDiffuse'), nos.nodes.new('ShaderNodeOutputMaterial')
        difuso.inputs[0].default_value = (.8, .8, .8, 1)
        nos.links.new(difuso.outputs[0], fim.inputs[0])
        mat.pass_index = i + 1


def ilumina(malha, direcao, pecas, tamanho=1.0):
    """Os quatro mapas que escultor.desenha espera."""
    import bpy
    import OpenEXR
    if _cena is None:
        _prepara(pecas)
    ang = direcao * math.pi / 4
    c, s = math.cos(ang), math.sin(ang)
    v = np.vstack(malha.v) * tamanho
    v = np.stack([v[:, 0] * c - v[:, 1] * s, -(v[:, 0] * s + v[:, 1] * c), v[:, 2]], 1)
    f, m = np.vstack(malha.f), np.concatenate(malha.m)
    tela = bpy.data.meshes.new('corpo')
    tela.from_pydata(v.tolist(), [], f.tolist())
    for i in range(pecas):
        tela.materials.append(bpy.data.materials[f'p{i}'])
    tela.polygons.foreach_set('material_index', m.astype(np.int32))
    tela.polygons.foreach_set('use_smooth', np.ones(len(f), bool))
    tela.update()
    corpo = bpy.data.objects.new('corpo', tela)
    _cena.collection.objects.link(corpo)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(corpo)
    bpy.data.meshes.remove(tela)
    canal = {}
    for parte in OpenEXR.File(_cena.render.filepath, separate_channels=True).parts:
        for nome, dado in parte.channels.items():
            canal[nome.split('.', 1)[1]] = dado.pixels
    qual = np.rint(canal['Material Index.X']).astype(int) - 1
    luz = np.sqrt(np.clip(canal['Combined.R'], 0, 1.4)) * 1.35 - .35
    x, y, z = (canal[f'Position.{e}'] for e in 'XYZ')
    fundo = np.where(qual >= 0, -y * ALTURA + z * CHAO, -1e9)
    return qual, luz, fundo, z / tamanho
