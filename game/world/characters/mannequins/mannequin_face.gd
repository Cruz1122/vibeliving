extends RefCounted
## Face pieces for the playtest mannequin. The mesh has a nose and no features,
## so brows, eyes, mouth and extras are ribbons and discs laid out on the front
## of the face, then painted onto the skin: every piece is cut into small
## triangles and each vertex is dropped onto the head surface, a hair off the
## skin along the facet it lands on (_conform). Flat pieces in front of a round
## low-poly head stood off it and were hidden by the facets next to them when the
## head turned; painted, a feature shows exactly while its patch of skin does.
## Mouths are flat strokes: a tube reads as beads.
##
## Pieces sit in the body's current space; the avatar hangs them from the head
## bone (mannequin_avatar.gd), so they follow the animation.

const INK := Color(0.122, 0.098, 0.165)
const BLUSH := Color(0.93, 0.45, 0.52)
const TONGUE := Color(0.86, 0.38, 0.48)
const TOOTH := Color(0.95, 0.93, 0.88)
const SWEAT := Color(0.62, 0.82, 0.95)
const VEIN := Color(0.55, 0.28, 0.62)
const SPARK := Color(1.0, 0.96, 0.75)
const CLOUD := Color(0.93, 0.94, 0.96)
const TEAR := Color(0.45, 0.68, 0.90)
const HEART := Color(0.86, 0.18, 0.35)

const EYE_X := 0.068
const EYE_Y := 0.0155
const BROW_Y := 0.0515
const MOUTH_Y := -0.0625
const MALE_CROWN := 0.2077
## The callers lift every feature 1.0-1.6 cm off the value of _front(); that
## margin was meant for the old forward-most vertex search. On the exact head
## surface it is far too much (the mouth stood out of the face), so _front()
## hands back the surface minus this, leaving each feature 2-8 mm off the skin.
const SURFACE_INSET := 0.008
## Where a painted piece lies against the skin (scaled by head size), and the
## extra gap of each piece painted after it, so a tongue lies over its mouth.
## Just under the skin: inside the head it can never show past its outline (a
## millimetre off, the mouth's corners did when the head turned), and
## face_paint.gdshader pulls it in front of the skin in depth only.
const PAINT_CLEARANCE := -0.0006
const PAINT_SHADER: Shader = preload("res://game/world/characters/mannequins/face_paint.gdshader")
const PAINT_LAYER := 0.00025
## Longest triangle edge of a painted piece: short enough to follow the facets.
const PAINT_EDGE := 0.004

## Head surface of the body being measured, for the ray tests in _front().
static var _surface: TriangleMesh

const BROWS: Array[String] = ["neutral", "arriba", "enojadas", "tristes", "uniceja", "sospecha"]
const EYES: Array[String] = ["punto", "grandes", "felices", "cansados", "bizcos", "corazones", "mareados", "llorando", "de_reojo"]
const MOUTHS: Array[String] = ["sonrisa", "comercial", "oh", "triste", "nervios", "lengua", "conejo", "meh", "grito", "recta"]
const EXTRAS: Array[String] = ["rubor", "sudor_frio", "venita", "brillo", "ojeras", "nube"]

## Each emotion is only a choice of pieces. Extras are optional.
const EMOTIONS := {
	"feliz": {"brows": "neutral", "eyes": "felices", "mouth": "sonrisa", "extras": []},
	"enamorado": {"brows": "neutral", "eyes": "corazones", "mouth": "sonrisa", "extras": ["rubor", "brillo"]},
	"sorprendido": {"brows": "arriba", "eyes": "grandes", "mouth": "oh", "extras": []},
	"estresado": {"brows": "sospecha", "eyes": "cansados", "mouth": "nervios", "extras": ["sudor_frio"]},
	"furioso": {"brows": "enojadas", "eyes": "punto", "mouth": "grito", "extras": ["venita"]},
		"cansado": {"brows": "tristes", "eyes": "cansados", "mouth": "meh", "extras": []},
	"pensativo": {"brows": "sospecha", "eyes": "de_reojo", "mouth": "meh", "extras": []},
	"triste": {"brows": "tristes", "eyes": "llorando", "mouth": "triste", "extras": []},
		"mareado": {"brows": "neutral", "eyes": "mareados", "mouth": "oh", "extras": ["nube"]},
	"asustado": {"brows": "arriba", "eyes": "grandes", "mouth": "grito", "extras": ["sudor_frio"]},
}

