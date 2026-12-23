"""Golpes do Senu a partir de presets CC0: Khopesh da Universal Animation Library 2 (Quaternius); Adagas e
Chave-Lança do KayKit Character Animations 1.1 (Kay Lousberg). Ligado por render_senu_3d2d.py -- --golpes.

instalar(rig, glb) cria as ações p_combo e p_heavy no rig, com o giro do quadril limitado (LIMITE_GIRO) e o corpo
recentrado no pivô. clipes(C) devolve golpe_1, golpe_2, golpe_3 e pesado com os MESMOS ticks totais e eventos de clips.py:
só as poses mudam; contato, janelas e fim ficam no mesmo instante.
"""
import math

from pathlib import Path

import bpy
from mathutils import Matrix, Vector

CLIPES_FONTE = {"p_combo": "Sword_Regular_Combo", "p_heavy": "Sword_Heavy_Combo"}
LIMITE_GIRO = 55.0     # graus: a fonte vira até 120 e o corpo escondia a lâmina
RECENTRAR = 0.7        # fração do deslocamento horizontal da pélvis devolvida ao pivô
DEDOS = ("index_", "middle_", "ring_", "pinky_", "thumb_")


def _ajustar(des, repouso, chao, limite=LIMITE_GIRO):
    """Limita o giro do quadril e recentra o corpo inteiro (tudo menos a raiz gira junto: a pose não se deforma)."""
    v = des["thigh_l"].translation - des["thigh_r"].translation
    q = math.degrees(math.atan2(v.y, v.x))
    alvo = limite * math.tanh(q / limite) if limite else q
    p = des["pelvis"].translation.copy()
    d = Vector((p.x - repouso.x, p.y - repouso.y, 0.0)) * -RECENTRAR + Vector((0, 0, max(0.0, chao - 0.02 - min(des[b].translation.z for b in ("ball_l", "ball_r", "foot_l", "foot_r")))))
    g = Matrix.Translation(p + d) @ Matrix.Rotation(math.radians(alvo - q), 4, "Z") @ Matrix.Translation(-p)
    return {b: (m if b == "root" else g @ m) for b, m in des.items()}


MAPA_KK = {"root": "root", "pelvis": "hips", "spine_01": "spine", "spine_03": "chest", "Head": "head"}
for _s in "lr":
    MAPA_KK.update({f"upperarm_{_s}": f"upperarm.{_s}", f"lowerarm_{_s}": f"lowerarm.{_s}", f"hand_{_s}": f"hand.{_s}", f"thigh_{_s}": f"upperleg.{_s}",
                    f"calf_{_s}": f"lowerleg.{_s}", f"foot_{_s}": f"foot.{_s}", f"ball_{_s}": f"toes.{_s}"})


