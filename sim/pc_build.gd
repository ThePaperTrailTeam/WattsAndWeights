class_name PcBuild
extends RefCounted
## The parts in one PC. `place` refuses a part that does not fit the other parts.

const SLOTS: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]
## A slot that must hold a part before the PC starts. A card is not needed.
const REQUIRED: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu",
]
## A slot that holds more than one part in each PC. Each other slot holds one part, but see
## `is_many`.
const MANY: Array[String] = ["memory", "storage", "gpu"]
## The drives that lie on the bottom sheet of a server case with no place for a drive.
const LOOSE_DRIVES: int = 2
## The load of the parts that have no watts of their own, such as fans and drives.
const BASE_WATTS: float = 50.0

var _slots: Dictionary[String, Array] = {}


func _init() -> void:
	for slot: String in SLOTS:
		var empty: Array[Part] = []
		_slots[slot] = empty


## True if a new part of this type goes beside the old ones. The case of a server can have
## places for two power supplies.
func is_many(type: String) -> bool:
	return MANY.has(type) or (type == "psu" and supply_places() > 1)


## The number of power supplies that the case holds. With no case, the supplies that are
## there stay.
func supply_places() -> int:
	var box: Part = _one("case")
	return maxi(_list("psu").size(), 1) if box == null else _supply_places(box)


## The watts of all power supplies together.
func supply_watts() -> float:
	var total: float = 0.0
	for supply: Part in _list("psu"):
		total += supply.num("capacity_w")
	return total


## What the power supplies give, as the first half of a sentence.
func supply_text() -> String:
	var supplies: Array[Part] = _list("psu")
	if supplies.size() == 1:
		return "%s gives %d W" % [supplies[0].name, supplies[0].num("capacity_w")]
	return "The %d power supplies give %d W together" % [supplies.size(), supply_watts()]


## Null on success. A part in a slot that holds one part replaces the old part.
## A refused part changes nothing.
func place(part: Part) -> BuildIssue:
	if not _slots.has(part.type):
		return BuildIssue.make("unknown_slot", part.type, true,
				"%s has the type %s. A PC has no slot for it." % [part.name, part.type])
	var issue: BuildIssue = _conflict(part)
	if issue != null:
		return issue
	var list: Array[Part] = _list(part.type)
	if not is_many(part.type):
		list.clear()
	list.append(part)
	return null


## Null if the slot or the index does not exist.
func remove(slot: String, index: int) -> Part:
	if not _slots.has(slot):
		return null
	var list: Array[Part] = _list(slot)
	if index < 0 or index >= list.size():
		return null
	var part: Part = list[index]
	list.remove_at(index)
	return part


## A copy, so a change to the result does not change the build.
func parts_in(slot: String) -> Array[Part]:
	if not _slots.has(slot):
		return []
	return _list(slot).duplicate()


func all_parts() -> Array[Part]:
	var all: Array[Part] = []
	for slot: String in SLOTS:
		all.append_array(_list(slot))
	return all


func issues() -> Array[BuildIssue]:
	var found: Array[BuildIssue] = []
	for slot: String in REQUIRED:
		if _list(slot).is_empty():
			found.append(BuildIssue.make("missing_" + slot, slot, true,
					"The build has no %s. The PC does not start." % slot))
	if not _list("psu").is_empty() and load_watts() > supply_watts():
		found.append(BuildIssue.make("supply_too_small", "psu", false,
				"%s, but the parts need %d W under load." % [supply_text(), load_watts()]))
	return found


func can_start() -> bool:
	for issue: BuildIssue in issues():
		if issue.blocks:
			return false
	return true


## The watts of all parts under load, plus the base load.
func load_watts() -> float:
	var total: float = BASE_WATTS
	for part: Part in all_parts():
		total += part.watts
	return total


func price() -> float:
	var total: float = 0.0
	for part: Part in all_parts():
		total += part.price
	return total


