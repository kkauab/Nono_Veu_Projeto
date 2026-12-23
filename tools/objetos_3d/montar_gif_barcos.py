"""Monta qa/objetos_3d/barcos_no_jogo_r1.gif dos quadros de barcos_no_jogo.gd -- --quadros (Python puro).

python tools/objetos_3d/montar_gif_barcos.py [escala]
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/senu_3d2d_v1"))
from montar_gif import read_png, write_gif, crop_scale  # noqa: E402

QA = ROOT / "qa/objetos_3d"


def main():
    k = int(sys.argv[1]) if len(sys.argv) > 1 else 2
    files = sorted((QA / "barcos_gif").glob("f_*.png"))
    # Navio: todos os quadros; o Senu remando (últimos 36): um sim, um não, para caber em 6 MB.
    files = files[:-36] + files[-36::2]
    raw = [read_png(f) for f in files]
    h, w = len(raw[0]), len(raw[0][0])
    frames = [crop_scale(r, 0, 0, w, h, k) for r in raw]
    out = QA / "barcos_no_jogo_r1.gif"
    write_gif(frames, out, [8] * (len(frames) - 18) + [16] * 18)  # 12,5 qps; o remo a 6
    print("GIF_OK", len(frames), "quadros", out.stat().st_size // 1024, "KiB")


if __name__ == "__main__":
    main()
