extends SceneTree
## Contract test for the Ntronix second-storey showroom (playtest map).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_ntronix_showroom.gd
##
## It proves the layout promises without driving the FPS controller: the real
## metres of each source model, one shop target per household item above the
## ground floor, the authored laptops, the deck/stair collision, and the seat,
## sleep and screen interactions that a placed copy must carry.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const FLOOR := 4.20
const TOLERANCE := 0.04
## Half the wardrobe depth: an open door must stand past the closed front face.
const WARDROBE_FRONT := 0.29

## Product id -> real world width in metres, measured on the source GLB.
const WIDTHS := {
	&"cama_individual": 1.09,
	&"cama_doble": 1.48,
	&"sofa_un_puesto": 0.98,
	&"sofa_tres_puestos": 2.26,
	&"pouf": 0.82,
	&"silla": 0.69,
	&"silla_gaming": 0.69,
	&"mesa_centro": 1.10,
	&"escritorio": 1.25,
	&"mueble_tv": 1.65,
	&"lampara_pie": 0.74,
	&"decoracion_lampara": 0.54,
	&"decoracion_planta": 0.41,
	&"planta_alta": 0.57,
	&"decoracion_cuadro": 0.60,
	&"televisor": 1.40,
	&"monitor": 0.62,
}
const UPPER_PRODUCTS: Array[StringName] = [
	&"cama_doble", &"cama_individual", &"decoracion_cuadro",
	&"decoracion_poster_aserrador", &"decoracion_poster_token",
	&"decoracion_poster_saltman", &"ducha", &"sofa_tres_puestos",
	&"sofa_un_puesto", &"pouf", &"mesa_centro", &"decoracion_planta",
	&"lampara_pie", &"planta_alta", &"mueble_tv", &"televisor",
	&"mesa_reuniones", &"silla", &"decoracion_escultura", &"silla_gaming",
	&"escritorio", &"monitor", &"decoracion_lampara", &"armario",
]
const LAPTOPS: Array[String] = [
	"laptop", "laptop_tier2", "laptop_tier3", "laptop_tier4_behemoth",
]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	# _ready() assembles synchronously; inspect source sizes before the deferred
	# static batch replaces the meshes with merged batches.
	var interior := map.get_node(^"Ntronix/ntronix/Interior") as Node3D
	_check(interior != null, "Ntronix interior exists")
	_check_shop_placement(map)
	_check_shop_clerks(map)
	_check_ntronix_access(map, interior)
	_check_d2_layout(map)
	_check_d2_ceiling_lamps(map)
	_check_showroom(map, interior)
	_check_products(map)
	_check_laptops(interior)
	_check_windows_transparent(map)
	_check_new_glass_walls(map)
	_check_laptops_rgb(interior)
	_check_sizes(map)
	for _frame in 4:
		await process_frame
	await physics_frame
	for path in [^"StartupOffice/two_story_house", ^"EnterpriseOffice/three_story_luxury_building"]:
		var building := map.get_node(path)
		var wall := building.find_child("Muro posterior", true, false) as MeshInstance3D
		_check(wall != null and wall.is_visible_in_tree() and wall.is_in_group(&"trimmed_facade"),
			"%s still renders its rear wall after the static pass" % building.name)
	_check_deck_collision(map, interior)
	_check_under_stair_collision(interior)
	_check_poster_reach(map, interior)
	await _check_placed_interactions(map)
	map.queue_free()
	await process_frame
	if _failures.is_empty():
		print("[test_ntronix_showroom] PASS: second storey, sizes, laptops and placed interactions.")
		quit(0)
		return
	for failure in _failures:
		print("[test_ntronix_showroom] FAIL: %s" % failure)
	quit(1)


## The D2 bulbs used to shimmer whenever the camera moved: thin casters in the
## directional shadow map. They must stay out of that map, before the static
## batch copies the flag into the shadow proxy.
func _check_d2_ceiling_lamps(map: Node3D) -> void:
	var shop := map.get_node_or_null(^"D2/d2") as Node3D
	_check(shop != null, "D2 building exists")
	if shop == null:
		return
	var bulbs := 0
	var quiet_surfaces := 0
	for mesh: MeshInstance3D in shop.find_children("*", "MeshInstance3D", true, false):
		var mesh_name := String(mesh.name)
		if not mesh_name.begins_with("Bombillo de techo"):
			continue
		bulbs += 1
		_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s does not cast a camera-swimming shadow" % mesh_name)
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material is BaseMaterial3D and (material as BaseMaterial3D).disable_receive_shadows:
				quiet_surfaces += 1
	_check(bulbs == 4, "D2 keeps its four ceiling lamps (got %d)" % bulbs)
	_check(quiet_surfaces >= 8, "each lamp surface ignores the sun shadow (got %d)" % quiet_surfaces)


