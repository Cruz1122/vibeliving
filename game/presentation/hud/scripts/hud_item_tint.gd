extends RefCounted
## Dominant colour of an item, used to tint the glass figure of a quick access slot and
## of the inventory hotbar (team request, 12/12). Order: an explicit colour, then the
## main material of the 3D model (albedo colour times the average of its albedo
## texture, each surface weighted by its size and a bit by its saturation, so a black
## phone with a coloured screen still picks the screen), then the colour of the drawn
## icon, then neutral. Tints are lifted to a minimum brightness so they read on the
## dark HUD.

const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const NEUTRAL := Color(0.792, 0.765, 0.851)  # Palette.TEXT_MUTED
const MIN_VALUE: float = 0.62
const MIN_SATURATION_FOR_LIFT: float = 0.08
## Share of the saturation the hotbar glass keeps: a quieter tint than the grid and
## the HUD elsewhere.
const HOTBAR_SATURATION: float = 0.5
## Tint of each drawn quick access icon (no model).
const ICON_TINTS: Dictionary = {
	HudIcon.Kind.PHONE: Color(0.55, 0.62, 1.0),
	HudIcon.Kind.VAPER: Color(0.38, 0.86, 0.95),
	HudIcon.Kind.PAPAS: Color(1.0, 0.78, 0.2),
	HudIcon.Kind.SPEEDMIN: Color(0.36, 0.86, 0.42),
	HudIcon.Kind.HUMAN: Color(1.0, 0.55, 0.35),
}

static var _cache: Dictionary = {}


## Tint for an item: [param explicit] when its alpha is above 0, else from [param model],
## else from [param icon_kind] (a hud_icon.gd Kind, -1 for none), else NEUTRAL.
static func resolve(explicit: Color, model: Resource, icon_kind: int) -> Color:
	if explicit.a > 0.0:
		return explicit
	if model != null:
		var sampled: Color = from_model(model)
		if sampled.a > 0.0:
			return sampled
	if ICON_TINTS.has(icon_kind):
		return ICON_TINTS[icon_kind]
	return NEUTRAL


## Quieter version of [param color] for the hotbar glasses (saturation only).
static func soften(color: Color) -> Color:
	var out := color
	out.s *= HOTBAR_SATURATION
	return out


## Dominant colour of a Mesh or a PackedScene with a Node3D root; alpha 0 when it has no
## usable material. Cached per resource.
static func from_model(model: Resource) -> Color:
	if _cache.has(model):
		return _cache[model]
	var totals := {"rgb": Vector3.ZERO, "weight": 0.0}
	if model is Mesh:
		_add_mesh(model as Mesh, null, totals)
	elif model is PackedScene:
		var node: Node = (model as PackedScene).instantiate()
		_walk(node, totals)
		node.free()
	var result := Color(0, 0, 0, 0)
	if totals.weight > 0.0:
		var rgb: Vector3 = totals.rgb / totals.weight
		result = lift(Color(rgb.x, rgb.y, rgb.z))
	_cache[model] = result
	return result


## Brightens dark colours so the glass still shows the hue on the dark HUD.
static func lift(color: Color) -> Color:
	var out := color
	out.a = 1.0
	if out.v < MIN_VALUE:
		out.v = MIN_VALUE
		if out.s < MIN_SATURATION_FOR_LIFT:
			out = NEUTRAL
	return out


static func _walk(node: Node, totals: Dictionary) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh != null:
			_add_mesh(instance.mesh, instance, totals)
	for child in node.get_children():
		_walk(child, totals)


static func _add_mesh(mesh: Mesh, instance: MeshInstance3D, totals: Dictionary) -> void:
	var aabb: AABB = mesh.get_aabb()
	var area: float = maxf(aabb.size.x * aabb.size.y + aabb.size.y * aabb.size.z + aabb.size.x * aabb.size.z, 0.0001)
	var surfaces: int = mesh.get_surface_count()
	for i in surfaces:
		var material: Material = null
		if instance != null:
			material = instance.get_active_material(i)
		if material == null:
			material = mesh.surface_get_material(i)
		if material == null and mesh is PrimitiveMesh:
			material = (mesh as PrimitiveMesh).material
		var color: Variant = _material_color(material)
		if color == null:
			continue
		var c: Color = color
		var weight: float = area / surfaces * (0.25 + c.s * 1.5) * (0.4 + c.v)
		totals.rgb += Vector3(c.r, c.g, c.b) * weight
		totals.weight += weight


static func _material_color(material: Material) -> Variant:
	var base := material as BaseMaterial3D
	if base == null:
		return null
	var color: Color = base.albedo_color
	var texture: Texture2D = base.albedo_texture
	if texture != null:
		var image: Image = texture.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			image.resize(4, 4, Image.INTERPOLATE_BILINEAR)
			var sum := Color(0, 0, 0)
			for y in 4:
				for x in 4:
					sum += image.get_pixel(x, y)
			color *= Color(sum.r / 16.0, sum.g / 16.0, sum.b / 16.0)
	return color
