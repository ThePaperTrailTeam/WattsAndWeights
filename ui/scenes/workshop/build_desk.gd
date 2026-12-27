class_name BuildDesk
extends RefCounted
## The PC on the workbench and the part in the hand of the player, with the rules for a place.
## It has no picture. The PC is a new one, one from the rack, or the one of a customer.
##
## The desk owns no part. A part on the desk stays in the inventory of the state, and a PC
## from the rack stays in the rack, until `finish`. So a save, a trip, or an exit in the
## middle loses nothing and doubles nothing. While the PC of a customer is on the desk, the PC
## of the player waits beside it, and its parts are not free.

## The numbers of the parts on the drawing: the first type is number 1. A person builds a PC
## in this order.
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "psu", "memory", "storage", "gpu",
]
const STEPS: Dictionary[String, String] = {
	"case": "Start with the case. All other parts go into it.",
	"motherboard": "Put the motherboard into the case.",
	"cpu": "Put the processor into its socket on the motherboard.",
	"cooler": "Put the cooler on the processor.",
	"psu": "Put the power supply into the lower part of the case.",
	"memory": "Put the memory into its slots on the motherboard.",
	"storage": "Put a drive into the case.",
	"gpu": "Add a graphics card, so that the PC can train models.",
}
const ON_BOARD: Array[String] = ["cpu", "cooler", "memory", "gpu"]

var build: PcBuild = PcBuild.new()
## The place of the company where the workbench stands.
var site_id: String = Site.GARAGE
## The part that the player moves now, or null.
var hand: Part
## The PC from the rack that is on the desk, or 0 for a new PC.
var machine_id: int = 0
## The id of the PC that `finish` moved last.
var finished_id: int = 0
## True while the PC of the customer is on the desk.
var is_repair: bool = false

## The ids of the dead parts that the bench found. They are not a help for the player, so the
## list and the plan do not count them.
var known_dead: Array[String] = []

var _state: GameState
## The PC of the player that waits during a repair, and its id in the rack or 0.
var _aside: PcBuild
var _aside_id: int = 0
## The numbers of the memory slots of each kit, in the order of `build.parts_in("memory")`.
var _kit_places: Array[PackedInt32Array] = []


func bind(state: GameState) -> void:
	_state = state
	is_repair = false
	_aside = null
	_aside_id = 0
	clear()


# ---------------------------------------------------------------- the numbers of parts

## The parts with this id that are in the build or in the hand.
func on_desk(part_id: String) -> int:
	var count: int = 1 if hand != null and hand.id == part_id else 0
	for part: Part in build.all_parts():
		if part.id == part_id:
			count += 1
	return count


## The parts with this id that the player can still take.
func free_count(part_id: String) -> int:
	return _state.inventory.count(part_id) + _in_machine(part_id) - on_desk(part_id) \
			- _in_aside(part_id)


## The parts with this id on the desk that are in the inventory of the state, for the shop.
func from_inventory(part_id: String) -> int:
	if _state == null:
		return 0
	return clampi(maxi(on_desk(part_id) - _in_machine(part_id), 0) + _in_aside(part_id), 0, _state.inventory.count(part_id))


## The ids of the parts that the player can take. Each id is there one time, in the order of
## the numbers, and the cheap parts first.
func free_ids() -> Array[String]:
	var ids: Array[String] = _state.inventory.duplicate()
	var whole: PcBuild = _whole()
	if whole != null:
		for part: Part in whole.all_parts():
			ids.append(part.id)
	var found: Array[Part] = []
	for id: String in ids:
		var part: Part = find(id)
		if not found.has(part) and free_count(id) > 0:
			found.append(part)
	found.sort_custom(func(a: Part, b: Part) -> bool:
		if a.type != b.type:
			return ORDER.find(a.type) < ORDER.find(b.type)
		return a.price < b.price if a.price != b.price else a.id < b.id)
	var sorted: Array[String] = []
	for part: Part in found:
		sorted.append(part.id)
	return sorted


## A different screen can sell a part or a PC. True if the desk has something that is gone.
func has_lost_part() -> bool:
	if is_repair and _state.repair == null:
		return true
	if machine_id != 0 and _state.find_machine(machine_id) == null:
		return true
	if hand != null and free_count(hand.id) < 0:
		return true
	return build.all_parts().any(func(part: Part) -> bool: return free_count(part.id) < 0)


