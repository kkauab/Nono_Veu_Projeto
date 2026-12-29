"""Relógio do HUD: o sol e a lua cruzam o céu do medalhão do nível.

O sol nasce às 6h de um lado, passa por cima do número e se põe às 20h do outro;
nessa hora a lua nasce do lado contrário e faz o mesmo caminho até as 6h.
A moldura vem de assets/ui/icones_v1/hud/sol.png.
Saída: assets/ui/icones_v1/hud/sol_lua.png, 96 quadros de 64 px (um a cada 15 min),
12 por linha, a partir da meia-noite. Horas iguais às de scripts/world/day_night.gd.

Uso: python3 tools/noite/sol_e_lua.py   (precisa do Pillow)
"""
import math
from pathlib import Path

from PIL import Image

PASTA = Path(__file__).resolve().parents[2] / "assets/ui/icones_v1/hud"
# Sentido real, escolhido pelo Kauã (28/12/2026): nasce à direita (leste) e se põe à
# esquerda (oeste). True inverte os dois astros.
NASCE_A_ESQUERDA = False
QUADROS, POR_LINHA, LADO = 96, 12, 64
MEIO = 31.5
ALCANCE = 26.0                  # começo da moldura
MEDALHA = 9.4                   # disco escuro do número
CAMINHO = (18.0, 26.0, 9.0)     # raio em x, raio em y, altura do horizonte
AURORA, OCASO = 6.0, 20.0
TINTA = (10, 11, 18)
OURO = ((133, 78, 24), (176, 116, 32), (217, 167, 46), (247, 214, 104))
BRASA = ((112, 38, 24), (178, 70, 30), (232, 118, 44), (255, 182, 92))
PRATA = ((112, 128, 170), (164, 180, 212), (212, 222, 238), (246, 248, 252))
# hora: céu no alto, céu no horizonte, areia
CEUS = [
    (0.0, (13, 20, 54), (30, 44, 98), (30, 36, 66)),
    (4.8, (15, 23, 60), (38, 50, 106), (34, 39, 70)),
    (6.0, (52, 58, 112), (226, 132, 88), (108, 74, 70)),
    (7.6, (52, 116, 150), (178, 196, 176), (168, 128, 76)),
    (13.0, (38, 112, 156), (132, 186, 190), (188, 146, 86)),
    (17.4, (52, 104, 142), (206, 176, 124), (176, 128, 74)),
    (19.4, (72, 52, 106), (240, 118, 62), (118, 72, 60)),
    (20.4, (32, 34, 84), (140, 72, 98), (62, 48, 70)),
    (21.6, (13, 20, 54), (30, 44, 98), (30, 36, 66)),
    (24.0, (13, 20, 54), (30, 44, 98), (30, 36, 66)),
]
ESTRELAS = ((-15, -13, 0), (-7, -20, 1), (5, -21, 0), (14, -15, 1), (20, -6, 0), (-21, -4, 1), (10, -14, 1), (-11, -8, 0))
CRATERAS = ((-3, 1), (-2, 1), (-3, 2), (-1, 4), (0, 4), (-4, -2))
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def misturar(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def cores(hora):
    for antes, depois in zip(CEUS, CEUS[1:]):
        if hora <= depois[0]:
            t = (hora - antes[0]) / (depois[0] - antes[0])
            return [misturar(antes[k], depois[k], t) for k in (1, 2, 3)]
    return CEUS[-1][1:]


def volta(hora):
    """Meia-volta de dia (0 a 1) e a outra de noite (1 a 2)."""
    if AURORA <= hora < OCASO:
        return (hora - AURORA) / (OCASO - AURORA)
    return 1 + ((hora - OCASO) % 24) / (24 - OCASO + AURORA)


def lugar(giro):
    lado = -1 if NASCE_A_ESQUERDA else 1
    rx, ry, chao = CAMINHO
    return round(lado * rx * math.cos(math.pi * giro)), round(chao - ry * math.sin(math.pi * giro))


def sol(por, cx, cy, altura):
    """Disco com oito raios, em ouro; perto do horizonte vira brasa."""
    rubor = max(0.0, 1 - altura / .35)
    paleta = [misturar(a, b, rubor) for a, b in zip(OURO, BRASA)]
    for y in range(-9, 10):
        for x in range(-9, 10):
            r = math.hypot(x, y)
            volta8 = math.degrees(math.atan2(y, x)) % 45
            raio = min(volta8, 45 - volta8)
            if r <= 4.6:
                tom = 3 if x + y < -1 else 2 if x + y < 4 else 1
                por(cx + x, cy + y, paleta[tom])
            elif 5.6 < r <= 8.3 and raio * r < 44:
                por(cx + x, cy + y, paleta[2 if x + y < 3 else 1])


def lua(por, cx, cy):
    for y in range(-8, 9):
        for x in range(-8, 9):
            if math.hypot(x, y) > 7.2 or math.hypot(x - 4.2, y + 2.8) <= 5.3:
                continue
            tom = min(3, max(0, int((-x * .75 - y * .45) / 7.2 * 2 + 2.4)))
            if (x, y) in CRATERAS:
                tom = max(0, tom - 1)
            por(cx + x, cy + y, PRATA[tom])


def quadro(moldura, indice):
    hora = indice * 24 / QUADROS
    alto, baixo, areia = cores(hora)
    arte = moldura.copy()
    px = arte.load()
    noite = max(0.0, 1 - sum(alto) / 190)

    def dentro(x, y):
        return math.hypot(x - MEIO, y - MEIO) <= ALCANCE

    # Céu em faixas com retícula, do alto ao horizonte.
    for y in range(LADO):
        for x in range(LADO):
            if dentro(x, y):
                t = max(0.0, min(1.0, (y - 6) / 36)) ** 1.5
                t = math.floor(t * 6 + (BAYER[y % 4][x % 4] + .5) / 16) / 6
                px[x, y] = misturar(alto, baixo, t) + (255,)

    def por(dx, dy, cor):
        x, y = 32 + dx, 32 + dy
        if dentro(x, y):
            px[x, y] = cor + (255,)

    if noite > .25:
        for ex, ey, fase in ESTRELAS:
            por(ex, ey, misturar(alto, PRATA[3], noite * (1.5 if (indice // 2 + fase) % 2 else .8)))
    giro = volta(hora)
    sx, sy = lugar(giro)
    lx, ly = lugar(giro - 1)
    if sy < 20:
        sol(por, sx, sy, (CAMINHO[2] - sy) / CAMINHO[1])
    if ly < 20:
        lua(por, lx, ly)

    # Dunas: o que está abaixo do horizonte some atrás delas.
    for x in range(LADO):
        dx = x - 32
        crista = 32 + round(9.5 + 1.3 * math.sin(dx * .17 + .6))
        for y in range(crista, LADO):
            if dentro(x, y):
                fundo = (y - crista) / 16
                cor = misturar(areia, (14, 16, 30), .15 + fundo * .75)
                if y == crista:
                    cor = misturar(areia, baixo, .45)
                px[x, y] = cor + (255,)

    # Medalha do número, igual ao centro do sol antigo.
    aro = misturar(OURO[2], PRATA[1], noite * 1.4)
    for y in range(LADO):
        for x in range(LADO):
            r = math.hypot(x - MEIO, y - MEIO)
            if r <= MEDALHA:
                px[x, y] = misturar((14, 30, 46), (11, 18, 42), noite) + (255,)
            elif r <= MEDALHA + 1:
                luz = .8 - ((x - MEIO) + (y - MEIO)) / 60
                px[x, y] = tuple(min(255, round(c * luz)) for c in aro) + (255,)
            elif r <= MEDALHA + 2:
                px[x, y] = TINTA + (255,)
    return arte


def main():
    moldura = Image.open(PASTA / "sol.png").convert("RGBA")
    folha = Image.new("RGBA", (LADO * POR_LINHA, LADO * (QUADROS // POR_LINHA)))
    for indice in range(QUADROS):
        folha.paste(quadro(moldura, indice), (LADO * (indice % POR_LINHA), LADO * (indice // POR_LINHA)))
    folha.save(PASTA / "sol_lua.png")


if __name__ == "__main__":
    main()
