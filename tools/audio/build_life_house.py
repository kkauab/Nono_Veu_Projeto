"""Som da Casa da Vida (docs/CASA_DA_VIDA.md, scripts/world/life_house_life.gd).

Python puro e determinístico, no estilo de build_catacombs_life.py. Não reescreve outro som.

Saída, em assets/audio/ambient/:
  vida_calamo.wav  um cálamo risca o papiro numa sala vizinha: três palavras e um ponto
  vida_espelho.wav o disco de bronze gira no pé de pedra e assenta
  vida_estante.wav a estante corre no trilho de bronze (laço)
  vida_batente.wav a estante bate no fim do trilho
  vida_olho.wav    a luz acerta o Olho: três sinos de vidro que sobem
  vida_placa.wav   a placa sai do suporte e soa na mão
  vida_pano.wav    o linho estica, o cordão trava e o devolve

Uso: python tools/audio/build_life_house.py
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from build_ambient_and_music import Biquad, write_wav  # noqa: E402
from build_ambient_places import loop_reverb, normalize, SR  # noqa: E402

ROOT = HERE.parents[1]
OUT = ROOT / 'assets/audio/ambient'


def stroke(rng: random.Random, seconds: float, pitch: float) -> list[float]:
    """Um traço: ruído áspero que abre e fecha, com o grão das fibras."""
    grain = Biquad('bp', pitch, 1.6, SR)
    body = Biquad('bp', pitch * .42, 1.2, SR)
    out = []
    for k in range(int(seconds * SR)):
        p = k / (seconds * SR)
        noise = rng.uniform(-1.0, 1.0)
        fibre = 0.55 + 0.45 * math.sin(2.0 * math.pi * (95.0 + 40.0 * p) * k / SR) ** 2
        out.append((grain(noise) + body(noise) * .5) * fibre * math.sin(math.pi * p) ** .6)
    return out


def build_reed() -> list[float]:
    rng = random.Random(910)
    size = int(4.2 * SR)
    buffer = [0.0] * size
    at = 0.1
    for word in (5, 7, 4):
        for _ in range(word):
            seconds = rng.uniform(.06, .19)
            event = stroke(rng, seconds, rng.uniform(1900.0, 3100.0))
            gain = rng.uniform(.55, 1.0)
            for k, value in enumerate(event):
                buffer[int(at * SR) + k] += value * gain
            at += seconds + rng.uniform(.02, .06)
        at += rng.uniform(.3, .45)
    far = Biquad('lp', 3400.0, .7, SR)
    out = loop_reverb([far(value) for value in buffer], .22)
    fade = int(.3 * SR)
    for k in range(fade):
        out[size - fade + k] *= 1.0 - k / fade
    return normalize(out, .55)


def ring(out: list[float], at: float, freq: float, decay: float, gain: float, attack: float = .002) -> None:
    """Um parcial de bronze ou vidro que se apaga."""
    start = int(at * SR)
    for k in range(start, len(out)):
        t = (k - start) / SR
        out[k] += gain * math.sin(2.0 * math.pi * freq * t) * math.exp(-t / decay) * min(1.0, t / attack)


def knock(out: list[float], rng: random.Random, at: float, freq: float, decay: float, gain: float) -> None:
    """Uma pancada seca: corpo grave e um estalo de madeira."""
    body = Biquad('bp', freq, 2.2, SR)
    crack = Biquad('bp', freq * 7.0, 1.1, SR)
    start = int(at * SR)
    for k in range(start, len(out)):
        t = (k - start) / SR
        noise = rng.uniform(-1.0, 1.0)
        out[k] += gain * (body(noise) * 5.0 * math.exp(-t / decay) + crack(noise) * math.exp(-t / .012))


def close(out: list[float], seconds: float = .05) -> list[float]:
    fade = int(seconds * SR)
    for k in range(fade):
        out[len(out) - fade + k] *= 1.0 - k / fade
    return out


def build_mirror() -> list[float]:
    rng = random.Random(911)
    out = [0.0] * int(.62 * SR)
    grit = Biquad('bp', 900.0, 1.0, SR)
    for k in range(int(.26 * SR)):
        p = k / (.26 * SR)
        grit.set(700.0 + 700.0 * p, 1.3)
        grain = .5 + .5 * math.sin(2.0 * math.pi * 46.0 * k / SR) ** 2
        out[k] += grit(rng.uniform(-1.0, 1.0)) * grain * math.sin(math.pi * p) ** .5 * .9
    knock(out, rng, .25, 210.0, .03, .35)
    for freq, decay, gain in ((1244.0, .16, .10), (1871.0, .11, .07), (2790.0, .07, .04)):
        ring(out, .25, freq, decay, gain)
    return normalize(close(out), .5)


def build_shelf() -> list[float]:
    """Pouco mais de um segundo que emenda: ronco das rodas e um rangido lento de cedro."""
    rng = random.Random(912)
    size, extra = int(1.2 * SR), int(.15 * SR)
    low, mid = Biquad('lp', 190.0, .8, SR), Biquad('bp', 620.0, 1.4, SR)
    raw = []
    for k in range(size + extra):
        t = k / SR
        noise = rng.uniform(-1.0, 1.0)
        wheel = .7 + .3 * math.sin(2.0 * math.pi * 7.5 * t)
        sway = math.sin(2.0 * math.pi * 1.6667 * t)
        creak = math.sin(2.0 * math.pi * 236.0 * t + 4.2 * sway) * max(0.0, sway) ** 3
        raw.append(low(noise) * 3.2 * wheel + mid(noise) * .5 * wheel + creak * .06)
    out = raw[:size]
    for k in range(extra):
        p = k / extra
        out[k] = raw[k] * math.sqrt(p) + raw[size + k] * math.sqrt(1.0 - p)
    return normalize(out, .5)


def build_stop() -> list[float]:
    rng = random.Random(913)
    out = [0.0] * int(.42 * SR)
    knock(out, rng, .0, 96.0, .07, 1.0)
    knock(out, rng, .055, 150.0, .035, .35)
    for freq, gain in ((522.0, .05), (811.0, .03)):
        ring(out, .0, freq, .06, gain)
    return normalize(close(out), .7)


def build_eye() -> list[float]:
    out = [0.0] * int(1.9 * SR)
    for at, base in ((.0, 587.33), (.11, 880.0), (.22, 1174.66)):
        for ratio, decay, gain in ((1.0, .55, .30), (2.0, .35, .12), (2.76, .22, .06), (5.4, .09, .03)):
            ring(out, at, base * ratio, decay, gain, .006)
    return normalize(close(loop_reverb(out, .2), .4), .5)


def build_plate() -> list[float]:
    rng = random.Random(914)
    out = [0.0] * int(.95 * SR)
    knock(out, rng, .0, 260.0, .02, .3)
    for freq, decay, gain in ((698.46, .30, .22), (1046.5, .24, .16), (1568.0, .16, .08), (2637.0, .08, .04)):
        ring(out, .05, freq, decay, gain, .003)
    return normalize(close(out, .2), .5)


def build_cloth() -> list[float]:
    """O pano range ao esticar, o cordão trava com um baque surdo e o linho bate de volta."""
    rng = random.Random(915)
    out = [0.0] * int(.72 * SR)
    fibre = Biquad('bp', 900.0, 1.6, SR)
    for k in range(int(.24 * SR)):
        p = k / (.24 * SR)
        fibre.set(700.0 + 1500.0 * p, 2.2)
        grain = max(0.0, math.sin(2.0 * math.pi * (38.0 + 60.0 * p) * k / SR)) ** 3
        out[k] += fibre(rng.uniform(-1.0, 1.0)) * (.25 + grain) * p ** .7 * 1.5
    knock(out, rng, .24, 170.0, .045, .9)
    for freq, decay, gain in ((196.0, .11, .30), (294.0, .07, .16), (441.0, .04, .08)):
        ring(out, .24, freq, decay, gain)
    for at, gain in ((.36, .5), (.47, .25)):
        flap = Biquad('bp', 520.0, .8, SR)
        for k in range(int(.09 * SR)):
            p = k / (.09 * SR)
            out[int(at * SR) + k] += flap(rng.uniform(-1.0, 1.0)) * math.sin(math.pi * p) ** 2 * gain * 1.6
    return normalize(close(out), .7)


def main() -> None:
    for name, build, loop in (('calamo', build_reed, False), ('espelho', build_mirror, False), ('estante', build_shelf, True),
                              ('batente', build_stop, False), ('olho', build_eye, False), ('placa', build_plate, False),
                              ('pano', build_cloth, False)):
        path = OUT / ('vida_%s.wav' % name)
        samples = build()
        write_wav(path, samples, SR, loop)
        print('%s: %.1f s' % (path.relative_to(ROOT), len(samples) / SR))


if __name__ == '__main__':
    main()
