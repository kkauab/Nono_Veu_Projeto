"""Andarilhos das estradas do norte: quatro aparências próprias, com o corpo e o andar dos moradores (docs/CONTINENTE_NORTE.md).

Uso (na raiz):  D:\\blender.exe --background --factory-startup --python tools/blender/viajantes_norte/andarilhos.py -- andarilho,mascate [--prova]
Usa render_porto.py, figurino_morador.py e clips_morador.py sem alterá-los: as pessoas novas entram só na memória deste processo.
Saída: assets/sprites/viajantes_norte_v1/<nome>.png/.json (idle e walk em 8 direções), no formato dos moradores.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PERS = HERE.parent / "personagens_3d2d"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.argv = sys.argv[:sys.argv.index("--")] + ["--"] if "--" in sys.argv else sys.argv + ["--"]
sys.path.insert(0, str(PERS))
import render_porto as RP  # noqa: E402  (sem opções não faz nada ao ser importado)
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

FM, CM, R = RP.FM, RP.CM, RP.R
AREIA, POEIRA, FERRUGEM, NOITE = (0.46, 0.34, 0.19), (0.27, 0.20, 0.13), (0.30, 0.09, 0.035), (0.028, 0.050, 0.095)
NOVOS = {
    # manto de estrada com capuz e cajado: o que anda sozinho no deserto do oeste
    "andarilho": {"skin": "dark", "torso": POEIRA, "dress": (POEIRA, FM.DARK), "head": ("capuz", AREIA), "cape": (AREIA, POEIRA, 0.34), "bastao": True,
                  "beard": (0.42, 0.39, 0.35), "posture": {"spine_02": ("pitch", 5)}},
    # vendedor ambulante com a trouxa grande nas costas
    "mascate": {"skin": "mid", "torso": FERRUGEM, "dress": (FERRUGEM, AREIA), "head": ("turbante", FM.WHITE), "beard": FM.DARK, "trouxa": (FM.CREAM, FM.BLUE)},
    # mulher de véu com um cesto preso às costas
    "viajante": {"skin": "mid", "torso": NOITE, "dress": (NOITE, FM.OCHRE), "head": ("lenco", FM.OCHRE), "female": True, "trouxa": (AREIA, FERRUGEM), "pequena": True},
    # condutor de camelos: saiote, manto curto no ombro e turbante escuro
    "condutor": {"skin": "dark", "torso": AREIA, "kilt": (FM.WHITE, 0.58), "head": ("turbante", FERRUGEM), "beard": FM.DARK, "sash": FERRUGEM},
}
FM.PEOPLE.update(NOVOS)
_extras = FM._extras


def _trouxa(rig):
    """Trouxa de pano amarrada nas costas, com um tapete enrolado por cima e a tira cruzando o peito."""
    p = FM.who()
    if "trouxa" not in p:
        return
    s = 0.74 if p.get("pequena") else 1.0
    c = Vector((0.0, 0.27 if s == 1.0 else 0.235, 1.30))
    import math
    m = FM._Mesh(lambda q: Vector(q))
    verts, faces, seg = [], [], 12
    aneis = [(-0.21, 0.07), (-0.16, 0.15), (-0.03, 0.19), (0.10, 0.16), (0.18, 0.08), (0.24, 0.05)]
    for dz, r in aneis:
        for i in range(seg):
            a = math.tau * i / seg
            verts.append(Vector((c.x + math.cos(a) * r * 1.12 * s, c.y + math.sin(a) * r * 0.86 * s, c.z + dz * s)))
    for k in range(len(aneis) - 1):
        for i in range(seg):
            a, b = k * seg + i, k * seg + (i + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    faces += [tuple(range(seg))[::-1], tuple(range((len(aneis) - 1) * seg, len(aneis) * seg))]
    peso = [{"spine_03": 0.6, "spine_02": 0.4}]
    FM._skinned("Morador_Trouxa", verts, faces, peso * len(verts), rig, [FM._material("Morador_trouxa", p["trouxa"][0])])
    v, f = [], []
    for k, x in enumerate((-0.26 * s, 0.26 * s)):
        for i in range(8):
            a = math.tau * i / 8
            v.append(Vector((x, c.y - 0.01 + math.cos(a) * 0.065 * s, c.z + 0.25 * s + math.sin(a) * 0.065 * s)))
    f = [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)] + [tuple(range(8))[::-1], tuple(range(8, 16))]
    FM._skinned("Morador_Trouxa_Rolo", v, f, peso * 16, rig, [FM._material("Morador_trouxa_rolo", p["trouxa"][1])])
    FM._sash(rig, tuple(k * 0.45 for k in p["trouxa"][0]))


def _bastao(rig):
    """Cajado em pé: segue a mão direita, mas não gira com ela (o dos moradores deita quando o braço balança)."""
    if not FM.who().get("bastao"):
        return
    m = FM._Mesh(lambda q: Vector((q[1], q[2], q[0])))
    m.tube(-0.90, 0.72, 0.020, 0.022, 0)
    m.cone((0.72, 0, 0), (0.80, 0, 0), 0.036, 0)
    me = bpy.data.meshes.new("Morador_Arma_Bastao")
    me.from_pydata([tuple(v) for v in m.v], [], [tuple(f) for f in m.f])
    me.materials.append(FM._material("Morador_bastao", FM.WOOD))
    ob = bpy.data.objects.new("Morador_Arma_Bastao", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = rig


_pose = FM.pose


def _pose_bastao(rig, *a, **k):
    _pose(rig, *a, **k)
    ob = bpy.data.objects.get("Morador_Arma_Bastao")
    if ob is None:
        return
    bpy.context.view_layer.update()
    mao = rig.pose.bones["hand_r"]
    at = (mao.head + mao.tail) / 2
    # A ponta toca o chão quando a mão vem para trás e sai dele quando ela avança (frente = -Y).
    ob.matrix_local = Matrix.Translation(Vector((at.x - 0.02, at.y, max(at.z, 0.92)))) @ Matrix.Rotation(at.y * 0.55, 4, "X")


FM.pose = _pose_bastao


def _com_trouxa(rig):
    _extras(rig)
    _trouxa(rig)
    _bastao(rig)


FM._extras = _com_trouxa


def main():
    nomes = ARGS[0].split(",") if ARGS and not ARGS[0].startswith("--") else list(NOVOS)
    if "--prova" in ARGS:
        import numpy as np
        linhas = []
        for nome in nomes:
            scene, rig = RP.setup(nome)
            st = RP.cape_states()
            cels = [RP.render_cel(scene, rig, RP.CLIPS["walk"], 0.25, d, (st.get("walk") or [None] * 8)[2]) for d in (3, 1, 7, 5, 0)]
            cels += [RP.render_cel(scene, rig, RP.CLIPS["idle"], 0.0, d, (st.get("idle") or [None])[0]) for d in (3, 6)]
            linhas.append(np.concatenate([c[72:160, 72:152] for c in cels], axis=1))
            print("PROVA", nome, flush=True)
        folha = RP.comp(np.concatenate(linhas, axis=0))
        R.save_png(folha.repeat(3, 0).repeat(3, 1), R.ROOT / "tmp/viajantes/andarilhos.png")
        return
    CM.ORDER = ["idle", "walk"]
    # build_kind grava na pasta dos moradores; aqui a raiz aponta para uma pasta própria e nada dela muda.
    raiz = R.ROOT
    fora = raiz / "tmp/viajantes/saida"
    RP.ROOT = fora
    for nome in nomes:
        RP.build_kind(nome)
    import json, shutil
    dest = raiz / "assets/sprites/viajantes_norte_v1"
    dest.mkdir(parents=True, exist_ok=True)
    for nome in nomes:
        de = fora / "assets/sprites/moradores_3d2d_v1"
        shutil.copyfile(de / f"{nome}.png", dest / f"{nome}.png")
        info = json.loads((de / f"{nome}.json").read_text(encoding="utf-8"))
        info["versao"], info["fonte"], info["passada"] = "viajantes_norte_v1", "tools/blender/viajantes_norte/andarilhos.py", 34.0
        (dest / f"{nome}.json").write_text(json.dumps(info, ensure_ascii=False), encoding="utf-8")


main()
