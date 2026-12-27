class_name ShopRules
extends RefCounted
## The orders of parts, and the delivery on the next morning.
## Its event is `delivery`: `count` of all parts of this morning, and `names` as one text.

## A delivery with more types of parts than this does not name each one.
const MAX_DELIVERY_NAMES: int = 3


## Why the player cannot buy this part now, or an empty text.
static func buy_problem(state: GameState, part_id: String) -> String:
	var part: Part = state.catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if part.is_used():
		return "The shop sells only new parts."
	if not part.is_on_sale(state.iso_date()):
		return "%s goes on sale on %s." % [part.name, GameState._long_date(part.launch)]
	if part.is_server() and not state.has_hall():
		return "%s is a part for a server, and you have no hall." % part.name
	if part.is_rack() and not state.has_office():
		return "%s goes in a rack, and you have no rack." % part.name
	var rule: String = state.rules().part_problem(part)
	if not rule.is_empty():
		return rule
	if part.price > state.cash:
		return state._price_text(part.name, part.price)
	return ""


## The part arrives on the next morning. The money leaves now.
static func buy(state: GameState, part_id: String) -> String:
	var problem: String = buy_problem(state, part_id)
	if not problem.is_empty():
		return problem
	_order(state, part_id)
	return state._done()


static func _order(state: GameState, part_id: String) -> void:
	state._pay("parts", -state.catalog.find(part_id).price)
	state.orders.append({"part_id": part_id, "hour": _next_morning(state)})


## Why the player cannot buy these parts together, or an empty text.
static func buy_all_problem(state: GameState, part_ids: Array[String]) -> String:
	if part_ids.is_empty():
		return "There is no part to buy."
	var sum: float = 0.0
	for id: String in part_ids:
		var problem: String = buy_problem(state, id)
		if not problem.is_empty():
			return problem
		sum += state.catalog.find(id).price
	if sum > state.cash:
		return "The parts cost %s together. You need %s more." % [
			Money.text(sum), Money.missing(sum, state.cash)]
	return ""


## Buys all of these parts, or none of them. An id can be there more than one time.
static func buy_all(state: GameState, part_ids: Array[String]) -> String:
	var problem: String = buy_all_problem(state, part_ids)
	if not problem.is_empty():
		return problem
	var arrival: int = _next_morning(state)
	for id: String in part_ids:
		state._pay("parts", -state.catalog.find(id).price)
		state.orders.append({"part_id": id, "hour": arrival})
	return state._done()


## The hour in which the next parts arrive, or -1 if nothing is on the way.
static func next_delivery_hour(state: GameState) -> int:
	return -1 if state.orders.is_empty() else int(state.orders[0]["hour"])


## The number of parts with this id that are on the way.
static func ordered_count(state: GameState, part_id: String) -> int:
	var count: int = 0
	for order: Dictionary in state.orders:
		if order["part_id"] == part_id:
			count += 1
	return count


static func sell_part(state: GameState, part_id: String) -> String:
	var part: Part = state.catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if not state.inventory.has(part_id):
		if ordered_count(state, part_id) > 0:
			return _way_text(state, part)
		return "You do not own a free %s." % part.name
	state.inventory.erase(part_id)
	state._pay("sales", state.used().value(state, part))
	state.used().forget(part_id)
	return state._done()


static func _price_problem(state: GameState, name: String, price: float) -> String:
	return state._price_text(name, price) if price > state.cash else ""


## All orders have the same hour, because each one is for the next morning.
static func _take_delivery(state: GameState) -> void:
	if state.orders.is_empty() or state.hour < next_delivery_hour(state):
		return
	var counts: Dictionary[String, int] = {}
	for order: Dictionary in state.orders:
		var part_id: String = order["part_id"]
		state.inventory.append(part_id)
		counts[part_id] = counts.get(part_id, 0) + 1
	state._events.append({
		"type": "delivery", "count": state.orders.size(), "names": _delivery_names(state, counts),
	})
	state.orders.clear()


## A text such as "2 x GTX 1060, Ryzen 5 3600". The names are in the order of the purchases.
static func _delivery_names(state: GameState, counts: Dictionary[String, int]) -> String:
	var names: PackedStringArray = PackedStringArray()
	var rest: int = 0
	for part_id: String in counts:
		var count: int = counts[part_id]
		if names.size() == MAX_DELIVERY_NAMES:
			rest += count
			continue
		var name: String = state.catalog.find(part_id).name
		names.append(name if count == 1 else "%d x %s" % [count, name])
	return ", ".join(names) + ("" if rest == 0 else ", and %d more" % rest)


## The first 08:00 after this hour.
static func _next_morning(state: GameState) -> int:
	var today: int = state.hour - state.hour % 24 + GameState.DELIVERY_HOUR
	return today if state.hour < today else today + 24


## Why the player cannot use a part that is in delivery.
static func _way_text(state: GameState, part: Part) -> String:
	return "%s is on its way. It arrives at %02d:00 on %s." % [
		part.name, GameState.DELIVERY_HOUR, GameState._long_date(GameState._iso_date(next_delivery_hour(state)))]
