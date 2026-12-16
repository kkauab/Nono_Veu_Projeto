"""Ícones da fase 4 (inscrições; Gustavo, 15/12/2026).

Desenhados à mão em 16 px, no estilo dos ícones da torre do Kauã (traço fino, paleta curta
de ouro, bronze, marfim e uma cor própria). Gera:

- torre/torre_inscricao.png  (16 px): opção Inscrição do menu da torre;
- glifos/glifo_<id>.png      (16 px): os quatro glifos, no painel da torre;
- glifos/glifo_<id>_32.png   (32 px, ampliação 2x sem suavizar): inventário.

Não usa PIL: escreve o PNG com zlib, então roda em qualquer Python 3.
Uso: python gerar_glifos.py [pasta]   (padrão: assets/ui/icones_v1/)
"""
import os
import struct
import sys
import zlib

# Paleta dos ícones da torre (assets/ui/icones_v1/torre/).
PALETTE = {
    ".": None,
    "G": "cfac70",  # ouro
    "B": "967646",  # bronze
    "b": "785434",  # bronze escuro
    "i": "f1e8d3",  # marfim
    "c": "5cd6f0",  # turquesa
    "C": "cdf8ff",  # turquesa clara
    "w": "3a9fc0",  # água funda
    "o": "e07a3c",  # brasa
    "O": "ffbe5a",  # chama
    "J": "8fe3b8",  # jade (Thoth)
    "j": "4f9e7c",  # jade escuro
    "v": "a58cf0",  # violeta (Apep)
    "V": "6a55a8",  # violeta escuro
}

ICONS = {
    # Um cartucho com dois sinais e o cinzel que os grava.
    "torre/torre_inscricao": [
        "................",
        "....GGGGG....b..",
        "...G.....G..b...",
        "...G.iii.G.b....",
        "...G.....Gi.....",
        "...G..c..G......",
        "...G.ccc.G......",
        "...G..c..G......",
        "...G.....G......",
        "...G.iii.G......",
        "...G.....G......",
        "....GGGGG.......",
        "................",
        "..BBBBBBBBB.....",
        "................",
        "................",
    ],
    # Fogo de Sekhmet: a chama da leoa sobre o altar.
    "glifos/glifo_sekhmet": [
        "................",
        ".......o........",
        "......oo........",
        "......oOo....o..",
        ".....oOOo...oo..",
        ".....oOiOo.oOo..",
        "....oOiiOooOo...",
        "....oOiiiOOOo...",
        "...oOOiiiiOOo...",
        "...oOiiiiiOOo...",
        "...oOOiiiiOo....",
        "....oOOiiOOo....",
        ".....ooOOoo.....",
        "................",
        "..GGGGGGGGGGG...",
        "................",
    ],
    # Água de Hapi: o sinal da água, três linhas em ziguezague.
    "glifos/glifo_hapi": [
        "................",
        "................",
        "...C...C...C....",
        "..C.C.C.C.C.C...",
        ".C...C...C...C..",
        "................",
        "...c...c...c....",
        "..c.c.c.c.c.c...",
        ".c...c...c...c..",
        "................",
        "...w...w...w....",
        "..w.w.w.w.w.w...",
        ".w...w...w...w..",
        "................",
        "..GGGGGGGGGGG...",
        "................",
    ],
    # Mente de Thoth: a cabeça do íbis sob o disco da lua.
    "glifos/glifo_thoth": [
        "................",
        "........GGG.....",
        ".......G...G....",
        "........GGG.....",
        "................",
        "........JJJJ....",
        ".......JJJJJJ...",
        "......JiJJJJJ...",
        "....jjJJJJJJJ...",
        "...jj....JJJJ...",
        "..jj......JJJ...",
        "..j.......JJ....",
        ".j........JJ....",
        "..........JJJ...",
        ".........GGGGG..",
        "................",
    ],
    # Sombra de Apep: a serpente do caos, enrolada e de cabeça erguida.
    "glifos/glifo_apep": [
        "................",
        "..........vv....",
        ".........vvvv...",
        ".........viVv...",
        "..........vV....",
        "...........vV...",
        "....vvvv....vV..",
        "...vVVVVv...vV..",
        "..vV....Vv.vV...",
        "..vV.....VvV....",
        "..vV......V.....",
        "...vV...........",
        "....vVv....vv...",
        ".....VVvvvvV....",
        "................",
        "................",
    ],
}


def _png(path, rows, scale=1):
    size = len(rows) * scale
    raw = bytearray()
    for row in rows:
        line = bytearray()
        for char in row:
            hex_color = PALETTE[char]
            pixel = bytes(4) if hex_color is None else bytes.fromhex(hex_color) + b"\xff"
            line += pixel * scale
        for _ in range(scale):
            raw += b"\x00" + line

    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)))
        handle.write(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
        handle.write(chunk(b"IEND", b""))


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "assets", "ui", "icones_v1")
    for name, rows in ICONS.items():
        assert len(rows) == 16 and all(len(row) == 16 for row in rows), name
        _png(os.path.join(out, name + ".png"), rows)
        if name.startswith("glifos/"):
            _png(os.path.join(out, name + "_32.png"), rows, 2)
    print("ícones da fase 4:", len(ICONS))


if __name__ == "__main__":
    main()