def instalar(rig, glb, clipes_fonte=CLIPES_FONTE, mapa=None, limite=LIMITE_GIRO):
    """Rotação relativa ao repouso + posição pela proporção (mesma conta de senu_quaternius_v2/build.py)."""
    antes, antes_a = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    doadores = set(bpy.data.objects) - antes
    src = next(o for o in doadores if o.type == "ARMATURE")
    acoes = {a.name.split(".")[0]: a for a in set(bpy.data.actions) - antes_a}
    for t in src.animation_data.nla_tracks:
        t.mute = True
    rs = {b.name: b.matrix_local.copy() for b in src.data.bones}
    rt = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    ordem = sorted((n for n in rt if not n.startswith(("manto_", "faixa_"))), key=lambda n: len(rig.data.bones[n].parent_recursive))
    k = rt["pelvis"].translation.z / rs[(mapa or {}).get("pelvis", "pelvis")].translation.z
    idle = bpy.data.actions["idle"]          # dedos fechados no cabo: vêm do repouso do Senu
    rig.animation_data.action = idle
    rig.animation_data.action_slot = idle.slots[0]
    cena = bpy.context.scene
    cena.frame_set(0)
    dedos = {b.name: b.matrix_basis.copy() for b in rig.pose.bones if b.name.startswith(DEDOS)}
    for novo, nome in clipes_fonte.items():
        act = acoes[nome]
        src.animation_data.action = act
        src.animation_data.action_slot = act.slots[0]
        a0, a1 = act.frame_range
        n = int(round((a1 - a0) * 2))
        quadros = []
        for i in range(n + 1):
            fr = a0 + i / 2
            cena.frame_set(int(fr), subframe=fr - int(fr))
            des = {}
            for b in ordem:
                pai = rig.data.bones[b].parent
                sb = src.pose.bones.get(mapa.get(b, "") if mapa else b)
                if sb is None:
                    des[b] = des[pai.name] @ rt[pai.name].inverted() @ rt[b]
                    continue
                pose, sr = sb.matrix.copy(), rs[sb.name]
                q = pose.to_quaternion() @ sr.to_quaternion().inverted() @ rt[b].to_quaternion()
                if pai is None or b == "pelvis":
                    pos = rt[b].translation + (pose.translation - sr.translation) * k
                else:
                    pos = (des[pai.name] @ rt[pai.name].inverted() @ rt[b]).translation
                des[b] = Matrix.LocRotScale(pos, q, Vector((1, 1, 1)))
            des = _ajustar(des, rt["pelvis"].translation, rt["ball_l"].translation.z, limite)
            local = {}
            for b in ordem:
                pai = rig.data.bones[b].parent
                m = rt[b].inverted()
                if pai:
                    m = m @ rt[pai.name] @ des[pai.name].inverted()
                local[b] = dedos.get(b) or m @ des[b]
            quadros.append((fr - a0, local))
        nova = bpy.data.actions.new(novo)
        rig.animation_data.action = nova
        ant = {}
        for t, local in quadros:
            for b, m in local.items():
                pb = rig.pose.bones[b]
                pb.rotation_mode = "QUATERNION"
                l, q, s = m.decompose()
                if b in ant and ant[b].dot(q) < 0:
                    q.negate()
                ant[b] = q
                pb.location, pb.rotation_quaternion, pb.scale = l, q, s
                for p in ("location", "rotation_quaternion", "scale"):
                    pb.keyframe_insert(p, frame=t, group=b)
    rig.animation_data.action = None
    for nome in [o.name for o in doadores]:
        if nome in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[nome], do_unlink=True)
    print("GOLPES_PRESETS instalados")


def mostrar_arma(rig, peso):
    """Gira a arma de haste no próprio eixo para a face larga da cabeça olhar para a câmera (senão, de frente e de
    costas, ela aparece de perfil e some). Só o pulso direito gira; a direção do golpe não muda."""
    import pose_ops as P
    import figurino_porteiro as FP
    mao = rig.pose.bones["hand_r"]
    q = (mao.matrix @ rig.data.bones["hand_r"].matrix_local.inverted()).to_quaternion()
    eixo, normal = (q @ FP.SHAFT_A).normalized(), q @ FP.SHAFT_N
    camera = rig.matrix_world.to_quaternion().inverted() @ Vector((0.0, -math.sqrt(0.5), math.sqrt(0.5)))
    v = camera - eixo * camera.dot(eixo)
    if v.length < 0.15:
        return
    ang = math.degrees(math.atan2(normal.cross(v).dot(eixo), normal.dot(v)))
    ang = (ang + 90.0) % 180.0 - 90.0
    P.rotate_axis(rig, "hand_r", tuple(eixo), ang * peso)


def _clipe(C, chaves, quadros):
    """Chave: None = guarda; (ação, quadro da fonte) ; terceiro item = ajustes do rig (ex.: lift do pé que dá o passo)."""
    keys = []
    for c in chaves:
        extra = c[2] if c is not None and len(c) > 2 else {}
        keys.append(C.K(C.GUARD, **extra) if c is None or c[0] is None else C.K(src=(c[0], c[1] / 24.0), ease="lin", **extra))
    return {"loop": False, "keys": keys, "frames": quadros}


def _pe(lado, z):
    return {"lift": {lado: (0.0, 0.0, z)}}