func _check_showroom(map: Node3D, interior: Node3D) -> void:
	var upper_boxes := interior.find_children("UpperBox*", "MeshInstance3D", true, false)
	_check(upper_boxes.size() >= 30, "the showroom builds its deck, walls and stairs (got %d boxes)" % upper_boxes.size())
	var guards := interior.find_children("UpperStairGuard*", "MeshInstance3D", true, false)
	_check(guards.size() >= 3, "the open stairs get sloped glass guards (got %d)" % guards.size())
	var bulbs := 0
	var shop := map.get_node(^"Ntronix/ntronix") as Node3D
	if shop != null:
		for mesh: MeshInstance3D in shop.find_children("*", "MeshInstance3D", true, false):
			var mesh_name := String(mesh.name)
			if mesh_name.begins_with("Bombillo de techo") or mesh_name.begins_with("Portalámpara de techo"):
				bulbs += 1
	_check(bulbs == 0, "no floating authored ceiling bulbs remain in Ntronix (got %d)" % bulbs)
	var high := 0
	for box: MeshInstance3D in upper_boxes:
		if box.global_position.y >= FLOOR:
			high += 1
	_check(high >= 10, "most of the new structure lives above the shop floor")
	var labels := 0
	for label: Label3D in interior.find_children("*", "Label3D", true, false):
		if String(label.text).contains("MUEBLES") or String(label.text) == "SALA" \
				or String(label.text) == "DORMITORIO" or String(label.text) == "COMEDOR":
			labels += 1
	_check(labels >= 3, "the showroom is signed by area")
	_check(map.can_furnish(&"wastestation"), "the WasteStation is placeable")
	_check(map.can_furnish(&"televisor") and map.can_furnish(&"monitor"), "both screens are placeable")
	for product: StringName in UPPER_PRODUCTS:
		if not map.can_furnish(product):
			_check(false, "every showroom product is placeable: %s" % product)


func _check_products(map: Node3D) -> void:
	var by_id := {}
	var counter := false
	for target: WorldInteractable in map.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == &"shop_ntronix":
			counter = true
		if target.is_in_group(&"playtest_shop_product"):
			var id: StringName = target.get_meta(&"product_id", &"")
			by_id[id] = target
	_check(counter, "the Ntronix counter opens the catalog and the sell panel")
	_check(by_id.has(&"computer_basic_laptop") and by_id.has(&"computer_desktop")
		and by_id.has(&"computer_workstation") and by_id.has(&"computer_high_end_tower"),
		"all four computer tiers keep their shop target")
	for product: StringName in UPPER_PRODUCTS:
		_check(by_id.has(product), "showroom sells %s" % product)
		if by_id.has(product):
			var target: WorldInteractable = by_id[product]
			_check(target.global_position.y > FLOOR + 0.15,
				"%s is physically upstairs (y=%.2f)" % [product, target.global_position.y])
	for product: StringName in by_id:
		var target: WorldInteractable = by_id[product]
		_check(not target.has_meta(&"furniture_unit") and is_zero_approx(float(target.get_meta(&"hold_seconds", 0.0))),
			"shop display %s is never hold-grabbable" % product)


func _check_laptops(interior: Node3D) -> void:
	for laptop in LAPTOPS:
		_check(interior.find_child(laptop, true, false) != null, "Ntronix shows the player laptop %s" % laptop)
	for retired in ["desktop", "workstation", "tower"]:
		_check(interior.find_child(retired, true, false) == null, "no desktop prop remains in Ntronix (%s)" % retired)


func _check_windows_transparent(map: Node3D) -> void:
	for path in [^"House/single_story_house", ^"D2/d2", ^"Ntronix/ntronix",
			^"StartupOffice/two_story_house", ^"EnterpriseOffice/three_story_luxury_building"]:
		var building := map.get_node_or_null(path) as Node3D
		_check(building != null, "building exists for transparent windows: %s" % path)
		if building == null:
			continue
		var interior := building.get_node_or_null(^"Interior") as Node3D
		var checked := 0
		for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if interior != null and interior.is_ancestor_of(mesh):
				continue
			var label := String(mesh.name)
			if not (label.contains("Vidrio") or label.contains("Cristal")):
				continue
			if label.contains("Puerta") or label.contains("Entrada"):
				continue
			if label.begins_with("UpperBox") or label.begins_with("GlassWall"):
				continue
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_surface_override_material(surface) as StandardMaterial3D
				_check(material != null,
					"%s window %s surface %d has a StandardMaterial3D override" % [path, label, surface])
				if material != null:
					_check(material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
						"%s window %s is transparent" % [path, label])
					_check(material.albedo_color.a < 0.5,
						"%s window %s has a low alpha (%.2f)" % [path, label, material.albedo_color.a])
				checked += 1
		_check(checked > 0, "%s has at least one transparent window" % path)


