class_name PcSearch
extends RefCounted
## The PCs and the changes of a PC that make sense on one day. It takes the cheapest parts that fit
## each card, because the simulation reads only the card, the watts, and the price of a PC.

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
			var ids: Array[String] = pc_with(card, count)
			if not ids.is_empty():
				pcs.append(ids)


## The cheapest PC with this many of one card, or an empty list.
func pc_with(card: Part, count: int) -> Array[String]:
	var same: Array[Part] = []
	for i: int in count:
		same.append(card)
	return GaragePlayer.pc_with(same, shop)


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
	var now: Array[Part] = old.parts_in("gpu")
	if now.size() == count and now.all(func(part: Part) -> bool: return part.id == card.id):
		return []
	var build: PcBuild = PcBuild.new()
	for part: Part in old.all_parts():
		if part.type != "gpu":
			build.place(part)
	for i: int in count:
		if build.place(card) != null:
			return []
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