static var _paints: Dictionary = {}
## Head size of the face being built (measure["scale"]), for the paint gap.
static var _paint_scale := 1.0


static func emotion_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in EMOTIONS:
		ids.append(id)
	return ids


static func emotion(id: String) -> Dictionary:
	if not EMOTIONS.has(id):
		return {}
	var source: Dictionary = EMOTIONS[id]
	var extras := PackedStringArray()
	for extra: String in source["extras"]:
		extras.append(extra)
	return {
		"brows": String(source["brows"]),
		"eyes": String(source["eyes"]),
		"mouth": String(source["mouth"]),
		"extras": extras,
	}


## Draws `parts` (brows, eyes, mouth, extras) on `body`. Replaces a previous Face.
## [param brow_floor] is the lowest height (body space) a brow may sit at: the top
## of a glasses frame, which otherwise hides the brows behind it.
static func apply(body: Node3D, parts: Dictionary, local_space := false, brow_floor := -INF) -> Node3D:
	var old := body.get_node_or_null(^"Face")
	if old != null:
		body.remove_child(old)
		old.free()
	var measure := _measure(body, local_space)
	if measure.is_empty():
		return null
	_paint_scale = float(measure["scale"])
	var mount := Node3D.new()
	mount.name = "Face"
	body.add_child(mount)
	var brows := String(parts.get("brows", "neutral"))
	var eyes := String(parts.get("eyes", "punto"))
	var mouth := String(parts.get("mouth", "meh"))
	if not BROWS.has(brows):
		brows = "neutral"
	if not EYES.has(eyes):
		eyes = "punto"
	if not MOUTHS.has(mouth):
		mouth = "meh"
	_brows(mount, measure, brows, brow_floor)
	_name_pieces(mount, "FaceBrow")
	_eyes(mount, measure, eyes)
	_name_pieces(mount, "FaceEye")
	_mouth(mount, measure, mouth)
	_name_pieces(mount, "FaceMouth")
	var extras: Variant = parts.get("extras", PackedStringArray())
	if extras is PackedStringArray:
		for extra: String in extras:
			_extra(mount, measure, extra, brow_floor)
	elif extras is Array:
		for extra: Variant in extras:
			_extra(mount, measure, String(extra), brow_floor)
	_name_pieces(mount, "FaceExtra")
	mount.set_meta(&"face", {"brows": brows, "eyes": eyes, "mouth": mouth})
	return mount


## Names the still-anonymous meshes under [param mount] "<prefix><n>", so the
## features can be found by name (cinematic checks look for "Face*").
static func _name_pieces(mount: Node3D, prefix: String) -> void:
	var index := 0
	for mesh: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with("@"):
			mesh.name = "%s%d" % [prefix, index]
			index += 1


static func _measure(body: Node3D, local_space: bool) -> Dictionary:
	var pts: Array[Vector3] = []
	var origin := body.global_transform.affine_inverse() if local_space else Transform3D.IDENTITY
	for mesh in _meshes(body):
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			pts.append(origin * mesh.global_transform * vertex)
	if pts.is_empty():
		return {}
	var crown := 0.0
	for point in pts:
		crown = maxf(crown, point.y)
	var neck_y := crown - 0.34
	var head: Array[Vector3] = []
	for point in pts:
		if point.y > neck_y:
			head.append(point)
	var nose := Vector3.ZERO
	var found := false
	for point in head:
		if absf(point.x) < 0.05 and point.y < crown - 0.08 and point.y > neck_y + 0.08 and (not found or point.z > nose.z):
			nose = point
			found = true
	if not found:
		return {}
	var faces := PackedVector3Array()
	for mesh in _meshes(body):
		var xf := origin * mesh.global_transform
		for vertex in mesh.mesh.get_faces():
			var point := xf * vertex
			faces.append(point)
	_surface = TriangleMesh.new()
	if not _surface.create_from_faces(faces):
		_surface = null
	nose.x = _axis(head, nose, (crown - nose.y) / MALE_CROWN)
	return {
		"head": head,
		"nose": nose,
		"scale": (crown - nose.y) / MALE_CROWN,
	}


