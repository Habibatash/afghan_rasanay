#!/usr/bin/env python3
"""Create official Nawa PNG assets from the checked-in source logo."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE_NAMES = (
    "mobile/assets/images/nawa_logo.png",
    "assets/nawa_logo.png",
    "mobile/assets/icon.png",
    "157512.jpg",
    "nawa_logo.jpg",
    "1797311860995.jpg",
)
source = next((ROOT / name for name in SOURCE_NAMES if (ROOT / name).is_file()), None)
if source is None:
    raise SystemExit("Nawa source logo is missing from the repository root.")

with Image.open(source) as opened:
    original = opened.convert("RGBA")
    side = max(original.width, original.height)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 255))
    square.alpha_composite(
        original,
        ((side - original.width) // 2, (side - original.height) // 2),
    )
    logo = square.convert("RGB")

def save_png(path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    logo.resize((size, size), Image.Resampling.LANCZOS).save(
        path, format="PNG", optimize=True
    )

save_png(ROOT / "mobile/assets/images/nawa_logo.png", 1024)
save_png(ROOT / "mobile/assets/icon.png", 512)
save_png(ROOT / "assets/nawa_logo.png", 1024)
save_png(ROOT / "assets/favicon-16.png", 16)
save_png(ROOT / "assets/favicon-32.png", 32)
save_png(ROOT / "assets/apple-touch-icon.png", 180)
save_png(ROOT / "assets/icon-192.png", 192)
save_png(ROOT / "assets/icon-512.png", 512)

(ROOT / "assets").mkdir(parents=True, exist_ok=True)
logo.resize((48, 48), Image.Resampling.LANCZOS).save(
    ROOT / "favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)]
)
print(f"Prepared Nawa logo from {source.name}")
