"""Monta qa/objetos_3d/cais_vivo_r1.gif dos quadros de cais_vivo.gd (Python puro, até 6 MB).

python tools/objetos_3d/montar_gif_cais.py [passo]
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
from montar_gif import read_png, write_gif  # noqa: E402

QA = ROOT / "qa/objetos_3d"


def main():
    step = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    files = sorted((QA / "cais_vivo_quadros").glob("f_*.png"))[::step]
    frames = [read_png(f) for f in files]
    out = QA / "cais_vivo_r1.gif"
    write_gif(frames, out, [10 * step] * len(frames))
    print("GIF_OK", len(frames), "quadros", out.stat().st_size // 1024, "KiB")


if __name__ == "__main__":
    main()
