"""Renderiza os clipes da luta nova do Porteiro em assets/sprites/porteiro_luta_v1/ (o atlas porteiro_3d2d_v1 não muda).

  blender --background --factory-startup --python tools/blender/personagens_3d2d/render_porteiro_luta.py -- --clipes corre,anda --cels tmp/porteiro_luta
  ... -- --montar --cels tmp/porteiro_luta      (junta os quadros já renderizados no atlas)
Mesmo figurino, luz, escala e contorno do Porteiro atual. As 8 direções e as camadas de um quadro saem num render só:
cópias da pose lado a lado, cada uma na sua célula de 256 px, com os mesmos pixels do render de uma em uma.
"""
import json
import math
import sys
from pathlib import Path

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.argv = sys.argv[:1]                       # render_porteiro.main() não faz nada sem argumentos
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import render_porteiro as RP  # noqa: E402
import clips_porteiro_luta as CL  # noqa: E402

R, P, F, C = RP.R, RP.P, RP.F, RP.C
ROOT = RP.ROOT
OUT = ROOT / "assets/sprites/porteiro_luta_v1"
N = 256
LAYERS = ("corpo", "capa", "bracos", "tudo")
FRENTE = Vector((0.0, -1.0, 0.0))             # para onde o rig olha
DIREITA = Vector((-1.0, 0.0, 0.0))            # direita dele
LANCA_DIRS = 32