func _check_new_glass_walls(map: Node3D) -> void:
	var startup := map.get_node_or_null(^"StartupOffice/two_story_house") as Node3D
	_check(startup != null, "the Startup building exists for its glass wall")
	if startup != null:
		var high := 0
		var f2 := startup.find_children("StartupF2Glass*", "MeshInstance3D", true, false)
		_check_glass_frame_clearance(startup, f2)
		for panel: MeshInstance3D in f2:
			var center := startup.to_local(panel.global_position)
			var bounds := startup.global_transform.affine_inverse() * panel.global_transform * panel.get_aabb()
			if center.y > 3.17:
				high += 1
			_check(center.z > 3.30 and bounds.end.z < 3.599,
				"the Startup glazing sits behind the sliding door")
		_check(high > 0, "the Startup second floor has a glass wall above y=4.0 (got %d pieces)" % high)
		_check(startup.find_children("OfficeSideWall*", "MeshInstance3D", true, false).size() == 2
			and startup.find_child("StartupBackWall*", true, false) != null,
			"Startup has two visible side walls and a back wall around the glass facade")
		_check_facade_height(startup, "Fachada con vanos", 3.17)
		_check_facade_height(startup, "Muros laterales", 3.17)
		_check_facade_height(startup, "Muro posterior", 3.17)
		_check(startup.find_child("Barandas del balcón", true, false) != null,
			"the balcony keeps its railing outside the glass")
	var enterprise := map.get_node_or_null(^"EnterpriseOffice/three_story_luxury_building") as Node3D
	_check(enterprise != null, "the Enterprise building exists for its glass walls")
	if enterprise == null:
		return
	var f2 := enterprise.find_children("EnterpriseF2Glass*", "MeshInstance3D", true, false)
	_check(not f2.is_empty(), "the Enterprise second floor has a front glass wall")
	_check_glass_frame_clearance(enterprise, f2)
	for panel: MeshInstance3D in f2:
		var bounds := enterprise.global_transform.affine_inverse() * panel.global_transform * panel.get_aabb()
		_check(bounds.get_center().z > 4.30 and bounds.end.z < 4.589,
			"the middle-floor glazing clears both sliding-door tracks")
	var f3 := enterprise.find_children("EnterpriseF3Glass*", "MeshInstance3D", true, false)
	_check(f3.size() >= 8, "the Enterprise top floor has a glass perimeter (got %d pieces)" % f3.size())
	_check_glass_frame_clearance(enterprise, f3)
	var center := enterprise.global_position
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var high_panels := 0
	for panel: MeshInstance3D in f3:
		var local := enterprise.global_transform.affine_inverse() * panel.global_transform * panel.get_aabb()
		_check(local.end.z < 4.589, "the top-floor glazing clears both sliding-door tracks")
		var box := panel.global_transform * panel.get_aabb()
		if box.get_center().y <= 6.5:
			continue
		high_panels += 1
		min_x = minf(min_x, box.position.x)
		max_x = maxf(max_x, box.end.x)
		min_z = minf(min_z, box.position.z)
		max_z = maxf(max_z, box.end.z)
	_check(high_panels >= 8, "the top-floor glass sits above y=6.5 (got %d)" % high_panels)
	_check(min_x < center.x - 6.0 and max_x > center.x + 6.0,
		"the top-floor glass spans the building width (x %.2f..%.2f)" % [min_x, max_x])
	_check(min_z < center.z - 4.0 and max_z > center.z + 4.0,
		"the top-floor glass spans the building depth (z %.2f..%.2f)" % [min_z, max_z])
	_check_facade_height(enterprise, "Muros laterales", 3.50)
	_check_facade_height(enterprise, "Muro posterior", 6.42)
	_check_facade_height(enterprise, "Fachada · Muros entre vanos", 3.50)
	var side_walls := enterprise.find_children("OfficeSideWall*", "MeshInstance3D", true, false)
	_check(side_walls.size() == 2, "the middle floor has closed side walls")
	for wall: MeshInstance3D in side_walls:
		var material := wall.get_active_material(0) as BaseMaterial3D
		_check(material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
			"the middle-floor wall is rendered opaque")
		var local := enterprise.global_transform.affine_inverse() * wall.global_transform * wall.get_aabb()
		_check(local.end.y <= 6.421, "the side wall ends beneath the third-floor sill")
	var roof := enterprise.find_child("Techo desmontable", true, false) as MeshInstance3D
	_check(roof != null and roof.global_position.y + roof.get_aabb().end.y * roof.global_basis.y.length() > 10.8,
		"the enlarged Enterprise roof rises above 10.8 m")
	_check(enterprise.find_child("Paneles de vidrio de baranda", true, false) != null,
		"the Enterprise balconies keep their outside guards")


