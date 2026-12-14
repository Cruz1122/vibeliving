extends SceneTree
## Headless test for the adaptive first-person reticle (SECTION F):
## game/presentation/hud/reticle.gd, its mount in hud.tscn and the HUD state API.
## Covers neutral, focused, unfocused, hidden outside the world view, a focus change in
## one raycast update, the zero-work steady state and the pre-ready calls.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_reticle.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const ReticleScene: PackedScene = preload("res://game/presentation/hud/reticle.tscn")
const ReticleScript = preload("res://game/presentation/hud/reticle.gd")

var _failures: int = 0


func _initialize() -> void:
	await _test_neutral_default()
	await _test_focused_and_unfocused()
	await _test_hidden_and_reactivated()
	await _test_focus_changes_in_one_update()
	await _test_steady_state_does_no_work()
	await _test_calls_before_ready()
	await _test_ui_scale_keeps_center()
	await _test_outline_keeps_it_visible_on_bright_backgrounds()
	if _failures == 0:
		print("PASS test_reticle")
	quit(1 if _failures > 0 else 0)


## A12-011: a dark outline under the dot and the rings, so a pale reticle still reads on a
## bright wall or sky. Rendering is not available headless, so the test pins what is drawn.
func _test_outline_keeps_it_visible_on_bright_backgrounds() -> void:
	var outline: Color = ReticleScript.OUTLINE_COLOR
	_check(outline.v < 0.2 and outline.a >= 0.4, "the outline is dark and strong enough (%s)" % outline)
	_check(ReticleScript.OUTLINE_PX >= 1.0, "the outline is at least 1 px on each side")
	for color: Color in [ReticleScript.NEUTRAL_COLOR, ReticleScript.FOCUSED_COLOR]:
		_check(color.v - outline.v > 0.6, "%s is much lighter than its outline" % color)
	var reticle: Control = ReticleScene.instantiate()
	root.add_child(reticle)
	reticle.visible = true
	await process_frame
	var strokes: Array[Dictionary] = reticle.get_strokes()
	var dark: int = 0
	for stroke: Dictionary in strokes:
		if stroke["color"] == outline:
			dark += 1
	_check(dark == 2 and strokes.size() == 4, "neutral draws a dark dot and ring under the light ones (%s)" % [strokes])
	reticle.show_focused("Abrir")
	strokes = reticle.get_strokes()
	dark = 0
	for stroke: Dictionary in strokes:
		if stroke["color"] == outline:
			dark += 1
	_check(dark == 2 and strokes.size() == 4, "focused draws its outline too (%s)" % [strokes])
	for i in strokes.size() / 2:
		_check(strokes[i]["color"] == outline and strokes[i + 2]["color"] != outline, "each outline is drawn before the stroke it backs")
		_check(strokes[i]["radius"] + strokes[i]["width"] * 0.5 > strokes[i + 2]["radius"] + strokes[i + 2]["width"] * 0.5 or strokes[i]["width"] > strokes[i + 2]["width"], "each outline is wider than the stroke it backs")
	reticle.free()


