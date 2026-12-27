class_name TestParts
extends RefCounted
## Builds parts for tests. Each default part fits each other default part.

const FIELDS: Array[String] = [
	"id", "type", "name", "maker", "launch", "source", "price", "watts",
]


## Keys in `changes` replace a field or a spec of the default part.
static func make(type: String, changes: Dictionary = {}) -> Part:
	var d: Dictionary = {
		"id": type, "type": type, "name": "Test " + type, "maker": "Maker",
		"launch": "2020-01-31", "source": "https://example.com", "price": 100,
		"watts": _watts(type), "specs": _specs(type),
	}
	for key: String in changes:
		if FIELDS.has(key):
			d[key] = changes[key]
		else:
			d["specs"][key] = changes[key]
	return Part.from_dict(d)


## A case for a rack. It fits each other default part.
static func rack_case(id: String = "case_rack") -> Part:
	return make("case", {
		"id": id, "kind": "rack", "rack_units": 4, "depth_mm": 470, "card_slots": 7,
		"drive_places": 4, "front_fans": 2, "front_bays": 0})


## A case for a server, with places for two supplies. It fits each other default part.
static func server_case(changes: Dictionary = {}) -> Part:
	var values: Dictionary = {
		"id": "case_server", "kind": "server", "rack_units": 4, "depth_mm": 700, "card_slots": 8,
		"drive_places": 2, "front_fans": 3, "front_bays": 0, "supply_places": 2}
	return make("case", values.merged(changes, true))


## The ids of one default part of each type, for a PC of this place.
static func ids(site_id: String = Site.GARAGE) -> Array[String]:
	var made: Array[String] = PcBuild.SLOTS.duplicate()
	if site_id != Site.GARAGE:
		made[made.find("case")] = "case_rack"
	return made


static func _watts(type: String) -> int:
	match type:
		"cpu":
			return 65
		"gpu":
			return 120
		"cooler", "memory", "storage", "motherboard":
			return 10
	return 0


## A new dictionary for each call, so a caller can change it.
static func _specs(type: String) -> Dictionary:
	match type:
		"case":
			return {"forms": ["ATX", "mATX"], "gpu_max_mm": 350, "cooler_max_mm": 165}
		"motherboard":
			return {
				"socket": "AM4", "ddr": 4, "form": "ATX", "pcie_slots": 2, "memory_slots": 4,
			}
		"cpu":
			return {"socket": "AM4", "cores": 6}
		"cooler":
			return {"sockets": ["AM4"], "height_mm": 155}
		"memory":
			return {"ddr": 4, "size_gb": 16, "sticks": 2}
		"storage":
			return {"size_gb": 500}
		"gpu":
			return {
				"vram_gb": 6, "tflops": 4.4, "bandwidth_gbs": 192, "length_mm": 250,
				"slots": 2, "efficiency": 0.3, "fans": 1,
			}
		"psu":
			return {"capacity_w": 450}
	return {}


## Stops the events of the world, for a test that needs a company with no surprise.
static func no_events(state: GameState) -> GameState:
	if state.events() != null:
		state.events().book = EventBook.new()
	return state
