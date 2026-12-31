"""Clipes das Irmãs do Eco. É AQUI que se acrescenta um golpe: o modelo não muda.

Um clipe é um dicionário (tudo em TIQUES de 1/24 s, sem animação do glb):
  laco      True repete (a última chave volta sozinha para a primeira)
  chaves    [(tique, pose, curva)]  curva até a próxima chave: "io" suave, "in" acelera, "out" freia, "lin" reta
  func      no lugar de `chaves`: função(tique) -> pose (o andar usa)
  quadros   duração em tiques de cada desenho; a soma é a duração do clipe
  eventos   {nome: tique}; vira segundos no manifesto (o jogo lê com Sheet.event_time)
  vento     (x, y, z) em m/s²; +y sopra para as costas dela
  passada   só no andar: quanto o corpo avança por ciclo (vai para o manifesto como passada_px)

Pose = `pose(base, **mudancas)`. Medidas em unidades da armadura; do ombro ao pulso há 0,49.
  pelvis    (lado esquerdo dela, frente, descida)
  quadril, tronco, cabeca   (inclina para a frente, gira para a esquerda dela, tomba para a direita dela) em graus
  mao_r/l   pulso em relação ao ombro: (para fora, frente, cima)
  cot_r/l   para que lado o cotovelo dobra: (para fora, frente, cima)
  dedos_r/l direção dos dedos: (para fora, frente, cima)
  pe_r/l    desvio do pé: (para fora, frente, cima) + inclinação da ponta para baixo em graus
  boca      0 fechada, 1 grito
  fita_r/l  guia da fita da mão: g(w, a, e, c, ca, onda, fase, compr). w = 0 solta (só física), 1 = curva exata;
            a = azimute (0 frente, + esquerda dela), e = elevação (180 = para trás), c/ca = quanto a curva gira até a
            ponta (ca=360 fecha um laço), onda = ondulação, compr = estica a fita
"""
import math

ORDEM = ["idle", "walk", "lament", "lash"]


def g(w=0.0, a=0.0, e=0.0, c=0.0, ca=0.0, onda=0.0, fase=0.0, compr=1.0):
    return {"w": w, "a": a, "e": e, "c": c, "ca": ca, "onda": onda, "fase": fase, "compr": compr}


def pose(base=None, **k):
    out = dict(base or {})
    out.update(k)
    return out


def misturar(a, b, f):
    out = {}
    for n, va in a.items():
        vb = b[n]
        if isinstance(va, dict):
            out[n] = {i: va[i] + (vb[i] - va[i]) * f for i in va}
        elif isinstance(va, tuple):
            out[n] = tuple(x + (y - x) * f for x, y in zip(va, vb))
        else:
            out[n] = va + (vb - va) * f
    return out


def curva(tipo, f):
    return {"in": f * f, "out": 1 - (1 - f) ** 2, "lin": f}.get(tipo, f * f * (3 - 2 * f))


def duracao(clipe):
    return sum(clipe["quadros"])


def pose_em(clipe, t):
    if "func" in clipe:
        return clipe["func"](t)
    ch = list(clipe["chaves"])
    if clipe["laco"]:
        ch.append((duracao(clipe), ch[0][1], "io"))
    if t <= ch[0][0]:
        return ch[0][1]
    for (t0, p0, c0), (t1, p1, _) in zip(ch, ch[1:]):
        if t <= t1:
            return misturar(p0, p1, curva(c0, (t - t0) / (t1 - t0)))
    return ch[-1][1]


# ------------------------------------------------------------------ poses-base

# Guarda: uma mão erguida à testa (gesto de luto), a outra baixa com a fita no chão; peso numa perna.
LUTO = pose(
    pelvis=(.018, 0.0, .030), quadril=(0, 0, -2), tronco=(4, 8, 5), cabeca=(-8, 4, 10),
    mao_l=(.27, .14, .30), cot_l=(1, .1, -.6), dedos_l=(-.15, .15, 1),
    mao_r=(.26, .09, -.40), cot_r=(.8, -.6, 0), dedos_r=(.35, .45, -.8),
    pe_r=(.02, .05, 0, 0), pe_l=(0, -.03, 0, 0), boca=0.0, fita_r=g(), fita_l=g())

