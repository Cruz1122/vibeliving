#!/usr/bin/env python3
"""Shrinks the cover PNGs written by compose_cover.gd (issue #190).

Usage: python optimize_png.py [--colors N] <png> [<png> ...]

Without --colors the re-encode is lossless (zlib level 9 + PNG optimize).
With --colors N the image is reduced to an N-colour palette (Floyd-Steinberg
dithering), which keeps the low-poly flat shading and roughly halves the size.
Needs Pillow (pip install pillow). Files are rewritten in place.
"""
import argparse
from pathlib import Path

from PIL import Image


def optimize(path: Path, colors: int) -> None:
    before = path.stat().st_size
    image = Image.open(path).convert('RGB')
    if colors:
        image = image.quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                               dither=Image.Dither.FLOYDSTEINBERG)
    image.save(path, format='PNG', optimize=True, compress_level=9)
    after = path.stat().st_size
    print(f'{path.name}: {before:,} -> {after:,} bytes')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--colors', type=int, default=0, help='palette size (0 = lossless)')
    parser.add_argument('pngs', nargs='+', type=Path)
    args = parser.parse_args()
    for path in args.pngs:
        optimize(path, args.colors)


if __name__ == '__main__':
    main()
