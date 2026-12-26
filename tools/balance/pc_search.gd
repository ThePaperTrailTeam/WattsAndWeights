class_name PcSearch
extends RefCounted
## The PCs and the changes of a PC that make sense on one day. It takes the cheapest parts that fit
## each card. More cores, more memory, and larger drives come only when they give something.

const MOST_CARDS: int = 3

## The parts that are on sale.
var shop: Catalog
## The cards that no other card beats, as `is_beaten` says.
var cards: Array[Part] = []
## The ids of the parts of each good PC.
var pcs: Array[Array] = []

## The searches of before. The shop is the same for each game, so a process does each search once.
static var _known: Dictionary[String, PcSearch] = {}
static var _known_parts: Catalog = null


## The search for the shop of this day.
static func on(date: String, parts: Catalog) -> PcSearch:
	if parts != _known_parts:
		_known.clear()
		_known_parts = parts
	var newest: String = ""
	for type: String in PcBuild.SLOTS:
		for part: Part in parts.of_type(type):
			if part.is_on_sale(date) and part.launch > newest:
				newest = part.launch
	if not _known.has(newest):
		var search: PcSearch = PcSearch.new()
		search._read(GaragePlayer.on_sale(parts, date))
		_known[newest] = search
	return _known[newest]


func _read(on_sale: Catalog) -> void:
	shop = on_sale
	var all: Array[Part] = shop.of_type("gpu")
	for card: Part in all:
		if not all.any(func(other: Part) -> bool: return is_beaten(card, other)):
			cards.append(card)
	for card: Part in cards:
		for count: int in range(1, MOST_CARDS + 1):
			pcs.append_array(pcs_with(card, count))


## The cheapest PC with this many of one card, and then each PC with a faster processor, until the
## processor feeds all cards. The list is empty if no PC takes the cards.
func pcs_with(card: Part, count: int) -> Array[Array]:
	var same: Array[Part] = []
	for i: int in count:
		same.append(card)
	var found: Array[Array] = []
	var cores: int = 0
	while true:
		var ids: Array[String] = GaragePlayer.pc_with(same, shop, cores)
		if ids.is_empty():
			break
		found.append(ids)
		var build: PcBuild = GaragePlayer.build_of(ids, shop)
		if _is_fed(build):
			break
		cores = _cores(build) + 1
	return found


## True if the other card costs no more, needs no more watts, and is not worse in any value that
## the simulation reads. Of two equal cards, the first one stays.
static func is_beaten(card: Part, other: Part) -> bool:
	if card == other:
		return false
	var mine: Array[float] = _values(card)
	var others: Array[float] = _values(other)
	for i: int in mine.size():
		if others[i] < mine[i]:
			return false
	return others != mine or other.id < card.id


## Each value is better if it is higher.
static func _values(card: Part) -> Array[float]:
	return [
		card.num("tflops") * card.num("efficiency"), card.num("bandwidth_gbs"), card.num("vram_gb"),
		-card.price, -card.watts,
	]


## The same PC with these cards, and with the cheapest supply that holds them if its own supply is
## too small. An empty list if they do not fit, or if the PC has them now.
func with_cards(old: PcBuild, card: Part, count: int) -> Array[String]:
	if has_cards(old, card, count):
		return []
	var build: PcBuild = PcBuild.new()
	for part: Part in old.all_parts():
		if part.type != "gpu":
			build.place(part)
	for i: int in count:
		if build.place(card) != null:
			return []
	return _with_supply(build)


## The changes of a PC to this many of one card. The first one keeps the processor if it can, and
## each next one has a faster processor. With the cards of now, only the processor changes.
func changes(old: PcBuild, card: Part, count: int) -> Array[Array]:
	var found: Array[Array] = []
	var build: PcBuild = old
	var ids: Array[String] = with_cards(old, card, count)
	if not ids.is_empty():
		found.append(ids)
		build = _build_with(old, ids)
	elif not has_cards(old, card, count):
		return found
	found.append_array(faster(build))
	return found