func _check_glass_frame_clearance(building: Node3D, pieces: Array[Node]) -> void:
	var panes: Array[AABB] = []
	var frames: Array[AABB] = []
	var inverse := building.global_transform.affine_inverse()
	for piece: MeshInstance3D in pieces:
		var bounds := inverse * piece.global_transform * piece.get_aabb()
		if String(piece.name).contains("Frame") or String(piece.name).contains("Corner"):
			frames.append(bounds)
		else:
			panes.append(bounds)
	_check(not panes.is_empty() and not frames.is_empty(), "%s has separate glass and frames" % building.name)
	for pane in panes:
		for frame in frames:
			var overlap := pane.intersection(frame).size
			_check(minf(overlap.x, minf(overlap.y, overlap.z)) < 0.0001,
				"%s keeps each pane clear of its frame" % building.name)


func _check_shop_clerks(map: Node3D) -> void:
	for entry in [["D2/d2/Interior", &"shop_d2", "d2"], ["Ntronix/ntronix/Interior", &"shop_ntronix", "ntronix"]]:
		var clerk := map.get_node_or_null(entry[0] + "/ShopClerk") as Node3D
		_check(clerk != null and clerk.get_meta(&"shop_id") == entry[1], "%s has a dedicated clerk" % entry[0])
		if clerk == null:
			continue
		var shirt := clerk.find_child("top_1", true, false) as MeshInstance3D
		var material := shirt.material_override as StandardMaterial3D
		_check(material != null and material.albedo_texture != null
			and material.albedo_texture.resource_path.get_file().begins_with(entry[2] + "_"),
			"%s has its store logo printed on the uniform texture" % entry[0])
		_check(clerk.find_child("ShopLogo", true, false) == null, "the uniform has no floating logo mesh")
		_check(clerk._animation.current_animation == &"Reposo", "the clerk is animated")


func _check_ntronix_access(map: Node3D, interior: Node3D) -> void:
	var footprint: Rect2 = map._world_footprint(interior.get_parent())
	for mesh: MeshInstance3D in map.find_children("Poste de alumbrado*", "MeshInstance3D", true, false):
		var center := (mesh.global_transform * mesh.get_aabb()).get_center()
		_check(not footprint.has_point(Vector2(center.x, center.z)), "street posts stay outside Ntronix")
	var checkout := interior.get_node(^"display_case") as Node3D
	var clerk := interior.get_node(^"ShopClerk") as Node3D
	_check(clerk.position.x > checkout.position.x and clerk.position.x > 2.0 and clerk.position.x < 2.5
		and checkout.position.z < -0.8 and clerk.basis.z.is_equal_approx(Vector3.LEFT),
		"the Ntronix clerk stands against the stair wall facing the sales floor")
	var front := checkout.find_child("Cristal frontal", true, false) as MeshInstance3D
	var panel := front.material_override as StandardMaterial3D if front != null else null
	_check(panel != null and panel.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and panel.albedo_color.a == 1.0,
		"the Ntronix checkout front hides the clerk")
	for pane_name in ["Cristal lateral", "Cristal lateral_001"]:
		var side := checkout.find_child(pane_name, true, false) as MeshInstance3D
		_check(side != null and side.material_override == panel,
			"the Ntronix checkout sides hide the clerk (%s)" % pane_name)
	var lid := checkout.find_child("Cubierta cristal", true, false) as MeshInstance3D
	var lid_material := lid.get_active_material(0) as StandardMaterial3D
	_check(lid.material_override == null and lid_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
		"the Ntronix checkout keeps a glass lid")
	_check(front != null and checkout.to_local(clerk.global_position).z < checkout.to_local(front.global_position).z - 0.3,
		"the Ntronix clerk stands behind the counter front")