def clipes(C):
    c, h = "p_combo", "p_heavy"
    return {
        # corte de baixo para cima, da direita para a esquerda
        "golpe_1": _clipe(C, [None, (c, 2.5), (c, 4), (c, 5.2), (c, 6.2), (c, 7.2), (c, 9), (c, 11), (c, 11, _pe("l", .05)), (None, 0, _pe("l", .05)), None],
                          [(0.6, 1), (1, 1), (2, 4, "antecipacao"), (3, 1, "corte"), (4, 2, "contato"),
                           (5, 2, "janela_cancelar", "janela_combo"), (6, 2), (7, 2), (8.35, 2), (8.7, 2, "fim"), (10, 2)]),
        # revés horizontal, da esquerda para a direita; na volta o pé esquerdo dá um passo
        "golpe_2": _clipe(C, [(c, 12), (c, 14), (c, 15.4), (c, 16.4), (c, 17.2), (c, 18.2), (c, 20), (c, 23), (c, 23, _pe("l", .18)), (None, 0, _pe("l", .18)), None],
                          [(0, 1), (1, 1), (2, 3, "antecipacao"), (3, 1, "corte"), (4, 2, "contato"),
                           (5, 2, "janela_cancelar", "janela_combo"), (6, 2), (7, 2), (8.35, 2), (8.7, 2, "fim"), (10, 2)]),
        # golpe final de cima para baixo (sem o giro de 360 graus da fonte, ilegível em 0,12 s)
        "golpe_3": _clipe(C, [(c, 23), (c, 34.5), (c, 35.8), (c, 37), (c, 38), (c, 39.3), (c, 42), (c, 48), (c, 54), None],
                          [(0, 1), (0.6, 2), (2, 5, "antecipacao"), (3, 1, "corte"), (4, 3, "contato"),
                           (5, 3, "poeira", "janela_cancelar"), (6, 3), (7, 2, "janela_combo"), (7.6, 2), (8, 2, "fim"), (8.5, 2), (9, 2)]),
        # carga longa atrás do corpo e varredura ampla
        "pesado": _clipe(C, [None, (h, 3), (h, 5), (h, 7.5), (h, 10.8), (h, 11.9, _pe("r", .08)), (h, 13.2), (h, 15), (h, 18), None],
                         [(0, 2), (1, 3), (2, 3), (3, 6, "antecipacao"), (4, 1, "corte"), (5, 4, "contato"),
                          (6, 3, "poeira", "janela_cancelar"), (7, 2), (8, 2), (8.3, 2, "janela_combo"), (8.55, 2), (8.75, 2, "fim"), (8.9, 2), (9, 2)]),
    }


# Trajetória da lâmina para os arcos: (início, corte, contato, fim) em u.
SMEAR_U = {"golpe_1": (2.0, 3.0, 4.0, 4.9), "golpe_2": (2.0, 3.0, 4.0, 4.9), "golpe_3": (2.0, 3.0, 4.0, 4.8), "pesado": (3.0, 4.0, 5.0, 6.0)}

# ------------------------------------------------------------------ KayKit Character Animations 1.1 (Kay Lousberg, CC0)
KK_ADAGAS = {"k_fatia": "Melee_Dualwield_Attack_Slice", "k_estoca": "Melee_Dualwield_Attack_Stab", "k_talha": "Melee_Dualwield_Attack_Chop"}
KK_LANCA = {"k2_estoca": "Melee_2H_Attack_Stab", "k2_fatia": "Melee_2H_Attack_Slice", "k2_talha": "Melee_2H_Attack_Chop"}


def _chaves(C, G, lista, extra=None):
    out = []
    for c in lista:
        ajuste = c[2] if c is not None and len(c) > 2 else {}
        out.append(C.K(G, **ajuste) if c is None or c[0] is None else C.K(src=(c[0], c[1] / 24.0), ease="lin", **dict(extra or {}, **ajuste)))
    return out


def clipes_adagas(C, G):
    f, e, t = "k_fatia", "k_estoca", "k_talha"
    return {
        # direita, depois esquerda por cima
        "golpe_1": {"loop": False, "keys": _chaves(C, G, [None, (t, 7), (t, 9.6), (t, 11.6), (t, 16), (t, 21.5), (t, 24), None]),
                    "frames": [(0.5, 1), (1, 1, "antecipacao"), (2, 1, "corte"), (3, 2, "contato"), (4, 1), (5, 2, "contato_2", "janela_cancelar", "janela_combo"),
                               (6, 2), (6.35, 2, "fim"), (6.7, 2), (7, 1)]},
        # as duas lâminas cruzam e abrem
        "golpe_2": {"loop": False, "keys": _chaves(C, G, [(t, 24), (f, 11), (f, 13.5), (f, 15.6), (f, 17.4), (f, 20), (f, 22.5), None]),
                    "frames": [(0.5, 1), (1, 1, "antecipacao"), (2, 1, "corte"), (3, 2, "contato"), (4, 1), (5, 2, "contato_2", "janela_cancelar", "janela_combo"),
                               (6, 2), (6.35, 2, "fim"), (6.7, 2), (7, 1)]},
        # estocada dupla com o corpo todo
        "pesado": {"loop": False, "keys": _chaves(C, G, [None, (e, 4), (e, 8, {"drop": 0.04}), (e, 9.6), (e, 11.5, {"fwd": 0.08}), (e, 17, {"fwd": 0.06}), (e, 24), None]),
                   "frames": [(0.4, 2), (1, 2), (2, 4, "antecipacao"), (3, 1, "corte"), (4, 3, "contato"), (5, 2, "poeira", "janela_cancelar"), (6, 2),
                              (6.5, 2, "janela_combo", "fim"), (7, 2)]},
    }


