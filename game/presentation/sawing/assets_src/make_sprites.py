#!/usr/bin/env python3
"""Genera el arte pixel del minijuego de aserrar (R4-19, parte visual).

Todo se dibuja con formas de Pillow a la resolucion nativa de 480x72 px; nada se
copia del mock. Las posiciones y la paleta se calcaron de
`r4-kit/sawing_reference/template_480x72.png` (ver SAWING_UI_SPEC.md).

Uso (desde la raiz del repo):
    python game/presentation/sawing/assets_src/make_sprites.py

Salida en `game/presentation/sawing/assets/`:
    bg.png           fondo opaco 480x72 (cielo, colinas, pinos, pasto)
    log_pile.png     pila de troncos (capa 480x72 con transparencia)
    log_dome.png     domo del tronco detras de la sierra (capa 480x72)
    log_cut.png      corte circular delante, abajo (capa 480x72)
    saw.png          hoja y mangos (capa 480x72; se desplaza en x)
    arm_left.png     mano y manga izquierdas (capa 480x72; se desplaza con la sierra)
    arm_right.png    espejo de arm_left.png
    sawdust_pose.png aserrin quieto de la pose fija (capa 480x72)
    sawdust.png      particula de aserrin 2x2
    loose_log.png    tronco suelto que aparece al completar una madera
    icon_log.png     icono de tronco de los paneles
    log_half_left.png / log_half_right.png
                     mitades del tronco partido al acertar (capas 480x72; salen
                     de log_dome + log_cut, cortadas por una linea en zigzag)
    log_crack.png    grieta que deja el atasco al fallar (capa 480x72)
    splinter.png     astilla 3x2 que salta al partirse el tronco
"""
from pathlib import Path

from PIL import Image, ImageDraw

W, H = 480, 72
OUT = Path(__file__).resolve().parent.parent / "assets"


def rgb(hex_color: str, alpha: int = 255) -> tuple:
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


# ---------------------------------------------------------------- paleta
P = {
    "sky_top": rgb("#7cb3db"),
    "sky_bottom": rgb("#86b8d9"),
    "cloud": rgb("#a9cbe4"),
    "cloud_hi": rgb("#cfe1ee"),
    "hill_far": rgb("#5d86ab"),
    "hill_far_dark": rgb("#56809f"),
    "hill_mid": rgb("#527a8c"),
    "pine_teal": rgb("#4a6c6f"),
    "pine_teal_hi": rgb("#557a78"),
    "pine_dark": rgb("#3a525b"),
    "pine_dark_hi": rgb("#405f5f"),
    "pine_green": rgb("#4c6d55"),
    "pine_green_hi": rgb("#58795c"),
    "bush": rgb("#466765"),
    "trunk": rgb("#463f4c"),
    "trunk_hi": rgb("#6e4c44"),
    "grass": rgb("#6d9459"),
    "grass_hi": rgb("#79a062"),
    "grass_dark": rgb("#5f8551"),
    "outline": rgb("#2c2433"),
    "blade": rgb("#a09fa5"),
    "blade_hi": rgb("#d9d9db"),
    "blade_lo": rgb("#8a8992"),
    "blade_slot": rgb("#6a5a5e"),
    "teeth": rgb("#3a3344"),
    "handle": rgb("#d24b43"),
    "handle_lo": rgb("#9d3f3d"),
    "handle_hi": rgb("#e8665a"),
    "handle_hole": rgb("#2c2433"),
    "skin": rgb("#f4ac73"),
    "skin_lo": rgb("#d98d5c"),
    "skin_hi": rgb("#f8bf8a"),
    "sleeve": rgb("#524d6d"),
    "sleeve_lo": rgb("#3e3a56"),
    "sleeve_hi": rgb("#5f5a7c"),
    "wood": rgb("#aa673d"),
    "wood_lo": rgb("#8e5235"),
    "wood_hi": rgb("#bb7647"),
    "wood_edge": rgb("#6e4434"),
    "ring": rgb("#eea95f"),
    "ring_lo": rgb("#d58d4c"),
    "ring_line": rgb("#c97e43"),
    "bark": rgb("#6e4331"),
    "bark_lo": rgb("#4e3128"),
    "bark_hi": rgb("#9a5f3a"),
    "dome_shadow": rgb("#4a3433"),
    "pile_body": rgb("#6f4a40"),
    "pile_body_lo": rgb("#5a3d3a"),
    "pile_hi": rgb("#9a5a3e"),
    "pile_end": rgb("#c48c4c"),
    "pile_end_hi": rgb("#d9a25c"),
    "pile_end_lo": rgb("#a8743c"),
    "dust": rgb("#e9a050"),
    "dust_lo": rgb("#b97a3e"),
    "dust_heap": rgb("#7a4a32"),
}


