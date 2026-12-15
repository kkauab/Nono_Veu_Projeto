"""Re-dress the existing rig using the same skin and original animation data."""
import json
import math
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "assets/models/senu_quaternius_v7/senu.glb"
DESTINATION = ROOT / "assets/models/senu_quaternius_v11/senu.glb"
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

LINEN = (177, 160, 137)
WINE = (106, 51, 54)
BLACK = (57, 52, 52)
BRONZE_THREAD = (164, 127, 77)
CLAY = (122, 89, 74)


def stitched_band(across, along, ground=WINE):
    if .09 < across < .16 or .84 < across < .91:
        return BRONZE_THREAD
    phase = (along * 18) % 1
    diamond = abs(phase - .5) * 2 + abs(across - .5) * 4
    return BRONZE_THREAD if .53 < diamond < .70 else ground


def tunic(u, v):
    x = (u - .5) * .52
    y = 1.82 - v * .82
    # A shallow woven yoke makes the neckline read at sprite scale.
    collar = 1.592 + .141 * (abs(x) / .193) ** 1.67
    neck = 1.729 + .036 * (abs(x) / .145) ** 2
    if abs(x) < .193 and collar < y < neck:
        rim = y - collar
        if rim < .012:
            return BRONZE_THREAD
        if .021 < rim < .037 and abs((x * 48) % 1 - .5) < .22:
            return (148, 110, 71)
        return (39, 63, 65) if rim < .047 else (31, 52, 57)
    if y > neck and abs(x) < .128:
        return BLACK
    # Woven vertical panels and a heavy patterned lower edge.
    stripe = abs(abs(x) - .127)
    if y < 1.137:
        return stitched_band((y - 1.025) / .112, u, BLACK)
    if stripe < .035:
        return stitched_band((abs(x) - .092) / .070, y, WINE)
    fold = round(8 * math.cos(x * 74) + 4 * math.sin(x * 109 + y * 7))
    # The dark upper garment and light skirt separate torso and legs in the sprite.
    cloth = (110, 83, 62) if y > 1.384 else LINEN
    return tuple(channel + fold for channel in cloth)


def sleeve(u, v):
    x = u * 1.05
    if .38 < x < .447:
        return stitched_band((x - .38) / .067, v)
    if x >= .705:
        return (133, 111, 91) if (u * 54 + v * .7) % 1 > .15 else CLAY
    return (130, 105, 80) if x < .447 else (164, 144, 116)


def sash(u, v):
    y = 1 - v
    if y < .07 or y > .93:
        return BLACK
    if .11 < y < .17 or .81 < y < .87:
        return BRONZE_THREAD
    fold = round(8 * math.sin(v * math.tau * 3 + u * 2))
    return (WINE[0] + fold, WINE[1] + fold, WINE[2] + fold)


def footwear(u, v):
    y = .64 * (1 - v)
    if y < .14:
        return (49, 32, 25) if y < .045 else (76, 46, 30)
    fold = (y * 22 - u * 1.1) % 1
    if y < .162 or fold < .115:
        return (83, 57, 44)
    if fold < .22:
        return (136, 101, 71)
    return (111, 80, 59)


def hematite(u, v):
    x, y = (u - .5) * 2, (.5 - v) * 2
    stone = 48 + round(6 * math.sin(x * 7 + y * 3) + 4 * math.cos(y * 14))
    radius = math.hypot(x, y)
    etched = (170, 139, 87)
    if .81 < radius < .87:
        return etched
    body = -.05 + .27 * math.sin((y + .73) * 8.8)
    if -.63 < y < .30 and abs(x - body) < .066:
        return etched
    head = math.hypot((x - .08) * 1.12, y - .35)
    if head < .133 or (.08 < x < .32 and .30 < y < .38):
        return etched
    angle = math.atan2(y - .35, x - .08)
    if y > .34 and .15 < head < .28 and abs(math.sin(angle * 6)) < .35:
        return etched
    return (stone, stone + 2, stone + 4)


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
reweave(mesh_primitive("Male_Ranger_Body_Belt_1"), "Senu_faixa_vinho", sash,
        lambda x, y, z: (x / .37 + .5, (1.397 - y) / .067))
materials = {mat["name"]: mat for mat in document["materials"]}
materials["Senu2D_linen_light"]["pbrMetallicRoughness"]["baseColorFactor"] = [.58, .52, .47, 1.]
materials["Senu2D_band"]["pbrMetallicRoughness"]["baseColorFactor"] = [.34, .197, .104, 1.]
materials["Senu2D_band_shadow"]["pbrMetallicRoughness"]["baseColorFactor"] = [.16, .048, .035, 1.]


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
BRONZE = material("Senu_bronze_envelhecido", (172, 122, 62), metal=.29)
GEM = material("Senu_hematita_gravada", BLACK, textile("Senu_Chnoubis_gravado", hematite), metal=.16)
CORD = material("Senu_cordao_escuro", (60, 42, 36))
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
        if surface == GEM:
            primitives[-1]["attributes"]["TEXCOORD_0"] = accessor(
                [(x / .115 + .5, (1.655 - y) / .146 + .5) for x, y, z in positions], 5126, "VEC2"
            )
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

def oval(width, height):
    return [
        (width * .5 * math.cos(i * math.tau / 24), 1.655 + height * .5 * math.sin(i * math.tau / 24))
        for i in range(24)
    ]


cord = [
    (-.093, 1.754, .066), (-.063, 1.729, .095), (0, 1.711, .137),
    (.063, 1.729, .095), (.093, 1.754, .066),
    (-.093, 1.746, .067), (-.063, 1.719, .096), (0, 1.701, .139),
    (.063, 1.719, .096), (.093, 1.746, .067),
]
cord_faces = [(i, i + 5, i + 6, i + 1) for i in range(4)]
attach("Senu_Amuleto_de_Hematita", "spine_03", [
    (cord, cord_faces, CORD),
    prism(oval(.135, .166), .113, .145, "z", BRONZE),
    prism(oval(.115, .146), .145, .154, "z", GEM),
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
print("INITIATE_MODEL_READY", len(document["animations"]), "unchanged animations", len(removed), "retired outfit pieces")

