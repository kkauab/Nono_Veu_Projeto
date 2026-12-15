"""Build the playtest as a separate Windows executable from its scene dependencies."""
import json
import os
import re
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCENE = "scenes/art/arena_3d/demo.tscn"
OUT = ROOT / "build/arena_3d"
QA = ROOT / "qa/arena_3d"
GODOT = Path(os.environ["USERPROFILE"]) / "Downloads/Godot_v4.7.2-stable_win64_console.exe"
TEMPLATE = ROOT / "build/dependencies/templates/windows_release_x86_64.exe"


def dependencies() -> set[str]:
    class_paths = {}
    for script in (ROOT / "scripts").rglob("*.gd"):
        match = re.search(r"^class_name\s+(\w+)", script.read_text(encoding="utf-8-sig"), re.M)
        if match:
            class_paths[match[1]] = script.relative_to(ROOT).as_posix()
    seen = set()
    pending = [SCENE]
    while pending:
        name = pending.pop()
        path = ROOT / name
        if name in seen or not path.is_file():
            continue
        if not name.startswith(("assets/", "scenes/", "scripts/", "resources/")):
            continue
        # These sprites are optional diagnostics in the prior comparison scene.
        if name.startswith(("assets/models/senu_quaternius_v12/poses_",
                            "assets/sprites/senu_v3", "assets/sprites/senu_v4",
                            "assets/sprites/senu_motion_v5")):
            continue
        seen.add(name)
        if path.suffix not in {".gd", ".tscn", ".tres", ".json", ".gdshader"}:
            continue
        source = path.read_text(encoding="utf-8-sig")
        pending.extend(re.findall(r'res://([^"\s\)]+)', source))
        if path.suffix == ".gd":
            pending.extend(class_paths[token] for token in set(re.findall(r"\b\w+\b", source))
                           if token in class_paths)
    if any(name.startswith("scripts/save/") for name in seen):
        raise RuntimeError("Arena depends on campaign saves")
    return seen


def run(log: str, *command: Path | str) -> str:
    log_path = QA / log
    with log_path.open("w", encoding="utf-8") as stream:
        subprocess.run([str(arg) for arg in command], cwd=ROOT, stdout=stream,
                       stderr=subprocess.STDOUT, check=True, timeout=180)
    output = log_path.read_text(encoding="utf-8", errors="replace")
    if re.search(r"^(?:SCRIPT ERROR|ERROR:)", output, re.M):
        raise RuntimeError(output[-4000:])
    return output


def main() -> None:
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    stage = ROOT / "build/arena_3d_source" / stamp
    stage.mkdir(parents=True)
    OUT.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)
    files = dependencies()
    for name in sorted(files):
        destination = stage / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / name, destination)
        importer = ROOT / (name + ".import")
        if importer.is_file():
            shutil.copy2(importer, stage / (name + ".import"))
    (stage / "project.godot").write_text(f'''config_version=5
[application]
config/name="O Nono Véu - Arena 3D"
run/main_scene="res://{SCENE}"
config/features=PackedStringArray("4.7", "GL Compatibility")
config/use_custom_user_dir=true
config/custom_user_dir_name="nono_veu_arena_3d"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
2d/snap/snap_2d_transforms_to_pixel=true
[physics]
common/physics_ticks_per_second=60
''', encoding="utf-8")
    (stage / "export_presets.cfg").write_text(f'''[preset.0]
name="Arena"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.bin"
exclude_filter=""
script_export_mode=2
[preset.0.options]
custom_template/release="{TEMPLATE.as_posix()}"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
''', encoding="utf-8")
    run("package_import.log", GODOT, "--headless", "--editor", "--path", stage, "--import", "--quit")
    candidate = stage / "Arena_3D.exe"
    run("package_export.log", GODOT, "--headless", "--path", stage, "--export-release", "Arena", candidate)
    log = QA / "export_smoke.log"
    run("export_stdout.log", candidate, "--log-file", log, "--", "--qa", "--arena-smoke")
    output = log.read_text(encoding="utf-8", errors="replace")
    if "ARENA_EXPORT_SMOKE_OK" not in output or re.search(r"^(?:SCRIPT ERROR|ERROR:)", output, re.M):
        raise RuntimeError(output[-4000:])
    shutil.copy2(candidate, OUT / candidate.name)
    for name in ["Godot-LICENSE.txt", "Godot-COPYRIGHT.txt"]:
        shutil.copy2(ROOT / "tools/distribution/legal" / name, OUT / name)
    shutil.copy2(ROOT / "assets/models/senu_quaternius_v12/CREDITOS.txt", OUT / "CREDITOS.txt")
    for part in ["ranger", "base", "animations"]:
        license_path = ROOT / "art/third_party/quaternius_fantasy_standard" / part / "LICENSE_QUATERNIUS.txt"
        shutil.copy2(license_path, OUT / f"Quaternius-{part}-LICENSE.txt")
    (QA / "package_manifest.json").write_text(json.dumps(sorted(files), indent=2), encoding="utf-8")
    print("ARENA_PACKAGE_OK", OUT / candidate.name, len(files), "dependencies")


if __name__ == "__main__":
    main()
