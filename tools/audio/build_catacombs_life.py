"""Sons da vida das Catacumbas do Eco (docs/CATACUMBAS.md, scripts/world/catacombs_life.gd).

Python puro e determinístico, no mesmo estilo de build_ambient_places.py (semente fixa,
laço que termina onde começa). Não reescreve nenhum outro arquivo de som.

Saída, em assets/audio/ambient/:
  cata_lamento_loop.wav  choro baixo de duas vozes atrás da grade da Capela (laço de 16 s)
  cata_poco_passo.wav    um passo que sobe do fundo do poço: abafado e longe, depois perto
  cata_morcego.wav       o bater de asas de um morcego que foge
  cata_passo.wav         o passo de Senu que cumpre o que o poço já disse

Uso: python tools/audio/build_catacombs_life.py
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from build_ambient_and_music import Biquad, write_wav  # noqa: E402
from build_ambient_places import add_wrapped, loop_filter, loop_reverb, normalize, SR  # noqa: E402

ROOT = HERE.parents[1]
OUT = ROOT / 'assets/audio/ambient'


def build_lament() -> list[float]:
    """Duas carpideiras, longe: frases que descem devagar, com soluço e respiração."""
    seconds = 16.0
    size = int(seconds * SR)
    rng = random.Random(3105)
    voice = [0.0] * size
    # (início, duração, nota de partida, nota final, volume): as duas vozes se alternam.
    phrases = [(0.4, 2.6, 440.0, 330.0, 1.0), (3.6, 2.2, 392.0, 294.0, 0.7), (6.4, 3.0, 466.0, 311.0, 0.9),
               (10.0, 1.8, 415.0, 349.0, 0.6), (12.2, 2.8, 440.0, 294.0, 0.85)]
    for start, length, high, low, gain in phrases:
        count = int(length * SR)
        phase = 0.0
        event = []
        for k in range(count):
            t = k / SR
            p = t / length
            # Desce como um suspiro, com um tremor lento e um soluço no meio.
            pitch = high * (low / high) ** (p ** 1.4)
            pitch *= 1.0 + 0.018 * math.sin(2.0 * math.pi * 5.2 * t) + 0.03 * math.exp(-((p - 0.45) / 0.05) ** 2)
            phase += 2.0 * math.pi * pitch / SR
            tone = sum(math.sin(phase * h) / h ** 1.3 for h in range(1, 7))
            envelope = math.sin(math.pi * min(1.0, p * 1.15)) ** 1.5
            event.append(tone * envelope)
        add_wrapped(voice, int(start * SR), event, gain)
    # Vogal "a" aberta: dois formantes; o resto fica abafado pela grade.
    f1, f2 = Biquad('bp', 760.0, 3.0, SR), Biquad('bp', 1180.0, 4.0, SR)
    shaped = loop_filter(voice, lambda v: f1(v) * 1.0 + f2(v) * 0.6)
    breath = Biquad('bp', 1600.0, 0.8, SR)
    for i in range(size):
        t = i / SR
        shaped[i] += breath(rng.uniform(-1.0, 1.0)) * 0.05 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t / 4.0))
    behind = Biquad('lp', 1700.0, 0.7, SR)
    shaped = loop_filter(shaped, behind)
    return normalize(loop_reverb(shaped, 0.62), 0.5)


def thud(brightness: float) -> list[float]:
    """Um passo descalço na pedra."""
    rng = random.Random(int(brightness * 1000))
    size = int(0.16 * SR)
    low = Biquad('lp', 260.0 + 1400.0 * brightness, 0.8, SR)
    event = []
    for k in range(size):
        t = k / SR
        body = math.sin(2.0 * math.pi * 92.0 * t) * math.exp(-t / 0.035)
        grit = low(rng.uniform(-1.0, 1.0)) * math.exp(-t / 0.02)
        event.append(body * 0.8 + grit * (0.5 + brightness))
    return event


def build_well_step() -> list[float]:
    """O passo sobe: três repetições do fundo, cada uma mais perto e mais clara."""
    size = int(2.4 * SR)
    buffer = [0.0] * size
    for index, (start, bright, gain) in enumerate([(0.0, 0.0, 0.25), (0.42, 0.25, 0.45), (0.78, 0.55, 0.7), (1.05, 1.0, 1.0)]):
        event = thud(bright)
        for k, value in enumerate(event):
            if int(start * SR) + k < size:
                buffer[int(start * SR) + k] += value * gain
    tail = loop_reverb(buffer, 0.5)
    fade = int(0.3 * SR)
    for k in range(fade):
        tail[size - fade + k] *= 1.0 - k / fade
    return normalize(tail, 0.75)


def build_step() -> list[float]:
    size = int(0.6 * SR)
    buffer = thud(0.8) + [0.0] * (size - int(0.16 * SR))
    tail = loop_reverb(buffer, 0.3)
    fade = int(0.15 * SR)
    for k in range(fade):
        tail[size - fade + k] *= 1.0 - k / fade
    return normalize(tail, 0.7)


def build_bat() -> list[float]:
    rng = random.Random(77)
    size = int(0.7 * SR)
    air = Biquad('bp', 900.0, 0.9, SR)
    out = []
    for k in range(size):
        t = k / SR
        flap = max(0.0, math.sin(2.0 * math.pi * 17.0 * t)) ** 3
        out.append(air(rng.uniform(-1.0, 1.0)) * flap * math.exp(-t / 0.35))
    return normalize(out, 0.6)


def main() -> None:
    for name, build, loop in [('cata_lamento_loop', build_lament, True), ('cata_poco_passo', build_well_step, False), ('cata_morcego', build_bat, False), ('cata_passo', build_step, False)]:
        samples = build()
        path = OUT / (name + '.wav')
        write_wav(path, samples, SR, loop=loop)
        print('%-18s %6d amostras (%.1f s) -> %s' % (name, len(samples), len(samples) / SR, path.relative_to(ROOT)))


if __name__ == '__main__':
    main()