# ---------------------------------------------------------------- the places

## The number of places for this type now. A place for a part on the board comes with the board.
func places(slot: String) -> int:
	if slot == "case":
		return 1
	var box: Part = _one("case")
	if box == null:
		return 0
	if slot == "storage":
		return mini(build.parts_in("storage").size() + 1, PartSizes.BAYS)
	if slot == "psu":
		return build.supply_places()
	var board: Part = _one("motherboard")
	if not ON_BOARD.has(slot):
		return 1
	if board == null:
		return 0
	match slot:
		"memory":
			return PartSizes.memory_count(board)
		"gpu":
			# A card needs the room of two slots above the floor of the case.
			var count: int = 0
			var floor_y: float = PartSizes.floor_mm(box)
			for index: int in PartSizes.card_count(board):
				var top: float = PartSizes.board_at(box).y + PartSizes.card_slot(board, index).y
				if top + PartSizes.CARD_PITCH <= floor_y + 2.0:
					count += 1
			return maxi(count, build.parts_in("gpu").size())
	return 1


## The part in this place, or null. A kit of memory is in each slot that it uses.
func part_at(slot: String, index: int = 0) -> Part:
	var at: int = _index_of(slot, index)
	return null if at < 0 else build.parts_in(slot)[at]


## The first place on the board or in the case of the part with this number in the build.
func first_place(slot: String, number: int) -> int:
	return _kit_places[number][0] if slot == "memory" else maxi(number, 0)


## The memory slots that the kit in this slot uses.
func kit_places(index: int) -> PackedInt32Array:
	var at: int = _index_of("memory", index)
	return PackedInt32Array() if at < 0 else _kit_places[at]


## True if the part in the hand can go to this place.
func fits(slot: String, index: int = 0) -> bool:
	if hand == null or hand.type != slot or index >= places(slot):
		return false
	if slot == "memory" and not _slots_for(hand).has(index):
		return false
	return drop_problem(hand, slot, index).is_empty()


## The first type, in the order of the numbers, that the PC does not have, or an empty text.
func next_type() -> String:
	for slot: String in ORDER:
		if build.parts_in(slot).is_empty():
			return slot
	return ""


## The PC with one free part for each type that it does not have, for the watts of the full PC.
func plan() -> PcBuild:
	var full: PcBuild = _copy()
	if hand != null:
		full.place(hand)
	for id: String in free_ids():
		if known_dead.has(id):
			continue
		var part: Part = find(id)
		if full.parts_in(part.type).is_empty():
			full.place(part)
	return full


# ---------------------------------------------------------------- the hand

## Takes a free part into the hand. False if there is none.
func take(part_id: String) -> bool:
	put_back()
	if free_count(part_id) <= 0:
		return false
	hand = find(part_id)
	return true


## Takes a part out of the build into the hand. An empty text on success, or the reason.
func take_out(slot: String, index: int = 0) -> String:
	var at: int = _index_of(slot, index)
	if at < 0:
		return "There is no part to take out."
	var reason: String = cover_problem(slot)
	if not reason.is_empty():
		return reason
	put_back()
	hand = build.remove(slot, at)
	_lay_kits()
	return ""


## Puts the part from the hand into a place. An empty text on success, or the reason. A part
## that is refused goes back to the free parts. Each free slot of a type is good: a card goes
## to the first free card slot, and a kit fills all of its slots together.
func drop(slot: String, index: int = 0) -> String:
	if hand == null:
		return "There is no part in your hand."
	var part: Part = hand
	var reason: String = drop_problem(part, slot, index)
	hand = null
	if not reason.is_empty():
		return reason
	build.place(part)
	_lay_kits()
	return ""


func put_back() -> void:
	hand = null