func _check_under_stair_collision(interior: Node3D) -> void:
	var space := interior.get_world_3d().direct_space_state
	for z: float in [-3.25, -1.40, 0.65]:
		var from := interior.to_global(Vector3(2.0, 0.8, z))
		var to := interior.to_global(Vector3(3.0, 0.8, z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		_check(not hit.is_empty(), "the space under the Ntronix stairs is closed at z=%.2f" % z)
	var from := interior.to_global(Vector3(5.1, 0.85, 1.45))
	var to := interior.to_global(Vector3(5.1, 0.85, 0.0))
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty(),
		"the approach to the first flight remains clear")


func _check_d2_layout(map: Node3D) -> void:
	var interior := map.get_node(^"D2/d2/Interior") as Node3D
	var clerk := interior.get_node(^"ShopClerk") as Node3D
	var checkout := interior.get_node_or_null(^"cash_register") as Node3D
	_check(checkout != null and checkout.find_child("Banda fija para productos", true, false) != null,
		"D2 uses its authored checkout with conveyor")
	if checkout != null:
		_check(map._bounds(checkout).size.x >= 2.6 and clerk.position.z > checkout.position.z
			and clerk.basis.z.is_equal_approx(Vector3.FORWARD)
			and checkout.basis.z.is_equal_approx(clerk.basis.z),
			"the full-sized checkout is oriented for the clerk to face the store interior")
	var aisles := interior.get_node(^"GroceryAisles").get_children()
	_check(aisles.size() == 3, "D2 has three parallel gondolas")
	for i in range(1, aisles.size()):
		var left := aisles[i - 1] as Node3D
		var right := aisles[i] as Node3D
		var span_left: AABB = map._bounds(left)
		var span_right: AABB = map._bounds(right)
		_check(right.position.x + span_right.position.x - left.position.x - span_left.end.x > 1.0,
			"each aisle gives the player room to pass")
	var cold := interior.get_node(^"ColdDrinks")
	_check(cold.find_children("UprightCooler*", "Node3D", false, false).size() == 4,
		"D2 has four upright drink fridges")
	for cooler: Node3D in cold.find_children("UprightCooler*", "Node3D", false, false):
		_check(cooler.get_node(^"LeftDoor/Glass").material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
			and cooler.get_node(^"Drinks").get_child_count() > 0, "drinks are visible through cooler doors")
	_check(not map._d2_stock.is_empty(), "packaged snacks stay stocked in the new layout")
	if not map._d2_stock.is_empty():
		var snack: WorldInteractable = map._d2_stock.front()
		map.restock_d2(1)
		map.take_d2_unit(snack)
		_check(not snack.interaction_enabled, "picking up a snack removes it from the aisle")
		map.restock_d2(4)
		_check(snack.interaction_enabled, "the aisle restocks on schedule")


func _check_facade_height(building: Node3D, prefix: String, top: float) -> void:
	var parts := building.find_children(prefix + "*", "MeshInstance3D", true, false)
	_check(not parts.is_empty(), "%s preserves its lower facade" % prefix)
	var inverse := building.global_transform.affine_inverse()
	for part: MeshInstance3D in parts:
		var bounds := inverse * part.global_transform * part.get_aabb()
		_check(bounds.end.y <= top + 0.001, "%s ends at the slab (got %.3f)" % [part.name, bounds.end.y])


func _check_laptops_rgb(interior: Node3D) -> void:
	var tier2 := interior.find_child("laptop_tier2", true, false) as Node3D
	_check(tier2 != null, "the tier-2 laptop holder exists")
	if tier2 != null:
		var emissive := false
		for mesh: MeshInstance3D in tier2.find_children("*", "MeshInstance3D", true, false):
			if not mesh.is_in_group(&"animated_rgb"):
				continue
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_surface_override_material(surface) as StandardMaterial3D
				if material != null and material.emission_enabled:
					emissive = true
		_check(emissive, "the tier-2 keyboard has an animated emissive material")
	var behemoth := interior.find_child("laptop_tier4_behemoth", true, false) as Node3D
	_check(behemoth != null, "the Behemoth holder exists")
	if behemoth == null:
		return
	var grouped: Array[String] = []
	var lid_back_emissive := false
	for mesh: MeshInstance3D in behemoth.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_in_group(&"animated_rgb"):
			grouped.append(String(mesh.name))
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(surface) as StandardMaterial3D
			if material != null and material.resource_name.contains("Emblema") and material.emission_enabled:
				lid_back_emissive = true
	_check(not lid_back_emissive, "the Behemoth lid back stays dark instead of glowing")
	var emblem := behemoth.find_child("BehemothEmblemGlow", true, false) as MeshInstance3D
	_check(emblem != null and emblem.is_in_group(&"animated_rgb"),
		"the Behemoth emblem quad is animated")
	if emblem != null:
		var emblem_material := emblem.material_override as ShaderMaterial
		_check(emblem_material != null and emblem_material.get_shader_parameter(&"logo") != null
			and emblem_material.get_shader_parameter(&"tint") != null,
			"the Behemoth emblem shader masks the glow to the alien logo")
	for label in ["Difusor RGB perimetral", "Difusor RGB inferior"]:
		var mesh := behemoth.find_child(label, true, false) as MeshInstance3D
		_check(mesh != null, "the Behemoth keeps %s" % label)
		if mesh == null:
			continue
		var material := mesh.get_surface_override_material(0) as StandardMaterial3D
		_check(material != null and not material.emission_enabled,
			"%s is neutralised on the Behemoth" % label)
	_check(grouped.size() == 1 and grouped[0] == "BehemothEmblemGlow",
		"only the Behemoth emblem quad is animated (got %s)" % [grouped])
	for label in ["Bandeja del teclado", "Teclado · Teclas sin grabados"]:
		var mesh := behemoth.find_child(label, true, false) as MeshInstance3D
		_check(mesh != null, "the Behemoth keeps %s" % label)
		if mesh != null:
			_check(not mesh.is_in_group(&"animated_rgb"),
				"the Behemoth %s stays out of animated_rgb" % label)


func _check_sizes(map: Node3D) -> void:
	var holder := Node3D.new()
	map.add_child(holder)
	for product: StringName in WIDTHS:
		var model: Node3D = map.make_furniture(holder, product, Vector3.ZERO)
		var bounds := _bounds(model)
		var expected: float = WIDTHS[product]
		_check(absf(bounds.size.x - expected) <= TOLERANCE,
			"%s uses its real width %.2f m (got %.2f m)" % [product, expected, bounds.size.x])
		holder.remove_child(model)
		model.queue_free()
	holder.queue_free()


func _check_deck_collision(map: Node3D, interior: Node3D) -> void:
	var space := map.get_world_3d().direct_space_state
	for point in [Vector3(-2.0, 4.35, 0.0), Vector3(4.3, 4.35, 2.5)]:
		var world := interior.to_global(point)
		var query := PhysicsRayQueryParameters3D.create(world + Vector3.UP, world - Vector3.UP * 1.4)
		var hit := space.intersect_ray(query)
		_check(not hit.is_empty(), "the upper deck answers a physics ray at %s" % point)
	for point in [Vector3(5.1, 0.25, 0.65), Vector3(3.3, 4.25, 0.55), Vector3(4.2, 2.3, -3.2)]:
		var world := interior.to_global(point)
		var query := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 0.4, world - Vector3.UP * 0.9)
		var hit := space.intersect_ray(query)
		_check(not hit.is_empty(), "the stair has a walking surface at %s" % point)
	# The old deck strip that read as an empty right-hand corridor must be gone.
	# The point is outside the new east wall (x=5.9) and above the shop floor.
	var corridor := interior.to_global(Vector3(6.45, 4.35, -2.1))
	var corridor_query := PhysicsRayQueryParameters3D.create(corridor, corridor - Vector3.UP * 1.4)
	_check(space.intersect_ray(corridor_query).is_empty(),
		"the old right-side corridor is gone above x=6.45")


