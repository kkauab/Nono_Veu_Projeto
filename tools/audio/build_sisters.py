"""Sons das Irmãs do Eco, a chefe das Catacumbas (scripts/actors/echo_sisters.gd).

Python puro e determinístico: voz de carpideira por soma de harmônicos sob formantes, e
linho, areia e pedra por ruído filtrado. Nada é baixado e nenhum outro som é reescrito.

Saída, em assets/audio/bosses/irmas/ (mono, 16 bits, 44100 Hz, como os sons de combate):
  irmas_aviso      preparo: o fôlego sobe e prende
  irmas_linho      a faixa de luto estala e ainda bate no ar
  irmas_cortejo    o corpo que avança, arrastado na pedra
  irmas_po         o chão cede e o pó escorre
  irmas_pranto     o grito, com a parte forte nos 0,80 s da onda
  irmas_coro       uma batida no peito e outra no chão
  irmas_nome       a mão apaga um sinal; cabe entre duas batidas de 0,33 s
  irmas_eco        o contato do eco: oco, baixo, sem ataque
  irmas_troca      a sombra corre de 0,50 a 1,08 s e a voz muda de dona em 1,08 s
  irmas_dano       carne e pano, por cima do som comum de acerto
  irmas_atravessa  a arma passa pela tinta
  irmas_queda      duas vozes acabam na mesma nota e viram areia

O volume já é o de jogo: toque a 0 dB. Tabes e Sebat usam o mesmo arquivo, com altura de
0,85 a 1,15. Os golpes têm a pancada no começo, porque o código os toca no contato.

Uso: python tools/audio/build_sisters.py
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from build_combat_sfx import Biquad, SR, decay, mix, noise, swell, thump, write_wav  # noqa: E402

OUT = HERE.parents[1] / 'assets/audio/bosses/irmas'
PEAK_DB = -3.2

# Formantes de mulher adulta: (Hz, ganho, Q).
VOWELS = {
    'a': ((850, 1.0, 5), (1350, .7, 7), (2850, .28, 9), (3900, .14, 9)),
    'o': ((520, 1.0, 5), (930, .55, 7), (2700, .10, 9), (3800, .05, 9)),
    'u': ((390, 1.0, 4), (820, .28, 7), (2600, .04, 9), (3700, .02, 9)),
    'grito': ((900, 1.0, 3), (1600, .95, 4), (3000, .85, 5), (4100, .45, 6)),
}


def line(points):
    """Curva por pontos (segundo, valor), com passagem suave entre eles."""
    def at(s):
        if s <= points[0][0]:
            return points[0][1]
        for (s0, v0), (s1, v1) in zip(points, points[1:]):
            if s < s1:
                t = (s - s0) / (s1 - s0)
                return v0 + (v1 - v0) * t * t * (3 - 2 * t)
        return points[-1][1]
    return at


def wander(rng, rate):
    """Valor de -1 a 1 que passeia sem se repetir, `rate` vezes por segundo."""
    knots = [rng.uniform(-1, 1) for _ in range(int(rate * 4) + 4)]

    def at(s):
        i = int(s * rate)
        t = s * rate - i
        t = t * t * (3 - 2 * t)
        return knots[i % len(knots)] * (1 - t) + knots[(i + 1) % len(knots)] * t
    return at


def voice(rng, seconds, pitch, loud, vowels, rough=None, breath=.1, vibrato=.012, tilt=1.1):
    """Voz cantada: `pitch` em Hz, `loud` e `rough` de 0 a 1, `vowels` = ((segundo, vogal), ...)."""
    morph = line([(s, float(i)) for i, (s, _) in enumerate(vowels)])
    drift, shake, rasp = wander(rng, 9), wander(rng, 31), wander(rng, 140)
    air = [Biquad('bp', f, 2.5) for f, _, _ in VOWELS[vowels[0][1]][:3]]
    rate = rng.uniform(5.0, 6.0)
    count, phase, gains, steps = int(seconds * SR), 0.0, [], []
    out = []
    for i in range(count):
        s = i / SR
        if i % 64 == 0:
            m = morph(s)
            a, b = VOWELS[vowels[int(m)][1]], VOWELS[vowels[min(int(m) + 1, len(vowels) - 1)][1]]
            t = m - int(m)
            tract = [tuple(x + (y - x) * t for x, y in zip(p, q)) for p, q in zip(a, b)]
            f0 = pitch(s) * (1 + vibrato * math.sin(math.tau * rate * s) + .010 * drift(s) + .005 * shake(s))
            target = []
            for h in range(1, min(30, int(9500 / f0)) + 1):
                f = f0 * h
                body = .04 + sum(g / math.sqrt(1 + (q * (f / c - c / f)) ** 2) for c, g, q in tract)
                target.append(body * h ** -tilt)
            target += [0.0] * (30 - len(target))
            gains = gains or target[:]
            steps = [(y - x) / 64 for x, y in zip(gains, target)]
            edge = rough(s) if rough else 0.0
            for f, (c, _, _) in zip(air, tract):
                f.set(c, 2.5)
        phase += math.tau * f0 / SR
        value = 0.0
        for h in range(30):
            gains[h] += steps[h]
            if gains[h] > .0005:
                value += math.sin(phase * (h + 1)) * gains[h]
        # Garganta rasgada: um período mais forte que o outro, e um tremor irregular.
        value *= 1 - edge * (.30 + .30 * math.sin(phase * .5) + .30 * rasp(s))
        hiss = rng.uniform(-1, 1)
        value += sum(f(hiss) for f in air) * breath
        out.append(value * loud(s))
    return out


def flaps(rng, seconds, times, tone, length=.022):
    """Batidas soltas de um pano: (segundo, força), cada vez mais surdas."""
    layers = [([0.0] * int(seconds * SR), 0, 0)]
    for i, (at, force) in enumerate(times):
        dull = tone * .86 ** i
        layers.append((noise(rng, length * 5, 'bp', dull, .8, env=decay(length, .004)), at, force))
    return mix(*layers)


def sand(rng, seconds, density, env, center=4200.0):
    """Grãos: estalidos minúsculos e irregulares sobre um chiado fraco."""
    fine, coarse = Biquad('bp', center, 1.1), Biquad('bp', center * .5, 1.4)
    out = []
    for i in range(int(seconds * SR)):
        s = i / SR
        grain = rng.uniform(-1, 1) * rng.random() ** 2 * 9 if rng.random() < density / SR else 0.0
        out.append((fine(grain + rng.uniform(-.10, .10)) + coarse(grain) * .7) * env(s))
    return out


def drag(rng, seconds, env, center=520.0):
    """Peso arrastado na pedra: prende e solta, sem nota."""
    grip = wander(rng, 46)
    low, mid = Biquad('bp', center, .9), Biquad('bp', center * 2.7, 1.1)
    out = []
    for i in range(int(seconds * SR)):
        s = i / SR
        hiss = rng.uniform(-1, 1)
        out.append((low(hiss) + mid(hiss) * .45) * env(s) * (.55 + .45 * grip(s)))
    return out


def tomb(samples, wet, tail=.5):
    """Pedra em volta: reflexos curtos e uma cauda escura. Só soma, não atrasa o golpe."""
    size = len(samples) + int(tail * SR)
    dark = Biquad('lp', 1900, .6)
    source = [dark(v) for v in samples] + [0.0] * (size - len(samples))
    combs = [0.0] * size
    for ms, back in ((29.7, .70), (37.1, .67), (41.1, .65), (43.7, .63)):
        n = int(ms * SR / 1000)
        lane = [0.0] * size
        for i in range(n, size):
            lane[i] = source[i - n] + lane[i - n] * back
            combs[i] += lane[i]
    n = int(.005 * SR)
    diffuse = [0.0] * size
    for i in range(size):
        diffuse[i] = -.6 * combs[i] + (combs[i - n] + .6 * diffuse[i - n] if i >= n else 0.0)
    return [(samples[i] if i < len(samples) else 0.0) + diffuse[i] * wet * .3 for i in range(size)]


def loudness(samples, window=.4):
    """Volume percebido: maior trecho de 400 ms com a curva K da BS.1770, em LUFS."""
    def run(x, b0, b1, b2, a1, a2):
        x1 = x2 = y1 = y2 = 0.0
        for v in x:
            y = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2, x1, y2, y1 = x1, v, y1, y
            yield y
    k, q, high = math.tan(math.pi * 1681.9745 / SR), .7071752, 10 ** (3.99984 / 20)
    band, d = high ** .4996668, 1 + k / q + k * k
    shelf = run(samples + [0.0] * int(window * SR), (high + band * k / q + k * k) / d, 2 * (k * k - high) / d,
                (high - band * k / q + k * k) / d, 2 * (k * k - 1) / d, (1 - k / q + k * k) / d)
    k, q = math.tan(math.pi * 38.13547 / SR), .5003270
    d = 1 + k / q + k * k
    squares = [v * v for v in run(shelf, 1.0, -2.0, 1.0, 2 * (k * k - 1) / d, (1 - k / q + k * k) / d)]
    n, total, best = int(window * SR), 0.0, 0.0
    for i, v in enumerate(squares):
        total += v - (squares[i - n] if i >= n else 0.0)
        best = max(best, total)
    return -.691 + 10 * math.log10(max(best / n, 1e-12))


def finish(samples, target, fade_in=.002, fade_out=.03):
    """Tira o grave parado, apara o silêncio, zera as pontas e acerta o volume."""
    still = Biquad('hp', 40, .7)
    samples = [still(v) for v in samples]
    top = max(abs(v) for v in samples)
    end = len(samples)
    while abs(samples[end - 1]) < top * .0015:
        end -= 1
    samples = samples[:end]
    for i in range(int(fade_in * SR)):
        samples[i] *= .5 - .5 * math.cos(math.pi * i / (fade_in * SR))
    for i in range(int(fade_out * SR)):
        samples[-1 - i] *= .5 - .5 * math.cos(math.pi * i / (fade_out * SR))
    limit = 10 ** (PEAK_DB / 20)
    knee = limit * .7
    for _ in range(4):
        gain = 10 ** ((target - loudness(samples)) / 20)
        samples = [v * gain for v in samples]
        if max(abs(v) for v in samples) <= limit:
            break
        # Só a ponta da pancada é arredondada; abaixo de 70% do teto nada muda.
        samples = [v if abs(v) < knee else math.copysign(knee + (limit - knee) * math.tanh((abs(v) - knee) / (limit - knee)), v)
                   for v in samples]
    return samples


# --- os doze sons ------------------------------------------------------------

def warning(rng):
    length = .60
    rise = lambda s: (s / length) ** 1.5 * min(1.0, (length - s) / .05)
    hum = voice(rng, length, line([(0, 262), (.35, 330), (length, 494)]), rise, ((0, 'u'), (length, 'o')), breath=.25)
    gasp = noise(rng, length, 'bp', q=1.6, env=rise, sweep=lambda t: 420 + 1500 * t ** 1.5)
    return mix((hum, 0, 1.0), (gasp, 0, .9), (flaps(rng, length, [(.05, .5), (.21, .4)], 900), 0, .35))


def linen(rng):
    whip = noise(rng, .10, 'bp', q=1.1, env=swell(.10, .35), sweep=lambda t: 600 + 2100 * math.sin(math.pi * t))
    crack = mix((noise(rng, .05, 'bp', 2600, .7, env=decay(.006, .0015)), 0, 1.3),
                (noise(rng, .16, 'bp', 820, .8, env=decay(.030, .002)), 0, 1.6))
    tail = flaps(rng, .42, [(.03, .9), (.085, .65), (.15, .45), (.225, .28), (.31, .15)], 1150)
    return tomb(mix((whip, 0, 1.0), (crack, .030, 1.0), (tail, .03, 1.6), (thump(150, 78, .02, .045, .2), .03, .13)), .35, .25)


def procession(rng):
    rush = noise(rng, .42, 'bp', q=.9, env=swell(.42, .16, 1.0), sweep=lambda t: 380 + 1000 * math.sin(math.pi * min(1, t * 1.6)))
    scrape = drag(rng, .55, line([(0, 0), (.03, 1), (.18, .8), (.55, 0)]))
    feet = mix(*[(thump(130, 70, .02, .045, .25), at, g) for at, g in ((.012, 1.0), (.105, .7), (.19, .4))])
    moan = voice(rng, .5, line([(0, 247), (.5, 185)]), line([(0, 0), (.05, 1), (.2, .7), (.5, 0)]), ((0, 'o'), (.5, 'u')), breath=.2)
    return tomb(mix((rush, 0, 1.2), (scrape, 0, 1.3), (feet, 0, .30), (moan, 0, .34),
                    (sand(rng, .6, 900, line([(0, 0), (.05, 1), (.6, 0)])), 0, .5)), .4, .3)


def dust(rng):
    sink = mix((thump(125, 64, .035, .11, .5), 0, 1.0), (noise(rng, .3, 'bp', 340, .8, env=decay(.06, .003)), 0, 2.2))
    crumble = drag(rng, .5, line([(0, 0), (.02, 1), (.15, .5), (.5, 0)]), 430)
    pour = sand(rng, 1.0, 1500, line([(0, .3), (.12, 1), (.45, .5), (1.0, 0)]), 3600)
    return tomb(mix((sink, 0, 1.0), (crumble, .01, 1.1), (pour, .03, .85)), .4, .2)


def scream(rng):
    length = 1.45
    # Sobe de um salto, segura rasgado enquanto o anel corre e quebra em soluço no fim.
    pitch = line([(0, 494), (.14, 831), (.55, 880), (.80, 740), (.86, 860), (.98, 560), (length, 330)])
    loud = line([(0, 0), (.045, .9), (.16, 1), (.66, .95), (.82, .45), (.88, .62), (1.05, .30), (length, 0)])
    rough = line([(0, .5), (.2, 1), (.7, .8), (1.0, .3)])
    vowels = ((0, 'a'), (.10, 'grito'), (.75, 'grito'), (length, 'o'))
    first = voice(rng, length, pitch, loud, vowels, rough, .30, .020, .30)
    # A irmã grita quase na mesma nota: a diferença bate, e é isso que incomoda.
    second = voice(rng, length, lambda s: pitch(max(0, s - .035)) * 1.055, lambda s: loud(max(0, s - .035)), vowels, rough, .20, .026, .40)
    chest = voice(rng, length, lambda s: pitch(s) * .5, loud, vowels, rough, .1, .012, .60)
    burst = noise(rng, .3, 'bp', 1500, .7, env=decay(.06, .004))
    return tomb(mix((first, 0, 1.0), (second, 0, .62), (chest, 0, .45), (burst, 0, .5)), .55, .7)


def chorus(rng):
    chest = mix((thump(185, 98, .018, .045, .25), 0, .7), (noise(rng, .1, 'bp', 760, .9, env=decay(.014, .0015)), 0, 1.6))
    ground = mix((thump(130, 66, .03, .085, .4), 0, 1.0), (noise(rng, .2, 'bp', 380, .8, env=decay(.035, .002)), 0, 1.6),
                 (sand(rng, .28, 1100, decay(.07, .004)), 0, .8))
    grunt = voice(rng, .3, line([(0, 262), (.3, 196)]), line([(0, 0), (.025, 1), (.10, .55), (.3, 0)]), ((0, 'o'), (.3, 'u')),
                  line([(0, .6), (.3, .2)]), .35)
    return tomb(mix((chest, 0, .8), (ground, .060, 1.0), (grunt, .015, .42)), .45, .25)


def name(rng):
    env = line([(0, 0), (.022, 1), (.12, .75), (.30, 0)])
    wipe = noise(rng, .30, 'bp', q=1.0, env=env, sweep=lambda t: 2500 - 1700 * t)
    # Sussurro sem voz: a boca vai do "a" ao "u" e o nome não chega a sair.
    lips = [Biquad('bp', 850, 5), Biquad('bp', 1350, 5)]
    whisper = []
    for i in range(int(.26 * SR)):
        t = i / (.26 * SR)
        if i % 64 == 0:
            lips[0].set(850 - 440 * t, 5)
            lips[1].set(1350 - 520 * t, 5)
        hiss = rng.uniform(-1, 1)
        whisper.append((lips[0](hiss) + lips[1](hiss)) * math.sin(math.pi * t) ** 1.3)
    return mix((wipe, 0, 1.0), (drag(rng, .28, env, 600), 0, .9), (whisper, .02, 1.5),
               (thump(135, 74, .02, .05, .25), .004, .24), (sand(rng, .32, 1300, line([(0, .2), (.05, 1), (.32, 0)])), 0, .6))


def echo(rng):
    env = line([(0, 0), (.028, 1), (.11, .55), (.42, 0)])
    hollow = mix(*[(noise(rng, .42, 'bp', f, 3.2, env=env), 0, g) for f, g in ((205, 1.0), (470, .8), (790, .35))])
    breath = voice(rng, .4, line([(0, 233), (.4, 196)]), env, ((0, 'u'), (.4, 'u')), breath=.5)
    return tomb(mix((hollow, 0, 1.6), (breath, 0, .22)), .8, .3)


def swap(rng):
    length = 1.80
    run = noise(rng, length, 'bp', q=1.0, env=line([(0, 0), (.45, .18), (.95, .8), (1.08, 1), (1.22, .25), (1.7, 0)]),
                sweep=lambda t: 260 + 900 * min(1, t * length / 1.08) ** 2)
    scrape = drag(rng, length, line([(0, 0), (.48, 0), (.62, .6), (1.05, 1), (1.12, 0)]), 460)
    # A voz grave se apaga enquanto a aguda nasce; em 1,08 s as duas passam pela mesma nota.
    old = voice(rng, length, line([(0, 247), (.6, 262), (1.08, 370)]), line([(0, 0), (.35, .7), (.85, .8), (1.10, 0)]),
                ((0, 'o'), (1.08, 'u')), breath=.2)
    new = voice(rng, length, line([(0, 330), (.6, 340), (1.08, 370), (1.25, 494), (length, 440)]),
                line([(0, 0), (.6, .05), (1.06, .75), (1.2, .85), (length, 0)]), ((0, 'u'), (1.08, 'u'), (1.25, 'a'), (length, 'o')), breath=.25)
    land = mix((thump(140, 62, .035, .12, .5), 0, 1.0), (noise(rng, .25, 'bp', 900, .8, env=decay(.04, .003)), 0, 1.3))
    return tomb(mix((run, 0, 1.1), (scrape, 0, .8), (old, 0, .42), (new, 0, .42), (land, 1.075, .9)), .45, .12)


def wound(rng):
    # O grave do golpe já vem de `hit_light` e `hit_heavy`, que tocam junto (combat_fx.gd).
    # Este entra 28 ms depois, para os dois picos não caírem no mesmo instante.
    flesh = mix((thump(170, 84, .024, .045, .35), 0, .22), (noise(rng, .2, 'bp', 460, .9, env=decay(.036, .0015)), 0, 2.0),
                (noise(rng, .1, 'bp', 1500, .8, env=decay(.013, .001)), .002, 1.3))
    gasp = noise(rng, .2, 'bp', 1050, 2.0, env=swell(.2, .25))
    return tomb(mix((flesh, .028, .8), (flaps(rng, .3, [(.02, .9), (.075, .5), (.14, .3)], 1300), .028, 1.3), (gasp, .066, .45)), .25, .15)


def through(rng):
    air = noise(rng, .32, 'bp', q=1.0, env=swell(.32, .28, 1.2), sweep=lambda t: 420 + 900 * math.sin(math.pi * t))
    return tomb(mix((air, 0, 1.0), (flaps(rng, .34, [(.04, .6), (.10, .5), (.17, .32), (.25, .15)], 780, .03), 0, .9)), .6, .2)


def fall(rng):
    length = 2.35
    # Duas vozes separadas descem até a mesma nota: é o mesmo nome, voltando.
    # Os joelhos tocam o chão em 0,83 s, no quadro 20 de `defeat`.
    loud = line([(0, 0), (.16, 1), (.66, .9), (.79, .25), (.92, .85), (1.22, .6), (1.32, .18), (1.44, .5), (length, 0)])
    vowels = ((0, 'a'), (.7, 'o'), (1.5, 'u'), (length, 'u'))
    high = voice(rng, length, line([(0, 494), (.22, 554), (.66, 440), (.88, 494), (1.25, 349), (1.40, 370), (length, 262)]), loud, vowels,
                 line([(0, .1), (.72, .5), (.95, .1), (1.3, .5), (1.6, .1)]), .18, .018)
    low = voice(rng, length, line([(0, 370), (.22, 392), (.66, 330), (.88, 349), (1.25, 311), (1.40, 330), (length, 262)]),
                lambda s: loud(max(0, s - .05)), vowels, None, .22, .015)
    grains = sand(rng, 2.7, 1700, line([(0, 0), (.9, .05), (1.7, 1), (2.7, 0)]), 3400)
    knees = mix((thump(120, 66, .03, .08, .4), 0, 1.0), (noise(rng, .2, 'bp', 520, .8, env=decay(.04, .004)), 0, 1.2))
    return tomb(mix((high, 0, .75), (low, 0, .6), (grains, 0, .75), (knees, .83, .30)), .6, .2)


# nome -> (receita, volume percebido em LUFS, segundos da entrada e da saída)
RECIPES = {
    'aviso': (warning, -26.0, .010, .03),
    'linho': (linen, -23.5, .002, .05),
    'cortejo': (procession, -22.0, .003, .06),
    'po': (dust, -21.0, .002, .12),
    'pranto': (scream, -17.0, .006, .25),
    'coro': (chorus, -20.5, .0015, .06),
    'nome': (name, -23.0, .003, .04),
    'eco': (echo, -28.0, .010, .08),
    'troca': (swap, -20.0, .020, .12),
    'dano': (wound, -26.0, .0015, .05),
    'atravessa': (through, -29.0, .010, .06),
    'queda': (fall, -20.0, .010, .30),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key, (build, target, fade_in, fade_out) in RECIPES.items():
        samples = finish(build(random.Random('irmas:' + key)), target, fade_in, fade_out)
        write_wav(OUT / f'irmas_{key}.wav', samples)
        top = 20 * math.log10(max(abs(v) for v in samples))
        print(f'irmas_{key:<10} {len(samples) / SR:5.2f} s  pico {top:6.1f} dBFS  volume {loudness(samples):6.1f} LUFS')


if __name__ == '__main__':
    main()
