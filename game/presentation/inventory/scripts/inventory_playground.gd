extends Control
## Inventory playground: this script plays R1's inventory owner. It sends the items of the
## in-game list (Celular, WasteStation, Vaper nivel 1 and 2, Portátil básico, Papas,
## Speedmin) with the stand-in models of R3 (game/presentation/_models/) and answers the
## intents the way the contract describes: assigning sets the hotbar, placing marks the
## item as out in the world, storing brings it back, closing hides the screen (I reopens).
## A model that is missing gets a primitive mesh. In the game R1 injects the real models.

const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const MODELS_DIR: String = "res://game/presentation/_models/"
const NONE: StringName = &""

## id, name, description, count, placeable, model path (relative to MODELS_DIR), icon.
const ITEMS: Array = [
	[&"phone", "Celular", "Tu celular: Crews, LinkedOut, ScrollTok y Stopify.", 1, false, "products/phone_tier1.glb", HudIcon.Kind.PHONE],
	[&"waste_station", "WasteStation", "Consola de ocio. Colócala en tu casa para jugar sus cinco cartuchos.", 1, true, "products/waste_station.glb", -1],
	[&"vaper_1", "Vaper nivel 1", "Un vaper básico. Sube la dopamina un rato.", 1, false, "products/vape_tier1.glb", HudIcon.Kind.VAPER],
	[&"vaper_2", "Vaper nivel 2", "Más sabores, más nubes, más dopamina.", 1, false, "", HudIcon.Kind.VAPER],
	[&"laptop_basic", "Portátil básico", "Portátil de entrada. Colócalo en un escritorio para vibecodear.", 1, true, "products/laptop.glb", -1],
	[&"papas", "Papas", "Bolsa de papas. Un bocado rápido.", 4, false, "products/potato_chips.glb", HudIcon.Kind.PAPAS],
	[&"speedmin", "Speedmin", "Lata energética. Aguanta el sueño un rato más.", 4, false, "products/speedmin.glb", HudIcon.Kind.SPEEDMIN],
]

var hotbar: Array[StringName] = [&"phone", &"vaper_1", &"papas", &"speedmin", NONE]
var placed: Dictionary = {}

@onready var _inventory: Control = $Inventory
@onready var _status: Label = $Status


func _ready() -> void:
	_inventory.hotbar_assign_requested.connect(_on_assign)
	_inventory.place_requested.connect(func(item_id: StringName) -> void:
		placed[item_id] = true
		_say("Colocar en el mundo: %s" % item_id)
		_send_items())
	_inventory.store_requested.connect(func(item_id: StringName) -> void:
		placed.erase(item_id)
		_say("Guardar en inventario: %s" % item_id)
		_send_items())
	_inventory.close_requested.connect(func() -> void:
		_inventory.visible = false
		_say("Cerrado. Pulsa Tab para abrir."))
	_send_items()
	_inventory.set_hotbar(hotbar)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_TAB and not _inventory.visible:
		_inventory.visible = true
		_say("Inventario abierto")
		get_viewport().set_input_as_handled()


func _on_assign(slot: int, item_id: StringName) -> void:
	# The owner keeps each item on one slot only.
	for i in hotbar.size():
		if hotbar[i] == item_id:
			hotbar[i] = NONE
	hotbar[slot] = item_id
	_inventory.set_hotbar(hotbar)
	_say("Acceso rápido %d: %s" % [slot + 1, item_id if item_id != NONE else "vacío"])


func _send_items() -> void:
	var items: Array[Dictionary] = []
	for row: Array in ITEMS:
		items.append({
			"id": row[0],
			"display_name": row[1],
			"description": row[2],
			"count": row[3] - (1 if placed.has(row[0]) else 0),
			"placeable": row[4],
			"placed": placed.has(row[0]),
			"model": _model(row[5], row[0]),
			"icon_kind": row[6],
		})
	_inventory.set_items(items)


func _model(relative: String, item_id: StringName) -> Resource:
	if relative != "" and ResourceLoader.exists(MODELS_DIR + relative):
		return load(MODELS_DIR + relative)
	return _primitive(item_id)


## Primitive stand-in for an item without a model (PROVISIONAL, playground only).
func _primitive(item_id: StringName) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.1
	mesh.bottom_radius = 0.12
	mesh.height = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.64, 0.35, 0.97) if item_id == &"vaper_2" else Color(0.7, 0.7, 0.75)
	mesh.material = material
	return mesh


func _say(text: String) -> void:
	_status.text = text