func _check_shop_placement(map: Node3D) -> void:
	var d2 := map.get_node_or_null(^"D2/d2") as Node3D
	var ntronix := map.get_node_or_null(^"Ntronix/ntronix") as Node3D
	_check(d2 != null and ntronix != null, "both shop buildings exist")
	if d2 == null or ntronix == null:
		return
	var nt_bounds := _shop_shell_bounds(ntronix)
	var startup := map.get_node(^"StartupOffice/two_story_house") as Node3D
	_check(nt_bounds.end.z < startup.global_position.z, "Ntronix stands behind Startup")
	_check(ntronix.global_basis.z.is_equal_approx(Vector3.LEFT) and nt_bounds.position.x < 11.0,
		"Ntronix faces the north road from the east sidewalk")
	_check(map.has_node(^"NtronixAccess"), "Ntronix has a walkway from the sidewalk")


## The authored shop shell, excluding the session-built interior and upper
## showroom, which can overhang the scaled storefront model.
func _shop_shell_bounds(shop: Node3D) -> AABB:
	var box := AABB()
	var interior := shop.get_node_or_null(^"Interior")
	for mesh: MeshInstance3D in shop.find_children("*", "MeshInstance3D", true, false):
		if interior != null and interior.is_ancestor_of(mesh):
			continue
		var piece := mesh.global_transform * mesh.get_aabb()
		box = box.merge(piece) if box.has_volume() else piece
	return box