## The nose tip vertex sits off the head's axis, so a face centered on it
## has one side deeper than the other. The axis is where both eyes and both
## brow ends meet the skin at the same depth.
static func _axis(head: Array[Vector3], nose: Vector3, scale: float) -> float:
	if _surface == null:
		return nose.x
	var best := nose.x
	var best_error := INF
	for step in 81:
		var center := nose.x + (float(step) - 40.0) * 0.0005
		var error := 0.0
		for offset in [0.6, 1.0, 1.3]:
			for rise in [EYE_Y, BROW_Y]:
				var y: float = nose.y + rise * scale
				var dx: float = EYE_X * offset * scale
				error += absf(_front(head, center - dx, y) - _front(head, center + dx, y))
		if error < best_error:
			best_error = error
			best = center
	return best


static func _brows(mount: Node3D, measure: Dictionary, kind: String, floor_y: float = -INF) -> void:
	var head: Array[Vector3] = measure["head"]
	var nose: Vector3 = measure["nose"]
	var scale: float = measure["scale"]
	var y := maxf(nose.y + BROW_Y * scale, floor_y)
	if kind == "uniceja":
		_stroke_x(mount, head, y - 0.004 * scale, nose.x, 0.070 * scale, 0.0, 0.005 * scale, INK)
		return
	var lift := 0.0
	var roll := 0.0
	match kind:
		"arriba":
			lift = 0.032 * scale
		"enojadas":
			lift = -0.002 * scale
			roll = 0.62
		"tristes":
			lift = 0.004 * scale
			roll = -0.58
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var side_lift := lift
		var side_roll := roll
		if kind == "sospecha":
			# +X is the character's left: that brow sits high and flat.
			# The other only tips. A steep roll crosses the pupil.
			side_lift = 0.022 * scale if side > 0.0 else 0.010 * scale
			side_roll = 0.0 if side > 0.0 else 0.22
		var x := nose.x + side * EYE_X * scale
		var by := y + side_lift
		var bar := BoxMesh.new()
		bar.size = Vector3(0.038, 0.007, 0.006) * scale
		# A tilted brow dips at one end: keep that end over the glasses frame too.
		by = maxf(by, floor_y + 0.5 * (bar.size.x * absf(sin(side_roll)) + bar.size.y))
		var brow := MeshInstance3D.new()
		brow.mesh = bar
		brow.position = Vector3(x, by, _front(head, x, by) + 0.012 * scale)
		brow.rotation.z = side_roll * side
		_add(mount, brow, INK)


static func _eyes(mount: Node3D, measure: Dictionary, kind: String) -> void:
	var head: Array[Vector3] = measure["head"]
	var nose: Vector3 = measure["nose"]
	var scale: float = measure["scale"]
	var y := nose.y + EYE_Y * scale
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var x := nose.x + side * EYE_X * scale
		if kind == "bizcos":
			x -= side * 0.040 * scale
		elif kind == "de_reojo":
			# Shift the pair together. A large shift parks one eye on the ear.
			x += 0.018 * scale
		if kind == "felices":
			_arc(mount, head, x, y + 0.002 * scale, 0.016 * scale, 0.007 * scale, true, 0.0026 * scale, INK)
		elif kind == "corazones":
			_heart(mount, head, Vector3(x, y, 0.0), 0.020 * scale)
		elif kind == "mareados":
			_spiral(mount, head, x, y, scale)
		else:
			var radius := 0.011 * scale
			var flat := 1.0
			if kind == "grandes":
				radius = 0.022 * scale
			if kind == "cansados":
				# A single heavy lid. A flat dot under it stacks into a scribble.
				var outer := x + side * 0.016 * scale
				var inner := x - side * 0.014 * scale
				_lid(mount, head, inner, y + 0.004 * scale, outer, y - 0.002 * scale, 0.004 * scale)
			else:
				_dot(mount, head, x, y, radius, flat, INK)
				if kind == "llorando":
					_disc(mount, head, x + side * 0.004 * scale, y - 0.022 * scale, 0.004 * scale, 0.009 * scale, TEAR)


