extends SceneTree
## Rendered proof, from the real session (app_root.tscn) on a real GL Compatibility
## driver, that the first-person hands take world light and world shadow like
## any mesh, stay in front of a wall, and keep the phone focus aligned.
## Each scenario pauses the tree, so pose, sky and camera are identical across
## its frames and only the named change differs. Checks are spatial (left arm
## vs right arm, inside vs outside the mask), which a uniform tint cannot fake.
## Needs a display (no --headless); exits 1 when a check fails.
## Run:
##   prime-run godot --path . --resolution 1280x720 \
##     -s res://tests/integration/capture_viewmodel_lighting.gd \
##     -- --out-dir="$(mktemp -d /tmp/vibeliving-viewmodel-light.XXXXXX)"

const MAIN := preload("res://game/app/app_root.tscn")
const ScreenPointer := preload("res://game/app/session/screen_pointer.gd")
## A pixel that differs by this much (max channel, /255) with the arms shown vs
## hidden belongs to an arm.
const ARM_DELTA := 24
## Pixels this far from the arm silhouette edge are dropped (MSAA edges).
const ERODE := 3
## Smallest luma change (/255) counted as lit or shadowed.
const CHANGE := 6
## The player capsule radius is 0.35 m; the probe wall sits just outside it.
const WALL_DISTANCE := 0.36

var _out_dir := ""
var _failures := 0
var _metrics := {}
var _app: AppRoot
var _flow: Node
var _player: CharacterBody3D
var _camera: Camera3D
var _arms: CanvasLayer
var _sun: DirectionalLight3D
var _cycle: Node
var _witness: MeshInstance3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_out_dir = OS.get_temp_dir().path_join("vibeliving-viewmodel-light-%d" % OS.get_process_id())
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out-dir="):
			_out_dir = argument.trim_prefix("--out-dir=")
	var error := DirAccess.make_dir_recursive_absolute(_out_dir)
	if error != OK and error != ERR_ALREADY_EXISTS:
		printerr("capture_viewmodel_lighting: cannot create %s (error %d)" % [_out_dir, error])
		quit(1)
		return
	# A tiling window manager may resize the window: render at a fixed size.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1280, 720)
	await _boot()
	print("renderer=%s adapter=%s frame=%s" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
		root.get_texture().get_size()])
	_metrics[&"renderer"] = RenderingServer.get_current_rendering_method()
	_metrics[&"adapter"] = RenderingServer.get_video_adapter_name()

	await _house_night()
	await _street_sun()
	await _wall()
	await _phone_focus()

	var file := FileAccess.open(_out_dir.path_join("metrics.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_metrics, "  "))
	file.close()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_app.save_path + suffix):
			DirAccess.remove_absolute(_app.save_path + suffix)
	if _failures > 0:
		printerr("FAIL capture_viewmodel_lighting: %d check(s) failed, evidence in %s" % [_failures, _out_dir])
		quit(1)
		return
	print("PASS capture_viewmodel_lighting: %s" % _out_dir)
	quit(0)


func _boot() -> void:
	_app = MAIN.instantiate() as AppRoot
	_app.save_path = "user://viewmodel_light_capture_%d.save" % OS.get_process_id()
	root.add_child(_app)
	var ui: CanvasLayer = _app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	await process_frame
	_flow = _app.get_node("SessionFlow")
	if _flow.get(&"_help") != null:
		_flow._help.hide_help()
	_player = _app.world_mount.get_node("FpsController")
	_camera = _flow._player_camera
	_arms = _flow._viewmodel
	_cycle = _flow._day_night_cycle
	_sun = _cycle.get_node("Sun")
	_arms.equip(&"hands")
	_arms.show()
	_witness = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	_witness.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.6, 0.55, 0.47)
	material.roughness = 0.75
	_witness.material_override = material
	_app.world_mount.add_child(_witness)


## Night inside the house: the authored CeilingLight, a local OmniLight3D.
func _house_night() -> void:
	_cycle.set_time_of_day(0.5)
	_player.global_position = (_app.world_mount.find_child("Spawn", true, false) as Node3D).global_position
	await _settle(0.5)
	var ceiling := _app.world_mount.find_child("CeilingLight", true, false) as OmniLight3D
	ceiling.visible = false
	var shots := await _arm_frames("house-night")
	var mask: Array = shots[&"mask"]
	var off: Image = shots[&"shown"]
	ceiling.visible = true
	var lamp_on := await _shot("house-night-03-ceiling-light-on")
	ceiling.visible = false
	var result := {
		&"arm_pixels": [mask[0].size(), mask[1].size()],
		&"ceiling_on": _compare(off, lamp_on, mask),
		&"witness_luma": [_witness_luma(off), _witness_luma(lamp_on)],
	}
	for side in 2:
		var change: Dictionary = result[&"ceiling_on"][side]
		_check(change[&"changed"] >= 0.6 and change[&"luma_delta"] >= 8.0,
			"house: the authored ceiling light brightens the %s arm (%s)" % [_side(side), change])
	_check(result[&"witness_luma"][1] - result[&"witness_luma"][0] >= 8.0,
		"house: the world witness brightens with the same light (%s)" % [result[&"witness_luma"]])
	_metrics[&"house_night"] = result
	_sheet("house-night", [shots[&"hidden"], off, lamp_on])
	paused = false


