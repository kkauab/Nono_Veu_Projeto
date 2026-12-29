"""Ícone de "Esperar" no menu da torre, na paleta dos icones_v1.

Uso: python3 tools/noite/icones.py   (precisa do Pillow)
"""
from pathlib import Path

from PIL import Image

PASTA = Path(__file__).resolve().parents[2] / "assets/ui/icones_v1"
CORES = {"o": (210, 172, 109), "m": (147, 114, 66), "l": (244, 234, 214), "a": (255, 183, 77), "z": (95, 211, 243), "n": (120, 150, 214)}
DESENHOS = {
    "torre/torre_esperar": """
.......a........
...a.......a....
......ooo.......
.a...ooaoo...a..
....ooaaaoo.....
....oaalaao.....
mmmmmmmmmmmmmmmm
oooooooooooooooo
....llln........
...lln......z...
...ln...........
...lln...n......
....llnnl...z...
.....lll........
""",
}

for nome, desenho in DESENHOS.items():
    linhas = desenho.strip("\n").split("\n")
    lado = 16
    arte = Image.new("RGBA", (lado, lado))
    dx = (lado - max(map(len, linhas))) // 2
    dy = (lado - len(linhas)) // 2
    for y, linha in enumerate(linhas):
        for x, letra in enumerate(linha):
            if letra != ".":
                arte.putpixel((x + dx, y + dy), CORES[letra] + (255,))
    arte.save(PASTA / (nome + ".png"))
