"""Monta os GIFs de QA do Senu 3D+2D v1 a partir de qa/senu_3d2d_v1/quadros (Python puro).

python tools/senu_3d2d_v1/montar_gif.py
"""
import struct
import zlib
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
QA = ROOT / "qa/senu_3d2d_v1"


def read_png(path):
    data = path.read_bytes()
    pos, chunks = 8, {}
    idat = b""
    while pos < len(data):
        length, tag = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if tag == b"IHDR":
            chunks["ihdr"] = struct.unpack(">IIBBBBB", body)
        elif tag == b"IDAT":
            idat += body
        pos += 12 + length
    w, h, depth, ctype, _, _, interlace = chunks["ihdr"]
    assert depth == 8 and interlace == 0 and ctype in (2, 6)
    bpp = 4 if ctype == 6 else 3
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows, prev = [], bytearray(stride)
    i = 0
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
        rows.append([tuple(line[x * bpp:x * bpp + 3]) for x in range(w)])
        prev = line
    return rows


def lzw(indices, min_size=8):
    clear, end = 1 << min_size, (1 << min_size) + 1
    table = {bytes([i]): i for i in range(clear)}
    size, nxt = min_size + 1, end + 1
    out, bits, nbits = bytearray(), 0, 0

    def emit(code):
        nonlocal bits, nbits
        bits |= code << nbits
        nbits += size
        while nbits >= 8:
            out.append(bits & 255)
            bits >>= 8
            nbits -= 8

    emit(clear)
    w = b""
    for k in indices:
        wk = w + bytes([k])
        if wk in table:
            w = wk
            continue
        emit(table[w])
        if nxt < 4096:
            table[wk] = nxt
            nxt += 1
            if nxt > (1 << size) and size < 12:
                size += 1
        else:
            emit(clear)
            table = {bytes([i]): i for i in range(clear)}
            size, nxt = min_size + 1, end + 1
        w = bytes([k])
    if w:
        emit(table[w])
    emit(end)
    if nbits:
        out.append(bits & 255)
    return bytes(out)


def write_gif(frames, path, delays):
    counts = Counter(c for f in frames for row in f for c in row)
    palette = [c for c, _ in counts.most_common(256)]
    lookup, cache = {c: i for i, c in enumerate(palette)}, {}

    def index(c):
        if c in lookup:
            return lookup[c]
        if c not in cache:
            cache[c] = min(range(len(palette)), key=lambda i: sum((palette[i][j] - c[j]) ** 2 for j in range(3)))
        return cache[c]

    palette += [(0, 0, 0)] * (256 - len(palette))
    h, w = len(frames[0]), len(frames[0][0])
    out = bytearray(b"GIF89a" + struct.pack("<HHBBB", w, h, 0xF7, 0, 0))
    out += bytes(v for c in palette for v in c)
    out += b"\x21\xFF\x0BNETSCAPE2.0\x03\x01\x00\x00\x00"
    for frame, delay in zip(frames, delays):
        out += b"\x21\xF9\x04\x00" + struct.pack("<H", delay) + b"\x00\x00"
        out += b"\x2C" + struct.pack("<HHHHB", 0, 0, w, h, 0)
        data = lzw([index(c) for row in frame for c in row])
        out += b"\x08"
        for i in range(0, len(data), 255):
            block = data[i:i + 255]
            out += bytes([len(block)]) + block
        out += b"\x00"
    out += b"\x3B"
    path.write_bytes(out)


def crop_scale(rows, x0, y0, x1, y1, k):
    out = []
    for row in rows[y0:y1]:
        line = [c for c in row[x0:x1] for _ in range(k)]
        out.extend([line] * k)
    return out


def main():
    files = sorted((QA / "quadros").glob("f_*.png"))
    raw = [read_png(f) for f in files]
    delays = [3 if i % 3 else 4 for i in range(len(raw))]  # média de 30 qps
    write_gif([crop_scale(r, 0, 96, 640, 336, 1) for r in raw], QA / "senu_3d2d_v1_lado_a_lado.gif", delays)
    write_gif([crop_scale(r, 360, 150, 600, 290, 3) for r in raw], QA / "senu_3d2d_v1_novo_3x.gif", delays)
    print("GIF_OK", len(raw), "quadros")


if __name__ == "__main__":
    main()
