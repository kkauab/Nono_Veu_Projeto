"""Instala os monumentos 3D+2D renderizados (qa/monumentos_3d2d/) no jogo.

Uso: python tools/blender/monumentos_3d2d/instalar.py
Copia os PNG para assets/world/monumentos_3d2d_v1/ e escreve o manifesto lido por
scripts/world/port_art.gd. Os tipos "grand_*" são peças novas, postas à mão; o farol
substitui o "lighthouse" do atlas v7. Depois rode o Godot com --import uma vez.
"""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "qa/monumentos_3d2d"
DST = ROOT / "assets/world/monumentos_3d2d_v1"
KINDS = {"farol": "lighthouse", "obelisco": "grand_obelisk", "templo": "grand_temple",
         "armazem": "grand_warehouse", "arco": "grand_arch"}

DST.mkdir(parents=True, exist_ok=True)
props = {}
for name, kind in KINDS.items():
    meta = json.loads((SRC / f"{name}.json").read_text(encoding="utf-8"))
    shutil.copyfile(SRC / f"{name}.png", DST / f"{name}.png")
    used = meta["used"]
    props[kind] = {"texture": f"{name}.png", "canvas": meta["canvas"], "pivot": meta["pivot"],
                   "content_size": [used[2], used[3]], "base_m": meta["base_m"],
                   "foundations": meta["foundations"]}
# Peças de distrito (kit.py): tipo "kit_<nome>", em subpasta própria.
KIT = SRC / "kit"
if KIT.exists():
    (DST / "kit").mkdir(exist_ok=True)
    for meta_path in sorted(KIT.glob("*.json")):
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        name = meta["name"]
        shutil.copyfile(KIT / f"{name}.png", DST / "kit" / f"{name}.png")
        used = meta["used"]
        props["kit_" + name] = {"texture": f"kit/{name}.png", "canvas": meta["canvas"], "pivot": meta["pivot"],
                                "content_size": [used[2], used[3]], "base_m": meta["base_m"],
                                "foundations": meta["foundations"]}
manifest = {"version": 1, "fonte": "tools/blender/monumentos_3d2d/monumentos.py", "props": props}
(DST / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
(SRC / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
print("instalados:", ", ".join(props))
