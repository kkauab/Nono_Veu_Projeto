"""Estilo compartilhado dos objetos 3D+2D (v2, 22/12/2026).

Na amostra v1 as peças novas saíram claras demais sobre o chão bege: contorno marrom claro e fino, quase
nenhum tom escuro. A arte antiga (atlas v7) mede mediana de luminosidade 0,18–0,30, 24–33 cores e 27–57 %
de pixels escuros; a v1 media 0,32–0,56, 12–15 cores e 5–10 % de escuros (tools/objetos_3d/medir_tons.gd).

Aqui fica o ajuste para TODAS as peças (não peça por peça):
- três tons mais fundos, com a luz só nas faces bem viradas para a luz (quinas e tampos);
- paleta = cores do próprio atlas v7 (barco, armazém, carga) mais as dos monumentos aprovados;
- contorno externo quase preto, como o v7, e linhas internas escuras (Freestyle, 1 px) nas quinas e vãos.
"""
import bpy

import monumentos as M

R = M.R

TONES = ((0.30, 0.27, 0.30), (0.70, 0.66, 0.60), (1.12, 1.04, 0.88))
THRESHOLDS = (0.10, 0.72)
OUTLINE = "100d0b"
V7 = ["332e28", "4b3b2d", "674d34", "14252c", "846443", "a49e66", "a27d50", "2c5b61", "bdad89", "1f444b",
      "3c5659", "c39e65", "1e343a", "2b4449", "7d8051", "5a623e", "343b38", "dbcfaa", "be733a", "a09a7e",
      "526765", "e0bd7e", "646b60", "81816e", "4b5553", "6d7b70", "e69d4a", "eee0ba", "3e7373", "8c9380",
      "609087", "f5cc76", "100d0b", "251f1b", "5e4630", "93714a", "3d3027", "b08a58", "6b2a1c", "8f3b26"]
CREASE = 128.0


def _render_settings_com_linhas(original):
    def wrapper(scene):
        original(scene)
        scene.render.use_freestyle = True
        scene.render.line_thickness_mode = "ABSOLUTE"
        scene.render.line_thickness = 1.0
        layer = scene.view_layers[0]
        layer.use_freestyle = True
        settings = layer.freestyle_settings
        settings.crease_angle = __import__("math").radians(CREASE)
        lineset = settings.linesets[0] if settings.linesets else settings.linesets.new("linhas")
        lineset.select_by_visibility = True
        lineset.select_by_edge_types = True
        lineset.select_silhouette = True
        lineset.select_border = True
        lineset.select_crease = True
        lineset.select_external_contour = True
        style = lineset.linestyle or bpy.data.linestyles.new("linhas")
        lineset.linestyle = style
        style.color = (0.035, 0.028, 0.024)
        style.alpha = 1.0
        style.thickness = 1.0
    return wrapper


def aplicar(linhas=True):
    M.TONES = TONES
    R.THRESHOLDS = THRESHOLDS
    M.PALETTE = V7
    M.OUTLINE = OUTLINE
    if linhas and not getattr(R._render_settings, "_com_linhas", False):
        wrapped = _render_settings_com_linhas(R._render_settings)
        wrapped._com_linhas = True
        R._render_settings = wrapped
