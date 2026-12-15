"""Build the short left-shoulder mantle for the Senu test scene."""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets/models/senu_quaternius_v7"
SOURCE = ROOT / "blender/personagens/senu_quaternius_v7"
QA = ROOT / "qa/senu_quaternius_v7"
PREVIEW = "--preview" in sys.argv
RETRY = "--refit-failed" in sys.argv
REPAIR = "--refit-shoulder" in sys.argv or RETRY
COLS, ROWS = 25, 17
VERTICES = COLS * ROWS
bpy.ops.wm.open_mainfile(filepath=str(ROOT / "blender/personagens/senu_quaternius_v6/senu.blend"))
rig = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
scene = bpy.context.scene
scene.render.fps = 100
for track in rig.animation_data.nla_tracks:
    track.mute = True
spec = json.loads((ROOT / "assets/models/senu_quaternius_v6/motion_spec.json").read_text())

def cape_triangles():
    blob = (ASSETS / "senu.glb").read_bytes()
    size = struct.unpack_from("<I", blob, 12)[0]
    document = json.loads(blob[20:20 + size])
    data = blob[28 + size:]
    def read(index):
        accessor = document["accessors"][index]
        view = document["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        shape = {5123: "<H", 5125: "<I", 5126: "<ff"}[accessor["componentType"]]
        stride = view.get("byteStride", struct.calcsize(shape))
        return [struct.unpack_from(shape, data, start + i * stride) for i in range(accessor["count"])]
    cape = next(node for node in document["nodes"] if node.get("name") == "Senu_Left_Shoulder_Cape")
    triangles = []
    for surface in document["meshes"][cape["mesh"]]["primitives"]:
        vertices = [round(uv[0] * VERTICES - .5) for uv in read(surface["attributes"]["TEXCOORD_1"])]
        indices = [vertices[index] for index, in read(surface["indices"])]
        triangles.extend(zip(indices[::3], indices[1::3], indices[2::3]))
    return np.array(triangles)

triangles = cape_triangles()
# First three rows sit on the armor. Test the exposed skirt separately.
free = triangles[(triangles // COLS).min(axis=1) >= 3]
free_faces = free.tolist()
upper_faces = triangles[(triangles // COLS).min(axis=1) < 3].tolist()
parts = []
body_faces, armor_faces, back_faces, arm_faces = [], [], [], []
vertex_count = 0
for obj in bpy.data.objects:
    if obj.type != "MESH" or not obj.name.startswith((
        "Male_Ranger_Acc_Pauldron", "Male_Ranger_Arms", "Male_Ranger_Body",
        "Male_Ranger_Legs", "Male_Ranger_Feet",
    )):
        continue
    count = len(obj.data.vertices)
    parts.append((obj, vertex_count, np.empty(count * 3, dtype=np.float32)))
    for polygon in obj.data.polygons:
        face = [vertex_count + index for index in polygon.vertices]
        body_faces.append(face)
        if obj.name.startswith("Male_Ranger_Arms"):
            arm_faces.append(face)
        if obj.name.startswith(("Male_Ranger_Acc_Pauldron", "Male_Ranger_Body")):
            armor_faces.append(face)
        if not obj.name.startswith("Male_Ranger_Arms"):
            back_faces.append(face)
    vertex_count += count

rest_chest = rig.data.bones["spine_03"].matrix_local.inverted()
u = np.linspace(0, 1, COLS)[None, :]
f = np.linspace(0, 1, ROWS)[:, None]
def posed_body(time):
    sample = time * 100
    scene.frame_set(math.floor(sample), subframe=sample % 1)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertices = np.empty((vertex_count, 3), dtype=np.float32)
    for obj, start, buffer in parts:
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        mesh.vertices.foreach_get("co", buffer)
        transform = np.array(rig.matrix_world.inverted() @ obj.matrix_world)
        vertices[start:start + len(mesh.vertices)] = buffer.reshape(-1, 3) @ transform[:3, :3].T + transform[:3, 3]
        evaluated.to_mesh_clear()
    transform = rig.pose.bones["spine_03"].matrix @ rest_chest
    return vertices, np.array(transform)

def silhouette(vertices, transform, phase, sway):
    rotation = transform[:3, :3]
    local = (vertices - transform[:3, 3]) @ np.linalg.inv(rotation).T
    armor = BVHTree.FromPolygons(local.tolist(), armor_faces)
    back = BVHTree.FromPolygons(local.tolist(), back_faces)
    # The fabric starts on top of the plate and unfolds inward across one half
    # of the back. Its inner edge is longer and its outer edge clears the arm.
    drape = np.clip((f - .18) / .82, 0, 1)
    inner = .105 - .148 * drape
    outer = .277 - .022 * drape + .025 * np.sin(drape * math.pi)
    x = inner + u * (outer - inner)
    x += sway * .046 * drape ** 2 * math.sin(phase - .8)
    y = np.broadcast_to(.149 + drape * .024 + np.sin(u * math.pi) * .018, x.shape).copy()
    y += .012 * np.sin(u * 5 * math.pi + drape * 1.4) * drape
    y += sway * .036 * drape ** 2 * (1 + .35 * math.sin(phase - 1.4))
    z = 1.48 - .53 * drape + (.112 * drape - .025) * u
    z += .022 * np.sin(u * math.pi * 2) * drape ** 2
    z += sway * .028 * drape ** 2 * np.sin(phase - u)
    # A visible front lip wraps over the armor, following the actual shoulder
    # contour instead of meeting it through a narrow point on the back.
    for row, depth in enumerate((-.106, -.034, .068)):
        for col in range(COLS):
            y[row, col] = depth + .038 * (u[0, col] - .5)
            hit, _, _, _ = armor.ray_cast(Vector((x[row, col], y[row, col], 1.72)), Vector((0, 0, -1)), .31)
            z[row, col] = hit.z + .012 if hit is not None else 1.515 - .036 * u[0, col]
            if row == 0:
                # Turn the leading edge down over the front of the shoulder.
                lip = min(z[row, col] - .018, 1.49 - .038 * u[0, col])
                front, _, _, _ = armor.ray_cast(Vector((x[row, col], -.40, lip)), Vector((0, 1, 0)), .42)
                if front is not None:
                    y[row, col] = min(y[row, col], front.y - .014)
                z[row, col] = lip
    # Give the free panel a small surface margin wherever the tunic protrudes.
    clearance = np.zeros_like(y)
    for row in range(3, ROWS):
        for col in range(COLS):
            hit, _, _, _ = back.ray_cast(Vector((x[row, col], .65, z[row, col])), Vector((0, -1, 0)), .75)
            if hit is not None:
                clearance[row, col] = max(0., hit.y + .019 - y[row, col])
    for axis in (0, 1):
        for shift in (-2, -1, 1, 2):
            neighbor = np.roll(clearance, shift, axis=axis)
            if axis == 0:
                if shift > 0:
                    neighbor[:shift] = 0
                else:
                    neighbor[shift:] = 0
            elif shift > 0:
                neighbor[:, :shift] = 0
            else:
                neighbor[:, shift:] = 0
            clearance = np.maximum(clearance, neighbor * (.70 if abs(shift) == 1 else .39))
    y[3:] += clearance[3:]
    return np.stack((x, y, z), axis=-1).reshape(-1, 3) @ rotation.T + transform[:3, 3]

def keep_clear(points, bodies, rotation):
    rear = rotation[:, 1]
    for _ in range(28):
        cape = BVHTree.FromPolygons(points.tolist(), free_faces, all_triangles=True)
        rows = {int(vertex) // COLS for body in bodies for face, _ in cape.overlap(body) for vertex in free[face]}
        if not rows:
            return True
        # Lift each affected cross section gently away from the obstacle while
        # retaining the authored outline and folds across the width.
        for row in range(3, ROWS):
            distance = min(abs(row - hit) for hit in rows)
            if distance < 4:
                points[row * COLS:(row + 1) * COLS] += rear * (.012 * (1 - distance / 4) ** 2)
    return False

def shoulder_variant(points, transform, armor, retreat):
    rotation = transform[:3, :3]
    width = .172 - .071 * retreat
    x = .105 + .015 * retreat + u[0] * width
    result = points.copy()
    for row, depth in enumerate((-.106, -.034, .068)):
        for col, lateral in enumerate(x):
            y = (depth + .038 * (u[0, col] - .5)) * (1 - retreat) + (.091 + .022 * row) * retreat
            hit, _, _, _ = armor.ray_cast(Vector((lateral, y, 1.72)), Vector((0, 0, -1)), .31)
            z = hit.z + .014 if hit is not None else 1.515 - .036 * u[0, col] - .013 * row * retreat
            if row == 0:
                lip = min(z - .018, 1.49 - .038 * u[0, col])
                front, _, _, _ = armor.ray_cast(Vector((lateral, -.40, lip)), Vector((0, 1, 0)), .42)
                if front is not None:
                    y = min(y, front.y - .014 + .28 * retreat)
                z += (lip - z) * (1 - retreat)
            result[row * COLS + col] = rotation @ np.array((lateral, y, z)) + transform[:3, 3]
    return result

def fit_shoulder(points, vertices, transform, arms, last_retreat):
    rotation = transform[:3, :3]
    local = (vertices - transform[:3, 3]) @ np.linalg.inv(rotation).T
    armor = BVHTree.FromPolygons(local.tolist(), armor_faces)
    # Carry part of the fold into the next pose so the lip relaxes over
    # several frames after an arm passes rather than snapping open.
    minimum = max(0., last_retreat - .075)
    for retreat in np.linspace(minimum, 1, 13):
        candidate = points if retreat == 0 else shoulder_variant(points, transform, armor, retreat)
        if clear_shoulder(candidate, arms):
            return candidate, float(retreat)

    # With an arm fully across the chest, tuck the leading edge behind
    # the plate. Extend the first exposed section back up to the shoulder.
    tucked = shoulder_variant(points, transform, armor, 1.)
    section = points[3 * COLS:4 * COLS]
    for clearance in (.0, .016, .033, .055, .078, .104):
        for lift in (.0, .019, .038):
            candidate = tucked.copy()
            for row in range(3):
                weight = (3 - row) / 3
                aim = section + rotation @ np.array((-.055 * weight, .015 * weight, (.060 + lift) * weight))
                candidate[row * COLS:(row + 1) * COLS] = aim + rotation[:, 1] * clearance
            if clear_shoulder(candidate, arms):
                return candidate, 1.
    # A high overhead windup can cover the entire shoulder. In those poses
    # fold the lip flat along the already clear beginning of the back panel.
    next_section = points[4 * COLS:5 * COLS]
    for spacing in (.11, .06, .035, .02):
        candidate = points.copy()
        for row in range(3):
            weight = 3 - row
            candidate[row * COLS:(row + 1) * COLS] = section + (next_section - section) * spacing * weight
            candidate[row * COLS:(row + 1) * COLS] += rotation[:, 1] * .001 * weight
        if clear_shoulder(candidate, arms):
            return candidate, 1.
    return points, -1.

def clear_shoulder(points, arms):
    cape = BVHTree.FromPolygons(points.tolist(), upper_faces, all_triangles=True)
    return not any(cape.overlap(arm) for arm in arms)

def normals(points):
    result = np.zeros_like(points)
    cross = np.cross(points[triangles[:, 1]] - points[triangles[:, 0]], points[triangles[:, 2]] - points[triangles[:, 0]])
    for i in range(3):
        np.add.at(result, triangles[:, i], cross)
    return result / np.maximum(np.linalg.norm(result, axis=1)[:, None], 1e-8)

positions, directions, frames, failures = [], [], {}, []
clips = {"idle": spec["clips"]["idle"]} if PREVIEW else spec["clips"]
if REPAIR:
    previous = json.loads((ASSETS / "motion_spec.json").read_text(encoding="utf-8"))["cloth"]
    cached = np.fromfile(ASSETS / "cloth_positions.bin", dtype=np.float32).reshape(-1, 4)
    cached = cached[:sum(info["count"] for info in previous["frames"].values()) * VERTICES, :3]
    cached = cached.reshape(-1, VERTICES, 3)[:, :, [0, 2, 1]]
    cached[:, :, 1] *= -1
if RETRY:
    retry_report = json.loads((QA / "mantle_build.json").read_text(encoding="utf-8"))
    pending = {(name, index) for name, index, area in retry_report["failures"] if area == "shoulder"}
for name, length in clips.items():
    rig.animation_data.action = bpy.data.actions[name]
    count = 1 if PREVIEW else math.ceil(length * 100)
    times = np.linspace(0, length, count + 1)
    midpoint = None
    mid_arm = None
    retreat = 0.
    adjusted = 0
    frames[name] = {"offset": len(positions), "count": count + 1, "length": length, "nearest": True}
    sway = .30 if "walk" in name else .78 if "run" in name else .14 if "idle" in name else .23
    for index, time in enumerate(times):
        if RETRY and (name, index) not in pending:
            points = cached[previous["frames"][name]["offset"] + index]
            positions.append(points)
            directions.append(normals(points))
            continue
        vertices, transform = posed_body(time)
        posed = vertices.tolist()
        arm = BVHTree.FromPolygons(posed, arm_faces, epsilon=.002)
        left_arm = mid_arm or arm
        if RETRY and index > 0:
            halfway, _ = posed_body((time + times[index - 1]) * .5)
            left_arm = BVHTree.FromPolygons(halfway.tolist(), arm_faces, epsilon=.002)
        mid_arm = arm
        if not REPAIR:
            center = BVHTree.FromPolygons(posed, body_faces)
            left = midpoint or center
            midpoint = center
        if index < count:
            halfway, _ = posed_body((time + times[index + 1]) * .5)
            mid_vertices = halfway.tolist()
            mid_arm = BVHTree.FromPolygons(mid_vertices, arm_faces, epsilon=.002)
            if not REPAIR:
                midpoint = BVHTree.FromPolygons(mid_vertices, body_faces)
        if REPAIR:
            points = cached[previous["frames"][name]["offset"] + index].astype(np.float64)
        else:
            points = silhouette(vertices, transform, time / length * math.tau, sway)
            points[:, 2] = np.maximum(points[:, 2], .016)
            if not keep_clear(points, (left, center, midpoint), transform[:3, :3]):
                failures.append((name, index, "drape"))
        arms = (left_arm, arm, mid_arm)
        points, fit = fit_shoulder(points, vertices, transform, arms, retreat)
        if fit < 0:
            # If the arm covers the seam itself, ease the start of the
            # exposed panel away as well, testing the whole panel again.
            bodies = [BVHTree.FromPolygons(posed, body_faces)]
            for neighbor in (index - 1, index + 1):
                if 0 <= neighbor <= count:
                    half_pose, _ = posed_body((time + times[neighbor]) * .5)
                    bodies.append(BVHTree.FromPolygons(half_pose.tolist(), body_faces))
            rear = transform[:3, 1]
            for clearance in (.005, .012, .024, .04, .065):
                relieved = points.copy()
                for row in range(3, 8):
                    relieved[row * COLS:(row + 1) * COLS] += rear * clearance * (8 - row) / 5
                if not keep_clear(relieved, bodies, transform[:3, :3]):
                    continue
                candidate, fit = fit_shoulder(relieved, vertices, transform, arms, retreat)
                if fit >= 0:
                    points = candidate
                    break
        if fit < 0:
            failures.append((name, index, "shoulder"))
        else:
            retreat = fit
            adjusted += fit > 0
        positions.append(points)
        directions.append(normals(points))
    print("MANTLE", name, count + 1, "folded", adjusted, "unresolved", len(failures), flush=True)

width = 1024
height = math.ceil(len(positions) * VERTICES / width)
for filename, values in (("cloth_positions.bin", positions), ("cloth_normals.bin", directions)):
    cache = np.zeros((width * height, 4), dtype=np.float32)
    xyz = np.array(values, dtype=np.float32).reshape(-1, 3)[:, [0, 2, 1]]
    xyz[:, 2] *= -1
    cache[:len(xyz), :3] = xyz
    cache[:, 3] = 1
    cache.tofile(ASSETS / filename)
    if filename == "cloth_positions.bin":
        spec["cloth"] = {
            "width": width, "height": height, "vertex_count": VERTICES, "frames": frames,
            "bounds_min": xyz.min(axis=0).tolist(), "bounds_max": xyz.max(axis=0).tolist(),
        }
spec["revision"] = "v7 short asymmetric mantle, draped over the left shoulder"
spec["cape_attachment"] = "left shoulder wrap across the pauldron"
(ASSETS / "motion_spec.json").write_text(json.dumps(spec, indent=2), encoding="utf-8")
(QA / "mantle_build.json").write_text(json.dumps({"clips": len(frames), "frames": len(positions), "failures": failures}), encoding="utf-8")
if not PREVIEW:
    rig.animation_data.action = bpy.data.actions["idle"]
    posed_body(0)
    cape = bpy.data.objects["Senu_Left_Shoulder_Cape"]
    for vertex, point in zip(cape.data.vertices, positions[frames["idle"]["offset"]]):
        vertex.co = point
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "senu.blend"))
print("MANTLE_READY", len(frames), len(positions), "unresolved", failures, flush=True)