# Onde a fita direita descansa: usar no fim de todo golpe, para ela não saltar na volta ao repouso.
REPOUSO = g(.6, -70, -96, 110)

# Curvada sobre si mesma, mãos cruzadas na altura do ventre.
CURVADA = pose(LUTO, pelvis=(0, -.05, .10), quadril=(12, 0, 0), tronco=(40, 0, 0), cabeca=(26, 0, 0),
               mao_l=(-.06, .27, -.30), cot_l=(1, .1, .1), dedos_l=(-.6, .3, -.6),
               mao_r=(-.06, .29, -.26), cot_r=(1, .1, .1), dedos_r=(-.6, .3, -.6))

# O lamento da parede da capela: braços erguidos e abertos, dedos para o alto, cabeça para trás, boca aberta.
ERGUIDA = pose(LUTO, pelvis=(0, .02, .015), quadril=(-3, 0, 0), tronco=(-12, 0, 0), cabeca=(-20, 0, 0),
               mao_l=(.27, .06, .37), cot_l=(1, .1, -.5), dedos_l=(.25, .05, 1),
               mao_r=(.27, .06, .37), cot_r=(1, .1, -.5), dedos_r=(.25, .05, 1), boca=1.0,
               fita_r=g(.5, -80, -48, -40), fita_l=g(.5, 80, -48, -40))

# Chicote da mão direita: armado atrás, solto por cima da cabeça, estalo à frente, sobra.
ARMADO = pose(LUTO, pelvis=(-.02, -.05, .06), quadril=(0, -14, 0), tronco=(-10, -38, 6), cabeca=(6, 34, 0),
              mao_r=(.24, -.20, .34), cot_r=(1, -.2, -.3), dedos_r=(.2, -.7, .7),
              mao_l=(.10, .42, .10), cot_l=(.8, -.2, -.6), dedos_l=(-.1, 1, .2),
              pe_r=(.03, -.12, 0, 0), pe_l=(.01, .10, 0, 0), fita_r=g(.55, 0, 145, 80, onda=.10, fase=1.0))
SOLTO = pose(ARMADO, pelvis=(0, .06, .06), quadril=(4, 4, 0), tronco=(8, 4, 0), cabeca=(6, 0, 0),
             mao_r=(.10, .20, .38), dedos_r=(0, .6, .8), mao_l=(.20, .20, -.10), fita_r=g(.95, 0, 118, 60, onda=.10, compr=1.15))
ESTALO = pose(ARMADO, pelvis=(.02, .15, .10), quadril=(8, 14, 0), tronco=(16, 26, -4), cabeca=(-22, -24, 0),
              mao_r=(-.02, .47, .06), cot_r=(.8, 0, -.6), dedos_r=(0, 1, -.05),
              mao_l=(.30, -.22, -.12), cot_l=(.6, -1, 0), dedos_l=(.6, -.6, -.2),
              pe_r=(.02, -.18, 0, 14), pe_l=(.01, .24, 0, 0), boca=.8, fita_r=g(1, 0, 6, -30, onda=.13, fase=.6, compr=1.35))
SEGUE = pose(ESTALO, tronco=(24, 32, -4), mao_r=(-.12, .42, -.18), dedos_r=(-.2, .8, -.5), boca=.4,
             fita_r=g(.6, 0, -30, 26, onda=.22, fase=4.2, compr=1.15))


# ------------------------------------------------------------------ andar

PASSO = .24           # meio passo no chão (unidades da armadura)
APOIO = .55           # fração do ciclo com o pé no chão
CICLO = 24            # tiques


def _pe(f):
    """O pé de apoio desliza reto para trás (não patina no jogo); o outro volta rente ao chão."""
    f %= 1.0
    if f < APOIO:
        return PASSO * (1 - 2 * f / APOIO), 0.0, 0.0
    k = (f - APOIO) / (1 - APOIO)
    return -PASSO + 2 * PASSO * curva("io", k), .045 * math.sin(math.pi * k), 26 * math.sin(math.pi * k) * (1 - k)