static func _mouth(mount: Node3D, measure: Dictionary, kind: String) -> void:
	var head: Array[Vector3] = measure["head"]
	var nose: Vector3 = measure["nose"]
	var scale: float = measure["scale"]
	var base_y := nose.y + MOUTH_Y * scale
	if kind == "oh" or kind == "grito":
		var rx := 0.012 * scale if kind == "oh" else 0.014 * scale
		var ry := 0.014 * scale if kind == "oh" else 0.030 * scale
		_disc(mount, head, nose.x, base_y - 0.004 * scale, rx, ry, INK)
		return
	if kind == "lengua":
		_disc(mount, head, nose.x, base_y - 0.002 * scale, 0.016 * scale, 0.008 * scale, INK)
		_disc(mount, head, nose.x, base_y - 0.016 * scale, 0.008 * scale, 0.012 * scale, TONGUE)
		return
	if kind == "conejo":
		_smile(mount, head, nose, base_y, 0.006 * scale, 0.020 * scale, scale, INK)
		_tooth(mount, head, nose.x - 0.005 * scale, base_y - 0.012 * scale, scale)
		_tooth(mount, head, nose.x + 0.005 * scale, base_y - 0.012 * scale, scale)
		return
	var depth := 0.0
	var half := 0.026 * scale
	var wave := 0.0
	var tilt := 0.0
	match kind:
		"sonrisa":
			depth = 0.016 * scale
			half = 0.034 * scale
		"comercial":
			depth = 0.010 * scale
			half = 0.046 * scale
		"triste":
			depth = -0.014 * scale
			half = 0.030 * scale
		"nervios":
			half = 0.030 * scale
			wave = 0.005 * scale
		"meh":
			half = 0.024 * scale
			tilt = 0.008 * scale
		"recta":
			half = 0.024 * scale
	_smile(mount, head, nose, base_y, depth, half, scale, INK, wave, tilt)
	if kind == "comercial":
		_smile(mount, head, nose, base_y - 0.007 * scale, 0.004 * scale, 0.028 * scale, scale, TOOTH)


static func _extra(mount: Node3D, measure: Dictionary, kind: String, brow_floor := -INF) -> void:
	if not EXTRAS.has(kind):
		return
	var head: Array[Vector3] = measure["head"]
	var nose: Vector3 = measure["nose"]
	var scale: float = measure["scale"]
	var eye_y := nose.y + EYE_Y * scale
	match kind:
		"rubor":
			for side: float in [-1.0, 1.0]:
				var x := nose.x + side * EYE_X * 1.55 * scale
				_disc(mount, head, x, eye_y - 0.018 * scale, 0.016 * scale, 0.010 * scale, BLUSH)
		"sudor_frio":
			# A drop on the temple, over the brow (and over a glasses frame).
			var brow_y := maxf(nose.y + BROW_Y * scale, brow_floor)
			_drop(mount, head, nose.x + 0.098 * scale, brow_y + 0.045 * scale, 0.0065 * scale, SWEAT)
		"venita":
			_vein(mount, head, nose, scale)
		"brillo":
			_spark(mount, head, nose.x + EYE_X * scale + 0.028 * scale, eye_y + 0.018 * scale, scale)
		"ojeras":
			for side: float in [-1.0, 1.0]:
				var x := nose.x + side * EYE_X * scale
				_lid(mount, head, x - 0.011 * scale, eye_y - 0.028 * scale, x + 0.011 * scale, eye_y - 0.032 * scale, 0.0032 * scale)
		"nube":
			_cloud(mount, head, nose.x - 0.11 * scale, eye_y + 0.055 * scale, scale)


static func _smile(mount: Node3D, head: Array[Vector3], nose: Vector3, base_y: float, depth: float, half: float, scale: float, color: Color, wave: float = 0.0, tilt: float = 0.0) -> void:
	var samples := PackedVector3Array()
	var count := 28
	for i in count:
		var u := 2.0 * float(i) / float(count - 1) - 1.0
		var x := nose.x + u * half
		# Positive depth drops the middle (smile). Negative lifts it (frown).
		var y := base_y - depth * (1.0 - u * u) + wave * sin(u * PI * 4.0) + tilt * u
		samples.append(Vector3(x, y, _front(head, x, y) + 0.014 * scale))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, 0.0052 * scale)
	_add(mount, stroke, color)


