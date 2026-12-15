"""Re-dress the existing rig using the same skin and original animation data."""
import json
import math
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "assets/models/senu_quaternius_v7/senu.glb"
DESTINATION = ROOT / "assets/models/senu_quaternius_v8/senu.glb"
blob = SOURCE.read_bytes()
json_length = struct.unpack_from("<I", blob, 12)[0]
document = json.loads(blob[20:20 + json_length])
binary = bytearray(blob[28 + json_length:])
base_binary = bytes(binary)
nodes = document["nodes"]
rig = next(node for node in nodes if node.get("name") == "Senu_Quaternius_Rig")
joints = {nodes[index]["name"]: slot for slot, index in enumerate(document["skins"][0]["joints"])}

def buffer_view(payload):
    binary.extend(b"\0" * (-len(binary) % 4))
    index = len(document["bufferViews"])
    document["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(payload)})
    binary.extend(payload)
    return index

def accessor(rows, component_type, kind, include_bounds=False):
    code = {5123: "H", 5126: "f"}[component_type]
    data = b"".join(struct.pack("<" + code * len(row), *row) for row in rows)
    value = {"bufferView": buffer_view(data), "componentType": component_type, "count": len(rows), "type": kind}
    if include_bounds:
        value.update(min=[min(axis) for axis in zip(*rows)], max=[max(axis) for axis in zip(*rows)])
    index = len(document["accessors"])
    document["accessors"].append(value)
    return index

def read_positions(primitive):
    value = document["accessors"][primitive["attributes"]["POSITION"]]
    view = document["bufferViews"][value["bufferView"]]
    assert value["componentType"] == 5126 and value["type"] == "VEC3"
    offset = view.get("byteOffset", 0) + value.get("byteOffset", 0)
    return [struct.unpack_from("<3f", binary, offset + i * view.get("byteStride", 12)) for i in range(value["count"])]

def material(name, rgb, texture=None, metal=0):
    pbr = {"metallicFactor": metal, "roughnessFactor": .88 - .3 * metal}
    if texture is None:
        pbr["baseColorFactor"] = [
            ((channel / 255 + .055) / 1.055) ** 2.4 if channel > 10 else channel / 3294.6
            for channel in rgb
        ] + [1.]
    else:
        pbr["baseColorTexture"] = {"index": texture}
    index = len(document["materials"])
    document["materials"].append({"name": name, "pbrMetallicRoughness": pbr})
    return index

def textile(name, paint, width=256, height=256):
    def chunk(tag, payload):
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload))
    rows = []
    for y in range(height):
        row = bytearray([0])
        for x in range(width):
            color = paint((x + .5) / width, (y + .5) / height)
            thread = ((x * 13 + y * 17) % 7 - 3) + (2 if x % 4 == 0 else 0)
            row.extend(max(0, min(255, channel + thread)) for channel in color)
        rows.append(row)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    image_index = len(document["images"])
    document["images"].append({"bufferView": buffer_view(png), "mimeType": "image/png", "name": name})
    texture_index = len(document["textures"])
    document["textures"].append({"source": image_index})
    return texture_index

LINEN = (225, 202, 157)
PETROL = (39, 95, 89)
OCHRE = (174, 112, 65)

def tunic(u, v):
    x = (u - .5) * .52
    y = 1.82 - v * .82
    # Paired woven stripes read across both the chest and the exposed back.
    stripe = abs(abs(x) - .113)
    if y > 1.745 and abs(x) < .105:
        return PETROL if y < 1.781 else (171, 146, 103)
    if y < 1.088:
        return PETROL if y < 1.065 else OCHRE
    if stripe < .027:
        diamond = abs((y * 19 % 1) - .5) * 2 + stripe / .014
        return (152, 153, 105) if diamond < .65 else PETROL
    if stripe < .035:
        return (168, 129, 75)
    pleat = round(5 * math.cos(x * 75) + 3 * math.sin(x * 130 + y * 6))
    return tuple(channel + pleat for channel in LINEN)

def sleeve(u, v):
    x = u * 1.05
    if .396 < x < .438:
        return PETROL
    if .386 < x < .396 or .438 < x < .449:
        return OCHRE
    if x >= .449:
        return (209, 182, 130)
    return LINEN

def footwear(u, v):
    y = .64 * (1 - v)
    if y < .14:
        return (100, 61, 37) if y < .045 else (125, 79, 47)
    # The original foot shape keeps its contact points. The leather stops
    # at the ankle, and the upper mesh reads as strips of wrapped cloth.
    fold = (y * 22 - u * 1.1) % 1
    if y < .162 or fold < .115:
        return (135, 106, 70)
    if fold < .22:
        return (194, 161, 111)
    return (170, 140, 95)

def mesh_primitive(name, index=0):
    node = next(node for node in nodes if node.get("name") == name)
    return document["meshes"][node["mesh"]]["primitives"][index]

def reweave(primitive, textile_name, paint, project):
    primitive["attributes"]["TEXCOORD_0"] = accessor(
        [project(x, y, z) for x, y, z in read_positions(primitive)], 5126, "VEC2"
    )
    # The original tangent and normal map described the Ranger's material.
    primitive["attributes"].pop("TANGENT", None)
    primitive["material"] = material(textile_name, LINEN, textile(textile_name, paint))

reweave(mesh_primitive("Male_Ranger_Body"), "Senu_linho_clavi", tunic,
        lambda x, y, z: (x / .52 + .5, (1.82 - y) / .82))
