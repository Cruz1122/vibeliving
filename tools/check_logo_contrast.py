"""Grayscale and polarity check for the VibeLiving logo (#178, AST-003).

usage: python3 tools/check_logo_contrast.py game/presentation/menus/assets/vibeliving_logo.png (needs Pillow)
Composites the logo on a light plate and on dark plates, converts to
grayscale and reports WCAG 2.x contrast between the plate and the logo.
"""
import sys
from PIL import Image, ImageFilter

def lin(c):
    c /= 255
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

def lum(rgb):
    r, g, b = rgb
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)

def ratio(a, b):
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)

def gray(rgb):  # Rec. 601 luma, what a grayscale filter uses
    v = round(0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2])
    return (v, v, v)

PLATES = {'light #FFFFFF': (255, 255, 255), 'theme background #2E2340': (46, 35, 64), 'dark #101010': (16, 16, 16)}
RING_PX = 8     # width of the silhouette band that touches the plate
MIN_RATIO = 3.0  # WCAG 2.x non-text contrast
img = Image.open(sys.argv[1]).convert('RGBA')
alpha = img.getchannel('A')
inner = alpha.point(lambda a: 255 if a >= 250 else 0).filter(ImageFilter.MinFilter(2 * RING_PX + 1))
pixels = list(img.getdata())
inner_px = list(inner.getdata())
opaque = [p[:3] for p in pixels if p[3] >= 250]
ring = [p[:3] for p, i in zip(pixels, inner_px) if p[3] >= 250 and i == 0]
fill = [p for p in opaque if gray(p)[0] >= 128]
print(f'{img.size[0]}x{img.size[1]}, {len(opaque)} opaque pixels, {len(ring)} in the {RING_PX}px outer band, {len(fill)} light-fill pixels (luma >= 128)')
ink = sorted(gray(p)[0] for p in opaque)
p05, p95 = ink[len(ink) // 20], ink[len(ink) * 19 // 20]
print(f'internal contrast, brightest 5% vs darkest 5% luma ({p95} vs {p05}): {ratio(lum((p95,)*3), lum((p05,)*3)):.2f}:1')

def median_ratio(group, plate_lum):
    r = sorted(ratio(lum(gray(p)), plate_lum) for p in group)
    return r[len(r) // 2]

for name, plate in PLATES.items():
    pl = lum(plate)
    band, light = median_ratio(ring, pl), median_ratio(fill, pl)
    verdict = 'PASS' if max(band, light) >= MIN_RATIO else 'FAIL'
    print(f'{name}: outer band median {band:.2f}:1, light fill median {light:.2f}:1 -> {verdict}')