def andar(t):
    """Procissão: o tronco desliza sem subir nem descer; só o quadril e a cabeça pesam de um lado para o outro."""
    f = t / CICLO
    s, c = math.sin(2 * math.pi * f), math.cos(2 * math.pi * f)
    (yr, zr, ir), (yl, zl, il) = _pe(f), _pe(f + .5)
    return pose(LUTO, pelvis=(-.022 * s, .02, .045), quadril=(2, 6 * c, 1.5 * s), tronco=(13, -5 * c, 3 - 2 * s),
                cabeca=(-8, -14 + 3 * c, 6 + 3 * s), mao_r=(.20, -.10 + .03 * c, -.44), dedos_r=(.3, -.35, -.8),
                mao_l=(.26, .16, .28 + .01 * c), dedos_l=(-.15, .15, 1), pe_r=(-.02, yr, zr, ir), pe_l=(-.02, yl, zl, il))


# ------------------------------------------------------------------ clipes

def _respira(k):
    return pose(LUTO, pelvis=(.018 - .012 * k, 0, .025 + .025 * k), tronco=(3 + 7 * k, 8, 5 + 2 * k), cabeca=(-19 - 5 * k, -16 - 3 * k, 10 + 2 * k),
                mao_l=(.27, .14 + .03 * k, .31 - .05 * k), mao_r=(.26, .09 + .02 * k, -.40))


def _treme(k):
    return pose(ERGUIDA, tronco=(-12 - 1.5 * k, 14 + 2.0 * k, 0), cabeca=(-20 - 3 * k, -8 + 5 * k, 0),
                fita_r=g(.5, -80, -48, -40, onda=.07 * k, fase=1), fita_l=g(.5, 80, -48, -40, onda=-.07 * k, fase=1),
                mao_l=(.27 + .02 * k, .06, .37 - .02 * k), mao_r=(.27 - .02 * k, .06, .37 + .02 * k))


CLIPES = {
    "idle": {
        "laco": True, "quadros": [6] * 8, "eventos": {}, "vento": (0, 0, 0),
        "chaves": [(0, _respira(0), "io"), (22, _respira(1), "io"), (28, _respira(1), "io")]},
    "walk": {
        "laco": True, "quadros": [2] * 12, "eventos": {"pe_direito": 0, "pe_esquerdo": 12}, "vento": (0, 2.6, 0),
        "func": andar, "passada": 2 * PASSO / APOIO},
    "lament": {
        "laco": False, "quadros": [3, 3, 4, 3, 2, 2, 2, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4], "vento": (0, 0, 0),
        "eventos": {"antecipacao": 0, "contato": 19, "laco_inicio": 22, "laco_fim": 37},
        "chaves": [(0, _respira(0), "io"), (10, CURVADA, "io"), (13, pose(CURVADA, tronco=(43, 0, 0)), "in"),
                   (19, pose(ERGUIDA, tronco=(-16, 0, 0), cabeca=(-26, 0, 0), fita_r=g(.75, -80, 50, -130), fita_l=g(.75, 80, 50, -130)), "out"), (22, _treme(1), "io"), (25, _treme(-1), "io"),
                   (28, _treme(1), "io"), (31, _treme(-1), "io"), (34, _treme(1), "io"), (37, _treme(-1), "io"),
                   (53, pose(_respira(0), fita_r=REPOUSO), "io")]},
    "lash": {
        "laco": False, "quadros": [3, 4, 4, 3, 1, 2, 2, 3, 4, 4, 3], "vento": (0, 0, 0),
        "eventos": {"antecipacao": 0, "corte": 14, "contato": 15, "recuperacao": 19},
        "chaves": [(0, _respira(0), "io"), (10, ARMADO, "lin"), (13, pose(ARMADO, tronco=(-13, -42, 6)), "in"), (14, SOLTO, "lin"),
                   (15, ESTALO, "out"), (17, pose(ESTALO, tronco=(19, 29, -4), fita_r=g(1, 0, -4, -10, onda=.20, fase=2.4, compr=1.35)), "io"),
                   (20, SEGUE, "io"), (24, pose(SEGUE, fita_r=g(.35, 0, -62, 30)), "io"),
                   (29, pose(_respira(0), fita_r=REPOUSO), "io"), (33, pose(_respira(0), fita_r=REPOUSO), "io")]},
}
