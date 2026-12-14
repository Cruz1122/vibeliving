extends Control
## Pulso Verde: top-down survival with automatic fire.

const SIZE := Vector2(960, 540)
const GREEN := Color("95f58b")
const FIELD := Rect2(55, 70, 850, 385)
const PULSE := preload("res://game/presentation/hud/arcade/sounds/arcade_pulse.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/arcade_hit.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/arcade_clear.wav")

var result := ""
var position_2d := Vector2.ZERO
var _move := Vector2.ZERO
var _facing := 1.0
var _elapsed := 0.0
var _spawn := 0.0
var _cooldown := 0.0
var _invincible := 0.0
var _health := 3
var _kills := 0
var _enemies: Array[Vector2] = []
var _shots: Array[Vector2] = []
var _directions: Array[Vector2] = []
var _sound := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()
var _enemy_poly := PackedVector2Array()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	_enemy_poly.resize(6)
	_sound.volume_db = -11.0
	add_child(_sound)
	_rng.randomize()


func start() -> void:
	result = ""
	position_2d = FIELD.get_center()
	_move = Vector2.ZERO
	_facing = 1.0
	_elapsed = 0.0
	_spawn = 0.65
	_cooldown = 0.0
	_invincible = 0.0
	_health = 3
	_kills = 0
	_enemies.clear()
	_shots.clear()
	_directions.clear()
	show()
	queue_redraw()


func stop() -> void:
	_sound.stop()
	hide()


func status() -> String:
	if not result.is_empty():
		return result + " · R para reintentar"
	return "%02d s · Vida %d · Pulsos acertados %d" % [ceili(35.0 - _elapsed), _health, _kills]


func step(delta: float, direction: Vector2) -> void:
	if not result.is_empty():
		return
	delta = minf(delta, 0.04)
	_elapsed += delta
	_move = direction
	if absf(direction.x) > 0.1:
		_facing = signf(direction.x)
	_survive(delta, direction)
	queue_redraw()


func _survive(delta: float, direction: Vector2) -> void:
	position_2d = (position_2d + direction * 208.0 * delta).clamp(FIELD.position + Vector2.ONE * 12, FIELD.end - Vector2.ONE * 12)
	_spawn -= delta
	_cooldown -= delta
	_invincible = maxf(_invincible - delta, 0.0)
	if _spawn <= 0 and _enemies.size() < 32:
		_spawn = maxf(0.28, 0.93 - _elapsed * 0.018)
		var edge := _rng.randi_range(0, 3)
		var x := _rng.randf_range(FIELD.position.x, FIELD.end.x)
		var y := _rng.randf_range(FIELD.position.y, FIELD.end.y)
		match edge:
			0:
				_enemies.append(Vector2(x, FIELD.position.y - 12))
			1:
				_enemies.append(Vector2(x, FIELD.end.y + 12))
			2:
				_enemies.append(Vector2(FIELD.position.x - 12, y))
			_:
				_enemies.append(Vector2(FIELD.end.x + 12, y))
	if _cooldown <= 0 and not _enemies.is_empty():
		_cooldown = 0.38 if _kills < 12 else 0.25
		var nearest := _enemies[0]
		var best_sq := position_2d.distance_squared_to(nearest)
		for i in range(1, _enemies.size()):
			var enemy := _enemies[i]
			var dist_sq := position_2d.distance_squared_to(enemy)
			if dist_sq < best_sq:
				best_sq = dist_sq
				nearest = enemy
		_shots.append(position_2d)
		_directions.append(position_2d.direction_to(nearest))
		if _invincible < 0.45:
			_play(PULSE, 1.15)
	for shot in range(_shots.size() - 1, -1, -1):
		_shots[shot] += _directions[shot] * 500.0 * delta
		var remove := not FIELD.grow(48).has_point(_shots[shot])
		for enemy in range(_enemies.size() - 1, -1, -1):
			if _shots[shot].distance_squared_to(_enemies[enemy]) < 16.0 * 16.0:
				_enemies.remove_at(enemy)
				_kills += 1
				remove = true
				break
		if remove:
			_shots.remove_at(shot)
			_directions.remove_at(shot)
	for enemy in range(_enemies.size() - 1, -1, -1):
		_enemies[enemy] = _enemies[enemy].move_toward(position_2d, (58.0 + _elapsed * 1.25) * delta)
		if _invincible <= 0 and _enemies[enemy].distance_to(position_2d) < 23.0:
			_enemies.remove_at(enemy)
			_health -= 1
			_invincible = 1.0
			_play(HIT)
	if _health <= 0:
		result = "El pulso se apagó"
	elif _elapsed >= 35.0:
		result = "Sector despejado · %d pulsos acertados" % _kills
		_play(CLEAR)