func _list(slot: String) -> Array[Part]:
	return _slots[slot]


## The part in a slot that holds one part, or null.
func _one(slot: String) -> Part:
	var list: Array[Part] = _list(slot)
	return null if list.is_empty() else list[0]


## A part that `place` replaces is not a partner for the new part.
func _partner(slot: String, part: Part) -> Part:
	return null if slot == part.type else _one(slot)


## The first reason why the part does not fit the other parts, or null.
func _conflict(part: Part) -> BuildIssue:
	var box: Part = _partner("case", part)
	var board: Part = _partner("motherboard", part)
	var cpu: Part = _partner("cpu", part)
	var cooler: Part = _partner("cooler", part)
	var cards: Array[Part] = _list("gpu")
	var kits: Array[Part] = _list("memory")
	var found: Array[BuildIssue] = []
	match part.type:
		"case":
			found.append(_form_issue(part, board))
			found.append(_cooler_height_issue(part, cooler))
			for card: Part in cards:
				found.append(_card_length_issue(part, card))
				found.append(_card_air_issue(part, card))
			found.append(_card_room_issue(part, cards))
			found.append(_drive_room_issue(part, _list("storage")))
			found.append(_supply_room_issue(part, _list("psu").size()))
		"motherboard":
			found.append(_form_issue(box, part))
			found.append(_socket_issue(cpu, part))
			for kit: Part in kits:
				found.append(_memory_type_issue(part, kit))
			found.append(_free_slot_issue(part, cards, kits))
		"cpu":
			found.append(_socket_issue(part, board))
			found.append(_cooler_socket_issue(cooler, part))
		"cooler":
			found.append(_cooler_height_issue(box, part))
			found.append(_cooler_socket_issue(part, cpu))
		"memory":
			found.append(_memory_type_issue(board, part))
			var more_kits: Array[Part] = kits.duplicate()
			more_kits.append(part)
			found.append(_free_slot_issue(board, cards, more_kits))
		"gpu":
			found.append(_card_length_issue(box, part))
			found.append(_card_air_issue(box, part))
			var more_cards: Array[Part] = cards.duplicate()
			more_cards.append(part)
			found.append(_free_slot_issue(board, more_cards, kits))
			found.append(_card_room_issue(box, more_cards))
		"storage":
			var more_drives: Array[Part] = _list("storage").duplicate()
			more_drives.append(part)
			found.append(_drive_room_issue(box, more_drives))
		"psu":
			if is_many("psu"):
				found.append(_supply_room_issue(box, _list("psu").size() + 1))
	for issue: BuildIssue in found:
		if issue != null:
			issue.slot = part.type
			return issue
	return null


func _issue(code: String, message: String) -> BuildIssue:
	return BuildIssue.make(code, "", true, message)


func _form_issue(box: Part, board: Part) -> BuildIssue:
	if box == null or board == null:
		return null
	var forms: Array = box.specs["forms"]
	if forms.has(board.text("form")):
		return null
	return _issue("board_does_not_fit", "%s has the form %s, but %s takes only %s." % [
		board.name, board.text("form"), box.name, ", ".join(PackedStringArray(forms))])


func _socket_issue(cpu: Part, board: Part) -> BuildIssue:
	if cpu == null or board == null or cpu.text("socket") == board.text("socket"):
		return null
	return _issue("socket_mismatch", "%s has the socket %s, but %s has the socket %s." % [
		cpu.name, cpu.text("socket"), board.name, board.text("socket")])


func _memory_type_issue(board: Part, kit: Part) -> BuildIssue:
	if board == null or kit == null or board.num("ddr") == kit.num("ddr"):
		return null
	return _issue("memory_mismatch", "%s is DDR%d, but %s takes DDR%d." % [
		kit.name, kit.num("ddr"), board.name, board.num("ddr")])