def clipes_lanca(C, G):
    e, f, t = "k2_estoca", "k2_fatia", "k2_talha"
    g = {"grip": 0.30, "glow": 0.6, "mostra": 1.0}
    forte = {"grip": 0.36, "glow": 1.0}
    return {
        # estocada
        "golpe_1": {"loop": False, "keys": _chaves(C, G, [None, (e, 3), (e, 7.5, {"glow": 0.8}), (e, 9.8, forte), (e, 12, dict(forte, fwd=0.08)), (e, 16, dict(forte, fwd=0.05)), (e, 22), None], g),
                    "frames": [(0.5, 1), (1, 1), (2, 4, "antecipacao"), (3, 1, "corte"), (4, 2, "contato"), (5, 2, "janela_cancelar", "janela_combo"), (5.6, 2), (6, 2), (6.35, 2),
                               (6.7, 2, "fim"), (7, 2)]},
        # varredura larga
        "golpe_2": {"loop": False, "keys": _chaves(C, G, [(e, 22), (f, 3.5), (f, 7, {"glow": 0.8}), (f, 9.4, forte), (f, 11.4, forte), (f, 14, forte), (f, 21), None], g),
                    "frames": [(0.5, 1), (1, 1), (2, 3, "antecipacao"), (3, 1, "corte"), (4, 2, "contato"), (5, 2, "janela_cancelar", "janela_combo"), (5.6, 2), (6, 2), (6.35, 2),
                               (6.7, 2, "fim"), (7, 2)]},
        # golpe de cima para baixo, com a haste erguida
        "pesado": {"loop": False, "keys": _chaves(C, G, [None, (t, 5), (t, 10, {"glow": 0.8}), (t, 14, forte), (t, 19.3, forte), (t, 22, forte), (t, 25, forte), (t, 30), (t, 35), None], g),
                   "frames": [(0, 2), (1, 3), (2, 3), (3, 6, "antecipacao"), (4, 1, "corte"), (5, 4, "contato"), (6, 3, "poeira", "janela_cancelar"), (7, 2), (8, 2),
                              (8.3, 2, "janela_combo"), (8.55, 2), (8.75, 2, "fim"), (8.9, 2), (9, 2)]},
    }
FONTES = Path(__file__).resolve().parents[3] / "art/third_party/golpes_presets_cc0"
# Chave-Lança: golpe_3 e poder seguem os de clips_lanca.py.
SMEAR_U_LANCA = {"golpe_1": (2.0, 3.0, 4.0, 4.9), "golpe_2": (2.0, 3.0, 4.0, 4.9), "pesado": (3.0, 4.0, 5.0, 6.0)}


def ligar(C, rig, arma):
    """Troca os golpes de C.CLIPS pelos dos presets (arma: espada, adagas ou lanca). Chamar depois de reset_scene."""
    if arma == "espada":
        instalar(rig, FONTES / "UAL2_Standard.glb")
        novos, arcos = clipes(C), SMEAR_U
    elif arma == "adagas":
        import clips_extra as CE
        instalar(rig, FONTES / "Rig_Medium_CombatMelee.glb", KK_ADAGAS, MAPA_KK)
        novos, arcos = clipes_adagas(C, CE.GA), {}
    else:
        import clips_lanca as CL
        instalar(rig, FONTES / "Rig_Medium_CombatMelee.glb", KK_LANCA, MAPA_KK)
        novos, arcos = clipes_lanca(C, CL.GL), SMEAR_U_LANCA
    C.CLIPS = dict(C.CLIPS, **novos)
    C.SMEAR_U = dict(C.SMEAR_U, **arcos)