class_name MeadowRelief
extends RefCounted
## Gentle, deterministic relief for the open meadow around the playtest street.
##
## One pure function of the world xz position, so the terrain meshes of the playtest map and the
## canyon ring evaluate it independently and still meet without a seam. The built-up core (lots,
## roads, buildings, spawn) and a margin around it stay perfectly flat; the relief eases in
## beyond that, and is zero along the north hillside, which has terrain of its own.

## Lots, roads, buildings, parking and spawn all stand inside this rectangle.
const CORE := Rect2(-40.0, -35.0, 80.0, 70.0)
## Flat margin kept around the core before the relief begins.
const FLAT_MARGIN := 4.0
## Distance over which the relief grows from nothing to full height.
const EASE_DISTANCE := 14.0
## The north hillside's southern edge; the relief is zero there and eases in southwards.
const HILL_EDGE_Z := -36.0
const HILL_EASE_DISTANCE := 8.0
const MOUND_HEIGHT := 2.6
const HOLLOW_DEPTH := 1.0
const NOISE_SEED := 20261214
const NOISE_FREQUENCY := 0.034

static var _noise: FastNoiseLite


## Ground offset in metres at [param point]; positive for mounds, negative for hollows.
static func height(point: Vector2) -> float:
	var mask := ease_mask(point)
	if mask <= 0.0:
		return 0.0
	var value := _terrain_noise().get_noise_2d(point.x, point.y)
	return (value * MOUND_HEIGHT if value > 0.0 else value * HOLLOW_DEPTH) * mask


## 0 inside the flat zone, rising smoothly to 1 as the relief takes over.
static func ease_mask(point: Vector2) -> float:
	var flat_zone := CORE.grow(FLAT_MARGIN)
	var outside := Vector2(
		maxf(maxf(flat_zone.position.x - point.x, point.x - flat_zone.end.x), 0.0),
		maxf(maxf(flat_zone.position.y - point.y, point.y - flat_zone.end.y), 0.0))
	return smoothstep(0.0, EASE_DISTANCE, outside.length()) * smoothstep(HILL_EDGE_Z, HILL_EDGE_Z + HILL_EASE_DISTANCE, point.y)


static func _terrain_noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = NOISE_SEED
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = NOISE_FREQUENCY
		_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		_noise.fractal_octaves = 2
		_noise.fractal_gain = 0.4
	return _noise