## The same PC with each faster processor that fits, until it feeds all cards.
func faster(old: PcBuild) -> Array[Array]:
	var found: Array[Array] = []
	var build: PcBuild = old
	while not _is_fed(build):
		var ids: Array[String] = with_cores(build, _cores(build) + 1)
		if ids.is_empty():
			break
		found.append(ids)
		build = _build_with(build, ids)
	return found


static func has_cards(build: PcBuild, card: Part, count: int) -> bool:
	var now: Array[Part] = build.parts_in("gpu")
	return now.size() == count and now.all(func(part: Part) -> bool: return part.id == card.id)


## The same PC with the cheapest processor that has this many cores, or an empty list.
func with_cores(old: PcBuild, cores: int) -> Array[String]:
	var cooler: Array = old.parts_in("cooler")[0].specs["sockets"]
	var socket: String = old.parts_in("motherboard")[0].text("socket")
	var cpu: Part = GaragePlayer.cheapest(shop, "cpu", func(part: Part) -> bool:
		return part.num("cores") >= cores and part.text("socket") == socket and cooler.has(socket))
	if cpu == null:
		return []
	var build: PcBuild = copy_of(old)
	if build.place(cpu) != null:
		return []
	return _with_supply(build)


## The same PC with this many gigabytes of `memory` or `storage`. The new parts come next to the old
## ones, or in their place, and the way with the lowest cost wins. The player gets `share` of the
## price of an old part back. It is empty if no way fits.
func with_size(old: PcBuild, type: String, size_gb: float, share: float) -> Array[String]:
	var best: PcBuild = null
	var best_cost: float = INF
	for keeps: bool in [true, false]:
		var start: PcBuild = copy_of(old)
		var back: float = 0.0
		while not keeps and not start.parts_in(type).is_empty():
			back += start.remove(type, 0).price * share
		for part: Part in shop.of_type(type):
			var build: PcBuild = copy_of(start)
			var cost: float = -back
			while size_of(build, type) < size_gb and cost < best_cost and build.place(part) == null:
				cost += part.price
			if size_of(build, type) >= size_gb and cost < best_cost:
				best = build
				best_cost = cost
	if best == null:
		return []
	return _with_supply(best)


## The gigabytes of all parts of the type.
static func size_of(build: PcBuild, type: String) -> float:
	var sum: float = 0.0
	for part: Part in build.parts_in(type):
		sum += part.num("size_gb")
	return sum


static func copy_of(old: PcBuild) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for part: Part in old.all_parts():
		build.place(part)
	return build


static func _cores(build: PcBuild) -> int:
	return roundi(build.parts_in("cpu")[0].num("cores"))


## True if a faster processor gives nothing.
static func _is_fed(build: PcBuild) -> bool:
	var speed: float = 0.0
	for card: Part in build.parts_in("gpu"):
		speed += card.num("tflops") * card.num("efficiency")
	return _cores(build) >= ModelMath.cores_for(speed)


## The build of ids that come from the shop of today or from the old PC.
func _build_with(old: PcBuild, ids: Array[String]) -> PcBuild:
	var known: Dictionary[String, Part] = {}
	for part: Part in old.all_parts():
		known[part.id] = part
	var build: PcBuild = PcBuild.new()
	for id: String in ids:
		build.place(known[id] if known.has(id) else shop.find(id))
	return build


## The ids of the build, with the cheapest supply that holds it if its own supply is too small.
func _with_supply(build: PcBuild) -> Array[String]:
	if build.load_watts() > build.parts_in("psu")[0].num("capacity_w"):
		var supply: Part = GaragePlayer.cheapest(shop, "psu", func(part: Part) -> bool:
			return part.num("capacity_w") >= build.load_watts())
		if supply == null:
			return []
		build.place(supply)
	return ids_of(build)


static func ids_of(build: PcBuild) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	return ids


## The ids that are in `ids` and not in `others`. Two equal ids are two parts.
static func without(ids: Array[String], others: Array[String]) -> Array[String]:
	var left: Array[String] = ids.duplicate()
	for id: String in others:
		left.erase(id)
	return left


static func price_of(ids: Array[String], parts: Catalog) -> float:
	var sum: float = 0.0
	for id: String in ids:
		sum += parts.find(id).price
	return sum
