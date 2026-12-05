extends SceneTree

const ScrollTokFeed := preload("res://game/world/first_person/scrolltok/scrolltok_feed.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var preview := load("res://game/world/first_person/preview.tscn") as PackedScene
	assert(preview != null)
	var demo := preview.instantiate()
	root.add_child(demo)
	var viewmodel := demo.get_node("PlayerCamera/FirstPersonViewmodel")
	await process_frame
	assert(viewmodel != null)
	var mount := viewmodel.get_node("Display/Viewport/ModelMount")
	for item in viewmodel.MODELS:
		if item != &"hands":
			assert(viewmodel.equip(item))
		var model := mount.get_child(0)
		var left_sleeve := model.find_child("left_sleeve") as MeshInstance3D
		var right_sleeve := model.find_child("right_sleeve") as MeshInstance3D
		assert(left_sleeve != null and right_sleeve != null)
		assert(left_sleeve.visible == viewmodel.long_sleeves)
		assert(right_sleeve.visible == viewmodel.long_sleeves)
		viewmodel.long_sleeves = not viewmodel.long_sleeves
		assert(left_sleeve.visible == viewmodel.long_sleeves)
		assert(right_sleeve.visible == viewmodel.long_sleeves)
		var animation := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		assert(animation != null)
		for clip in [&"equip", &"idle", &"use"]:
			assert(animation.has_animation(clip))
			assert(animation.get_animation(clip).length > 0.35)
		assert(animation.current_animation == &"equip")
		assert(not viewmodel.use_equipped())
		animation.advance(animation.get_animation(&"equip").length + 0.03)
		assert(animation.current_animation == &"idle")
		animation.advance(animation.get_animation(&"idle").length + 0.03)
		assert(animation.current_animation == &"idle")
		assert(viewmodel.use_equipped())
		if item == &"potato_chips":
			var seal := model.find_child("bag_seal") as Node3D
			var bag := model.find_child("held_item") as MeshInstance3D
			var pinch := bag.find_blend_shape_by_name(&"seal_pinch")
			assert(pinch >= 0 and is_equal_approx(bag.get_blend_shape_value(pinch), 1.0))
			assert(seal.visible)
			assert(animation.current_animation == &"open")
			assert(not viewmodel.use_equipped())
			animation.advance(0.10)
			animation.seek(0.80, true)
			assert(bag.get_blend_shape_value(pinch) < 0.9)
			animation.advance(animation.get_animation(&"open").length + 0.03)
			assert(not seal.visible)
			assert(is_zero_approx(bag.get_blend_shape_value(pinch)))
		assert(animation.current_animation == &"use")
		assert(is_equal_approx(animation.get_playing_speed(), 1.3 if item == &"hands" else 1.0))
		assert(not viewmodel.use_equipped())
		if item in [&"furniture_box", &"waste_station_controller", &"potato_chips"]:
			var time := 1.01 if item == &"potato_chips" else 0.69
			animation.seek(time, true)
			viewmodel._process(0.0)
			var sound := viewmodel.get_node("Foley/OneShot") as AudioStreamPlayer
			assert(sound.playing and sound.stream != null)
			if item != &"potato_chips":
				var prop := model.find_child("HeldProp", true, false) as Node3D
				assert(prop != null and prop.find_children("*", "MeshInstance3D", true, false).size() > 2)
		animation.advance(animation.get_animation(&"use").length + 0.03)
		if item.begins_with("phone_"):
			var feed := viewmodel.get_node("ScrollTok") as VideoStreamPlayer
			var screen := model.find_child("phone_screen") as MeshInstance3D
			assert(animation.current_animation == &"phone_read")
			assert(feed.is_playing() and screen.material_override != null)
			assert(not feed.has_node("SwipeSound"))
			if item == &"phone_tier1":
				assert(not viewmodel.scroll_phone(false))
			var seen: Array[VideoStream] = [feed.stream]
			var round_size := ScrollTokFeed.CLIPS.size()
			var scrolls := round_size * 3 - 1 if item == &"phone_tier1" else 1
			for _step in range(scrolls):
				assert(viewmodel.scroll_phone())
				animation.advance(animation.get_animation(&"phone_scroll").length + 0.03)
				assert(feed.is_playing())
				var recent_start := maxi(0, seen.size() - 10)
				assert(not seen.slice(recent_start).has(feed.stream))
				var round_start := seen.size() - seen.size() % round_size
				assert(not seen.slice(round_start).has(feed.stream))
				seen.append(feed.stream)
			assert(viewmodel.scroll_phone(false))
			assert(animation.get_playing_speed() < 0.0)
			animation.advance(animation.get_animation(&"phone_scroll").length + 0.03)
			assert(feed.is_playing() and feed.stream == seen[-2])
			assert(viewmodel.scroll_phone())
			animation.advance(animation.get_animation(&"phone_scroll").length + 0.03)
			assert(feed.is_playing() and feed.stream == seen[-1])
			assert(viewmodel.use_equipped())
			assert(not feed.is_playing() and screen.material_override == null)
			animation.advance(animation.get_animation(&"phone_lower").length + 0.03)
			assert(not viewmodel.scroll_phone())
		assert(animation.current_animation == &"idle")
		assert(is_equal_approx(animation.get_playing_speed(), 1.0))
		if item == &"speedmin" or item.begins_with("vape_"):
			assert(viewmodel.use_equipped(true))
			viewmodel._process(0.30)
			assert(is_equal_approx(animation.current_animation_position, 0.30))
			viewmodel._process(2.5)
			assert(animation.current_animation == &"use")
			assert(animation.current_animation_position >= viewmodel.HOLD_START)
			assert(animation.current_animation_position < viewmodel.HOLD_END)
			viewmodel.release_use()
			if item.begins_with("vape_"):
				var vapor := model.find_child("vapor_amount") as Node3D
				assert(vapor.scale.x > 1.0)
			animation.advance(animation.get_animation(&"use").length)
			assert(animation.current_animation == &"idle")
		print("VERIFIED ", item)
		assert(mount.get_child_count() == 1)
	assert(not viewmodel.equip(&"unknown"))
	assert(viewmodel.equip(&"potato_chips"))
	var reopened := mount.get_child(0)
	# A new packet is a new instance: it starts sealed again.
	assert(reopened.find_child("bag_seal").visible)
	var open_bag := reopened.find_child("held_item") as MeshInstance3D
	assert(is_equal_approx(open_bag.get_blend_shape_value(open_bag.find_blend_shape_by_name(&"seal_pinch")), 1.0))
	var chips_animation := reopened.find_child("AnimationPlayer") as AnimationPlayer
	chips_animation.advance(chips_animation.get_animation(&"equip").length + 0.03)
	assert(viewmodel.use_equipped())
	assert(chips_animation.current_animation == &"open")
	chips_animation.advance(chips_animation.get_animation(&"open").length + 0.03)
	assert(chips_animation.current_animation == &"use")
	chips_animation.advance(chips_animation.get_animation(&"use").length + 0.03)
	assert(chips_animation.current_animation == &"idle")

	var thrown: Array[StringName] = []
	viewmodel.throw_finished.connect(func(item: StringName) -> void: thrown.append(item))
	assert(viewmodel.play_throw())
	assert(chips_animation.current_animation == viewmodel.THROW_CLIP)
	assert(chips_animation.get_animation(viewmodel.THROW_CLIP).length == viewmodel.THROW_LENGTH)
	var chips_paths: Array[String] = []
	var chips_throw := chips_animation.get_animation(viewmodel.THROW_CLIP)
	for track in chips_throw.get_track_count():
		chips_paths.append(String(chips_throw.track_get_path(track)))
	assert(chips_paths.has("viewmodel/left_wrist/item_socket/held_item"))
	chips_animation.advance(chips_throw.length + 0.03)
	assert(thrown == [&"potato_chips"])
	assert(open_bag.scale.x < 0.01)

	assert(viewmodel.equip(&"speedmin"))
	var can := mount.get_child(0)
	var can_animation := can.find_child("AnimationPlayer") as AnimationPlayer
	can_animation.advance(can_animation.get_animation(&"equip").length + 0.03)
	assert(can_animation.current_animation == &"idle")
	thrown.clear()
	assert(viewmodel.play_throw())
	assert(can_animation.current_animation == viewmodel.THROW_CLIP)
	var can_paths: Array[String] = []
	var can_throw := can_animation.get_animation(viewmodel.THROW_CLIP)
	for track in can_throw.get_track_count():
		can_paths.append(String(can_throw.track_get_path(track)))
	assert(can_paths.has("viewmodel/right_wrist/item_socket/held_item"))
	can_animation.advance(can_throw.length + 0.03)
	assert(thrown == [&"speedmin"])
	var can_held := can.find_child("held_item") as Node3D
	assert(can_held.scale.x < 0.01)
	assert(viewmodel.equip(&"hands"))
	# Stop the foley players and process-driven sync before quitting; an active
	# AudioStreamPlayback keeps its stream alive past the SceneTree shutdown and
	# the headless runner reports it as a leaked resource. Give the audio server
	# one mix tick to release the playbacks.
	viewmodel.set_process(false)
	(viewmodel.get_node("Foley") as Node).reset()
	demo.queue_free()
	await create_timer(0.25).timeout
	quit()
