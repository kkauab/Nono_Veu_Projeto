"""Senu em pé e reto, de corpo inteiro, uma pose por veste, para os quadros da página Vestes.

  python tools/blender/senu_3d2d_v1/figura_vestes.py -- <veste|base> <saida.png>
Mesmo boneco, rosto e roupas do jogo (skins.py), sem arma, com a câmera na altura do peito. Fundo transparente.
Depois: python tools/pixelorama/build_vestes_v1.py <pasta das figuras> monta os quadros.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import render_senu_3d2d as RS  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

R, P, K = RS.R, RS.P, RS.C.K
quem, saida = sys.argv[sys.argv.index("--") + 1:][:2]
LADO, PPM, ALTURA = 960, 352.0, 1.10        # tela quadrada, px por metro (4x o quadro final), altura do centro
ELEVACAO = math.radians(2.0)
# giro do corpo (graus; 0 = de frente) e direção de cada braço e antebraço (lado, frente, baixo)
POSES = {
    "base": (30, {"r": ((-.34, .05, -1), (-.12, -.35, -1)), "l": ((.75, .25, -1), (-.95, -.35, -.35))}),
    "eco": (8, {"r": ((-.45, .0, -1), (.85, -.75, .12)), "l": ((.45, .0, -1), (-.85, -.75, .12))}),
    "escriba": (-30, {"r": ((-.32, .0, -1), (-.05, -.2, -1)), "l": ((.34, -.15, -1), (-.15, -1, .28))}),
    "porteiro": (16, {"r": ((-.5, .0, -1), (-.22, -.3, -1)), "l": ((.5, .0, -1), (.22, -.15, -1))}),
    "mare": (-22, {"r": ((-.85, .25, -1), (.95, -.3, -.5)), "l": ((.85, .25, -1), (-.95, -.3, -.5))}),
    "chacal": (64, {"r": ((-.34, .05, -1), (-.1, -.25, -1)), "l": ((.34, .05, -1), (.12, -.15, -1))}),
}
giro, bracos = POSES[quem]


def mira(rig, nome, filho, alvo):
    b = rig.pose.bones[nome]
    fim = rig.pose.bones[filho].head.copy() if filho else b.tail.copy()
    P.aim(rig, nome, fim, b.head + Vector(alvo).normalized() * (fim - b.head).length)


def em_pe(rig):
    """Pernas esticadas, coluna na vertical e braços soltos: nada de guarda de luta."""
    for s, x in (("l", .10), ("r", -.10)):
        mira(rig, "thigh_" + s, "calf_" + s, (x, -.03, -1))
        mira(rig, "calf_" + s, "foot_" + s, (x * .4, .05, -1))
    for nome, filho in (("pelvis", None), ("spine_01", "spine_02"), ("spine_02", "spine_03"), ("spine_03", "neck_01"), ("neck_01", "Head"), ("Head", None)):
        mira(rig, nome, filho, (0, .16 if nome == "Head" and quem in ("mare", "escriba", "porteiro") else -.01, 1))   # chapéu baixo: queixo erguido mostra os olhos
    for s in ("l", "r"):
        mira(rig, "thigh_" + s, "calf_" + s, ({"l": .12, "r": -.12}[s], -.03, -1))
        mira(rig, "calf_" + s, "foot_" + s, ({"l": .05, "r": -.05}[s], .06, -1))
        mira(rig, "foot_" + s, "ball_" + s, ({"l": .35, "r": -.35}[s], -1, -.42))
        mira(rig, "ball_" + s, None, ({"l": .35, "r": -.35}[s], -1, 0))
        mira(rig, "upperarm_" + s, "lowerarm_" + s, bracos[s][0])
        mira(rig, "lowerarm_" + s, "hand_" + s, bracos[s][1])


if __name__ == "__main__":
    import figurino_classico as FCl
    FCl.paleta_v2()
    if quem != "base":
        import skins
        fora = RS.OUT_DIR
        skins.vestir(RS, quem)
        RS.OUT_DIR = fora
    scene, rig = R.reset_scene("capa4")
    import passos_3d2d
    passos_3d2d.rapido(scene)
    antes = P.apply_offsets
    P.apply_offsets = lambda r, off: (antes(r, off), em_pe(r))
    RS.C.CLIPS = {"repouso": {"loop": True, "keys": [K(), K()], "frames": [(0.0, 6)]}}
    some = ("Weapon_", "Senu_Amuleto")
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith(some):
            o.data.clear_geometry()
        elif o.name.startswith("Senu_Xale_turb"):       # de perto e de frente o turbante tapava os olhos
            for v in o.data.vertices:
                v.co.z += .05
    cam = scene.camera
    cam.data.ortho_scale, cam.data.shift_x, cam.data.shift_y = LADO / PPM, 0, 0
    cam.location = Vector((0, -20 * math.cos(ELEVACAO), ALTURA + 20 * math.sin(ELEVACAO)))
    cam.rotation_euler = (math.pi / 2 - ELEVACAO, 0, 0)
    scene.render.resolution_x = scene.render.resolution_y = LADO
    R.face(rig, 2)
    RS.pose_clip(scene, rig, RS.C.CLIPS["repouso"], 0.0)
    rig.rotation_euler.z += math.radians(giro)
    P.update()
    from bpy_extras.object_utils import world_to_camera_view
    q = world_to_camera_view(scene, cam, rig.matrix_world @ rig.pose.bones["neck_01"].head)
    Path(saida).with_suffix(".json").write_text(json.dumps({"pescoco": [q.x * LADO, (1 - q.y) * LADO], "ppm": PPM}))
    print("OBJ", [o.name for o in bpy.data.objects if o.type == "MESH" and len(o.data.vertices)])
    import figurino_capa4 as F4
    R.save_png(RS.compor_real(scene, F4.bolsa_embaixo(rig)), Path(saida))
    print("FIGURA_OK")
