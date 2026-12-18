"""Builds the boot splash shown while the engine loads the game.

The logo sits in the middle of a 1920x1080 card in the menus' purple, at the
same width share as the title's logo, so the splash flows into the title. The
project shows it with stretch mode Keep, so it scales with the window.

Output (shipped): game/presentation/menus/assets/boot_splash.png
Run from the project root:  python tools/packaging/make_boot_splash.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
LOGO = ROOT / "game/presentation/menus/assets/vibeliving_logo.png"
OUT = ROOT / "game/presentation/menus/assets/boot_splash.png"
SIZE = (1920, 1080)
PURPLE = (46, 35, 64, 255)  # Palette.BACKGROUND #2E2340, also boot_splash/bg_color
LOGO_WIDTH_SHARE = 0.45


def main() -> None:
    card = Image.new("RGBA", SIZE, PURPLE)
    logo = Image.open(LOGO).convert("RGBA")
    width = round(SIZE[0] * LOGO_WIDTH_SHARE)
    logo = logo.resize((width, round(logo.height * width / logo.width)), Image.LANCZOS)
    card.alpha_composite(logo, ((SIZE[0] - logo.width) // 2, (SIZE[1] - logo.height) // 2))
    card.convert("RGB").save(OUT, optimize=True)


if __name__ == "__main__":
    main()