## Afternoon on the street: sun shadows from a small occluder over one hand and
## from a building-sized box 25 m away, far beyond any viewmodel camera range.
func _street_sun() -> void:
	_cycle.set_time_of_day(15.0)
	await _settle(0.2)
	var to_sun := _sun.global_basis.z.normalized()
	var spot: Variant = await _open_ground(to_sun)
	_check(spot != null, "street: found open ground in full sun")
	if spot == null:
		return
	_player.global_position = spot
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(to_sun.x, to_sun.z)
	(_player.get_node("Head") as Node3D).rotation.x = 0.0
	await _settle(0.6)
	var shots := await _arm_frames("street-sun")
	var mask: Array = shots[&"mask"]
	var lit: Image = shots[&"shown"]

	var edge := _box(Vector3(0.3, 0.3, 0.3), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	edge.global_position = _wrist(&"right_wrist") + to_sun * 1.0
	var edged := await _shot("street-sun-03-occluder-over-right-hand")
	edge.queue_free()

	var building := _box(Vector3(12.0, 12.0, 12.0), GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	building.global_position = _camera.global_position + to_sun * 25.0
	var shaded := await _shot("street-sun-04-building-25m-toward-sun")
	building.queue_free()

	var result := {
		&"sun_elevation_deg": rad_to_deg(asin(to_sun.y)),
		&"sun_energy": _sun.light_energy,
		&"spot": spot,
		&"arm_pixels": [mask[0].size(), mask[1].size()],
		&"right_hand_occluder": _compare(lit, edged, mask),
		&"building_25m": _compare(lit, shaded, mask),
		&"witness_luma": [_witness_luma(lit), _witness_luma(shaded)],
	}
	var edge_change: Array = result[&"right_hand_occluder"]
	_check(edge_change[1][&"changed"] >= 0.25 and edge_change[1][&"luma_delta"] <= -10.0
		and edge_change[0][&"changed"] <= 0.1 and absf(edge_change[0][&"luma_delta"]) <= 2.0,
		"street: a 30 cm occluder over the right hand shadows the right arm only (%s)" % [edge_change])
	for side in 2:
		var change: Dictionary = result[&"building_25m"][side]
		_check(change[&"changed"] >= 0.5 and change[&"luma_delta"] <= -10.0,
			"street: a building 25 m toward the sun shadows the %s arm (%s)" % [_side(side), change])
	_check(result[&"witness_luma"][0] - result[&"witness_luma"][1] >= 10.0,
		"street: the world witness falls into the same building shadow (%s)" % [result[&"witness_luma"]])
	_metrics[&"street_sun"] = result
	_sheet("street-sun", [shots[&"hidden"], lit, edged, shaded])
	paused = false


## A wall at the capsule radius: the hands stay in front. The control frame turns
## the depth squeeze off and must lose part of the arms, which proves the wall
## really is closer than the hands. The forearms entering from the frame edge are
## nearer than 0.36 m, so the control never loses all of them.
func _wall() -> void:
	await _settle(0.1)
	var free := await _arm_frames("wall-00-free")
	var wall := _box(Vector3(3.0, 3.0, 0.04), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	wall.global_transform = _camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -WALL_DISTANCE))
	var against := await _arm_frames("wall-01-at-capsule-radius")
	var projections: Dictionary = _arms._projections
	for material: BaseMaterial3D in projections.values():
		material.z_clip_scale = 1.0
	var control := await _arm_frames("wall-02-control-without-depth-squeeze")
	for material: BaseMaterial3D in projections.values():
		material.z_clip_scale = _arms.DEPTH_SCALE
	wall.queue_free()
	# The wall casts no shadow, so an arm pixel drawn in front keeps its colour;
	# a clipped one shows the wall instead.
	var total := _count(free[&"mask"])
	var kept := _unchanged(free[&"shown"], against[&"shown"], free[&"mask"]) / maxf(total, 1.0)
	var lost := _unchanged(free[&"shown"], control[&"shown"], free[&"mask"]) / maxf(total, 1.0)
	_metrics[&"wall"] = {&"distance_m": WALL_DISTANCE, &"arm_pixels": total, &"kept": kept, &"control_kept": lost}
	_check(kept >= 0.95, "wall: %.0f%% of the arm pixels stay in front of a wall at %.2f m" % [kept * 100.0, WALL_DISTANCE])
	_check(lost <= 0.95, "wall control: without the depth squeeze the wall cuts the arms (%.0f%% left)" % [lost * 100.0])
	_sheet("wall", [free[&"shown"], against[&"shown"], control[&"shown"]])
	paused = false


## Phone focus: the screen texture must fill the mask aperture that the display
## camera computes, and screen picking must hit the screen center there.
func _phone_focus() -> void:
	var image := Image.create(36, 64, false, Image.FORMAT_RGB8)
	image.fill(Color(1.0, 0.0, 1.0))
	var screen: MeshInstance3D = _arms.show_phone_ui(&"phone_tier2", ImageTexture.create_from_image(image))
	await _settle(0.8)
	_arms.set_phone_focus(screen, 1.0, false)
	var frame := await _shot("phone-01-focus")
	var parameters := (_arms.get_node("PhoneFocusMask") as ColorRect).material as ShaderMaterial
	var low: Vector2 = parameters.get_shader_parameter(&"screen_min")
	var high: Vector2 = parameters.get_shader_parameter(&"screen_max")
	var size := Vector2(frame.get_size())
	var aperture := Rect2(low * size, (high - low) * size)
	var data := frame.get_data()
	var inside := 0
	var outside := 0
	for index in frame.get_width() * frame.get_height():
		var offset := index * 3
		if data[offset] > 150 and data[offset + 1] < 90 and data[offset + 2] > 150:
			if aperture.has_point(Vector2(index % frame.get_width(), index / frame.get_width())):
				inside += 1
			else:
				outside += 1
	var camera: Camera3D = _arms.get_display_camera()
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var uv := ScreenPointer.uv_at(camera, screen, (low + high) * 0.5 * viewport_size)
	var fill := inside / maxf(aperture.get_area(), 1.0)
	var spill := outside / maxf(inside + outside, 1.0)
	_metrics[&"phone_focus"] = {
		&"aperture_px": aperture, &"screen_px_inside": inside, &"screen_px_outside": outside,
		&"fill": fill, &"picked_uv_at_aperture_center": uv,
	}
	_check(fill >= 0.6 and spill <= 0.03,
		"phone: the screen fills the focus aperture (fill %.2f, spill %.3f)" % [fill, spill])
	_check(uv.distance_to(Vector2(0.5, 0.5)) <= 0.06, "phone: picking at the aperture center hits the screen center (%s)" % uv)
	_arms.set_phone_focus(null, 0.0, false)
	_arms.lower_phone_ui(screen)
	paused = false


## Arms hidden and shown in the same paused frame; returns the eroded arm mask
## split into the left and right halves of the frame.
func _arm_frames(prefix: String) -> Dictionary:
	_arms.hide()
	var hidden := await _shot(prefix + "-01-arms-hidden")
	_arms.show()
	var shown := await _shot(prefix + "-02-arms")
	return {&"hidden": hidden, &"shown": shown, &"mask": _arm_mask(hidden, shown)}


func _settle(seconds: float) -> void:
	paused = false
	await create_timer(seconds).timeout
	await physics_frame
	await process_frame
	paused = true
	_witness.global_position = _camera.global_transform * Vector3(0.0, 0.06, -1.3)


func _shot(name: String) -> Image:
	for index in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var path := _out_dir.path_join(name + ".png")
	if image.save_png(path) != OK:
		_check(false, "saved %s" % path)
	return image


func _arm_mask(hidden: Image, shown: Image) -> Array:
	var a := hidden.get_data()
	var b := shown.get_data()
	var width := hidden.get_width()
	var height := hidden.get_height()
	var raw := PackedByteArray()
	raw.resize(width * height)
	for index in width * height:
		var offset := index * 3
		var delta := maxi(absi(a[offset] - b[offset]), maxi(absi(a[offset + 1] - b[offset + 1]), absi(a[offset + 2] - b[offset + 2])))
		raw[index] = 1 if delta >= ARM_DELTA else 0
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	for y in range(ERODE, height - ERODE):
		for x in range(ERODE, width - ERODE):
			var index := y * width + x
			if raw[index] and raw[index - ERODE] and raw[index + ERODE] and raw[index - ERODE * width] and raw[index + ERODE * width]:
				if x < width / 2:
					left.append(index)
				else:
					right.append(index)
	return [left, right]


## Per side: share of arm pixels whose luma moved by CHANGE or more, and the
## mean luma delta (after - before).
func _compare(before: Image, after: Image, mask: Array) -> Array:
	var a := before.get_data()
	var b := after.get_data()
	var sides := []
	for side: PackedInt32Array in mask:
		var changed := 0
		var delta := 0.0
		for index in side:
			var d := _luma(b, index) - _luma(a, index)
			delta += d
			if absi(d) >= CHANGE:
				changed += 1
		var count := maxf(side.size(), 1.0)
		sides.append({&"changed": snappedf(changed / count, 0.001), &"luma_delta": snappedf(delta / count, 0.01)})
	return sides


func _witness_luma(image: Image) -> float:
	var viewport_size := _camera.get_viewport().get_visible_rect().size
	var scale := Vector2(image.get_size()) / viewport_size
	var center := _camera.unproject_position(_witness.global_position) * scale
	var rim := _camera.unproject_position(_witness.global_position + _camera.global_basis.y * 0.12) * scale
	var radius := int(center.distance_to(rim) * 0.5)
	var data := image.get_data()
	var total := 0.0
	var count := 0
	for y in range(int(center.y) - radius, int(center.y) + radius + 1):
		for x in range(int(center.x) - radius, int(center.x) + radius + 1):
			if Vector2(x, y).distance_to(center) <= radius and x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
				total += _luma(data, y * image.get_width() + x)
				count += 1
	return snappedf(total / maxf(count, 1.0), 0.01)


func _luma(data: PackedByteArray, index: int) -> int:
	var offset := index * 3
	return (77 * data[offset] + 150 * data[offset + 1] + 29 * data[offset + 2]) >> 8


func _count(mask: Array) -> float:
	return float((mask[0] as PackedInt32Array).size() + (mask[1] as PackedInt32Array).size())


func _unchanged(before: Image, after: Image, mask: Array) -> float:
	var a := before.get_data()
	var b := after.get_data()
	var same := 0
	for side: PackedInt32Array in mask:
		for index in side:
			var offset := index * 3
			if maxi(absi(a[offset] - b[offset]), maxi(absi(a[offset + 1] - b[offset + 1]), absi(a[offset + 2] - b[offset + 2]))) < ARM_DELTA:
				same += 1
	return float(same)


func _wrist(name: StringName) -> Vector3:
	var model := _arms.get_node("Rig/ModelMount").get_child(0) as Node3D
	return (model.find_child(String(name), true, false) as Node3D).global_position


## Nearest ground near the spawn with open sky above and toward the sun.
func _open_ground(to_sun: Vector3) -> Variant:
	await physics_frame
	var space := _player.get_world_3d().direct_space_state
	var origin := _player.global_position
	var best: Variant = null
	var best_distance := INF
	for x in range(-48, 49, 4):
		for z in range(-48, 49, 4):
			var top := origin + Vector3(x, 40.0, z)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 60.0, 0xFFFFFFFF, [_player.get_rid()]))
			if ground.is_empty() or (ground[&"normal"] as Vector3).y < 0.9 or absf((ground[&"position"] as Vector3).y - origin.y) > 0.5:
				continue
			var eye: Vector3 = ground[&"position"] + Vector3.UP * 1.6
			var clear := true
			for direction: Vector3 in [to_sun, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var reach := 150.0 if direction == to_sun else (40.0 if direction == Vector3.UP else 3.0)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + direction * reach, 0xFFFFFFFF, [_player.get_rid()])).is_empty():
					clear = false
					break
			var distance := Vector2(x, z).length()
			if clear and distance < best_distance:
				best = ground[&"position"] + Vector3.UP * 0.05
				best_distance = distance
	return best


func _box(size: Vector3, shadow: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.cast_shadow = shadow
	_app.world_mount.add_child(box)
	return box


func _sheet(name: String, images: Array) -> void:
	var tile_width := 480
	var tiles: Array[Image] = []
	for image: Image in images:
		var tile := image.duplicate() as Image
		tile.resize(tile_width, int(tile_width * float(image.get_height()) / image.get_width()), Image.INTERPOLATE_BILINEAR)
		tiles.append(tile)
	var sheet := Image.create(tile_width * tiles.size(), tiles[0].get_height(), false, Image.FORMAT_RGB8)
	for index in tiles.size():
		sheet.blit_rect(tiles[index], Rect2i(Vector2i.ZERO, tiles[index].get_size()), Vector2i(index * tile_width, 0))
	sheet.save_png(_out_dir.path_join("sheet-%s.png" % name))


func _side(side: int) -> String:
	return "left" if side == 0 else "right"


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