func _draw() -> void:
	var zoom := minf(size.x / SIZE.x, size.y / SIZE.y)
	var canvas_origin := (size - SIZE * zoom) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color("070c18"))
	draw_set_transform(canvas_origin, 0.0, Vector2.ONE * zoom)
	draw_rect(FIELD, Color("0b221b"))
	for x in range(68, 905, 28):
		draw_line(Vector2(x, FIELD.position.y), Vector2(x, FIELD.end.y), Color("153927"))
	for y in range(84, 455, 28):
		draw_line(Vector2(FIELD.position.x, y), Vector2(FIELD.end.x, y), Color("153927"))
	draw_rect(FIELD, Color("347b53"), false, 2)
	for enemy in _enemies:
		draw_circle(enemy + Vector2(0, 8), 13, Color("122b22"))
		_enemy_poly[0] = enemy + Vector2(-11, 8)
		_enemy_poly[1] = enemy + Vector2(-14, -3)
		_enemy_poly[2] = enemy + Vector2(-8, -14)
		_enemy_poly[3] = enemy + Vector2(8, -14)
		_enemy_poly[4] = enemy + Vector2(14, -3)
		_enemy_poly[5] = enemy + Vector2(11, 8)
		draw_colored_polygon(_enemy_poly, Color("285d39"))
		draw_rect(Rect2(enemy + Vector2(-5, -5), Vector2(3, 3)), Color("cbed70"))
		draw_rect(Rect2(enemy + Vector2(3, -5), Vector2(3, 3)), Color("cbed70"))
	for shot in _shots:
		draw_circle(shot, 4, Color("d8ffc8"))
	draw_set_transform(canvas_origin + position_2d * zoom, 0.0, Vector2.ONE * zoom * 1.24)
	_draw_runner()


func _draw_runner() -> void:
	var anchor := Vector2.ZERO
	var pace := sin(_elapsed * 24.0) * minf(1.0, _move.length()) * 4.0
	var suit := GREEN if _invincible <= 0 or int(_invincible * 14) % 2 == 0 else Color("4a8956")
	draw_circle(anchor + Vector2(0, 9), 15, Color("20452e"))
	for side in [-1, 1]:
		var hip := anchor + Vector2(side * 4, 6)
		var boot := hip + Vector2(side * 2, 8 + pace * side)
		draw_line(hip, boot, Color("255e47"), 7)
		draw_rect(Rect2(boot + Vector2(-4, -1), Vector2(8, 5)), Color("d4edb3"))
		draw_line(anchor + Vector2(side * 7, -4), anchor + Vector2(side * 12, 5 - pace * side), suit.darkened(0.22), 6)
	draw_rect(Rect2(anchor + Vector2(-8, -7), Vector2(16, 16)), suit)
	draw_rect(Rect2(anchor + Vector2(-7, 2), Vector2(14, 5)), Color("376c57"))
	draw_circle(anchor + Vector2(0, -11), 8, Color("d4edb3"))
	draw_rect(Rect2(anchor + Vector2(-5 + _facing * 3, -13), Vector2(10, 4)), Color("255e47"))
	draw_rect(Rect2(anchor + Vector2(8 * _facing - 2, 0), Vector2(5, 5)), Color("eefdc9"))


func _play(stream: AudioStream, pitch: float = 1.0) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
