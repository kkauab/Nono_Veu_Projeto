"""Sons da tela inicial (25/12/2026): corda dedilhada abafada e pano, feitos do zero.

As notas saem do tema do jogo (hijaz de Ré, docs/MUSICAS.md). O ré que fecha o tema, a nona
nota, nunca toca aqui também: escolher soa em lá, e abrir o véu fica sem resolver.

    python tools/audio/build_title_ui.py
"""
from pathlib import Path
import wave
import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets/audio/ui"
A3, SOL3, FAS3, MIB3 = 220.0, 196.0, 185.0, 155.56
rng = np.random.default_rng(9)


def seconds(n):
    return np.arange(int(n * RATE)) / RATE


def band(noise, low, high):
    """Ruído só entre duas frequências, com bordas suaves."""
    spectrum, f = np.fft.rfft(noise), np.fft.rfftfreq(len(noise), 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(spectrum, len(noise))


def pluck(freq, length, damp=0.5, bright=0.35, position=0.18):
    """Corda de Karplus-Strong: ruído que circula e perde brilho a cada volta."""
    period = RATE / freq
    size = int(period)
    burst = band(rng.uniform(-1, 1, size * 8), 40, 1200 + 5200 * bright)[:size]
    burst -= np.roll(burst, int(size * position))          # onde o dedo puxa a corda
    out = np.zeros(int(length * RATE) + size + 2)
    out[:size] = burst
    loss = 0.001 ** (1 / (freq * damp * 2.2))              # some em ~damp*2 segundos
    fraction = period - size
    for i in range(size, len(out)):
        a, b = out[i - size], out[i - size - 1] if i > size else 0.0
        out[i] = loss * ((1 - fraction) * a + fraction * b) * .5 + loss * .5 * a
    out = out[: int(length * RATE)]
    # O corpo do instrumento: a nota em si, que a corda abafada quase não deixa ouvir.
    t = seconds(length)[: len(out)]
    body = sum(np.sin(2 * np.pi * freq * k * t) * g for k, g in [(1, 1), (2, .45), (3, .15)])
    body *= np.minimum(t / .004, 1) * np.exp(-t / damp * 2.6)
    out = band(out / np.abs(out).max(), 60, 3200) + body * .55
    return out / np.abs(out).max()


def cloth(length, rise, low, high):
    """Pano roçando: ruído em sopro, com a trama fazendo o grão."""
    t = seconds(length)
    body = band(rng.normal(size=len(t)), low, high)
    grain = 1 + .5 * band(rng.normal(size=len(t)), 8, 40) / .03
    shape = np.minimum(t / rise, 1) ** 1.6 * np.exp(-np.maximum(t - rise, 0) / (length - rise) * 5)
    out = body * np.clip(grain, .2, 2) * shape
    return out / np.abs(out).max()


def room(dry, length, wet):
    """Sala de pedra pequena: cauda curta e escura."""
    t = seconds(length)
    tail = band(rng.normal(size=len(t)), 150, 2600) * np.exp(-t / length * 6.0)
    tail[: int(.012 * RATE)] = 0
    size = len(dry) + len(tail)
    wash = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(tail, size), size)
    out = np.zeros(size)
    out[: len(dry)] = dry
    return out + wash / np.abs(wash).max() * np.abs(dry).max() * wet


def mix(length, *parts):
    out = np.zeros(int(length * RATE))
    for at, gain, sound in parts:
        start = int(at * RATE)
        sound = sound[: len(out) - start]
        out[start: start + len(sound)] += sound * gain
    return out


def save(name, sound, peak):
    fade = int(.03 * RATE)
    sound = sound / np.abs(sound).max() * peak
    sound[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", ""))
        out.writeframes((sound * 32767).astype("<i2").tobytes())
    print(name, round(len(sound) / RATE, 2), "s")


def build():
    # Passar por uma opção: cada linha do menu desce uma nota do tema.
    for index, note in enumerate([A3, SOL3, FAS3, MIB3]):
        dry = mix(.34, (0, .20, cloth(.12, .02, 900, 5200)), (.008, .8, pluck(note, .33, .16, .22)))
        save(f"titulo_passar_{index + 1}", room(dry, .30, .22), .50)
    # Escolher: a mesma corda aberta, com a oitava grave por baixo.
    dry = mix(1.0, (0, .22, cloth(.16, .02, 700, 4200)), (0, .75, pluck(A3 / 2, 1.0, .8, .25)),
              (.012, .7, pluck(A3, .98, .6, .4)), (.05, .32, pluck(A3 * 1.5, .9, .5, .4)))
    save("titulo_escolher", room(dry, .9, .32), .62)
    # Voltar: duas notas descendo, abafadas.
    dry = mix(.5, (0, .20, cloth(.14, .03, 600, 3200)), (0, .6, pluck(SOL3, .3, .16, .18)),
              (.085, .8, pluck(MIB3, .4, .2, .16)))
    save("titulo_voltar", room(dry, .35, .22), .50)
    # Abrir o véu: o pano corre, um grave cresce e a noite entra com três notas do tema.
    t = seconds(3.0)
    swell = np.sin(np.pi * np.clip(t / 2.6, 0, 1)) ** 2
    low = sum(np.sin(2 * np.pi * f * t + p) * g for f, p, g in [(55, 0, 1), (110.3, 1, .6), (164.8, 2, .3), (220.6, .5, .16)])
    sweep = cloth(2.2, 1.15, 260, 1500) + .5 * cloth(2.2, 1.35, 1400, 6000)
    dry = mix(3.0, (0, .42, low / np.abs(low).max() * swell), (0, .5, sweep),
              (.95, .30, pluck(A3, 1.9, .9, .4)), (1.25, .24, pluck(A3 * 16 / 15, 1.6, .8, .4)),
              (1.55, .30, pluck(A3 * 2, 1.4, 1.0, .5)))
    save("titulo_abrir", room(dry, 1.6, .38), .72)


if __name__ == "__main__":
    build()
