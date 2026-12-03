extends Node
## Throwaway stand-in for the economy (#115), the catalog (#146) and the inventory, used
## only by the shop playground and its test. Every number here is test data.
## PROVISIONAL (R2/R5: #115 and #146 replace this stub).

signal changed()

const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
const RESALE_RATIO := 0.5  # PROVISIONAL (R5: OQ-06)

## Field names of ShopItemData (#146).
const CATALOG: Dictionary[StringName, Array] = {
	&"d2": [
		{"id": &"papas", "display_name": "Papas", "price": 15, "min_stage": &"freelancer", "resellable": false, "description": "Paquete de papas fritas."},
		{"id": &"speedmin", "display_name": "Speedmin", "price": 40, "min_stage": &"freelancer", "resellable": false, "description": "Bebida enlatada de marca ficticia."},
		{"id": &"human", "display_name": "Human", "price": 60, "min_stage": &"freelancer", "resellable": false, "description": "Comida empacada en presentación ejecutiva."},
	],
	&"ntronix": [
		{"id": &"silla", "display_name": "Silla", "price": 40, "min_stage": &"freelancer", "resellable": true, "description": "Silla para un puesto de trabajo."},
		{"id": &"escritorio", "display_name": "Escritorio", "price": 120, "min_stage": &"freelancer", "resellable": true, "description": "Escritorio para un puesto de trabajo."},
		{"id": &"portatil", "display_name": "Portátil básico", "price": 300, "min_stage": &"freelancer", "resellable": true, "description": "Equipo para una estación."},
		{"id": &"celular", "display_name": "Celular", "price": 500, "level": 2, "min_stage": &"freelancer", "resellable": true, "description": "Teléfono del catálogo."},
		{"id": &"vaper", "display_name": "Vaper", "price": 150, "level": 1, "min_stage": &"freelancer", "resellable": true, "description": "Artículo de ficción."},
		{"id": &"wastestation", "display_name": "WasteStation", "price": 1200, "min_stage": &"freelancer", "resellable": true, "description": "Consola ficticia con un control incluido."},
		{"id": &"mesa", "display_name": "Mesa de reuniones", "price": 300, "min_stage": &"startup", "resellable": true, "description": "Mesa amplia para reuniones diarias."},
		{"id": &"torre", "display_name": "Torre de alto rendimiento", "price": 9000, "min_stage": &"enterprise", "resellable": true, "description": "El mejor equipo del catálogo."},
	],
}

var balance: int = 200
var stage: StringName = &"freelancer"
var _assets: Array[Dictionary] = [
	{"asset_id": &"asset_200", "display_name": "Lámpara", "bought_for": 200, "description": "Comprada por 200 lucas."},
]
var _bought: int = 0


func set_balance(value: int) -> void:
	balance = value
	changed.emit()


func set_stage(value: StringName) -> void:
	stage = value
	changed.emit()


func get_products(shop_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in CATALOG[shop_id]:
		var entry: Dictionary = item.duplicate()
		entry["locked"] = STAGES.find(entry["min_stage"]) > STAGES.find(stage)
		entry["affordable"] = balance >= entry["price"]  # what R2 would compute (ECO-006)
		result.append(entry)
	return result


## One product as R1 would hand it to the label; empty when unknown.
func get_product(shop_id: StringName, item_id: StringName) -> Dictionary:
	for entry in get_products(shop_id):
		if entry["id"] == item_id:
			return entry
	return {}


func get_assets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for asset in _assets:
		var entry: Dictionary = asset.duplicate()
		entry["resale_price"] = int(asset["bought_for"] * RESALE_RATIO)
		result.append(entry)
	return result


## Empty reason = accepted.
func try_purchase(shop_id: StringName, item_id: StringName) -> StringName:
	for item in get_products(shop_id):
		if item["id"] != item_id:
			continue
		if item["locked"]:
			return &"stage_locked"
		if balance < item["price"]:
			return &"insufficient_balance"
		balance -= item["price"]
		if item["resellable"]:
			_bought += 1
			_assets.append({"asset_id": StringName("%s_%d" % [item_id, _bought]), "display_name": item["display_name"], "bought_for": item["price"], "description": item["description"]})
		changed.emit()
		return &""
	return &"unknown_item"


## Empty reason = accepted.
func try_sale(asset_id: StringName) -> StringName:
	for asset in get_assets():
		if asset["asset_id"] == asset_id:
			balance += asset["resale_price"]
			_assets = _assets.filter(func(a: Dictionary) -> bool: return a["asset_id"] != asset_id)
			changed.emit()
			return &""
	return &"unknown_asset"