func _test_neutral_default() -> void:
	var reticle: Control = ReticleScene.instantiate()
	root.add_child(reticle)
	await process_frame
	_check(not reticle.visible, "the reticle starts hidden")
	_check(reticle.get_state() == ReticleScript.State.NEUTRAL, "the default state is neutral")
	_check(not reticle.is_focused(), "neutral is not focused")
	_check(reticle.get_prompt_text() == "", "neutral has no prompt text")
	_check(not reticle.is_label_visible(), "the label is hidden while neutral")
	_check(is_equal_approx(reticle.get_target_ring_radius(), ReticleScript.NEUTRAL_RING_RADIUS), "neutral targets the small ring")
	_check(reticle.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the reticle never eats mouse input")
	_check((reticle.get_node("FocusLabel") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "the label never eats mouse input")
	reticle.free()


func _test_focused_and_unfocused() -> void:
	var reticle: Control = ReticleScene.instantiate()
	root.add_child(reticle)
	await process_frame
	reticle.visible = true
	reticle.show_focused("Usar computador")
	_check(reticle.get_state() == ReticleScript.State.FOCUSED, "show_focused switches to focused")
	_check(reticle.is_focused(), "is_focused reports the focused state")
	_check(reticle.get_prompt_text() == "Usar computador", "the prompt text is stored")
	_check(reticle.is_label_visible(), "the prompt label shows while focused")
	_check((reticle.get_node("FocusLabel") as Label).text == "Usar computador", "the label shows the prompt text")
	_check(is_equal_approx(reticle.get_target_ring_radius(), ReticleScript.FOCUSED_RING_RADIUS), "focused targets the expanded ring")
	_check(reticle.get_target_ring_radius() > ReticleScript.NEUTRAL_RING_RADIUS, "the focused ring is bigger than the neutral one")
	_check(is_equal_approx(reticle.get_ring_radius(), ReticleScript.NEUTRAL_RING_RADIUS), "the ring starts small and grows")
	await create_timer(0.3).timeout
	_check(is_equal_approx(reticle.get_ring_radius(), ReticleScript.FOCUSED_RING_RADIUS), "the ring reaches the focused radius")

	reticle.show_neutral()
	_check(reticle.get_state() == ReticleScript.State.NEUTRAL, "show_neutral returns to neutral")
	_check(reticle.get_prompt_text() == "" and not reticle.is_label_visible(), "neutral clears and hides the label")
	await create_timer(0.3).timeout
	_check(is_equal_approx(reticle.get_ring_radius(), ReticleScript.NEUTRAL_RING_RADIUS), "the ring shrinks back to neutral")
	var label := reticle.get_node("FocusLabel") as Label
	_check(label.get_theme_constant(&"outline_size") <= 4, "the reticle label keeps the soft HUD outline")
	reticle.free()


## The HUD stays visible in the phone, computer and shop, so the reticle has to hide
## itself explicitly; hide also resets the state so no stale prompt comes back.
func _test_hidden_and_reactivated() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	var reticle: Control = hud.get_reticle()
	_check(reticle != null, "the HUD mounts the reticle")
	_check(not hud.is_reticle_visible() and not reticle.is_visible_in_tree(), "the reticle starts hidden with the HUD")
	hud.set_reticle_view_active(true)
	_check(hud.is_reticle_visible() and reticle.is_visible_in_tree(), "the world view shows the reticle")
	_check(reticle.get_state() == ReticleScript.State.NEUTRAL, "the reticle starts neutral in the world view")
	hud.set_reticle_focus("Cama")
	_check(reticle.is_focused() and reticle.get_prompt_text() == "Cama", "the HUD forwards the focused text")
	await create_timer(0.2).timeout
	_check(is_equal_approx(reticle.get_ring_radius(), ReticleScript.FOCUSED_RING_RADIUS), "the focused ring expands before hiding")
	var visible_before := reticle.is_visible_in_tree()
	var hud_visible_before: bool = hud.visible
	hud.set_reticle_view_active(false)
	_check(visible_before, "the reticle was visible before leaving the world")
	_check(not hud.is_reticle_visible() and not reticle.is_visible_in_tree(), "leaving the world hides the reticle")
	_check(reticle.get_state() == ReticleScript.State.NEUTRAL and hud.get_reticle_focus_text() == "", "hiding resets the reticle and its text")
	_check(is_equal_approx(reticle.get_ring_radius(), ReticleScript.NEUTRAL_RING_RADIUS), "hiding snaps the ring back to neutral instead of flashing it on return")
	_check(hud.visible == hud_visible_before, "hiding the reticle does not change the HUD visibility")
	hud.set_reticle_view_active(true)
	_check(reticle.is_visible_in_tree() and not reticle.is_focused(), "coming back shows a neutral reticle, not the stale prompt")
	hud.set_reticle_focus("Cama")
	hud.clear_reticle_focus()
	_check(reticle.get_state() == ReticleScript.State.NEUTRAL and not reticle.is_label_visible(), "clear_reticle_focus returns to neutral")
	hud.free()


## The controller emits unfocused then focused in the same physics update when the
## raycast moves from one WorldInteractable to another; the reticle must end focused on
## the new text without an intermediate visible neutral state.
func _test_focus_changes_in_one_update() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	hud.set_reticle_view_active(true)
	hud.set_reticle_focus("Puerta")
	await create_timer(0.2).timeout
	hud.clear_reticle_focus()
	hud.set_reticle_focus("Computador")
	_check(hud.get_reticle().is_focused(), "the reticle ends focused after unfocus + focus in one update")
	_check(hud.get_reticle().get_prompt_text() == "Computador", "the reticle keeps only the new prompt text")
	_check(is_equal_approx(hud.get_reticle().get_target_ring_radius(), ReticleScript.FOCUSED_RING_RADIUS), "the ring target stays expanded across the change")
	var redraws: int = hud.get_reticle().get_redraw_count()
	hud.set_reticle_focus("Computador")
	_check(hud.get_reticle().get_redraw_count() == redraws, "repeating the same focus does no extra work")
	hud.free()


## A settled reticle stops touching the drawing pipeline: the redraw counter and the
## radius stay constant across frames (proxy for no per-frame allocation).
func _test_steady_state_does_no_work() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	hud.set_reticle_view_active(true)
	hud.set_reticle_focus("Computador")
	await create_timer(0.3).timeout
	var reticle: Control = hud.get_reticle()
	var redraws: int = reticle.get_redraw_count()
	var radius: float = reticle.get_ring_radius()
	for i in 12:
		await process_frame
	_check(reticle.get_redraw_count() == redraws, "a settled focused reticle requests no redraws")
	_check(is_equal_approx(reticle.get_ring_radius(), radius), "a settled focused reticle changes no radius")
	hud.set_reticle_view_active(false)
	var hidden_redraws: int = reticle.get_redraw_count()
	for i in 12:
		await process_frame
	_check(reticle.get_redraw_count() == hidden_redraws, "a hidden reticle requests no redraws")
	hud.free()


func _test_calls_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_reticle_view_active(true)
	hud.set_reticle_focus("Puerta")
	root.add_child(hud)
	await process_frame
	_check(hud.get_reticle().is_visible_in_tree(), "a view active set before ready shows the reticle")
	_check(hud.get_reticle().is_focused() and hud.get_reticle().get_prompt_text() == "Puerta", "a focus set before ready applies on the first frame")
	hud.free()

	var hidden: Control = HudScene.instantiate()
	hidden.set_reticle_focus("Puerta")
	root.add_child(hidden)
	await process_frame
	_check(not hidden.get_reticle().is_visible_in_tree(), "a focus set before ready does not show the reticle outside the world view")
	_check(hidden.get_reticle().get_state() == ReticleScript.State.NEUTRAL, "a hidden reticle stays neutral after a pre-ready focus")
	_check(hidden.get_reticle_focus_text() == "", "a focus received while hidden is not stored as a ghost prompt")
	hidden.set_reticle_view_active(true)
	_check(not hidden.get_reticle().is_focused(), "the world view does not bring back a focus received while hidden")
	hidden.free()


func _test_ui_scale_keeps_center() -> void:
	var hud: Control = HudScene.instantiate()
	root.add_child(hud)
	await process_frame
	hud.set_ui_scale(1.25)
	var reticle: Control = hud.get_reticle()
	_check(reticle.scale == Vector2.ONE, "the interface scale does not resize the aiming reticle")
	var hud_center: Vector2 = hud.size * 0.5
	var reticle_center: Vector2 = reticle.position + reticle.size * 0.5
	_check(reticle_center.distance_to(hud_center) < 1.0, "the reticle stays at the center of the HUD")
	hud.free()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_reticle: %s" % message)
