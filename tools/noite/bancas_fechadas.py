"""Desenha as bancas da rua fechadas para a noite.

Parte das bancas 3D+2D de assets/world/bairros_3d_v1 (mesma tela, mesmo pivô) e baixa
um pano, da cor do toldo, sobre os dois lados abertos; a mercadoria do tapete fica sob
uma lona amarrada. Saída: assets/world/noite_v1/<banca>_fechada.png.

Uso: python3 tools/noite/bancas_fechadas.py   (precisa do Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[2]
ORIGEM = RAIZ / "assets/world/bairros_3d_v1"
DESTINO = RAIZ / "assets/world/noite_v1"
TINTA = (17, 13, 14)
# Canto da banca dentro da tela de 256 px: as medidas abaixo partem daqui.
CANTO = (91, 133)
# banca: (cor da listra, cor do linho, tem mercadoria à esquerda)
BANCAS = {
    "merc_banca_peixe": ((38, 78, 80), (190, 163, 116), False),
    "merc_banca_tamaras": ((150, 58, 34), (190, 163, 116), True),
    "carav_banca_tecidos": ((150, 58, 34), (190, 163, 116), False),
    "carav_banca_especiarias": ((172, 116, 46), (190, 163, 116), False),
    "sal_banca": ((172, 116, 46), (190, 163, 116), False),
    "pere_banca_agua": ((172, 116, 46), (190, 163, 116), False),
}
DOBRAS = (1.0, 1.06, .98, .86, .74)


def tom(cor, luz):
    return tuple(max(0, min(255, round(c * luz))) for c in cor) + (255,)


def pano(px, x0, x1, topo, base, listra, linho, luz):
    """Pano entre as colunas x0 e x1; topo e base são (y em x0, y em x1)."""
    for x in range(x0, x1 + 1):
        t = (x - x0) / (x1 - x0)
        alto = round(topo[0] + (topo[1] - topo[0]) * t)
        baixo = round(base[0] + (base[1] - base[0]) * t) - (1 if (x - x0) % 5 in (3, 4) else 0)
        cor = listra if ((x - x0) // 5) % 2 == 0 else linho
        for y in range(alto, baixo + 1):
            claro = luz * DOBRAS[(x - x0) % 5]
            if y - alto < 4:
                claro *= .62          # sombra do toldo
            elif baixo - y < 4:
                claro *= .84          # barra
            px[x, y] = tom(cor, claro)
        px[x, baixo + 1] = TINTA + (255,)
        # Corda que prende o pano, com a mesma inclinação da base.
        meio = round(alto + (baixo - alto) * .56)
        px[x, meio] = tom((96, 70, 44), luz)
        px[x, meio + 1] = tom(cor, luz * .6)


def lona(arte, pontos, luz=1.0):
    """Volume coberto: contorno, corpo, lado na sombra e a corda por cima."""
    molde = Image.new("L", arte.size)
    ImageDraw.Draw(molde).polygon(pontos, fill=255)
    corpo = molde.load()
    px = arte.load()
    esquerda = min(p[0] for p in pontos)
    direita = max(p[0] for p in pontos)
    alto = min(p[1] for p in pontos)
    baixo = max(p[1] for p in pontos)
    for x in range(esquerda - 1, direita + 2):
        for y in range(alto - 1, baixo + 2):
            dentro = corpo[x, y] > 0
            if not dentro:
                if any(corpo[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = TINTA + (255,)
                continue
            u = (x - esquerda) / max(1, direita - esquerda)
            v = (y - alto) / max(1, baixo - alto)
            claro = 1.05 - .42 * u - .22 * v
            if (x * 2 + y) % 11 in (0, 1):
                claro -= .14          # vincos
            px[x, y] = tom((158, 132, 94), claro * luz)
            if abs(u - .5) < .5 / max(1, direita - esquerda) * 1.1 or (corpo[x, y - 1] and abs(v - .62) < .5 / max(1, baixo - alto)):
                px[x, y] = tom((92, 66, 42), luz)


def fechar(nome, listra, linho, carga_esquerda):
    arte = Image.open(ORIGEM / (nome + ".png")).convert("RGBA")
    ox, oy = CANTO
    fonte = arte.copy().load()
    px = arte.load()
    pontos = lambda lista: [(ox + x, oy + y) for x, y in lista]
    # Tira a mercadoria do tapete (à direita do pano) antes de cobrir.
    for x in range(ox + 46, ox + 86):
        for y in range(oy + 66, oy + 99):
            if not (x <= ox + 68 and y < oy + 72):
                px[x, y] = (0, 0, 0, 0)
    pano(px, ox + 46, ox + 67, (oy + 45, oy + 25), (oy + 92, oy + 81), listra, linho, .62)
    pano(px, ox + 9, ox + 41, (oy + 34, oy + 47), (oy + 77, oy + 92), listra, linho, .96)
    # O poste da frente continua na frente do pano.
    for coluna, cor in enumerate((TINTA, (150, 110, 74), (112, 78, 54), TINTA)):
        for y in range(oy + 50, oy + 95 - (coluna in (0, 3))):
            px[ox + 42 + coluna, y] = cor + (255,)
    for y in range(oy + 26, oy + 82):
        px[ox + 68, y] = TINTA + (255,)
        if y < oy + 78:
            px[ox + 8, y] = fonte[ox + 8, y] if fonte[ox + 8, y][3] else px[ox + 8, y]
    lona(arte, pontos([(50, 93), (52, 86), (57, 80), (64, 79), (70, 76), (76, 79), (80, 85), (81, 90), (72, 95), (62, 99)]))
    if carga_esquerda:
        for x in range(ox + 2, ox + 38):
            for y in range(oy + 70, oy + 99):
                if y > oy + 78 + (x - ox - 9) * .47 + 1 or x < ox + 8:
                    px[x, y] = (0, 0, 0, 0)
        lona(arte, pontos([(5, 87), (8, 79), (14, 76), (21, 79), (28, 83), (32, 91), (20, 97)]))
    DESTINO.mkdir(parents=True, exist_ok=True)
    arte.save(DESTINO / (nome + "_fechada.png"))


def cobrir_tapete():
    """merc_tapete: vendinha de chão. A mercadoria fica sob duas lonas; o toldo pequeno continua."""
    arte = Image.open(ORIGEM / "merc_tapete.png").convert("RGBA")
    fonte = arte.copy().load()
    ox, oy = 104, 141
    lona(arte, [(ox + x, oy + y) for x, y in ((36, 60), (36, 50), (40, 43), (47, 37), (59, 39), (64, 46), (64, 55), (54, 62), (45, 64))])
    px = arte.load()
    for x in range(ox + 56, ox + 59):
        for y in range(oy + 21, oy + 60):
            px[x, y] = fonte[x, y]
    lona(arte, [(ox + x, oy + y) for x, y in ((9, 66), (13, 58), (23, 52), (34, 57), (41, 66), (28, 74))])
    arte.save(DESTINO / "merc_tapete_fechada.png")


if __name__ == "__main__":
    for nome, dados in BANCAS.items():
        fechar(nome, *dados)
        print(nome + "_fechada.png")
    cobrir_tapete()