def new_layer() -> Image.Image:
    return Image.new("RGBA", (W, H), (0, 0, 0, 0))


def hline(d: ImageDraw.ImageDraw, x0: int, x1: int, y: int, c) -> None:
    if x1 >= x0:
        d.line([(x0, y), (x1, y)], fill=c)


# ---------------------------------------------------------------- fondo
def pine(d, cx, tip, base, hw, body, hi, tiers=4):
    """Pino de pixel art por niveles: cada nivel se ensancha y vuelve a cerrarse."""
    span = max(1, base - tip)
    tier_h = span / tiers
    for y in range(tip, base + 1):
        t = (y - tip) / span
        k = ((y - tip) % tier_h) / tier_h
        w = int(round(hw * (0.35 + 0.65 * t) * (0.55 + 0.45 * k)))
        w = max(0 if y == tip else 1, w)
        hline(d, cx - w, cx + w, y, body)
        # luz a la izquierda de cada nivel
        hline(d, cx - w, cx - w + max(0, w // 2 - 1), y, hi)


def trunk(d, x0, x1, y0, y1):
    d.rectangle([x0, y0, x1, y1], fill=P["trunk"])
    if x1 - x0 >= 5:
        d.rectangle([x1 - 3, y0, x1 - 2, y1], fill=P["trunk_hi"])


def make_bg() -> Image.Image:
    im = Image.new("RGBA", (W, H), P["sky_top"])
    d = ImageDraw.Draw(im)
    # cielo con degradado suave
    for y in range(H):
        t = min(1.0, y / 30)
        c = tuple(int(P["sky_top"][i] * (1 - t) + P["sky_bottom"][i] * t) for i in range(3)) + (255,)
        hline(d, 0, W - 1, y, c)
    # nubes pequenas
    for cx, cy, w in ((168, 6, 6), (312, 4, 5), (458, 13, 4)):
        d.rectangle([cx - w, cy, cx + w, cy + 1], fill=P["cloud"])
        d.rectangle([cx - w + 2, cy - 1, cx + w - 2, cy - 1], fill=P["cloud_hi"])
    # colinas lejanas azules con puntas de pino
    for x in range(W):
        top = 23 + (2 if (x // 13) % 2 else 0)
        d.line([(x, top), (x, 50)], fill=P["hill_far"])
    for x0 in range(0, W, 17):
        pine(d, x0 + 8, 19 + (x0 * 13) % 4, 34, 6, P["hill_far_dark"], P["hill_far"], tiers=3)
    # banda media teal (bosque denso)
    for x in range(W):
        top = 31 + ((x * 29) % 7) // 2
        d.line([(x, top), (x, 57)], fill=P["hill_mid"])
    for x0 in range(2, W, 11):
        pine(d, x0 + 5, 25 + (x0 * 7) % 6, 50, 6, P["pine_teal"], P["pine_teal_hi"], tiers=3)
    # pinos cercanos (oscuros al fondo, verdes delante)
    near = [
        # cx, tip, base, hw, body, hi
        (41, -6, 52, 20, "pine_green", "pine_green_hi"),
        (76, 12, 52, 16, "pine_dark_hi", "pine_teal"),
        (104, 17, 52, 13, "pine_green", "pine_green_hi"),
        (127, 12, 52, 15, "pine_dark", "pine_dark_hi"),
        (198, 19, 52, 11, "pine_teal", "pine_teal_hi"),
        (221, 11, 52, 12, "pine_dark", "pine_dark_hi"),
        (239, 12, 40, 9, "pine_dark", "pine_dark_hi"),
        (258, 15, 52, 10, "pine_teal", "pine_teal_hi"),
        (292, 16, 52, 13, "pine_teal", "pine_teal_hi"),
        (330, 18, 50, 12, "pine_dark_hi", "pine_teal"),
        (368, -1, 44, 18, "pine_dark_hi", "pine_teal_hi"),
        (421, 8, 50, 17, "pine_dark", "pine_dark_hi"),
        (467, -6, 52, 19, "pine_dark", "pine_dark_hi"),
    ]
    for cx, tip, base, hw, body, hi in near:
        pine(d, cx, tip, base, hw, P[body], P[hi], tiers=4)
    # arbol grande del borde izquierdo
    d.rectangle([0, 0, 22, 18], fill=P["pine_dark"])
    trunk(d, 0, 19, 14, 58)
    # troncos visibles
    for x0, x1, y0 in ((37, 46, 42), (72, 79, 45), (122, 129, 45), (243, 249, 46), (362, 371, 41), (472, 479, 16)):
        trunk(d, x0, x1, y0, 57)
    # arbustos que tapan la base del bosque
    for x0 in range(0, W, 6):
        y0 = 50 + (x0 * 11) % 4
        d.rectangle([x0, y0, x0 + 5, 57], fill=P["bush"])
    # pasto
    d.rectangle([0, 57, W - 1, H - 1], fill=P["grass"])
    for x in range(0, W, 3):
        if (x * 17) % 7 < 3:
            d.line([(x, 55 + (x % 2)), (x, 57)], fill=P["grass_hi"])
    for x0, y0 in ((60, 64), (140, 66), (300, 63), (350, 67), (20, 68), (200, 69), (460, 65)):
        hline(d, x0, x0 + 5, y0, P["grass_dark"])
    return im


# ---------------------------------------------------------------- sierra
def make_saw() -> Image.Image:
    im = new_layer()
    d = ImageDraw.Draw(im)
    # hoja
    d.rectangle([193, 38, 287, 55], fill=P["outline"])
    d.rectangle([194, 39, 286, 54], fill=P["blade"])
    d.rectangle([194, 39, 286, 41], fill=P["blade_hi"])
    d.rectangle([194, 51, 286, 54], fill=P["blade_lo"])
    d.rectangle([231, 48, 246, 51], fill=P["blade_slot"])
    # dientes hacia abajo: muescas oscuras en el borde y puntas bajo la hoja
    for x in range(196, 285, 7):
        d.rectangle([x, 52, x + 2, 55], fill=P["teeth"])
        d.point((x + 1, 56), fill=P["teeth"])
    # mangos rojos (izquierdo y derecho, simetricos respecto a x = 240)
    for x0 in (178, 286):
        x1 = x0 + 16
        left = x0 < 240
        d.rounded_rectangle([x0, 30, x1, 58], radius=3, fill=P["outline"])
        d.rounded_rectangle([x0 + 1, 31, x1 - 1, 57], radius=2, fill=P["handle"])
        d.rectangle([x0 + 1, 31, x0 + 4, 57] if left else [x1 - 4, 31, x1 - 1, 57], fill=P["handle_lo"])
        d.rectangle([x0 + 2, 31, x1 - 2, 32], fill=P["handle_hi"])
        hole_x = x0 + 4 if left else x1 - 10
        d.rectangle([hole_x, 38, hole_x + 6, 53], fill=P["handle_hole"])
    return im


def make_arm_left() -> Image.Image:
    im = new_layer()
    d = ImageDraw.Draw(im)
    # antebrazo en sombra que baja hacia la esquina
    d.polygon([(163, 58), (178, 56), (171, 72), (163, 72)], fill=P["outline"])
    d.polygon([(164, 59), (176, 57), (170, 72), (164, 72)], fill=P["skin_lo"])
    # puno: entra en diagonal y envuelve el lado exterior del mango
    fist = [(166, 38), (180, 38), (180, 43), (186, 43), (186, 53), (176, 60), (165, 66), (154, 56)]
    d.polygon(fist, fill=P["outline"])
    d.polygon([(167, 39), (179, 39), (179, 44), (185, 44), (185, 52), (175, 59), (165, 64), (156, 56)],
              fill=P["skin"])
    d.line([(167, 40), (178, 40)], fill=P["skin_hi"])
    d.line([(174, 53), (185, 49)], fill=P["skin_lo"])
    # manga gris azulada
    d.polygon([(129, 72), (144, 58), (154, 55), (165, 65), (167, 72)], fill=P["outline"])
    d.polygon([(132, 72), (145, 59), (154, 57), (164, 66), (165, 72)], fill=P["sleeve"])
    d.line([(135, 71), (146, 60)], fill=P["sleeve_hi"])
    return im


# ---------------------------------------------------------------- tronco
LOG_VANISH = (239, -70)  # punto de fuga: el tronco se aleja hacia arriba de la pantalla


def bark_grain(d, xs_bottom, y_top, y_bottom, color):
    """Vetas de la corteza que convergen hacia el punto de fuga (dan profundidad)."""
    vx, vy = LOG_VANISH
    for xb in xs_bottom:
        xt = vx + (xb - vx) * (y_top - vy) / (y_bottom - vy)
        d.line([(xb, y_bottom), (round(xt), y_top)], fill=color)


def make_dome() -> Image.Image:
    """Parte lejana del tronco, detrás de la hoja: se estrecha al alejarse."""
    im = new_layer()
    d = ImageDraw.Draw(im)
    cx = 238
    widths = [9, 10, 11, 13, 14, 15, 16, 17, 18] + [19] * 12  # y = 17 .. 37
    rows = {17 + i: hw for i, hw in enumerate(widths)}
    hline(d, cx - 9, cx + 9, 16, P["outline"])
    for y, hw in rows.items():
        hline(d, cx - hw - 1, cx + hw + 1, y, P["outline"])
    for y, hw in rows.items():
        if y == 17:
            continue
        hline(d, cx - hw, cx + hw, y, P["wood"])
        hline(d, cx - hw, cx - hw + 1, y, P["wood_edge"])
        hline(d, cx + hw - 4, cx + hw, y, P["wood_lo"])
    bark_grain(d, (225, 231, 246, 252), 20, 36, P["wood_lo"])
    d.line([(cx - 1, 36), (cx - 1, 19)], fill=P["wood_hi"])  # lomo iluminado del cilindro
    hline(d, cx - 7, cx + 6, 18, P["wood_hi"])
    # sombra en la base, justo encima de la hoja
    d.rectangle([cx - 19, 35, cx + 19, 37], fill=P["dome_shadow"])
    return im


def make_cut() -> Image.Image:
    """Parte cercana del tronco, delante de la hoja (los dientes quedan dentro de la madera),
    con la cara del extremo y sus anillos abajo."""
    im = new_layer()
    d = ImageDraw.Draw(im)
    # cuerpo: más ancho que la parte lejana porque está más cerca
    body = [(215, 51), (263, 51), (271, 72), (207, 72)]
    d.polygon(body, fill=P["outline"])
    d.polygon([(216, 52), (262, 52), (269, 72), (209, 72)], fill=P["wood"])
    d.polygon([(216, 52), (219, 52), (213, 72), (209, 72)], fill=P["wood_edge"])
    d.polygon([(256, 52), (262, 52), (269, 72), (262, 72)], fill=P["wood_lo"])
    bark_grain(d, (219, 227, 251, 259), 53, 72, P["wood_lo"])
    d.line([(239, 53), (239, 60)], fill=P["wood_hi"])
    hline(d, 216, 262, 51, P["dome_shadow"])  # ranura del corte, donde entra la hoja
    # cara del extremo: corteza oscura alrededor, anillos dentro
    d.ellipse([216, 59, 262, 95], fill=P["outline"])
    d.ellipse([217, 60, 261, 94], fill=P["bark"])
    d.ellipse([219, 62, 259, 92], fill=P["ring_lo"])
    d.ellipse([221, 64, 257, 90], fill=P["ring"])
    d.ellipse([227, 69, 251, 86], outline=P["ring_line"])
    d.ellipse([233, 73, 245, 82], outline=P["ring_line"])
    d.point((239, 77), fill=P["ring_line"])
    return im


def make_pile() -> Image.Image:
    im = new_layer()
    d = ImageDraw.Draw(im)
    # cuerpos (de atras hacia delante)
    for x0, x1, y0, y1 in ((410, 455, 31, 46), (418, 464, 44, 59), (426, 473, 57, 72)):
        d.rounded_rectangle([x0, y0, x1, y1], radius=3, fill=P["outline"])
        d.rounded_rectangle([x0 + 1, y0 + 1, x1 - 1, y1 - 1], radius=2, fill=P["pile_body"])
        hline(d, x0 + 2, x1 - 3, y0 + 2, P["pile_hi"])
        hline(d, x0 + 2, x1 - 3, y0 + 3, P["pile_hi"])
        d.rectangle([x0 + 2, y1 - 4, x1 - 2, y1 - 1], fill=P["pile_body_lo"])
        hline(d, x0 + 8, x1 - 10, (y0 + y1) // 2, P["pile_body_lo"])
    # extremos circulares en piramide 1-2-3
    for cx, cy in ((409, 39), (400, 52), (416, 52), (392, 65), (407, 65), (423, 65)):
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=P["outline"])
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=P["pile_end"])
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], outline=P["pile_end_lo"])
        d.point((cx - 4, cy - 4), fill=P["pile_end_hi"])
        d.point((cx - 3, cy - 5), fill=P["pile_end_hi"])
    return im


def make_sawdust_pose() -> Image.Image:
    im = new_layer()
    d = ImageDraw.Draw(im)
    # montoncitos de aserrin al pie del domo
    for x0, x1 in ((205, 219), (258, 272)):
        d.polygon([(x0, 37), (x0 + 3, 31), (x1 - 3, 31), (x1, 37)], fill=P["outline"])
        d.polygon([(x0 + 1, 37), (x0 + 3, 33), (x1 - 3, 33), (x1 - 1, 37)], fill=P["dust_heap"])
        d.point((x0 + 4, 34), fill=P["dust"])
    for x, y in ((213, 26), (265, 29), (273, 26), (279, 17), (282, 20), (284, 16), (262, 18),
                 (204, 31), (196, 64), (279, 66), (270, 23), (220, 23)):
        d.rectangle([x, y, x + 1, y + 1], fill=P["dust"])
        d.point((x + 1, y + 1), fill=P["dust_lo"])
    return im


# ---------------------------------------------------------------- reacciones (1/12)
# Comentario del equipo sobre la demo: al acertar el tronco se parte y entra otro;
# al fallar la sierra se atasca y queda una grieta. Se construyen a partir de las
# capas aprobadas (make_dome + make_cut), que no cambian.
SPLIT_X = 239  # eje del tronco: por aqui se parte


def split_x(y: int) -> int:
    """Linea de rotura en zigzag (madera astillada), igual para las dos mitades."""
    return SPLIT_X + (0, 1, 1, 0, -1, -1)[(y // 2) % 6]


def whole_log() -> Image.Image:
    log = make_dome()
    log.alpha_composite(make_cut())
    return log


def make_log_half(left: bool) -> Image.Image:
    """Una mitad del tronco partido a lo largo: la capa del tronco entero recortada
    por la linea de rotura, con borde oscuro y la madera clara de dentro al aire."""
    src = whole_log()
    im = new_layer()
    sp, dp = src.load(), im.load()
    for y in range(H):
        cut_at = split_x(y)
        xs = range(0, cut_at) if left else range(cut_at, W)
        for x in xs:
            if sp[x, y][3]:
                dp[x, y] = sp[x, y]
        edge = cut_at - 1 if left else cut_at
        inner = edge - 1 if left else edge + 1
        if sp[edge, y][3] and sp[edge, y] != P["outline"]:
            dp[edge, y] = P["outline"]
            if sp[inner, y][3] and sp[inner, y] != P["outline"]:
                dp[inner, y] = P["ring"] if y % 3 else P["ring_lo"]
    return im


def make_crack() -> Image.Image:
    """Grieta que deja el atasco: baja desde la ranura del corte por la madera y la
    cara de anillos, con una rama; otra pequena sube por la parte lejana."""
    im = new_layer()
    d = ImageDraw.Draw(im)
    near = [(238, 52), (240, 55), (237, 58), (239, 61), (236, 64), (238, 67), (236, 71)]
    branch = [(239, 61), (242, 63), (244, 66), (247, 67)]
    far = [(239, 37), (241, 34), (238, 31), (240, 28), (239, 25)]
    for path in (near, branch, far):
        d.line(path, fill=P["outline"])
        d.line([(x + 1, y) for x, y in path], fill=P["dome_shadow"])
    # solo sobre la madera: la grieta no se sale del tronco
    mask = whole_log().getchannel("A")
    im.putalpha(Image.composite(im.getchannel("A"), Image.new("L", (W, H), 0), mask))
    return im


def draw_splinter(d):
    d.point((0, 0), fill=P["ring"])
    d.point((1, 0), fill=P["ring"])
    d.point((2, 0), fill=P["wood_hi"])
    d.point((1, 1), fill=P["wood_lo"])
    d.point((2, 1), fill=P["wood_edge"])


def make_small(size, draw_fn) -> Image.Image:
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(im))
    return im


def draw_sawdust(d):
    d.rectangle([0, 0, 1, 1], fill=P["dust"])
    d.point((1, 1), fill=P["dust_lo"])


def draw_loose_log(d):
    d.rounded_rectangle([3, 0, 22, 9], radius=2, fill=P["outline"])
    d.rounded_rectangle([4, 1, 21, 8], radius=1, fill=P["pile_body"])
    hline(d, 5, 20, 2, P["pile_hi"])
    d.ellipse([0, 0, 9, 9], fill=P["outline"])
    d.ellipse([1, 1, 8, 8], fill=P["pile_end"])
    d.point((4, 4), fill=P["pile_end_lo"])


ICON_LOG = (
    # tronco que sube a la derecha con el extremo claro abajo a la izquierda
    ".......oooo.",
    ".....oohhwwo",
    "...oohwwwwwo",
    "..oowwwwwwwo",
    ".orroowwwwlo",
    "orrrrowwwllo",
    "orRrrowwllo.",
    "orrrrolloo..",
    ".orroooo....",
    "..oo........",
)
ICON_KEYS = {"o": "outline", "w": "wood", "h": "wood_hi", "l": "wood_lo", "r": "ring", "R": "ring_lo"}


def draw_icon_log(d):
    for y, row in enumerate(ICON_LOG):
        for x, ch in enumerate(row):
            if ch in ICON_KEYS:
                d.point((x, y), fill=P[ICON_KEYS[ch]])


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    arm_left = make_arm_left()
    images = {
        "bg.png": make_bg(),
        "log_pile.png": make_pile(),
        "log_dome.png": make_dome(),
        "log_cut.png": make_cut(),
        "saw.png": make_saw(),
        "arm_left.png": arm_left,
        "arm_right.png": arm_left.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
        "sawdust_pose.png": make_sawdust_pose(),
        "sawdust.png": make_small((2, 2), draw_sawdust),
        "loose_log.png": make_small((23, 10), draw_loose_log),
        "icon_log.png": make_small((12, 10), draw_icon_log),
        # reacciones del tronco (comentario del equipo del 1/12)
        "log_half_left.png": make_log_half(left=True),
        "log_half_right.png": make_log_half(left=False),
        "log_crack.png": make_crack(),
        "splinter.png": make_small((3, 2), draw_splinter),
    }
    for name, im in images.items():
        im.save(OUT / name)
        print(f"{name:18s} {im.size[0]}x{im.size[1]}")


if __name__ == "__main__":
    main()
