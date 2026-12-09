extends RefCounted
## Size compensation for the theme's bold Fredoka (#178). Measured at 1920x1080:
## Fredoka 700 draws its lowercase about 10 % lower (x-height 52 vs 58 px at 100 px)
## and its capitals and digits about 7-8 % lower than the old bold (the engine font
## with embolden 0.7), and it is about 7 % narrower. Small bold texts therefore go
## up by BOLD_SCALE, which gives back their previous visual size and roughly their
## previous width. The regular weight (500) is within 6 %: it keeps its sizes.
##   const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
##   label.add_theme_font_size_override(&"font_size", FontSizes.bold(18))  # 20

const BOLD_SCALE := 1.1


## Size for a bold text that used to be [param size] px with the old bold.
static func bold(size: int) -> int:
	return roundi(size * BOLD_SCALE)
