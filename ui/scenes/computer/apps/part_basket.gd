class_name PartBasket
extends RefCounted
## The parts that a PC still needs. `plan` finds the cheapest parts that fit the PC and each
## other. A part that the player owns, or that is on the way, costs nothing here.

enum Source { FREE, ON_THE_WAY, BUY, NONE }

## The search compares not more than this many sets of parts.
const MAX_STEPS: int = 6000
## A type with no part that fits costs this much, so each other set is better.
const NOTHING: float = 1e9
## A choice of an early type limits the later types.
const ORDER: Array[String] = [
	"motherboard", "cpu", "case", "cooler", "memory", "storage", "gpu", "psu",
]


class Line:
	var type: String
	## Null if the shop has no part that fits.
	var part: Part
	var source: Source = Source.NONE
	## False after the player removed the line.
	var is_wanted: bool = true


var lines: Array[Line] = []

var _state: GameState
var _draft: PcBuild
## The number of free parts with an id that are on the blueprint.
var _on_bench: Callable
var _best: float = INF
var _best_parts: Array[Part] = []
var _steps: int = 0
## The money for each part during one search.
var _costs: Dictionary[String, float] = {}


func _init(state: GameState, draft: PcBuild, on_bench: Callable) -> void:
	_state = state
	_draft = draft
	_on_bench = on_bench


## Makes a line for each type that the PC does not have.
func plan() -> void:
	lines.clear()
	_costs.clear()
	var types: Array[String] = []
	for type: String in ORDER:
		if _draft.parts_in(type).is_empty():
			types.append(type)
	var choices: Array[Array] = []
	var lowest: Array[float] = []
	for type: String in types:
		var list: Array[Part] = candidates(type)
		choices.append(list)
		lowest.append(cost(list[0]) if not list.is_empty() else NOTHING)
	for list: Array[Part] in choices:
		for part: Part in list:
			_costs[part.id] = cost(part)
	_best = INF
	_steps = 0
	var empty: Array[Part] = []
	_search(types, choices, lowest, PartPicks.copy_of(_draft), empty, 0.0)
	for index: int in types.size():
		var line: Line = Line.new()
		line.type = types[index]
		line.part = _best_parts[index]
		lines.append(line)
	lines.sort_custom(func(a: Line, b: Line) -> bool:
		return PcBuild.SLOTS.find(a.type) < PcBuild.SLOTS.find(b.type))
	refresh()


## Looks again where each part comes from: a part can arrive or go while the basket is open.
func refresh() -> void:
	for line: Line in lines:
		line.source = source_of(line.part)


func source_of(part: Part) -> Source:
	if part == null:
		return Source.NONE
	if _state.inventory.count(part.id) > int(_on_bench.call(part.id)):
		return Source.FREE
	return Source.ON_THE_WAY if _state.ordered_count(part.id) > 0 else Source.BUY


## The money that this part costs now.
func cost(part: Part) -> float:
	return part.price if source_of(part) == Source.BUY else 0.0


## The parts of a type that the player owns or can order, the cheap ones first. The cash has no
## effect.
func candidates(type: String) -> Array[Part]:
	var found: Array[Part] = []
	for part: Part in _state.catalog.of_type(type):
		if source_of(part) != Source.BUY or not _is_late(part):
			found.append(part)
	found.sort_custom(func(a: Part, b: Part) -> bool:
		var first: float = cost(a)
		var second: float = cost(b)
		return first < second if first != second else PartPicks.by_price(a, b))
	return found


## The parts that can take the place of a line: they fit the PC and all other lines.
func choices_for(line: Line) -> Array[Part]:
	var build: PcBuild = _build_without(line)
	var all: Array[Part] = candidates(line.type)
	var bad: Dictionary[String, String] = PartPicks.misfits(build, all)
	return all.filter(func(part: Part) -> bool: return not bad.has(part.id))


## The ids of the parts that the player must buy.
func ids_to_buy() -> Array[String]:
	var ids: Array[String] = []
	for line: Line in lines:
		if line.is_wanted and line.source == Source.BUY:
			ids.append(line.part.id)
	return ids


func sum() -> float:
	var total: float = 0.0
	for line: Line in lines:
		if line.is_wanted and line.source == Source.BUY:
			total += line.part.price
	return total


## The PC with all lines that the player wants.
func full_build() -> PcBuild:
	return _build_without(null)


## The first thing that is wrong with the full PC, or an empty text.
func warning() -> String:
	var build: PcBuild = full_build()
	for part: Part in build.parts_in("psu"):
		if build.load_watts() > part.num("capacity_w"):
			return "%s gives %d W, but the PC needs %d W at work." % [
				part.name, floori(part.num("capacity_w")), ceili(build.load_watts())]
	for line: Line in lines:
		if line.source == Source.NONE:
			return "The shop has no %s that fits." % PartFacts.NAMES[line.type].to_lower()
		if not line.is_wanted and PcBuild.REQUIRED.has(line.type):
			return "With no %s, the PC does not start." % PartFacts.NAMES[line.type].to_lower()
	return ""


func _is_late(part: Part) -> bool:
	return part.launch > Time.get_date_string_from_unix_time(
			GameState.START_UNIX + _state.hour * 3600)


func _build_without(skipped: Line) -> PcBuild:
	var build: PcBuild = PartPicks.copy_of(_draft)
	for line: Line in lines:
		if line != skipped and line.is_wanted and line.part != null:
			build.place(line.part)
	return build


## False if the PC has a power supply that is too weak for its parts.
func _has_power(build: PcBuild) -> bool:
	for supply: Part in build.parts_in("psu"):
		if build.load_watts() > supply.num("capacity_w"):
			return false
	return true


## Tries each part for the next type. The lists start with the cheapest part, so a branch ends
## when it cannot cost less than the best set.
func _search(types: Array[String], choices: Array[Array], lowest: Array[float], build: PcBuild,
		chosen: Array[Part], spent: float) -> void:
	var at: int = chosen.size()
	if at == types.size():
		if spent < _best:
			_best = spent
			_best_parts = chosen.duplicate()
		return
	var rest: float = 0.0
	for index: int in range(at + 1, types.size()):
		rest += lowest[index]
	var type: String = types[at]
	for part: Part in choices[at]:
		_steps += 1
		var total: float = spent + _costs[part.id]
		if total + rest >= _best or _steps > MAX_STEPS * 5 and _best < INF \
				or _steps > MAX_STEPS and _best < NOTHING:
			return
		if build.place(part) != null:
			continue
		if _has_power(build):
			chosen.append(part)
			_search(types, choices, lowest, build, chosen, total)
			chosen.pop_back()
		build.remove(type, 0)
	if spent + NOTHING + rest < _best:
		chosen.append(null)
		_search(types, choices, lowest, build, chosen, spent + NOTHING)
		chosen.pop_back()
