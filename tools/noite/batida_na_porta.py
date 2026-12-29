"""Gera assets/audio/sfx/door_knock.wav: três batidas numa porta de madeira.

Uso: python3 tools/noite/batida_na_porta.py
"""
import math
import random
import struct
import wave
from pathlib import Path

TAXA = 44100
SAIDA = Path(__file__).resolve().parents[2] / "assets/audio/sfx/door_knock.wav"

random.seed(9)
amostras = [0.0] * int(TAXA * .85)
for inicio, forca in ((0.0, .8), (.19, .7), (.40, 1.0)):
    grave = 0.0
    for n in range(int(TAXA * .22)):
        t = n / TAXA
        # Corpo da madeira (três modos) e o estalo do nó do dedo.
        corpo = sum(a * math.sin(math.tau * f * t) * math.exp(-t * q) for f, a, q in ((138, .9, 26), (231, .55, 34), (412, .28, 52)))
        grave += .22 * (random.uniform(-1, 1) - grave)
        estalo = grave * math.exp(-t * 190) * 1.5
        amostras[int(inicio * TAXA) + n] += forca * (corpo + estalo) * min(1.0, t / .0012)
pico = max(abs(a) for a in amostras)
with wave.open(str(SAIDA), "wb") as arquivo:
    arquivo.setnchannels(1)
    arquivo.setsampwidth(2)
    arquivo.setframerate(TAXA)
    arquivo.writeframes(b"".join(struct.pack("<h", round(a / pico * .7 * 32767)) for a in amostras))
