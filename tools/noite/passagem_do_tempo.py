"""Sol e lua grandes da animação de esperar na torre (scripts/ui/tower_wait_scene.gd).

Saída: assets/ui/icones_v1/torre/passagem.png, 3 células de 64 px: sol, sol com os raios
girados e lua. Mesmas paletas do relógio do HUD (sol_e_lua.py).

Uso: python3 tools/noite/passagem_do_tempo.py   (precisa do Pillow)
"""
import math

from PIL import Image

from sol_e_lua import OURO, PASTA, PRATA, TINTA

LADO = 64
MARES = ((-7, -3, 4.2), (-2, 6, 3.4), (-9, 6, 2.2), (-1, -10, 2.4), (-13, 0, 1.8))


def contorno(arte):
    px, sai = arte.load(), arte.copy()
    out = sai.load()
    for y in range(1, LADO - 1):
        for x in range(1, LADO - 1):
            if px[x, y][3] == 0 and any(px[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[x, y] = TINTA + (255,)
    return sai


def sol(giro):
    arte = Image.new("RGBA", (LADO, LADO))
    px = arte.load()
    for y in range(LADO):
        for x in range(LADO):
            dx, dy = x - 31.5, y - 31.5
            r = math.hypot(dx, dy)
            ang = (math.degrees(math.atan2(dy, dx)) + giro) % 30
            raio = min(ang, 30 - ang)
            # Doze raios, um comprido e um curto; os dois quadros trocam quais são os compridos.
            longo = int(((math.degrees(math.atan2(dy, dx)) + giro + 15) % 360) // 30) % 2 == 0
            fim = 28.5 if longo else 23.0
            if r <= 14.5:
                luz = -(dx + dy) / 14.5
                tom = 3 if luz > -.15 else 2 if luz > -.95 else 1
                if 12.6 < r and tom > 1:
                    tom -= 1
                px[x, y] = OURO[tom] + (255,)
            elif 17.0 < r <= fim:
                meia = 3.1 * (fim - r) / (fim - 17.0) + .55
                if math.radians(raio) * r <= meia:
                    px[x, y] = OURO[3 if r < 20 else 2 if r < 25 else 1] + (255,)
    return contorno(arte)


def lua():
    arte = Image.new("RGBA", (LADO, LADO))
    px = arte.load()
    for y in range(LADO):
        for x in range(LADO):
            dx, dy = x - 31.5, y - 31.5
            if math.hypot(dx, dy) > 19.5 or math.hypot(dx - 11.0, dy + 7.0) <= 15.5:
                continue
            tom = min(3, max(0, int((-dx * .75 - dy * .45) / 19.5 * 2 + 2.6)))
            if any(math.hypot(dx - mx, dy - my) <= mr for mx, my, mr in MARES):
                tom = max(0, tom - 1)
            px[x, y] = PRATA[tom] + (255,)
    return contorno(arte)


def main():
    folha = Image.new("RGBA", (LADO * 3, LADO))
    for indice, arte in enumerate((sol(0), sol(30), lua())):
        folha.paste(arte, (indice * LADO, 0))
    folha.save(PASTA.parent / "torre/passagem.png")


if __name__ == "__main__":
    main()
