"""Operações de pose no rig (espaço da armadura): inclinação, torção, queda da pélvis com IK de perna.

Tudo é aplicado nos ossos do Senu antes do render; nada escala ou deforma o sprite.
Eixos do personagem na armadura (repouso): frente = -Y, direita do Senu = -X, cima = +Z.
"""
import math

import bpy
from mathutils import Quaternion, Vector

AXES = {
    "pitch": Vector((1, 0, 0)),   # + inclina para a frente
    "twist": Vector((0, 0, 1)),   # + gira o tronco para a esquerda do Senu
    "roll": Vector((0, -1, 0)),   # + tomba para a direita do Senu
}
SPINE = ("spine_01", "spine_02", "spine_03")


def update():
    bpy.context.view_layer.update()


def rotate(rig, name, quat):
    pb = rig.pose.bones[name]
    m = pb.matrix.to_quaternion().normalized()
    delta = m.inverted() @ quat @ m
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = (pb.rotation_quaternion @ delta).normalized()
    update()


def rotate_axis(rig, name, axis, degrees):
    if abs(degrees) < 1e-4:
        return
    vec = AXES[axis] if isinstance(axis, str) else Vector(axis)
    rotate(rig, name, Quaternion(vec, math.radians(degrees)))


def translate(rig, name, offset):
    pb = rig.pose.bones[name]
    m = pb.matrix.to_quaternion().normalized()
    q = pb.rotation_quaternion.normalized()
    pb.location = pb.location + (q @ m.inverted()) @ Vector(offset)
    update()


def aim(rig, name, end_point, target):
    pb = rig.pose.bones[name]
    cur = Vector(end_point) - pb.head
    new = Vector(target) - pb.head
    if cur.length < 1e-6 or new.length < 1e-6:
        return
    rotate(rig, name, cur.rotation_difference(new))


def capture_legs(rig):
    legs = {}
    for s in ("l", "r"):
        thigh = rig.pose.bones["thigh_" + s]
        calf = rig.pose.bones["calf_" + s]
        foot = rig.pose.bones["foot_" + s]
        legs[s] = {
            "hip": thigh.head.copy(),
            "knee": calf.head.copy(),
            "ankle": foot.head.copy(),
            "foot_rot": foot.matrix.to_quaternion().normalized(),
        }
    return legs


def solve_legs(rig, legs, lift=None):
    """IK analítico de 2 ossos: tornozelos voltam ao lugar capturado após mover o quadril."""
    lift = lift or {}
    for s, leg in legs.items():
        thigh = rig.pose.bones["thigh_" + s]
        calf = rig.pose.bones["calf_" + s]
        foot = rig.pose.bones["foot_" + s]
        ankle = leg["ankle"] + Vector(lift.get(s, (0, 0, 0)))
        l1 = (leg["knee"] - leg["hip"]).length
        l2 = (leg["ankle"] - leg["knee"]).length
        hip = thigh.head.copy()
        span = ankle - hip
        d = min(span.length, (l1 + l2) * 0.999)
        axis = span.normalized()
        axis0 = (leg["ankle"] - leg["hip"]).normalized()
        pole = (leg["knee"] - leg["hip"])
        pole = pole - axis0 * pole.dot(axis0)
        pole = pole - axis * pole.dot(axis)
        if pole.length < 1e-5:
            pole = Vector((0, -1, 0)) - axis * axis.y * -1
        pole.normalize()
        a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
        h = math.sqrt(max(l1 * l1 - a * a, 0.0))
        knee = hip + axis * a + pole * h
        aim(rig, "thigh_" + s, calf.head.copy(), knee)
        aim(rig, "calf_" + s, foot.head.copy(), hip + axis * d)
        cur = foot.matrix.to_quaternion().normalized()
        rotate(rig, "foot_" + s, leg["foot_rot"] @ cur.inverted())


def apply_offsets(rig, k):
    """k: dicionário interpolado de ajustes do rig (graus e metros da armadura)."""
    if k.get("yaw"):
        rotate_axis(rig, "root", "twist", k["yaw"])
    legs = capture_legs(rig)
    if k.get("drop") or k.get("fwd") or k.get("side"):
        translate(rig, "pelvis", (-k.get("side", 0.0), -k.get("fwd", 0.0), -k.get("drop", 0.0)))
    if k.get("hip_twist"):
        rotate_axis(rig, "pelvis", "twist", k["hip_twist"])
    for axis in ("pitch", "twist", "roll"):
        total = k.get(axis, 0.0)
        if total:
            for bone in SPINE:
                rotate_axis(rig, bone, axis, total / 3.0)
    # Esticar/achatar o tronco pelo rig: escala dos ossos da coluna (volume compensado).
    stretch = k.get("stretch", 0.0)
    if stretch:
        for bone in SPINE:
            pb = rig.pose.bones[bone]
            pb.scale = (pb.scale.x / math.sqrt(1 + stretch), pb.scale.y * (1 + stretch), pb.scale.z / math.sqrt(1 + stretch))
        update()
    order = {"pitch": 0, "roll": 1, "twist": 2}
    items = []
    for name, deg in k.get("bones", {}).items():
        bone, axis = name.split("|")
        depth, parent = 0, rig.pose.bones[bone].parent
        while parent:
            depth, parent = depth + 1, parent.parent
        items.append((depth, order[axis], bone, axis, deg))
    for _, _, bone, axis, deg in sorted(items):
        rotate_axis(rig, bone, axis, deg)
    if k.get("head_level"):
        # Mantém o olhar no alvo: devolve parte da inclinação do tronco.
        rotate_axis(rig, "neck_01", "pitch", -k.get("pitch", 0.0) * k["head_level"])
    solve_legs(rig, legs, k.get("lift"))