## Why this part cannot go to this place, or an empty text.
func drop_problem(part: Part, slot: String, index: int = 0) -> String:
	if slot != part.type:
		return "This place is for a different part: %s." % PartFacts.NAMES[slot].to_lower()
	if part.type != "case" and _one("case") == null:
		return STEPS["case"]
	if is_closed(slot) and not _belongs_here(part):
		return "The customer did not ask for %s." % PartFacts.NAMES[slot].to_lower()
	if ON_BOARD.has(part.type) and _one("motherboard") == null:
		return "Put the motherboard into the case first. This part goes on it."
	var is_many: bool = build.is_many(part.type)
	if not is_many and _one(part.type) != null:
		var cover: String = cover_problem(part.type)
		if not cover.is_empty():
			return cover
	var issue: BuildIssue = _copy().place(part)
	if issue != null:
		return issue.message
	if index >= places(slot):
		return "The case has no free place for this part."
	if is_many and slot != "memory" and part_at(slot, index) != null:
		return "%s is in this place. Use a free place." % part_at(slot, index).name
	return _thick_problem(part) if slot == "gpu" else ""


## Why a card is too thick for the first free card slot, or an empty text.
func _thick_problem(card: Part) -> String:
	var cards: Array[Part] = build.parts_in("gpu")
	var board: Part = _one("motherboard")
	if not cards.is_empty() and PartSizes.card_thick(cards.back()) > PartSizes.card_pitch(board):
		return "%s is %s slots thick. It covers the next card slot." % [
			cards.back().name, UiKit.number(cards.back().num("slots"))]
	var top: float = PartSizes.board_at(_one("case")).y + PartSizes.card_slot(board, cards.size()).y
	var room: float = PartSizes.floor_mm(_one("case")) + 2.0 - top
	if PartSizes.card_thick(card) > room:
		return "%s is %s slots thick, but the case has room for %d slots here." % [
			card.name, UiKit.number(card.num("slots")), int(room / PartSizes.SLOT_MM)]
	return ""


## True if the customer wants to keep the part in this slot. A cooler comes off for a new
## processor, and all parts come off for a new motherboard.
func is_closed(slot: String) -> bool:
	if not is_repair or _state.repair == null:
		return false
	var open: Array[String] = _state.repair.open
	return not open.has(slot) and not (slot == "cooler" and open.has("cpu")) \
			and not (ON_BOARD.has(slot) and open.has("motherboard"))


## True if this part came with the PC of the customer and is not in it now.
func _belongs_here(part: Part) -> bool:
	return is_repair and _in_machine(part.id) > build.all_parts().filter(
			func(other: Part) -> bool: return other.id == part.id).size()


## Why the part in this slot cannot come out, or an empty text.
func cover_problem(slot: String) -> String:
	if is_closed(slot):
		return "The customer wants to keep this part."
	match slot:
		"case":
			if build.all_parts().size() > 1:
				return "The case is not empty. Take the other parts out first."
		"motherboard":
			for name: String in ON_BOARD:
				if _one(name) != null:
					return "Other parts are on the motherboard. Take them off first."
		"cpu":
			if _one("cooler") != null:
				return "The cooler is on top of the processor. Take the cooler off first."
	return ""


# ---------------------------------------------------------------- the full PC

## Makes the desk empty. All parts are free again, and a PC from the rack is as it was.
func clear() -> void:
	hand = null
	build = PcBuild.new()
	machine_id = 0
	_kit_places.clear()


## Takes the parts of the build off the desk, but the PC from the rack stays open.
func empty() -> void:
	var id: int = machine_id
	clear()
	machine_id = id


## Shows a copy of a PC from the rack, with each part in its place.
func open_machine(id: int) -> void:
	var machine: Machine = _state.find_machine(id)
	if machine == null:
		return
	close_repair()
	clear()
	machine_id = id
	build = _copy(machine.build)
	_lay_kits()


## Puts the PC of the customer on the desk. The PC of the player waits beside it.
func open_repair() -> void:
	if is_repair or _state.repair == null:
		return
	hand = null
	_aside = build
	_aside_id = machine_id
	is_repair = true
	known_dead.clear()
	machine_id = 0
	build = _state.repair.build(_state.catalog)
	_lay_kits()


## Takes the PC of the customer away and brings the PC of the player back, as it was. The
## changes to the PC of the customer are gone.
func close_repair() -> void:
	if not is_repair:
		return
	hand = null
	is_repair = false
	known_dead.clear()
	build = _aside
	machine_id = _aside_id
	_aside = null
	_aside_id = 0
	_lay_kits()


