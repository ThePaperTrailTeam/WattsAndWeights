class_name PlaceView
extends StatusBar.Item
## One place of the drawing. An empty place is a dashed outline in cream. A place with a part
## shows nothing itself: the picture of the part is below it. It gets the pushes of the
## pointer for both.

## The outline of a case, a cooler, and a card before the player has one, in millimeters.
const EMPTY_CASE: Vector2 = Vector2(411.0, 451.0)
const EMPTY_COOLER: Vector2 = Vector2(104.0, 130.0)
const EMPTY_CARD: Vector2 = Vector2(250.0, 38.0)

var slot: String = ""
var index: int = 0
## The part in this place, or null.
var part: Part
## True if the part in the hand can go here.
var fits: bool = false
## True if the part in the hand goes here when the player lets it go now.
var is_target: bool = false:
	set(value):
		if value != is_target:
			is_target = value
			queue_redraw()


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_NONE
	button_mask = MOUSE_BUTTON_MASK_LEFT
	paint = _paint


## The rectangle of a place in millimeters, from the top left of the case.
static func place_mm(desk: BuildDesk, name: String, at: int) -> Rect2:
	var box: Part = desk.part_at("case")
	var held: Part = desk.part_at(name, at)
	if name == "case":
		return Rect2(Vector2.ZERO, EMPTY_CASE if box == null
				else PartSizes.size_mm(box, PartArt.View.FREE))
	if held == null and desk.hand != null and desk.hand.type == name:
		held = desk.hand
	match name:
		"psu", "storage":
			var rect: Rect2 = PartSizes.place_in_case(box, name, at)
			if name == "psu" and held != null:
				rect.size = PartSizes.size_mm(held, PartArt.View.FREE)
			return rect
		"motherboard":
			var size_mm: Vector2 = PartSizes.case_board(box) if held == null \
					else PartSizes.size_mm(held, PartArt.View.FREE)
			return Rect2(PartSizes.BOARD_AT, size_mm)
	var board: Part = desk.part_at("motherboard")
	var place: Rect2 = Rect2()
	match name:
		"cpu":
			place = PartSizes.cpu_place(board)
		"cooler":
			if held != null:
				place = PartSizes.cooler_place(board, held)
			else:
				var socket: Vector2 = PartSizes.socket(board)
				var right: float = PartSizes.memory_slot(board, 0).position.x - 2.0
				var wide: float = minf(EMPTY_COOLER.x, (right - socket.x) * 2.0)
				var top: float = minf(socket.y - EMPTY_COOLER.y / 2.0,
						PartSizes.first_card_y(board) - EMPTY_COOLER.y - 2.0)
				place = Rect2(socket.x - wide / 2.0, top, wide, EMPTY_COOLER.y)
		"memory":
			place = PartSizes.memory_slot(board, at)
		"gpu":
			var size_mm: Vector2 = Vector2(minf(EMPTY_CARD.x, box.num("gpu_max_mm")), EMPTY_CARD.y) \
					if held == null else PartSizes.size_mm(held, PartArt.View.INSTALLED)
			place = Rect2(PartSizes.card_slot(board, at), size_mm)
	return Rect2(PartSizes.BOARD_AT + place.position, place.size)


## The distance from a point to this place, in pixels. It is 0 inside.
func distance_to(point: Vector2) -> float:
	var area: Rect2 = Rect2(position, size)
	return point.distance_to(point.clamp(area.position, area.end))


func _paint(ink: Ink, _me: Button) -> void:
	var area: Rect2 = Rect2(Vector2.ZERO, size)
	if part != null:
		if is_target or is_hovered():
			ink.frame(area.grow(1.0), Tone.SPOT, 2.2 if is_target else 1.4)
		return
	if is_target:
		ink.box(area, Color(Tone.SPOT, 0.4))
		ink.frame(area, Tone.SPOT, 3.0)
	elif fits:
		ink.box(area, Color(Tone.BLUE, 0.9))
		ink.frame(area, Tone.PAPER, 2.4)
	else:
		if slot != "case" and slot != "motherboard":
			ink.box(area, Color(Tone.BLUE, 0.82))
		_dashed(ink, area.grow(-0.7), Tone.SPOT if is_hovered() else Tone.PAPER)
	# The middle line of a slot.
	if slot in ["memory", "storage", "gpu"]:
		var middle: Vector2 = area.get_center()
		var line: PackedVector2Array = PackedVector2Array([
			Vector2(6.0, middle.y), Vector2(size.x - 6.0, middle.y)])
		if size.y > size.x:
			line = PackedVector2Array([Vector2(middle.x, 6.0), Vector2(middle.x, size.y - 6.0)])
		ink.dashes(line, Tone.PAPER, 1.0, 4.0, 4.0)


func _dashed(ink: Ink, area: Rect2, color: Color) -> void:
	var line: PackedVector2Array = Ink.corners(area)
	line.append(line[0])
	ink.dashes(line, color, 1.5, 6.0, 4.0)
