"""Builds VibeLiving's window and taskbar icon from the logo.

The icon is the logo's four tool tiles fanned like a hand of cards, with the
octopus in front (chosen by the team on 2026-12-16 over eight other ideas). The
tiles are cut from the logo itself, so the icon always matches it.

Outputs (shipped, so they live under game/):
  game/presentation/menus/assets/app_icon.ico  16, 24, 32, 48, 64, 128 and 256 px, for Windows
  game/presentation/menus/assets/app_icon.png  256 px (window icon and Linux export)

Run from the project root:
  python tools/packaging/make_app_icon.py [--preview-dir DIR]
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
LOGO = ROOT / "game/presentation/menus/assets/vibeliving_logo.png"
OUT_DIR = ROOT / "game/presentation/menus/assets"

## A pixel inside each tile of vibeliving_logo.png, and the box that holds the tiles
## (it stops above the letters, which touch the robot tile's shadow).
TILE_SEEDS = {"robot": (470, 200), "sparkle": (700, 110), "octo": (950, 130), "code": (1190, 200)}
TILES_BOX = (300, 0, 1330, 330)
## Back to front: tile, rotation (degrees, counter-clockwise), centre x as a share of the icon.
## A closed fan fills more of the square, so the icon reads as big as its neighbours
## on the taskbar and the desktop.
FAN = (("code", -16.0, 0.59), ("robot", 14.0, 0.41), ("sparkle", 6.0, 0.46), ("octo", -4.0, 0.53))
FAN_Y = 0.53
CARD_SIZE = 0.70
MASTER = 512
SIZES = (16, 24, 32, 48, 64, 128, 256)


def tile(logo: Image.Image, seed: tuple[int, int]) -> Image.Image:
    """The tile (with its outline and shadow) that contains [seed], straightened."""
    alpha = logo.getchannel("A")
    pixels = alpha.load()
    left, top, right, bottom = TILES_BOX
    width, height = logo.size
    keep = bytearray(width * height)
    keep[seed[1] * width + seed[0]] = 1
    stack = [seed]
    while stack:
        x, y = stack.pop()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if left <= nx < right and top <= ny < bottom and not keep[ny * width + nx] and pixels[nx, ny] > 0:
                keep[ny * width + nx] = 1
                stack.append((nx, ny))
    mask = Image.frombytes("L", logo.size, bytes(255 if k else 0 for k in keep))
    cut = logo.copy()
    cut.putalpha(Image.composite(alpha, Image.new("L", logo.size, 0), mask))
    cut = cut.crop(cut.getbbox())
    return _straighten(cut)


def _straighten(image: Image.Image) -> Image.Image:
    """Rotates the tile to the angle with the smallest bounding box (upright)."""
    best_area, best_angle = None, 0.0
    for step in range(-60, 61):
        angle = step * 0.5
        box = image.rotate(angle, resample=Image.BICUBIC, expand=True).getbbox()
        area = (box[2] - box[0]) * (box[3] - box[1])
        if best_area is None or area < best_area:
            best_area, best_angle = area, angle
    turned = image.rotate(best_angle, resample=Image.BICUBIC, expand=True)
    return turned.crop(turned.getbbox())


def fan_of_cards() -> Image.Image:
    logo = Image.open(LOGO).convert("RGBA")
    tiles = {name: tile(logo, seed) for name, seed in TILE_SEEDS.items()}
    icon = Image.new("RGBA", (MASTER, MASTER), (0, 0, 0, 0))
    for name, angle, x in FAN:
        card = tiles[name].rotate(angle, resample=Image.BICUBIC, expand=True)
        scale = MASTER * CARD_SIZE / max(card.size)
        card = card.resize((round(card.width * scale), round(card.height * scale)), Image.LANCZOS)
        icon.alpha_composite(card, (round(MASTER * x - card.width / 2), round(MASTER * FAN_Y - card.height / 2)))
    return icon.crop(_square_box(icon.getbbox()))


def _square_box(box: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    """The smallest square around [box], so the fan fills the icon edge to edge."""
    side = max(box[2] - box[0], box[3] - box[1])
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    return (round(cx - side / 2), round(cy - side / 2), round(cx + side / 2), round(cy + side / 2))


def scaled(image: Image.Image, size: int) -> Image.Image:
    small = image.resize((size, size), Image.LANCZOS)
    if size <= 32:
        small = small.filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=1))
    return small


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--preview-dir", type=Path, help="write each size as PNG here and do not touch the game files")
    args = parser.parse_args()

    icon = fan_of_cards()
    frames = {size: scaled(icon, size) for size in SIZES}
    if args.preview_dir:
        args.preview_dir.mkdir(parents=True, exist_ok=True)
        for size, frame in frames.items():
            frame.save(args.preview_dir / f"icon_{size}.png")
        return

    largest = frames[SIZES[-1]]
    others = [frames[size] for size in SIZES[:-1]]
    largest.save(OUT_DIR / "app_icon.ico", format="ICO", sizes=[(s, s) for s in SIZES], append_images=others)
    largest.save(OUT_DIR / "app_icon.png")


if __name__ == "__main__":
    main()
