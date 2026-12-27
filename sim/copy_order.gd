class_name CopyOrder
extends RefCounted
## Copies of a server plan that are on their way. The player paid for them, and each one has its own
## place in the hall. The order has its own list of parts, so a plan can go before the delivery.

## The name of the plan on the day of the order.
var plan_name: String = ""
var part_ids: Array[String] = []
## The rack and the slot of each copy, both from 1.
var places: Array[Vector2i] = []
## The number of the first copy. The others count on from it.
var first_number: int = 1
var hour: int = 0
## The money for all copies.
var paid: float = 0.0


func name_of(index: int) -> String:
	return "%s %d" % [plan_name, first_number + index]


func to_dict() -> Dictionary:
	return {
		"name": plan_name, "parts": part_ids.duplicate(), "first_number": first_number, "hour": hour, "paid": paid,
		"places": places.map(func(place: Vector2i) -> Array: return [place.x, place.y]),
	}


## Null if a value is absent or has the wrong type. The rest of the save stays good.
static func from_dict(d: Dictionary) -> CopyOrder:
	var read: GameState.Reader = GameState.Reader.new()
	var order: CopyOrder = CopyOrder.new()
	order.plan_name = ServerPlan.clean(read.text(d, "name"))
	order.part_ids = read.texts(d, "parts")
	order.first_number = read.integer(d, "first_number", 1, GameState.MAX_COUNT)
	order.hour = read.integer(d, "hour", 1, GameState.MAX_COUNT)
	order.paid = read.number(d, "paid", 0.0, GameState.MAX_MONEY)
	var list: Variant = d.get("places")
	for entry: Variant in (list as Array if list is Array else []):
		if not entry is Array or (entry as Array).size() != 2:
			return null
		var pair: Array[int] = read.integers({"pair": entry}, "pair", 1, GameState.MAX_COUNT)
		order.places.append(Vector2i(pair[0], pair[1]))
	return order if read.ok and not order.plan_name.is_empty() and not order.places.is_empty() else null
