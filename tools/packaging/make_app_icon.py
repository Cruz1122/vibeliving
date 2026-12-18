"""Builds VibeLiving's window and taskbar icon from the logo.

From 64 px up the icon is the logo's four tool tiles fanned like a hand of cards,
with the octopus in front (chosen by the team on 2026-12-16 over eight other ideas);
the back tiles are cut from the logo itself, and the front octopus is the bold one of
the small sizes, so every size shows the same face. At 16-48 px
(taskbar, title bar, desktop at 100 %) four detailed cards turn to mush, so those sizes
are the octopus tile alone, redrawn with thicker shapes and more contrast.

Outputs (shipped, so they live under game/):
  game/presentation/menus/assets/app_icon.ico  16-256 px (every size Windows asks for), for Windows
  game/presentation/menus/assets/app_icon.png  256 px (window icon and Linux export)

Run from the project root:
  python tools/packaging/make_app_icon.py [--preview-dir DIR]
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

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
SIZES = (16, 20, 24, 32, 40, 48, 64, 96, 128, 256)
## Up to this size the icon is the bold octopus; above it, the fan of cards.
SMALL_MAX = 48
## Colours of the octopus tile (title_icon.gd), with a darker body for contrast.
OCTO_TILE = (244, 137, 74)
OCTO_BODY = (150, 62, 30)
INK = (31, 25, 42)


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
    tiles["octo"] = bold_octopus()  # The front card matches the small sizes.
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


def bold_octopus(side: int = 1024) -> Image.Image:
    """The octopus tile redrawn for small sizes: thick ink border, no shadow, a darker
    body and oversized sunglasses, the shapes that still read at 16 px."""
    img = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    r = side
    border = round(r * 0.06)
    radius = round(r * 0.22)
    draw.rounded_rectangle((0, 0, r - 1, r - 1), radius=radius, fill=INK)
    draw.rounded_rectangle((border, border, r - 1 - border, r - 1 - border), radius=radius - border, fill=OCTO_TILE)
    cx, cy = r / 2, r / 2 + r * 0.02

    def circle(x: float, y: float, rad: float) -> None:
        draw.ellipse((cx + x - rad, cy + y - rad, cx + x + rad, cy + y + rad), fill=OCTO_BODY)

    for i in range(4):
        circle(-r * 0.255 + i * r * 0.17, r * 0.2, r * 0.085)
    circle(0, -r * 0.04, r * 0.29)
    draw.rectangle((cx - r * 0.33, cy - r * 0.1, cx + r * 0.33, cy - r * 0.035), fill=INK)
    for side_x in (-1, 1):
        x0 = cx + side_x * r * 0.165 - r * 0.135
        draw.rounded_rectangle((x0, cy - r * 0.1, x0 + r * 0.27, cy + r * 0.07), radius=round(r * 0.04), fill=INK)
    draw.arc((cx - r * 0.075, cy + r * 0.05, cx + r * 0.075, cy + r * 0.17), 20, 160, fill=INK, width=round(r * 0.03))
    return img


def scaled(fan: Image.Image, octopus: Image.Image, size: int) -> Image.Image:
    source = octopus if size <= SMALL_MAX else fan
    return source.resize((size, size), Image.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--preview-dir", type=Path, help="write each size as PNG here and do not touch the game files")
    args = parser.parse_args()

    fan = fan_of_cards()
    octopus = bold_octopus()
    frames = {size: scaled(fan, octopus, size) for size in SIZES}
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