reweave(mesh_primitive("Male_Ranger_Arms"), "Senu_linho_mangas", sleeve,
        lambda x, y, z: (abs(x) / 1.05, (1.82 - y) / .82))
reweave(mesh_primitive("Male_Ranger_Feet_Boots"), "Senu_couro_e_faixas", footwear,
        lambda x, y, z: (x / .42 + .5, 1 - y / .64))

removed_names = {
    "Senu_Left_Shoulder_Cape", "Senu_Scarf", "Male_Ranger_Acc_Pauldron",
    "Male_Ranger_Arms_Bracer", "Male_Ranger_Body_Belt_2",
    "Senu_Headband_v3_Tail_0", "Senu_Headband_v3_Tail_1",
}
removed = {i for i, node in enumerate(nodes) if node.get("name") in removed_names}
assert len(removed) == len(removed_names) and removed.issubset(rig["children"])
rig["children"] = [child for child in rig["children"] if child not in removed]
assert not any(channel["target"].get("node") in removed for clip in document["animations"] for channel in clip["channels"])
for index in removed:
    nodes[index] = {}

LEATHER = material("Senu_couro_tabaco", (101, 58, 34))
EDGE = material("Senu_couro_pesponto", (166, 112, 63))
BRONZE = material("Senu_bronze_selo", (189, 137, 68), metal=.20)
BLUE = material("Senu_pedra_azul", (48, 126, 122))
PAPYRUS = material("Senu_papiro", (221, 193, 137))

def attach(name, bone, parts):
    primitives = []
    for vertices, faces, surface in parts:
        positions, normals, indices = [], [], []
        for face in faces:
            points = [vertices[index] for index in face]
            a = tuple(b - a for a, b in zip(points[0], points[1]))
            b = tuple(b - a for a, b in zip(points[0], points[2]))
            normal = (a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0])
            unit = tuple(axis / math.sqrt(sum(value*value for value in normal)) for axis in normal)
            start = len(positions)
            positions.extend(points)
            normals.extend([unit] * len(points))
            for i in range(1, len(points)-1):
                indices.extend([(start,), (start+i,), (start+i+1,)])
        count = len(positions)
        primitives.append({
            "attributes": {
                "POSITION": accessor(positions, 5126, "VEC3", True),
                "NORMAL": accessor(normals, 5126, "VEC3"),
                "JOINTS_0": accessor([(joints[bone], 0, 0, 0)] * count, 5123, "VEC4"),
                "WEIGHTS_0": accessor([(1., 0., 0., 0.)] * count, 5126, "VEC4"),
            },
            "indices": accessor(indices, 5123, "SCALAR"),
            "material": surface,
        })
    mesh = len(document["meshes"])
    document["meshes"].append({"name": name, "primitives": primitives})
    rig["children"].append(len(nodes))
    nodes.append({"name": name, "mesh": mesh, "skin": 0})

def prism(outline, near, far, axis, material_index):
    def xyz(point, depth):
        a, b = point
        return (a, b, depth) if axis == "z" else (depth, a, b) if axis == "x" else (b, depth, a)
    count = len(outline)
    vertices = [xyz(point, depth) for depth in (near, far) for point in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    faces.extend((i, (i+1) % count, (i+1) % count + count, i+count) for i in range(count))
    return vertices, faces, material_index

def octagon(x, y, width, height, cut=.24):
    w, h = width / 2, height / 2
    return [(x+a*w, y+b*h) for a,b in (
        (-1+cut,-1),(1-cut,-1),(1,-1+cut),(1,1-cut),(1-cut,1),(-1+cut,1),(-1,1-cut),(-1,-1+cut)
    )]

seal = [(0, 1.701), (-.045, 1.651), (0, 1.604), (.045, 1.651)]
stone = [(x*.68, 1.651 + (y-1.651)*.68) for x,y in seal]
attach("Senu_Selo_Hermetico", "spine_03", [
    prism(seal, .113, .139, "z", BRONZE),
    prism(stone, .139, .151, "z", BLUE),
])
roll = [(x, y) for x, y in octagon(-.132, -.188, .04, .044)]
attach("Senu_Bolsa_de_Escrita", "pelvis", [
    prism(octagon(1.272, -.083, .165, .112), -.223, -.157, "x", LEATHER),
    prism(octagon(1.322, -.083, .081, .120), -.231, -.221, "x", EDGE),
    prism(octagon(1.294, -.084, .022, .026), -.239, -.231, "x", BRONZE),
    prism(roll, 1.22, 1.399, "y", PAPYRUS),
    prism([(x * 1.02, z * 1.02) for x, z in roll], 1.30, 1.323, "y", EDGE),
])

# Preserve the original samplers, inverse binds, skin weights and clip payloads.
assert len(document["animations"]) == 52 and binary.startswith(base_binary)
binary.extend(b"\0" * (-len(binary) % 4))
document["buffers"][0]["byteLength"] = len(binary)
header = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
header += b" " * (-len(header) % 4)
payload = struct.pack("<I4s", len(header), b"JSON") + header
payload += struct.pack("<I4s", len(binary), b"BIN\0") + binary
DESTINATION.write_bytes(struct.pack("<4sII", b"glTF", 2, len(payload) + 12) + payload)
print("SCRIBE_MODEL_READY", len(document["animations"]), "unchanged animations", len(removed), "retired outfit pieces")