func _check_poster_reach(map: Node3D, interior: Node3D) -> void:
	var posters: Array[WorldInteractable] = []
	for target: WorldInteractable in interior.find_children("*", "WorldInteractable", true, false):
		if not target.is_in_group(&"playtest_shop_product"):
			continue
		var product: StringName = target.get_meta(&"product_id", &"")
		if product in [&"decoracion_cuadro", &"decoracion_poster_aserrador",
				&"decoracion_poster_token", &"decoracion_poster_saltman"]:
			posters.append(target)
	_check(posters.size() == 4, "the four bedroom posters keep their shop targets")
	var interior_basis := interior.global_transform.basis
	for poster in posters:
		var hitbox := _first_hitbox(poster)
		if hitbox == null:
			_check(false, "poster %s has a hit shape" % poster.get_meta(&"product_id", &""))
			continue
		var center := hitbox.global_position
		var front := interior_basis.z.normalized()
		var query := PhysicsRayQueryParameters3D.create(center + front, center, 1)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
		var resolved: WorldInteractable = null
		if not hit.is_empty():
			resolved = WorldInteractable.find_for_collider(hit.get("collider"))
		_check(resolved == poster,
			"poster %s is reachable from the walkway" % poster.get_meta(&"product_id", &""))


func _check_placed_interactions(map: Node3D) -> void:
	var sofa: Node3D = map.mount_furniture(&"sofa_tres_puestos", Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)))
	_check(_count_id(sofa, &"sit") == 3, "a placed three-seat sofa has three seats")
	var chair: Node3D = map.mount_furniture(&"silla", Transform3D(Basis.IDENTITY, Vector3(2, 1, 0)))
	_check(_count_id(chair, &"sit") == 1, "a placed office chair has one seat")
	var gaming: Node3D = map.mount_furniture(&"silla_gaming", Transform3D(Basis.IDENTITY, Vector3(8, 1, 0)))
	_check(_count_id(gaming, &"sit") == 1, "a placed gaming chair has one seat")
	var bed: Node3D = map.mount_furniture(&"cama_doble", Transform3D(Basis.IDENTITY, Vector3(-2, 1, 0)))
	_check(_count_id(bed, &"bed") == 1, "a placed bed can be slept in")
	var bed_target := _first_id(bed, &"bed")
	if bed_target != null:
		_check(bed_target.has_meta(&"sleep_pose") and bed_target.has_meta(&"sleep_eye"),
			"the placed bed publishes its lying pose")
	var tv: Node3D = map.mount_furniture(&"televisor", Transform3D(Basis.IDENTITY, Vector3(4, 1, 0)))
	_check(_count_id(tv, &"waste_display") == 1, "a placed TV can be linked with T")
	var tv_stand := tv.find_child("ScreenStand", true, false) as MeshInstance3D
	_check(tv_stand != null and tv_stand.visible, "a floor TV keeps its stand")
	var tv_wall: Node3D = map.mount_furniture(&"televisor",
		Transform3D(Basis.IDENTITY, Vector3(4, 3, 0)), true)
	var wall_stand := tv_wall.find_child("ScreenStand", true, false) as MeshInstance3D
	_check(wall_stand != null and not wall_stand.visible, "a wall-mounted TV hides its stand")
	tv_wall.queue_free()
	var console: Node3D = map.mount_furniture(&"wastestation", Transform3D(Basis.IDENTITY, Vector3(6, 1, 0)))
	_check(_count_id(console, &"wastestation") == 1, "a placed WasteStation can be played")
	await physics_frame
	await _check_wardrobe(map)
	_check_seat_reach(map, chair, "silla")
	_check_seat_reach(map, gaming, "silla_gaming")
	_check_bed_reach(map, bed, "cama_doble")
	var interior := map.get_node(^"Ntronix/ntronix/Interior") as Node3D
	_check(_count_id(interior, &"sit") >= 2,
		"the showroom seats its dining and gaming chairs (%d sit targets)" % _count_id(interior, &"sit"))