## True if the PC from the rack has different parts now.
func is_changed() -> bool:
	var machine: Machine = _state.find_machine(machine_id)
	if machine == null:
		return not build.all_parts().is_empty()
	var ids: Callable = func(from: PcBuild) -> Array:
		var list: Array = from.all_parts().map(func(part: Part) -> String: return part.id)
		list.sort()
		return list
	return ids.call(machine.build) != ids.call(build)


## The place where the PC goes, or where it stands already. A rack case fits in each place with racks, so
## it goes to the room of the workbench. If that room has no space, it goes to the other one.
func goal_id() -> String:
	var machine: Machine = _state.find_machine(machine_id)
	if machine != null:
		return machine.site_id
	var goal: String = GameState.place_of(build)
	if goal != Site.OFFICE or not _state.has_hall():
		return goal
	var other: String = Site.HALL
	if site_id == Site.HALL:
		goal = Site.HALL
		other = Site.OFFICE
	var is_full: bool = not _state.full_racks_problem(goal).is_empty()
	return other if is_full and _state.full_racks_problem(other).is_empty() else goal


## Why the PC cannot go to the rack, or an empty text.
func finish_problem() -> String:
	if is_repair:
		return _state.repair_finish_problem(build)
	if machine_id != 0:
		return _state.rebuild_problem(machine_id, build)
	return _state.assemble_problem(build, goal_id())


## Moves the PC to the rack, or changes the PC that is there. `finished_id` is its id.
func finish(name: String) -> String:
	if is_repair:
		var reason: String = _state.finish_repair(build)
		if reason.is_empty():
			close_repair()
		return reason
	var problem: String = _state.rebuild(machine_id, build, name) if machine_id != 0 \
			else _state.assemble(build, name, goal_id())
	if problem.is_empty():
		finished_id = machine_id if machine_id != 0 else _state.machines[-1].id
		clear()
	return problem


# ---------------------------------------------------------------- inside

func _one(slot: String) -> Part:
	var parts: Array[Part] = build.parts_in(slot)
	return null if parts.is_empty() else parts[0]


## The part with this id. A dead part of a customer is not in the catalog.
func find(part_id: String) -> Part:
	var part: Part = _state.catalog.find(part_id)
	if part == null and is_repair and _state.repair != null:
		for other: Part in _state.repair.build(_state.catalog).all_parts():
			if other.id == part_id:
				return other
	return part


## The PC as it came to the desk: the one of the rack or of the customer. Null for a new PC.
func _whole() -> PcBuild:
	if is_repair:
		return null if _state.repair == null else _state.repair.build(_state.catalog)
	var machine: Machine = _state.find_machine(machine_id)
	return null if machine == null else machine.build


static func _count(from: PcBuild, part_id: String) -> int:
	return 0 if from == null else from.all_parts().filter(
			func(part: Part) -> bool: return part.id == part_id).size()


func _in_machine(part_id: String) -> int:
	return _count(_whole(), part_id)


## The parts of the inventory that the waiting PC of the player uses.
func _in_aside(part_id: String) -> int:
	if _aside == null:
		return 0
	var machine: Machine = _state.find_machine(_aside_id)
	return maxi(_count(_aside, part_id) - _count(null if machine == null else machine.build, part_id), 0)


func _copy(from: PcBuild = build) -> PcBuild:
	var copy: PcBuild = PcBuild.new()
	for part: Part in from.all_parts():
		copy.place(part)
	return copy


## The index in `build.parts_in(slot)` of the part in this place, or -1.
func _index_of(slot: String, index: int) -> int:
	if slot == "memory":
		for kit: int in _kit_places.size():
			if _kit_places[kit].has(index):
				return kit
		return -1
	return index if index < build.parts_in(slot).size() else -1


## Gives each kit its slots, in the order of the build. The 3D PC uses the same order.
func _lay_kits() -> void:
	_kit_places.clear()
	for kit: Part in build.parts_in("memory"):
		_kit_places.append(_slots_for(kit))


## The slots that this kit gets. A board wants each second slot first: 1 and 3, and then 0
## and 2.
func _slots_for(kit: Part) -> PackedInt32Array:
	var board: Part = _one("motherboard")
	var free: PackedInt32Array = PackedInt32Array()
	if board == null:
		return free
	for slot: int in PartSizes.memory_places(board, PartSizes.memory_count(board)):
		if _index_of("memory", slot) < 0 and free.size() < PartSizes.stick_count(kit):
			free.append(slot)
	return free
