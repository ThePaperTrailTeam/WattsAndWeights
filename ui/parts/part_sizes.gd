class_name PartSizes
extends RefCounted
## The size of each part and the place of each part in a machine, in millimeters.
## All functions are static. No other file has a size rule of the new pictures.
##
## A place on a board is in millimeters from the top left of the board. A place in a
## case is in millimeters from the top left of the case. The case lies with its open side
## up, so the back of the case is at the left.

## FREE is a part on the table, in the shop, or in the hand. INSTALLED is a part in a case.
## Memory, graphics cards, and drives show their thin edge there. Other parts have one view.
enum View { FREE, INSTALLED }

const BOARDS: Dictionary[String, Vector2] = {
	"EATX": Vector2(330.0, 305.0), "ATX": Vector2(244.0, 305.0),
	"mATX": Vector2(244.0, 244.0), "ITX": Vector2(170.0, 170.0),
}
## The top left of the board in a case.
const BOARD_AT: Vector2 = Vector2(26.0, 22.0)
## A stick of memory that lies flat, and the space between two sticks of a kit.
const STICK_FLAT: Vector2 = Vector2(133.35, 31.0)
const STICK_GAP: float = 7.0
## The top edge of a stick in its slot, and the distance between two slots.
const STICK_EDGE: Vector2 = Vector2(7.2, 133.35)
const STICK_PITCH: float = 9.5
## The top of the memory slots on a board.
const MEMORY_Y: float = 26.0
## The height of a card that lies flat, and of one card slot at the back of a case.
const CARD_HIGH: float = 120.0
const SLOT_MM: float = 20.32
## The smallest distance between two cards: the room of two slots.
const CARD_PITCH: float = SLOT_MM * 2.0
## The bracket of an installed card is this far to the left of the board.
const CARD_BACK: float = 21.0
## The slot of a card on the board, from its left end.
const CARD_SLOT: Rect2 = Rect2(38.0, 0.0, 90.0, 7.5)
const CHIP: Vector2 = Vector2(40.0, 40.0)
const DRIVE_FLAT: Vector2 = Vector2(100.0, 70.0)
const DRIVE_EDGE: Vector2 = Vector2(100.0, 9.0)
## The distance between two drive bays, and the number of bays.
const BAY_PITCH: float = 16.0
const BAYS: int = 5
const SUPPLY_HIGH: float = 86.0
## The length of the cables of a power supply in its picture.
const SUPPLY_CABLES: float = 26.0
## The part of a case below its floor: the power supply and the drives.
const BASEMENT: float = 116.0
## A rack case: the height of one unit of a rack, the width of its front with the two ears,
## and the width of its body between the rails of the rack. All makers use these sizes.
const RACK_UNIT: float = 44.45
const RACK_FRONT: float = 482.6
const RACK_BODY: float = 430.0
## In a rack case, the board is nearer to the side, and the power supply is at the side of
## the board and not below a floor. This part of the body is for the supply.
const RACK_BOARD_AT: Vector2 = Vector2(26.0, 8.0)
const RACK_SUPPLY: float = 93.0
## A second power supply of a server is near the front, with this space for its cable and the
## fans.
const FRONT_SUPPLY_GAP: float = 55.0


## The size of the picture of a part in one view.
static func size_mm(part: Part, view: View) -> Vector2:
	if part == null:
		return Vector2(60.0, 60.0)
	var installed: bool = view == View.INSTALLED
	match part.type:
		"gpu":
			var length: float = maxf(part.num("length_mm"), 130.0)
			return Vector2(length, card_thick(part) if installed else CARD_HIGH)
		"cpu":
			return CHIP
		"motherboard":
			return BOARDS.get(part.text("form"), BOARDS["ATX"])
		"cooler":
			var height: float = clampf(part.num("height_mm"), 60.0, 220.0)
			return Vector2(clampf(height - 38.0, 40.0, 120.0) + 14.0, height)
		"memory":
			var sticks: float = float(stick_count(part))
			if installed:
				return Vector2(sticks * STICK_PITCH, STICK_EDGE.y)
			return Vector2(STICK_FLAT.x, sticks * STICK_FLAT.y + (sticks - 1.0) * STICK_GAP)
		"storage":
			return DRIVE_EDGE if installed else DRIVE_FLAT
		"psu":
			return Vector2(supply_depth(part) + SUPPLY_CABLES, SUPPLY_HIGH)
		"case":
			if part.is_rack():
				return Vector2(part.num("depth_mm"), RACK_BODY)
			var board: Vector2 = case_board(part)
			# A small case is high enough for a card of three slots below its board.
			var cards: float = BOARD_AT.y + minf(168.0, board.y - 22.0) + SLOT_MM * 3.0 + BASEMENT
			return Vector2(maxf(part.num("gpu_max_mm") + 96.0, board.x + 140.0), maxf(board.y + 146.0, cards))
	return Vector2(60.0, 60.0)


## The top left of the board in this case. No case gives the place of a tower.
static func board_at(box: Part) -> Vector2:
	return RACK_BOARD_AT if box != null and box.is_rack() else BOARD_AT


## The lowest line for the cards in a case: the floor above the power supply, or the side
## of the power supply in a rack case.
static func floor_mm(box: Part) -> float:
	return size_mm(box, View.FREE).y - (RACK_SUPPLY if box.is_rack() else BASEMENT)


static func stick_count(kit: Part) -> int:
	return clampi(int(kit.num("sticks")), 1, 8)


