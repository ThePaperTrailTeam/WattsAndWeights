class_name PartPicks
extends RefCounted
## Finds and compares parts for the programs of the computer. All functions are static.

const TABS: Dictionary[String, String] = {
	"": "All", "gpu": "Cards", "cpu": "Processors", "motherboard": "Boards", "memory": "Memory",
	"storage": "Drives", "cooler": "Coolers", "psu": "Supplies", "case": "Cases",
}
## The value that orders the parts of one type in the column of the specifications.
const RANKS: Dictionary[String, String] = {
	"gpu": "vram_gb", "cpu": "cores", "motherboard": "memory_slots", "memory": "size_gb",
	"storage": "size_gb", "cooler": "height_mm", "psu": "capacity_w", "case": "gpu_max_mm",
}


## The parts of a type that the shop has for this company: rack cases come with the office, and server
## parts come with the hall.
static func parts_of(state: GameState, type: String) -> Array[Part]:
	return state.catalog.for_hall(type) if state.has_hall() else state.catalog.of_type(type, state.has_office())


## The most important values of a part in a few words.
static func short(part: Part) -> String:
	match part.type:
		"case":
			return "%s, cards to %s mm" % [
				(part.specs["forms"] as Array)[0], UiKit.number(part.num("gpu_max_mm"), 1)]
		"motherboard":
			return "%s, %s, DDR%d, %d slots" % [part.text("socket"), part.text("form"),
				int(part.num("ddr")), int(part.num("memory_slots"))]
		"cpu":
			return "%s, %d cores, %s W" % [
				part.text("socket"), int(part.num("cores")), UiKit.number(part.watts, 1)]
		"cooler":
			return "%s mm high" % UiKit.number(part.num("height_mm"), 1)
		"memory":
			var sticks: float = maxf(part.num("sticks"), 1.0)
			return "%d x %s GB, DDR%d" % [
				int(sticks), UiKit.number(part.num("size_gb") / sticks), int(part.num("ddr"))]
		"storage":
			return "%s GB" % UiKit.count(int(part.num("size_gb")))
		"gpu":
			return "%s GB, %s W" % [UiKit.number(part.num("vram_gb")), UiKit.number(part.watts, 1)]
		"psu":
			return "%s W" % UiKit.count(int(part.num("capacity_w")))
	return PartFacts.NAMES.get(part.type, "")


## Dollars with no cents if the price has none.
static func price(value: float) -> String:
	var text: String = UiKit.money(value)
	return text.trim_suffix(".00")


## The parts in the order in which a person builds a PC, and the cheap parts first.
static func by_type(a: Part, b: Part) -> bool:
	if a.type != b.type:
		return PcBuild.SLOTS.find(a.type) < PcBuild.SLOTS.find(b.type)
	return a.price < b.price if a.price != b.price else a.id < b.id


## As `by_type`, but the parts of the first PC come before the other parts of their type.
static func by_starter(a: Part, b: Part) -> bool:
	if a.type == b.type and a.is_starter != b.is_starter:
		return a.is_starter
	return by_type(a, b)


static func by_name(a: Part, b: Part) -> bool:
	var way: int = a.name.naturalnocasecmp_to(b.name)
	return way < 0 if way != 0 else a.id < b.id


static func by_value(a: Part, b: Part) -> bool:
	if a.type != b.type:
		return PcBuild.SLOTS.find(a.type) < PcBuild.SLOTS.find(b.type)
	var first: float = a.num(RANKS.get(a.type, ""))
	var second: float = b.num(RANKS.get(b.type, ""))
	return first < second if first != second else by_type(a, b)


static func by_price(a: Part, b: Part) -> bool:
	return a.price < b.price if a.price != b.price else by_name(a, b)


## All words in small letters that the search looks at.
static func words_of(part: Part) -> String:
	return " ".join([part.name, part.maker, PartFacts.NAMES[part.type],
		PartFacts.PLURALS[part.type], short(part)]).to_lower()


## True if the text has each word of the search.
static func has_words(text: String, search: PackedStringArray) -> bool:
	for word: String in search:
		if not text.contains(word):
			return false
	return true


## The day and the hour on which a part arrives that the player buys now.
static func arrival(hour: int) -> String:
	return "%s, %02d:00" % [
		"today" if hour % 24 < GameState.DELIVERY_HOUR else "tomorrow", GameState.DELIVERY_HOUR]


static func copy_of(build: PcBuild) -> PcBuild:
	var copy: PcBuild = PcBuild.new()
	for part: Part in build.all_parts():
		copy.place(part)
	return copy


## Why each of these parts does not fit the PC, by the id of the part. A part that fits is
## not in the result. The rules are the ones of `PcBuild.place`.
static func misfits(build: PcBuild, parts: Array[Part]) -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	var tries: Dictionary[String, PcBuild] = {}
	for part: Part in parts:
		if not tries.has(part.type):
			tries[part.type] = copy_of(build)
		var place: PcBuild = tries[part.type]
		var issue: BuildIssue = place.place(part)
		if issue != null:
			found[part.id] = issue.message
		elif place.is_many(part.type):
			place.remove(part.type, place.parts_in(part.type).size() - 1)
	return found
