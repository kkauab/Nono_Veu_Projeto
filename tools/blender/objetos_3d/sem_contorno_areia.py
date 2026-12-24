"""Tira o contorno preto da areia de uma peça e mistura a borda com o chão (24/12).

Uso: python sem_contorno_areia.py <pasta> <peça>   (ex.: qa/objetos_3d/bairros_v1 ilha_tora)
Precisa do render <peça>.png (com areia) e <peça>_sem_areia.png (só o objeto, mesmo enquadramento). O que está
no primeiro e não no segundo é areia: o contorno dela some, a borda fica meio transparente e a faixa seguinte
um pouco menos. O contorno do objeto em si fica como está. Grava por cima de <peça>.png.
"""
import struct
import sys
import zlib
from pathlib import Path

CONTORNO = (16, 13, 11)


def ler(path):
    data = Path(path).read_bytes()
    pos, idat, ihdr = 8, b"", None
    while pos < len(data):
        n, tag = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if tag == b"IHDR":
            ihdr = struct.unpack(">IIBBBBB", body)
        elif tag == b"IDAT":
            idat += body
        pos += 12 + n
    w, h, depth, ctype = ihdr[:4]
    assert depth == 8 and ctype == 6, "precisa de RGBA 8 bits"
    raw = zlib.decompress(idat)
    stride, bpp = w * 4, 4
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append([list(line[x * 4:x * 4 + 4]) for x in range(w)])
        prev = line
    return rows


def gravar(path, rows):
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(v for p in r for v in p) for r in rows)

    def ch(t, b):
        return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b) & 0xffffffff)
    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                           + ch(b"IDAT", zlib.compress(raw, 9)) + ch(b"IEND", b""))


def main(pasta, peca):
    pasta = Path(pasta)
    cheio = ler(pasta / f"{peca}.png")
    objeto = ler(pasta / f"{peca}_sem_areia.png")
    h, w = len(cheio), len(cheio[0])
    areia = [[cheio[y][x][3] > 0 and objeto[y][x][3] == 0 for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if areia[y][x] and tuple(cheio[y][x][:3]) == CONTORNO:
                cheio[y][x][3] = 0
    vazio = [[cheio[y][x][3] == 0 for x in range(w)] for y in range(h)]

    def perto(y, x):
        return any(0 <= y + dy < h and 0 <= x + dx < w and vazio[y + dy][x + dx] for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)))
    borda = [(y, x) for y in range(h) for x in range(w) if areia[y][x] and not vazio[y][x] and perto(y, x)]
    for y, x in borda:
        cheio[y][x][3] = 120
        vazio[y][x] = True
    for y in range(h):
        for x in range(w):
            if areia[y][x] and cheio[y][x][3] == 255 and perto(y, x):
                cheio[y][x][3] = 205
    gravar(pasta / f"{peca}.png", cheio)
    print("SEM_CONTORNO", peca, len(borda), "px de borda")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