## The thickness of a card: the slots that it covers at the back of the case.
static func card_thick(card: Part) -> float:
	return clampf(card.num("slots"), 1.0, 4.0) * SLOT_MM - 2.0


## A supply with more capacity is longer.
static func supply_depth(supply: Part) -> float:
	var capacity: float = supply.num("capacity_w")
	return 140.0 if capacity <= 550.0 else (160.0 if capacity <= 850.0 else 180.0)


## The largest board that a case holds.
static func case_board(box: Part) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var forms: Variant = box.specs.get("forms")
	if forms is Array:
		for form: Variant in forms:
			var board: Vector2 = BOARDS.get(form, Vector2.ZERO)
			if board.x * board.y > best.x * best.y:
				best = board
	return BOARDS["ATX"] if best == Vector2.ZERO else best


static func memory_count(board: Part) -> int:
	return clampi(int(board.num("memory_slots")), 1, 8)


static func card_count(board: Part) -> int:
	return clampi(int(board.num("pcie_slots")), 0, 7)


## The left side of the first memory slot.
static func memory_x(board: Part) -> float:
	return size_mm(board, View.FREE).x - 26.0 - float(memory_count(board)) * STICK_PITCH


## The place of one memory slot on a board. Each slot is a place of its own.
static func memory_slot(board: Part, index: int) -> Rect2:
	var x: float = memory_x(board) + float(index) * STICK_PITCH + (STICK_PITCH - STICK_EDGE.x) / 2.0
	return Rect2(Vector2(x, MEMORY_Y), STICK_EDGE)


## The slots that a number of sticks use, in the order in which a person fills them.
## A person fills each second slot first, as the book of a board says.
static func memory_places(board: Part, sticks: int) -> PackedInt32Array:
	var count: int = memory_count(board)
	var order: PackedInt32Array = PackedInt32Array()
	for slot: int in range(1, count, 2):
		order.append(slot)
	for slot: int in range(0, count, 2):
		order.append(slot)
	return order.slice(0, clampi(sticks, 0, count))


## The center of the socket of the processor.
static func socket(board: Part) -> Vector2:
	var wide: float = size_mm(board, View.FREE).x
	return Vector2(clampf((32.0 + memory_x(board)) / 2.0, 72.0, wide - 45.0), 88.0)


static func cpu_place(board: Part) -> Rect2:
	return Rect2(socket(board) - CHIP / 2.0, CHIP)


## The top of the first card slot of a board.
static func first_card_y(board: Part) -> float:
	return minf(168.0, size_mm(board, View.FREE).y - 22.0)


## The slot of one card on the board. The slots are far apart if the board has the room.
static func card_slot_bar(board: Part, index: int) -> Rect2:
	var high: float = size_mm(board, View.FREE).y
	var first: float = first_card_y(board)
	var pitch: float = card_pitch(board)
	var is_wide: bool = first + float(card_count(board) - 1) * pitch <= high - 14.0
	return Rect2(
			Vector2(CARD_SLOT.position.x, first + float(index) * (pitch if is_wide else SLOT_MM)),
			CARD_SLOT.size)


## The distance between two cards of a board. A board with the room has three slots for each
## card, so that a thick card does not cover the next slot. A smaller board has two.
static func card_pitch(board: Part) -> float:
	var last: float = first_card_y(board) + float(card_count(board) - 1) * SLOT_MM * 3.0
	return SLOT_MM * 3.0 if last + CARD_PITCH <= size_mm(board, View.FREE).y else CARD_PITCH


## The top left of an installed card. A person sees the edge of the card below its slot.
## Its bracket is at the back of the case. Card `index` is the card with that number, and
## each card has the room of two slots or more.
static func card_slot(board: Part, index: int) -> Vector2:
	return Vector2(-CARD_BACK, first_card_y(board) + float(index) * card_pitch(board))


## The place of a cooler. Its center is on the socket, but it does not cover a memory
## slot or the first card.
static func cooler_place(board: Part, cooler: Part) -> Rect2:
	var size: Vector2 = size_mm(cooler, View.FREE)
	var center: Vector2 = socket(board)
	var x: float = minf(center.x - size.x / 2.0, memory_slot(board, 0).position.x - 1.0 - size.x)
	var y: float = minf(center.y - size.y / 2.0, first_card_y(board) - 1.0 - size.y)
	return Rect2(Vector2(x, y), size)


## The place of the board, the power supply, or drive `index` in a case.
static func place_in_case(box: Part, type: String, index: int) -> Rect2:
	var size: Vector2 = size_mm(box, View.FREE)
	var floor_y: float = floor_mm(box)
	if box.is_rack():
		match type:
			"motherboard":
				return Rect2(RACK_BOARD_AT, case_board(box))
			"psu":
				# The second supply looks to the first one, so its cables are at the left.
				return Rect2(3.0 if index == 0 else size.x - FRONT_SUPPLY_GAP - 206.0, floor_y + 0.5, 206.0, SUPPLY_HIGH)
			"storage":
				return Rect2(Vector2(size.x - 138.0, 30.0 + float(clampi(index, 0, BAYS - 1)) * BAY_PITCH), DRIVE_EDGE)
	match type:
		"motherboard":
			return Rect2(BOARD_AT, case_board(box))
		"psu":
			return Rect2(14.0, floor_y + 8.0, 206.0, SUPPLY_HIGH)
		"storage":
			return Rect2(
					Vector2(size.x - 132.0, floor_y + 22.0 + float(clampi(index, 0, BAYS - 1)) * BAY_PITCH),
					DRIVE_EDGE)
	return Rect2()