## A placed wardrobe opens its clothes menu with E, its target is the first
## thing the aim meets from the front, and its two doors swing open and shut.
func _check_wardrobe(map: Node3D) -> void:
	var wardrobe: Node3D = map.mount_furniture(&"armario", Transform3D(Basis.IDENTITY, Vector3(10, 1, 0)))
	var target := _first_id(wardrobe, &"use_furniture_wardrobe")
	_check(target != null and target.get_meta(&"wardrobe_model", null) == wardrobe,
		"a placed wardrobe can be opened and names its model")
	_check(wardrobe.find_children("*", "StaticBody3D", true, false).size() == 1, "a placed wardrobe is solid")
	var bounds: AABB = map._bounds(wardrobe)
	_check(bounds.size.y > 1.8 and bounds.size.x > 0.9, "the wardrobe stands full height (%s)" % bounds.size)
	await physics_frame
	if target != null:
		var center := wardrobe.to_global(bounds.get_center())
		var query := PhysicsRayQueryParameters3D.create(center + Vector3(0, 0, 1.5), center, 1)
		query.collide_with_areas = true
		var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
		_check(not hit.is_empty() and WorldInteractable.find_for_collider(hit.get("collider")) == target,
			"the wardrobe target is the first ray hit from the front")
	_check(not map.is_wardrobe_open(wardrobe), "a new wardrobe starts closed")
	var packed: PackedScene = map.furniture_model(&"armario")
	var shown := packed.instantiate() as Node3D if packed != null else null
	_check(shown != null and shown.find_children("*", "MeshInstance3D", true, false).size() > 10,
		"the inventory gets a 3D wardrobe model")
	if shown != null:
		shown.free()
	_check(map.furniture_model(&"decoracion_escultura") != null,
		"the inventory gets a packed 3D sculpture model")
	var opening: Tween = map.set_wardrobe_open(wardrobe, true)
	_check(opening != null, "the wardrobe doors animate")
	if opening != null:
		await opening.finished
	_check(map.is_wardrobe_open(wardrobe), "the doors swing open")
	var hinges: Array = wardrobe.get_meta(&"wardrobe_hinges", [])
	if hinges.size() == 2:
		var left_door := (hinges[0] as Node3D).get_child(0) as Node3D
		_check(left_door.global_position.z > wardrobe.global_position.z + WARDROBE_FRONT,
			"an open door swings out to the front")
	var closing: Tween = map.set_wardrobe_open(wardrobe, false)
	if closing != null:
		await closing.finished
	_check(not map.is_wardrobe_open(wardrobe), "the doors shut again")
	_check(map.set_wardrobe_open(map.mount_furniture(&"silla", Transform3D(Basis.IDENTITY, Vector3(12, 1, 0))), true) == null,
		"other furniture has no doors")


func _check_seat_reach(map: Node3D, model: Node3D, label: String) -> void:
	var seat := _first_id(model, &"sit")
	_check(seat != null, "%s exposes a sit target" % label)
	if seat == null:
		return
	var hitbox := _first_hitbox(seat)
	if hitbox == null:
		_check(false, "%s has a seat hit shape" % label)
		return
	var center := hitbox.global_position
	var front := model.global_transform.basis.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(center + front, center, 1)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
	var resolved: WorldInteractable = null
	if not hit.is_empty():
		resolved = WorldInteractable.find_for_collider(hit.get("collider"))
	_check(resolved == seat, "%s seat is the first ray hit, not buried in the body" % label)


func _check_bed_reach(map: Node3D, model: Node3D, label: String) -> void:
	var bed := _first_id(model, &"bed")
	_check(bed != null, "%s exposes a sleep target" % label)
	if bed == null:
		return
	var hitbox := _first_hitbox(bed)
	if hitbox == null:
		_check(false, "%s has a sleep hit shape" % label)
		return
	var center := hitbox.global_position
	var front := model.global_transform.basis.z.normalized()
	# Start outside the box: a ray born inside a shape never reports it, and a
	# double bed is longer than 2 m.
	var reach := (hitbox.shape as BoxShape3D).size.z * 0.5 + 0.5
	var query := PhysicsRayQueryParameters3D.create(center + front * reach, center, 1)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
	var resolved: WorldInteractable = null
	if not hit.is_empty():
		resolved = WorldInteractable.find_for_collider(hit.get("collider"))
	_check(resolved == bed, "%s sleep target is the first ray hit" % label)


func _first_id(node: Node, id: StringName) -> WorldInteractable:
	for target: WorldInteractable in node.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == id:
			return target
	return null


func _first_hitbox(target: Node) -> CollisionShape3D:
	for child in target.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	return null


func _count_id(node: Node, id: StringName) -> int:
	var count := 0
	for target: WorldInteractable in node.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == id:
			count += 1
	return count


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var inverse := node.global_transform.affine_inverse()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		box = box.merge(piece) if box.has_volume() else piece
	return box


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
