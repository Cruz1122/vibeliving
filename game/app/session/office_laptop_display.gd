extends Node3D
class_name OfficeLaptopDisplay
## What an employee's computer shows while its owner works: the dashboard of the computer's
## tool level on the glass ("Vidrio frontal"), with a progress bar for the project.
##
## T-535 (GDD-D5): replaces the billboard label that floated above the screen. The dashboard is
## one static texture per tool level (office_screen_textures.gd) and the bar is a shader
## parameter, so the glass costs no viewport redraw. The display is hidden whenever nobody
## works at the computer, which gives the original glass material back.

const Textures := preload("res://game/app/session/office_screen_textures.gd")
const SCREEN_SHADER: Shader = preload("res://game/app/session/office_screen.gdshader")
const SCREEN_MESH := "Vidrio frontal*"

## Glass UV rectangle per mesh resource: the models share one mesh across every placed copy.
static var _uv_rects: Dictionary[Mesh, Rect2] = {}

var _screen: MeshInstance3D
var _material: ShaderMaterial
var _tier := -1
var _progress := -1.0


static func attach(computer: Node3D) -> Node3D:
	var display := OfficeLaptopDisplay.new()
	computer.add_child(display)
	display._attach_to_screen(computer)
	display.hide()
	return display


## Shows the dashboard of [param tool_tier] (0 contingency, 1-4 paid tools) with the project
## [param progress] (0-1) on the bar. Calling it every tick costs nothing while nothing changed.
func show_work(tool_tier: int, progress: float) -> void:
	if _material == null:
		return
	var level := Textures.level_of_tier(tool_tier)
	if tool_tier != _tier:
		_tier = tool_tier
		_material.set_shader_parameter(&"dashboard", Textures.texture_for_level(level))
		_material.set_shader_parameter(&"fill_color", Textures.fill_color(level))
	var clamped := clampf(progress, 0.0, 1.0)
	if not is_equal_approx(clamped, _progress):
		_progress = clamped
		_material.set_shader_parameter(&"progress", clamped)
	show()


## The glass this display paints, or null when the model has none.
func get_screen() -> MeshInstance3D:
	return _screen


## The dashboard texture currently on the glass, or null before the first show_work.
func get_dashboard_texture() -> Texture2D:
	return _material.get_shader_parameter(&"dashboard") if _material != null else null


## Progress shown on the bar (0-1), or -1 before the first show_work.
func get_progress() -> float:
	return _progress


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_surface()


func _attach_to_screen(computer: Node3D) -> void:
	var screen := computer.find_child(SCREEN_MESH, true, false) as MeshInstance3D
	if screen == null or screen.mesh == null:
		return
	screen.add_to_group(&"static_mesh_batcher_opt_out")
	_screen = screen
	var uv_rect := _glass_uv_rect(screen.mesh)
	_material = ShaderMaterial.new()
	_material.shader = SCREEN_SHADER
	_material.set_shader_parameter(&"uv_origin", uv_rect.position)
	_material.set_shader_parameter(&"uv_size", uv_rect.size)
	_material.set_shader_parameter(&"bar_rect", Textures.BAR_RECT)
	_material.set_shader_parameter(&"track_color", Textures.track_color())


## Shows the dashboard on the glass while visible; hidden gives the original material back.
func _sync_surface() -> void:
	if not is_instance_valid(_screen) or _material == null:
		return
	var painted: Material = _material if visible else null
	for surface in _screen.mesh.get_surface_count():
		_screen.set_surface_override_material(surface, painted)


## Where the glass sits in UV space, so the texture fills it whatever the atlas of the model.
static func _glass_uv_rect(mesh: Mesh) -> Rect2:
	if _uv_rects.has(mesh):
		return _uv_rects[mesh]
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for surface in mesh.get_surface_count():
		var uvs: Variant = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
		if uvs == null:
			continue
		for uv: Vector2 in uvs:
			low = low.min(uv)
			high = high.max(uv)
	var rect := Rect2(Vector2.ZERO, Vector2.ONE)
	if low.x < high.x and low.y < high.y:
		rect = Rect2(low, high - low)
	_uv_rects[mesh] = rect
	return rect