class Palco:
    """8 colunas (direções) x 4 linhas (camadas) de cópias da pose."""

    def __init__(self, scene, rig):
        self.scene, self.rig = scene, rig
        rig.rotation_euler.z = 0.0
        self.src = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render and not o.name.startswith("Weapon_")]
        self.cam = scene.camera
        scene.render.resolution_x, scene.render.resolution_y = 8 * N, 4 * N
        self.cam.data.ortho_scale *= 8
        self.cam.data.shift_x /= 8                # o desvio do pivô é uma fração da largura da imagem
        self.cam.data.shift_y /= 8
        self.unit = self.cam.data.ortho_scale / (8 * N)
        rot = self.cam.matrix_world.to_quaternion()
        self.right, self.up = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
        self.copies = []
        for o in self.src:
            o.hide_render = True
            cape, arm = o.name.startswith(F.CAPE_PREFIX), o.name.startswith(F.ARM_PREFIXES)
            for row, layer in enumerate(LAYERS):
                if (layer == "corpo" and cape) or (layer == "capa" and not cape) or (layer == "bracos" and not arm):
                    continue
                for d in range(8):
                    if row >= 2 and d not in F.CAPE_IN_FRONT:
                        continue
                    c = bpy.data.objects.new(f"copia_{o.name}_{row}_{d}", o.data)
                    scene.collection.objects.link(c)
                    self.copies.append((c, o, row, d))

    def place(self, row, d, deg):
        off = self.right * ((d - 3.5) * N * self.unit) + self.up * ((1.5 - row) * N * self.unit)
        return Matrix.Translation(off) @ Matrix.Rotation(math.radians(deg), 4, "Z")

    def render(self, scratch, com_lanca=True, so_lanca=None):
        """8 quadros prontos (camadas já compostas). so_lanca: 8 ângulos para desenhar apenas a arma."""
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        baked = {o.name: bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg) for o in self.src}
        for c, o, row, d in self.copies:
            c.data = baked[o.name]
            deg = (2 - d) * 45.0 if so_lanca is None else so_lanca[d]
            c.matrix_world = self.place(row, d, deg) @ o.matrix_world
            weapon = o.name.startswith("Chave_Lanca")
            c.hide_render = (weapon and not com_lanca) or (so_lanca is not None and (not weapon or row != 0))
        px = R.render_rgba(self.scene, scratch)
        for m in baked.values():
            bpy.data.meshes.remove(m) if m.users == 0 else None
        self.last = baked
        cell = lambda r, d: px[r * N:(r + 1) * N, d * N:(d + 1) * N]
        if so_lanca is not None:
            return [R.pixel_pass(cell(0, d)) for d in range(8)]
        return [self.compose(d, cell) for d in range(8)]

    def limpa(self):
        for m in self.last.values():
            for c, o, *_ in self.copies:
                if c.data == m:
                    c.data = o.data
            bpy.data.meshes.remove(m)

    @staticmethod
    def compose(d, cell):
        """A mesma composição de render_porteiro.render_layers."""
        body_raw, cape_raw = cell(0, d), cell(1, d)
        body, cape = R.pixel_pass(body_raw), R.pixel_pass(cape_raw)
        front = d in F.CAPE_IN_FRONT
        top, bottom = (cape, body) if front else (body, cape)
        out = np.where(top[..., 3:4] > 0, top, bottom)
        if front and cape[..., 3].any():
            arms_raw, both_raw = cell(2, d), cell(3, d)
            aa = arms_raw[..., 3] >= 0.5
            same = (np.abs(body_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03) & (np.abs(both_raw[..., :3] - arms_raw[..., :3]).sum(-1) < 0.03)
            arm = aa & same & (body[..., 3] > 0) & (cape[..., 3] > 0)
            grow = arm.copy()
            grow[1:] |= arm[:-1]; grow[:-1] |= arm[1:]; grow[:, 1:] |= arm[:, :-1]; grow[:, :-1] |= arm[:, 1:]
            arm = grow & (body[..., 3] > 0)
            out[arm] = body[arm]
        return out


PES = {}


def _pes_da_guarda(scene, rig):
    """Lugar dos dois pés na guarda: é de onde todos os passos partem e para onde voltam."""
    RP.pose_clip(scene, rig, {"keys": [CL.K(CL.BASE)]}, 0.0)
    P.update()
    for s in "lr":
        foot = rig.pose.bones["foot_" + s]
        PES[s] = (foot.head.copy(), foot.matrix.to_quaternion().normalized())
    chao = min(v[0].z for v in PES.values())
    for s in "lr":
        PES[s] = (Vector((PES[s][0].x, PES[s][0].y, chao)), PES[s][1])


def pernas(rig, alvos, giro):
    """alvos[lado] = (frente px, direita px, altura em unidades, ponta do pé em graus). giro: bacia, + para a direita dele."""
    P.update()
    centro = rig.pose.bones["pelvis"].head.copy()
    q = Matrix.Rotation(math.radians(-giro), 3, "Z")
    legs = {}
    for s in "lr":
        base, rot = PES[s]
        frente, lado, z, ponta = alvos[s]
        rel = Vector((base.x, base.y, 0.0))
        pe = q @ rel + FRENTE * (frente / CL.PX) + DIREITA * (lado / CL.PX) + Vector((0, 0, base.z + z))
        thigh, calf, foot = (rig.pose.bones[n + s] for n in ("thigh_", "calf_", "foot_"))
        hip, l1, l2 = thigh.head.copy(), (calf.head - thigh.head).length, (foot.head - calf.head).length
        olhar = q @ FRENTE
        span = pe - hip
        dist = min(span.length, (l1 + l2) * 0.995)
        axis = span.normalized()
        fora = (q @ DIREITA) * (0.16 if s == "r" else -0.16)
        pole = (olhar + fora) - axis * (olhar + fora).dot(axis)
        pole.normalize()
        a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
        h = math.sqrt(max(l1 * l1 - a * a, 0.0))
        P.aim(rig, "thigh_" + s, calf.head.copy(), hip + axis * a + pole * h)
        P.aim(rig, "calf_" + s, foot.head.copy(), hip + axis * dist)
        eixo = (q @ DIREITA).normalized()
        alvo = Matrix.Rotation(math.radians(-ponta), 3, eixo).to_quaternion() @ q.to_quaternion() @ rot
        P.rotate(rig, "foot_" + s, alvo @ foot.matrix.to_quaternion().normalized().inverted())
        legs[s] = (span.length - dist) * CL.PX      # quanto faltou para o pé chegar
    P.update()
    return legs


def pose_luta(scene, rig, c, t, capa=None):
    """t: quadro (loco) ou tique (golpe). Devolve o maior erro de alcance dos pés, em px."""
    if c["tipo"] == "loco":
        p = t / c["n"]
        onda = math.sin(2 * math.pi * p)
        k = CL.K(c["base"], twist=-c["quadril"] * -1.0 + c["torcer"] * onda, hip_twist=-c["quadril"],
                 drop=c["base"]["drop"] + c["balanco"] * math.cos(4 * math.pi * (p - c["apoio"] * 0.5)) - c["voo"] * 0.5)
        RP.pose_clip(scene, rig, {"keys": [k]}, 0.0, capa)
        ang = math.radians(c["viagem"])
        alvos = {}
        for s, f in (("l", p), ("r", p + 0.5)):
            px, z, ponta = CL.loco_pe(c, f)
            alvos[s] = (px * math.cos(ang), px * math.sin(ang), z, ponta * math.cos(ang - math.radians(c["quadril"])))
        return max(pernas(rig, alvos, c["quadril"]).values())
    keys = c["chaves"]
    i = max(j for j, (tt, _) in enumerate(keys) if tt <= t)
    a = keys[i]
    b = keys[min(i + 1, len(keys) - 1)]
    u = (t - a[0]) / (b[0] - a[0]) if b[0] > a[0] else 0.0
    RP.pose_clip(scene, rig, {"keys": [a[1], b[1]]}, u, capa)
    raiz = CL.valor(c["raiz"], t)
    alvos = {}
    voo = next((math.sin(math.pi * (t - x) / (y - x)) for x, y in c["alto"] if x < t < y), 0.0)
    nome = c["nome"]
    joelho = 0.0
    if nome in CL.AJOELHA:
        x, y = CL.AJOELHA[nome]
        joelho = 1.0 if x == y else (CL.smooth((t - x) / (y - x)) if y > x else 1 - CL.smooth((t - y) / (x - y)))
    for s in "lr":
        x, z, ponta = CL.pe_golpe(c, s, t)
        extra = (-16 if s == "r" else 6) * joelho
        alvos[s] = (x - raiz + extra + voo * (7 if s == "l" else -9), 0.0, z + voo * (0.22 if s == "l" else 0.10),
                    ponta + voo * 34 + (62 * joelho if s == "r" else 0))
    return max(pernas(rig, alvos, 0.0).values())


def ponta_da_lanca(rig, d):
    """Ponta e base da lâmina em px do sprite, relativas ao pivô, na direção d."""
    hand = rig.pose.bones["hand_r"]
    to = hand.matrix @ rig.data.bones["hand_r"].matrix_local.inverted()
    out = []
    for x in (1.42, 0.95):
        w = Matrix.Rotation(math.radians((2 - d) * 45.0), 4, "Z") @ rig.matrix_world @ (to @ F.spear_point(x))
        e = R.ELEVATION
        out += [round(w.x * R.PIXELS_PER_METER, 1), round(-(w.y * math.sin(e) + w.z * math.cos(e)) * R.PIXELS_PER_METER, 1)]
    return out


def marcas(c):
    return list(range(c["n"])) if c["tipo"] == "loco" else c["marcas"]


def tiques(c):
    if c["tipo"] == "loco":
        return [2] * c["n"]
    m = c["marcas"] + [c["fim"]]
    return [b - a for a, b in zip(m, m[1:])]


def simular_capa():
    import figurino_capa as FA
    import figurino_capa2 as F2
    clips, tw = {}, {}
    for n, c in CL.LUTA.items():
        clips[n] = {"loop": c["loop"], "frames": [(t, k) for t, k in zip(marcas(c), tiques(c))]}
    vel = {"corre": .95, "anda": .5, "recua": .15, "freia": .7, "pulo_atras": .3, "estoca": .6}

    def twist_of(n, u):
        c = CL.LUTA[n]
        if c["tipo"] == "loco":
            return c["torcer"] * math.sin(2 * math.pi * u / c["n"])
        ks = [(t, k.get("twist", 0.0) + k.get("yaw", 0.0)) for t, k in c["chaves"]]
        return CL.valor(ks, u)

    def speed(n, u):
        if n in vel:
            return vel[n]
        if n.startswith(("ronda", "cerca")):
            return .45
        return .55 if any(a <= u <= b + 2 for a, b in CL.LUTA[n].get("rastro", [])) else 0.0
    FA._speed = speed
    F2._inflate = lambda n, u: .5 if any(a < u < b for a, b in CL.LUTA[n].get("alto", [])) else 0.0
    F2.PRED = FA.PRED = {n: (["guarda"] if n not in ("guarda", "freia", "estoca") else []) for n in clips}
    return F2.simular_todos(clips, twist_of)[0]


def setup():
    scene, rig = R.reset_scene("porteiro")
    _pes_da_guarda(scene, rig)
    for n, c in CL.LUTA.items():
        c["nome"] = n
    return scene, rig


def renderizar(nomes, pasta):
    scene, rig = setup()
    capas = simular_capa()
    palco = Palco(scene, rig)
    pasta.mkdir(parents=True, exist_ok=True)
    for n in nomes:
        if n == "lanca":
            RP.pose_clip(scene, rig, {"keys": [CL.K(CL.BASE)]}, 0.0)
            hand = rig.pose.bones["hand_r"]
            eixo = ((hand.matrix @ rig.data.bones["hand_r"].matrix_local.inverted()).to_quaternion() @ F.SHAFT_A)
            # deita a haste e centra o punho no pivô, na altura do peito
            reto = Vector((eixo.x, eixo.y, 0)).normalized()
            P.rotate(rig, "hand_r", eixo.rotation_difference(reto))
            P.update()
            graus = math.degrees(math.atan2(reto.y, reto.x))
            for bloco in range(LANCA_DIRS // 8):
                angs = [-(bloco * 8 + i) * 360.0 / LANCA_DIRS - graus for i in range(8)]
                for i, px in enumerate(palco.render(pasta / f"_scr_{n}.png", so_lanca=angs)):
                    R.save_png(px, pasta / f"lanca_{bloco * 8 + i:02d}_00.png")
                palco.limpa()
            print("LUTA_OK lanca", flush=True)
            continue
        c = CL.LUTA[n]
        falta, rastro = 0.0, {}
        for i, t in enumerate(marcas(c)):
            falta = max(falta, pose_luta(scene, rig, c, t, capas[n][i]))
            sl = c.get("sem_lanca")
            com = sl is None or (t < sl if isinstance(sl, int) else not sl[0] <= t < sl[1])
            for d, px in enumerate(palco.render(pasta / f"_scr_{n}.png", com_lanca=com)):
                R.save_png(px, pasta / f"{n}_{d}_{i:02d}.png")
            palco.limpa()
        for a, b in c.get("rastro", []):
            for j in range((b - a) * 2 + 1):
                t = a + j / 2
                pose_luta(scene, rig, c, t)
                for d in range(8):
                    rastro.setdefault(str(d), []).append([t] + ponta_da_lanca(rig, d))
        (pasta / f"{n}.json").write_text(json.dumps({"falta": round(falta, 2), "rastro": rastro}))
        print(f"LUTA_OK {n} quadros={len(marcas(c))} falta_do_pe={falta:.2f}px", flush=True)


def conferir():
    """Mede o deslize: quanto o pé de APOIO anda no chão enquanto o corpo segue a raiz. Também aponta quadro fora da célula."""
    scene, rig = setup()
    for n, c in CL.LUTA.items():
        pior = {}
        trilha = {"l": [], "r": []}
        ang = math.radians(c.get("viagem", 0))
        for t in marcas(c):
            pose_luta(scene, rig, c, t)
            P.update()
            raiz = c["passada"] * t / c["n"] if c["tipo"] == "loco" else CL.valor(c["raiz"], t)
            for i, s in enumerate("lr"):
                if c["tipo"] == "loco":
                    fase = t / c["n"] + 0.5 * i
                    apoio, volta = fase % 1.0 < c["apoio"], math.floor(fase)
                else:
                    apoio = not any(l == s and a < t < b for l, a, b, _ in c["passos"]) and not any(a < t < b for a, b in c["alto"])
                    volta = sum(1 for l, a, b, _ in c["passos"] if l == s and t >= b) + 100 * sum(1 for a, b in c["alto"] if t >= b)
                if apoio:
                    pe = rig.pose.bones["foot_" + s].head
                    v = Vector((pe.dot(FRENTE), pe.dot(DIREITA))) * CL.PX + Vector((math.cos(ang), math.sin(ang))) * raiz
                    trilha[s].append((volta, v))
        for s in "lr":
            for volta in {v for v, _ in trilha[s]}:
                pts = [p for v, p in trilha[s] if v == volta]
                pior[s] = max(pior.get(s, 0), max((p - pts[0]).length for p in pts))
        print(f"DESLIZE {n:12s} quadros={len(marcas(c)):3d} esq={pior.get('l', 0):.2f}px dir={pior.get('r', 0):.2f}px", flush=True)


def pontas(pasta):
    """Ponta da lâmina em cada tique dos golpes (é onde o brilho da mira aparece). Só pose, sem render."""
    scene, rig = setup()
    out = {}
    for n, c in CL.LUTA.items():
        if c["tipo"] == "loco":
            continue
        out[n] = {str(d): [] for d in range(8)}
        for t in range(c["fim"] + 1):
            pose_luta(scene, rig, c, t)
            for d in range(8):
                out[n][str(d)].append([round(v) for v in ponta_da_lanca(rig, d)[:2]])
    (pasta / "pontas.json").write_text(json.dumps(out))
    print("PONTAS_OK", len(out))


def limpar_borda(px):
    """Apaga o pedacinho da célula vizinha que vaza para a borda (solto do corpo e com menos de 120 pixels)."""
    a = px[..., 3] > 0
    fila = [(y, x) for y in range(N) for x in ((0, N - 1) if 0 < y < N - 1 else range(N)) if a[y, x]]
    solto = set(fila)
    while fila and len(solto) < 120:
        y, x = fila.pop()
        for v, u in ((y + j, x + i) for j in (-1, 0, 1) for i in (-1, 0, 1)):
            if 0 <= v < N and 0 <= u < N and a[v, u] and (v, u) not in solto:
                solto.add((v, u))
                fila.append((v, u))
    if len(solto) < 120:
        for y, x in solto:
            px[y, x] = 0


def montar(pasta):
    from glob import glob
    man = {"versao": "porteiro_luta_v1", "fps": 24, "tile": [N, N], "pivo": list(R.PIVOT), "clipes": {}, "partes": []}
    cels = []

    def add(arq):
        img = bpy.data.images.load(arq)
        px = np.array(img.pixels[:], np.float32).reshape(N, N, 4)[::-1].copy()
        bpy.data.images.remove(img)
        limpar_borda(px)
        x, y, w, h = R.used_rect(px)
        if x <= 0 or y <= 0 or x + w >= N or y + h >= N:
            raise RuntimeError(f"quadro encostado na borda: {arq}")
        cels.append((px[y:y + h, x:x + w], x - R.PIVOT[0], y - R.PIVOT[1]))
        return len(cels) - 1
    for n, c in CL.LUTA.items():
        info = {"loop": c["loop"], "ticks": tiques(c), "direcoes": {str(d): [add(str(pasta / f"{n}_{d}_{i:02d}.png")) for i in range(len(tiques(c)))] for d in range(8)}}
        info["duracao"] = round(sum(info["ticks"]) / 24, 4)
        info["rastro"] = json.loads((pasta / f"{n}.json").read_text())["rastro"]
        if c["tipo"] == "loco":
            info.update(passada=c["passada"], viagem=c["viagem"])
        else:
            info["eventos"] = {k: round(v / 24, 4) for k, v in c["eventos"].items()}
            info["ponta"] = json.loads((pasta / "pontas.json").read_text())[n]
            info["raiz"] = [round(CL.valor(c["raiz"], t / 2), 2) for t in range(c["fim"] * 2 + 1)]      # px a cada meio tique
            info["voo"] = [round(v / 24, 4) for v in c["alto"][0]] if c["alto"] else []
        man["clipes"][n] = info
    man["clipes"]["lanca"] = {"loop": True, "ticks": [1], "direcoes": {str(d): [add(str(pasta / f"lanca_{d:02d}_00.png"))] for d in range(LANCA_DIRS)}, "duracao": 1.0, "eventos": {}, "rastro": {}}
    W, LIM = 2048, 4096
    order = sorted(range(len(cels)), key=lambda i: -cels[i][0].shape[0])
    place, x, y, shelf, part = {}, 1, 1, 0, 0
    alturas = {}
    for i in order:
        h, w = cels[i][0].shape[:2]
        if x + w + 1 > W:
            x, y, shelf = 1, y + shelf + 1, 0
        if y + h + 1 > LIM:
            part, x, y, shelf = part + 1, 1, 1, 0
        place[i] = (x, y, part)
        x += w + 1
        shelf = max(shelf, h)
        alturas[part] = y + shelf + 1
    OUT.mkdir(parents=True, exist_ok=True)
    for p, alt in alturas.items():
        atlas = np.zeros((alt, W, 4), np.float32)
        for i, (px, py, q) in place.items():
            if q == p:
                c = cels[i][0]
                atlas[py:py + c.shape[0], px:px + c.shape[1]] = c
        R.save_png(atlas, OUT / f"porteiro_luta_v1_parte{p}.png")
        man["partes"].append({"arquivo": f"porteiro_luta_v1_parte{p}.png", "altura": alt})
    for info in man["clipes"].values():
        for d, ids in info["direcoes"].items():
            info["direcoes"][d] = [[place[i][0], place[i][1], cels[i][0].shape[1], cels[i][0].shape[0], cels[i][1], cels[i][2], place[i][2]] for i in ids]
    (OUT / "porteiro_luta_v1.json").write_text(json.dumps(man, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("ATLAS_LUTA_OK", len(cels), man["partes"])


def main():
    pasta = ROOT / (ARGS[ARGS.index("--cels") + 1] if "--cels" in ARGS else "tmp/porteiro_luta")
    if "--conferir" in ARGS:
        conferir()
    elif "--pontas" in ARGS:
        pontas(pasta)
    elif "--montar" in ARGS:
        R.reset_scene("porteiro")
        montar(pasta)
    elif "--clipes" in ARGS:
        pedido = ARGS[ARGS.index("--clipes") + 1]
        renderizar(CL.ORDEM + ["lanca"] if pedido == "todos" else pedido.split(","), pasta)


main()