static func _stroke_x(mount: Node3D, head: Array[Vector3], y: float, origin_x: float, half: float, roll: float, width: float, color: Color) -> void:
	var samples := PackedVector3Array()
	var count := 18
	for i in count:
		var u := 2.0 * float(i) / float(count - 1) - 1.0
		var x := origin_x + u * half
		var py := y + roll * u * half
		samples.append(Vector3(x, py, _front(head, x, py) + 0.012))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, width)
	_add(mount, stroke, color)


static func _lid(mount: Node3D, head: Array[Vector3], x0: float, y0: float, x1: float, y1: float, width: float) -> void:
	var samples := PackedVector3Array()
	for i in 8:
		var u := float(i) / 7.0
		var x := lerpf(x0, x1, u)
		var y := lerpf(y0, y1, u)
		samples.append(Vector3(x, y, _front(head, x, y) + 0.012))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, width)
	_add(mount, stroke, INK)


static func _arc(mount: Node3D, head: Array[Vector3], x: float, y: float, half: float, depth: float, drop_center: bool, width: float, color: Color) -> void:
	var samples := PackedVector3Array()
	for i in 14:
		var u := 2.0 * float(i) / 13.0 - 1.0
		var px := x + u * half
		var sign := 1.0 if drop_center else -1.0
		var py := y - sign * depth * (1.0 - u * u)
		samples.append(Vector3(px, py, _front(head, px, py) + 0.012))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, width)
	_add(mount, stroke, color)


static func _dot(mount: Node3D, head: Array[Vector3], x: float, y: float, radius: float, flat: float, color: Color) -> void:
	var eye := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 24
	ball.rings = 16
	eye.mesh = ball
	eye.scale = Vector3(1.0, flat, 0.45)
	eye.position = Vector3(x, y, _front(head, x, y) + 0.010)
	_add(mount, eye, color)


static func _disc(mount: Node3D, head: Array[Vector3], x: float, y: float, rx: float, ry: float, color: Color) -> void:
	var z := _front(head, x, y) + 0.014
	var mesh := MeshInstance3D.new()
	mesh.mesh = _ellipse(head, Vector3(x, y, z), rx, ry)
	_add(mount, mesh, color)


## A drop of sweat: round at the bottom, pointed at the top; `y` is its middle.
static func _drop(mount: Node3D, head: Array[Vector3], x: float, y: float, radius: float, color: Color) -> void:
	var rim := PackedVector3Array()
	var steps := 18
	for i in steps:
		var t := TAU * float(i) / float(steps)
		# A circle whose top half narrows to a tip 2.4 radii over the centre.
		var dx := radius * sin(t)
		var dy := radius * cos(t)
		if dy > 0.0:
			var up := dy / radius
			dx *= 1.0 - up * up * 0.85
			dy *= 2.4
		var px := x + dx
		var py := y - radius * 0.6 + dy
		rim.append(Vector3(px, py, _front(head, px, py) + 0.014))
	var mesh := MeshInstance3D.new()
	mesh.mesh = _fan(rim)
	_add(mount, mesh, color)


static func _heart(mount: Node3D, head: Array[Vector3], center: Vector3, size: float) -> void:
	var rim := PackedVector3Array()
	var steps := 22
	for i in steps:
		var t := TAU * float(i) / float(steps)
		var s := sin(t)
		var hx := size * s * s * s
		var hy := size * (0.85 * cos(t) - 0.35 * cos(2.0 * t) - 0.15 * cos(3.0 * t) - 0.08 * cos(4.0 * t))
		var x := center.x + hx
		var y := center.y + hy
		rim.append(Vector3(x, y, _front(head, x, y) + 0.014))
	var mesh := MeshInstance3D.new()
	mesh.mesh = _fan(rim)
	_add(mount, mesh, HEART)


static func _spiral(mount: Node3D, head: Array[Vector3], x: float, y: float, scale: float) -> void:
	var samples := PackedVector3Array()
	var steps := 16
	for i in steps:
		var u := float(i) / float(steps - 1)
		var a := u * TAU * 1.7
		var r := (0.003 + 0.012 * u) * scale
		var px := x + cos(a) * r
		var py := y + sin(a) * r
		samples.append(Vector3(px, py, _front(head, px, py) + 0.012))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, 0.0024 * scale)
	_add(mount, stroke, INK)


