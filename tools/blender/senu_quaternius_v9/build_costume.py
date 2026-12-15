"""Apply the Reverso-inspired textile and seal to the capeless v8 model."""
import json
import math
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "assets/models/senu_quaternius_v8/senu.glb"
DESTINATION = ROOT / "assets/models/senu_quaternius_v9/senu.glb"

INDIGO = (54, 60, 73)
CHARCOAL = (35, 43, 51)
PATINA = (63, 94, 91)
DUSK = (76, 64, 88)
BRONZE_THREAD = (140, 115, 79)
FADED_THREAD = (93, 83, 72)


def tunic(u, v):
    x = (u - .5) * .52
    y = 1.82 - v * .82
    stripe = abs(abs(x) - .113)
    if y > 1.745 and abs(x) < .105:
        return BRONZE_THREAD if y < 1.755 else CHARCOAL
    if y < 1.096:
        return BRONZE_THREAD if 1.073 < y < 1.083 else CHARCOAL
    if stripe < .028:
        # The two bands echo the material world and its dimmer reflection.
        ground = PATINA if x > 0 else DUSK
        glyph = abs((y * 15 % 1) - .5) * 2 + stripe / .021
        return BRONZE_THREAD if .47 < glyph < .72 else ground
    if stripe < .034:
        return FADED_THREAD
    fold = round(5 * math.cos(x * 75) + 4 * math.sin(x * 131 + y * 6))
    return tuple(channel + fold for channel in INDIGO)


def sleeve(u, v):
    x = u * 1.05
    if .398 < x < .442:
        return PATINA if .41 < x < .428 else CHARCOAL
    if .385 < x < .398 or .442 < x < .45:
        return FADED_THREAD
    return INDIGO if x < .45 else (64, 67, 79)


def footwear(u, v):
    y = .64 * (1 - v)
    if y < .14:
        return (56, 43, 39) if y < .045 else (73, 53, 45)
    fold = (y * 22 - u * 1.1) % 1
    if y < .162 or fold < .115:
        return (63, 59, 60)
    if fold < .22:
        return (107, 99, 93)
    return (85, 80, 80)


def weave_png(paint, size=256):
    def chunk(tag, payload):
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload))

    image = bytearray()
    for y in range(size):
        image.append(0)
        for x in range(size):
            color = paint((x + .5) / size, (y + .5) / size)
            thread = (x * 13 + y * 17) % 7 - 3
            image.extend(max(0, min(255, channel + thread)) for channel in color)
    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(image, 9)) + chunk(b"IEND", b"")


def color_factor(rgb):
    return [
        ((channel / 255 + .055) / 1.055) ** 2.4 if channel > 10 else channel / 3294.6
        for channel in rgb
    ] + [1.]


def main():
    source = SOURCE.read_bytes()
    json_size = struct.unpack_from("<I", source, 12)[0]
    doc = json.loads(source[20:20 + json_size])
    original = source[28 + json_size:]
    data = bytearray(original)
    materials = {mat["name"]: mat for mat in doc["materials"]}

    for name, paint in [
        ("Senu_linho_clavi", tunic),
        ("Senu_linho_mangas", sleeve),
        ("Senu_couro_e_faixas", footwear),
    ]:
        texture_id = materials[name]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        image = doc["images"][doc["textures"][texture_id]["source"]]
        pixels = weave_png(paint)
        data.extend(b"\0" * (-len(data) % 4))
        image["bufferView"] = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(pixels)})
        data.extend(pixels)

    swatches = {
        "Senu2D_band": (149, 130, 103),
        "Senu2D_band_shadow": (85, 73, 64),
        "Senu_bronze_selo": (146, 112, 66),
        "Senu_pedra_azul": (150, 106, 176),
        "Senu_couro_tabaco": (65, 46, 41),
        "Senu_couro_pesponto": (110, 81, 59),
        "Senu_papiro": (177, 153, 109),
    }
    for name, rgb in swatches.items():
        materials[name]["pbrMetallicRoughness"]["baseColorFactor"] = color_factor(rgb)

    stone = materials["Senu_pedra_azul"]
    stone["name"] = "Senu_pedra_do_Reverso"
    stone["emissiveFactor"] = [.024, .009, .042]
    stone["pbrMetallicRoughness"]["roughnessFactor"] = .42
    materials["Senu2D_linen_light"]["pbrMetallicRoughness"]["baseColorFactor"] = [.20, .22, .27, 1.]

    assert len(doc["animations"]) == 52 and data.startswith(original)
    data.extend(b"\0" * (-len(data) % 4))
    doc["buffers"][0]["byteLength"] = len(data)
    header = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    header += b" " * (-len(header) % 4)
    payload = struct.pack("<I4s", len(header), b"JSON") + header
    payload += struct.pack("<I4s", len(data), b"BIN\0") + data
    DESTINATION.write_bytes(struct.pack("<4sII", b"glTF", 2, len(payload) + 12) + payload)
    print("REVERSO_MODEL_READY", len(doc["animations"]), "animations")


if __name__ == "__main__":
    main()