func _card_length_issue(box: Part, card: Part) -> BuildIssue:
	if box == null or card == null or card.num("length_mm") <= box.num("gpu_max_mm"):
		return null
	return _issue("card_too_long", "%s is %d mm long, but %s takes %d mm." % [
		card.name, card.num("length_mm"), box.name, box.num("gpu_max_mm")])


## A card with no fan of its own stays cold only in the air of a server case.
func _card_air_issue(box: Part, card: Part) -> BuildIssue:
	if box == null or box.is_server() or card.num("fans") > 0.0:
		return null
	return _issue("card_needs_air",
			"%s has no fan. It needs a server case, which blows air through the card. %s is not a server case." % [
				card.name, box.name])


## A case that gives the number of its card slots, as a rack case does, holds no more
## cards than these slots. A card of 2.7 slots uses three.
func _card_room_issue(box: Part, cards: Array[Part]) -> BuildIssue:
	if box == null or box.num("card_slots") <= 0.0:
		return null
	var used: float = 0.0
	for card: Part in cards:
		used += ceilf(card.num("slots"))
	if used <= box.num("card_slots"):
		return null
	return _issue("no_card_room", "%s has room for %d card slots, but the cards use %d." % [
		box.name, box.num("card_slots"), used])


## The same for the drives.
func _drive_room_issue(box: Part, drives: Array[Part]) -> BuildIssue:
	if box == null:
		return null
	var room: int = int(box.num("drive_places"))
	if room <= 0 and box.is_server():
		room = LOOSE_DRIVES
	if room <= 0 or drives.size() <= room:
		return null
	return _issue("no_drive_room", "%s has room for %d drives, but the build has %d." % [
		box.name, room, drives.size()])


static func _supply_places(box: Part) -> int:
	return maxi(int(box.num("supply_places")), 1)


## A case with one place takes a new supply for the old one, so it has this issue only if
## two supplies are already there.
func _supply_room_issue(box: Part, count: int) -> BuildIssue:
	if box == null:
		return _issue("no_supply_room", "Put a case first. It tells the number of power supplies.")
	var places: int = _supply_places(box)
	if count <= places:
		return null
	return _issue("no_supply_room", "%s has room for %s, but the build has %d." % [
		box.name, "1 power supply" if places == 1 else "%d power supplies" % places, count])


func _cooler_height_issue(box: Part, cooler: Part) -> BuildIssue:
	if box == null or cooler == null or cooler.num("height_mm") <= box.num("cooler_max_mm"):
		return null
	return _issue("cooler_too_tall", "%s is %d mm high, but %s takes %d mm." % [
		cooler.name, cooler.num("height_mm"), box.name, box.num("cooler_max_mm")])


func _cooler_socket_issue(cooler: Part, cpu: Part) -> BuildIssue:
	if cooler == null or cpu == null:
		return null
	var sockets: Array = cooler.specs["sockets"]
	if sockets.has(cpu.text("socket")):
		return null
	return _issue("cooler_mismatch", "%s has the socket %s, but %s fits only %s." % [
		cpu.name, cpu.text("socket"), cooler.name, ", ".join(PackedStringArray(sockets))])


## One card uses one PCIe slot. A memory kit uses one memory slot for each stick.
func _free_slot_issue(board: Part, cards: Array[Part], kits: Array[Part]) -> BuildIssue:
	if board == null:
		return null
	if cards.size() > board.num("pcie_slots"):
		return _issue("no_free_slot", "%s has %s, but the build has %d cards." % [
			board.name, "1 PCIe slot" if board.num("pcie_slots") == 1.0 else "%d PCIe slots" % board.num("pcie_slots"),
			cards.size()])
	var sticks: float = 0.0
	for kit: Part in kits:
		sticks += kit.num("sticks")
	if sticks > board.num("memory_slots"):
		return _issue("no_free_slot", "%s has %d memory slots, but the build has %d sticks." % [
			board.name, board.num("memory_slots"), sticks])
	return null