static func _tooth(mount: Node3D, head: Array[Vector3], x: float, y: float, scale: float) -> void:
	var tooth := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.008, 0.012, 0.004) * scale
	tooth.mesh = box
	tooth.position = Vector3(x, y, _front(head, x, y) + 0.012 * scale)
	_add(mount, tooth, TOOTH)


static func _vein(mount: Node3D, head: Array[Vector3], nose: Vector3, scale: float) -> void:
	var origin := Vector3(nose.x - 0.03 * scale, nose.y + (BROW_Y + 0.02) * scale, 0.0)
	var local: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.012, -0.008, 0.0),
		Vector3(0.002, -0.016, 0.0),
		Vector3(0.014, -0.024, 0.0),
	]
	var samples := PackedVector3Array()
	for offset in local:
		var x := origin.x + offset.x * scale
		var y := origin.y + offset.y * scale
		samples.append(Vector3(x, y, _front(head, x, y) + 0.012 * scale))
	var stroke := MeshInstance3D.new()
	stroke.mesh = _ribbon(samples, 0.003 * scale)
	_add(mount, stroke, VEIN)


static func _spark(mount: Node3D, head: Array[Vector3], x: float, y: float, scale: float) -> void:
	var z := _front(head, x, y) + 0.016 * scale
	var arms: Array[Vector3] = [Vector3(0.014, 0, 0), Vector3(0, 0.016, 0), Vector3(0.008, 0.008, 0), Vector3(-0.008, 0.008, 0)]
	for arm in arms:
		var samples := PackedVector3Array()
		samples.append(Vector3(x - arm.x * scale, y - arm.y * scale, z))
		samples.append(Vector3(x + arm.x * scale, y + arm.y * scale, z))
		var stroke := MeshInstance3D.new()
		stroke.mesh = _ribbon(samples, 0.0022 * scale)
		_add(mount, stroke, SPARK)


static func _cloud(mount: Node3D, head: Array[Vector3], x: float, y: float, scale: float) -> void:
	var puffs: Array[Vector2] = [Vector2(0, 0), Vector2(-0.016, -0.006), Vector2(0.018, -0.004), Vector2(0.002, 0.012)]
	for puff in puffs:
		_disc(mount, head, x + puff.x * scale, y + puff.y * scale, 0.018 * scale, 0.013 * scale, CLOUD)


