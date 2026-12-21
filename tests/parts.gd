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