static func _ribbon(samples: PackedVector3Array, half_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: PackedVector3Array = []
	var right: PackedVector3Array = []
	for i in samples.size():
		var prev: Vector3 = samples[maxi(i - 1, 0)]
		var next: Vector3 = samples[mini(i + 1, samples.size() - 1)]
		var tangent := next - prev
		if tangent.length_squared() < 0.0000001:
			tangent = Vector3.RIGHT
		tangent = tangent.normalized()
		var side := tangent.cross(Vector3.FORWARD).normalized()
		if side.length_squared() < 0.5:
			side = Vector3.UP
		left.append(samples[i] + side * half_w)
		right.append(samples[i] - side * half_w)
	if samples.size() < 2:
		return st.commit()
	for i in samples.size() - 1:
		st.add_vertex(left[i])
		st.add_vertex(right[i])
		st.add_vertex(right[i + 1])
		st.add_vertex(left[i])
		st.add_vertex(right[i + 1])
		st.add_vertex(left[i + 1])
	return st.commit()


static func _ellipse(head: Array[Vector3], center: Vector3, rx: float, ry: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	var rim := PackedVector3Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var x := center.x + cos(a) * rx
		var y := center.y + sin(a) * ry
		rim.append(Vector3(x, y, _front(head, x, y) + 0.014))
	var mid := Vector3(center.x, center.y, _front(head, center.x, center.y) + 0.016)
	for i in steps:
		var j := (i + 1) % steps
		st.add_vertex(mid)
		st.add_vertex(rim[i])
		st.add_vertex(rim[j])
	return st.commit()


static func _fan(rim: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if rim.is_empty():
		return st.commit()
	var mid := Vector3.ZERO
	for point in rim:
		mid += point
	mid /= float(rim.size())
	mid.z += 0.002
	for i in rim.size():
		var j := (i + 1) % rim.size()
		st.add_vertex(mid)
		st.add_vertex(rim[i])
		st.add_vertex(rim[j])
	return st.commit()


static func _add(mount: Node3D, mesh: MeshInstance3D, color: Color) -> void:
	if _surface != null and mesh.mesh != null:
		var layer := mount.get_child_count()
		mesh.mesh = _conform(mesh.mesh, mesh.transform, PAINT_CLEARANCE * _paint_scale + PAINT_LAYER * layer)
		mesh.transform = Transform3D.IDENTITY
	mesh.material_override = _paint(color)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(mesh)


## [param source] (placed by [param placement]) painted onto the head surface: its
## triangles are split until no edge is longer than PAINT_EDGE, and every vertex
## is moved along Z onto the skin, then [param gap] out along the facet's normal.
## A vertex past the edge of the head keeps its place.
static func _conform(source: Mesh, placement: Transform3D, gap: float) -> ArrayMesh:
	var faces := source.get_faces()
	var queue: Array[PackedVector3Array] = []
	for i in range(0, faces.size(), 3):
		queue.append(PackedVector3Array([placement * faces[i], placement * faces[i + 1], placement * faces[i + 2]]))
	var limit := PAINT_EDGE * PAINT_EDGE
	var triangles: Array[PackedVector3Array] = []
	while not queue.is_empty():
		var tri: PackedVector3Array = queue.pop_back()
		var longest := 0
		var length := 0.0
		for k in 3:
			var edge := Vector2(tri[(k + 1) % 3].x - tri[k].x, tri[(k + 1) % 3].y - tri[k].y).length_squared()
			if edge > length:
				length = edge
				longest = k
		if length <= limit or triangles.size() + queue.size() > 6000:
			triangles.append(tri)
			continue
		var a := tri[longest]
		var b := tri[(longest + 1) % 3]
		var c := tri[(longest + 2) % 3]
		var mid := (a + b) * 0.5
		queue.append(PackedVector3Array([a, mid, c]))
		queue.append(PackedVector3Array([mid, b, c]))
	var placed := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in triangles:
		for vertex in tri:
			if not placed.has(vertex):
				placed[vertex] = _on_skin(vertex, gap)
			# The skin's normal, so the paint is lit like the skin under it.
			st.set_normal(placed[vertex][1])
			st.add_vertex(placed[vertex][0])
	return st.commit()


## [position on the skin, the skin's normal there].
static func _on_skin(vertex: Vector3, gap: float) -> Array:
	var hit := _surface.intersect_ray(Vector3(vertex.x, vertex.y, vertex.z + 0.2), Vector3.FORWARD)
	if hit.is_empty():
		return [vertex, Vector3.BACK]
	var normal: Vector3 = hit["normal"]
	if normal.z < 0.0:
		normal = -normal
	normal = normal.normalized()
	return [(hit["position"] as Vector3) + normal * gap, normal]


static func _paint(color: Color) -> ShaderMaterial:
	var key := color.to_html(false)
	if _paints.has(key):
		return _paints[key] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = PAINT_SHADER
	material.set_shader_parameter(&"albedo", color)
	_paints[key] = material
	return material


static func _front(head: Array[Vector3], x: float, y: float) -> float:
	if _surface != null:
		var hit := _surface.intersect_ray(Vector3(x, y, 1.0), Vector3.FORWARD)
		if not hit.is_empty():
			return (hit["position"] as Vector3).z - SURFACE_INSET
	var best := -999.0
	var width := 0.05
	for _attempt in 3:
		for point in head:
			if absf(point.x - x) <= width and absf(point.y - y) <= width:
				best = maxf(best, point.z)
		if best > -100.0:
			return best
		width += 0.04
	return 0.12


static func _meshes(root_node: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if root_node is MeshInstance3D and (root_node as MeshInstance3D).mesh != null:
		meshes.append(root_node as MeshInstance3D)
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh != null and String(mesh.name) != "Face":
			meshes.append(mesh)
	return meshes
