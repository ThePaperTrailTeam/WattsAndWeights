class_name WorldBench
extends Control
## The workshop of the stage: the open case on the bench, the free parts at its sides,
## and the part in the hand of the player. The owner gives the build and the free parts,
## reads the areas on the screen, and tells what the hand does. The bench changes no
## build itself.
##
## A slot is a name of `PcBuild.SLOTS` and a number. The memory, the drives, and the
## cards have more than one place. All rectangles are in the units of this control.

## The part from the hand is in its slot now. The owner then puts it into the build.
signal snapped(slot: String, index: int)

const FREE_PLACES: int = BenchLayout.FREE_PLACES
## The marks of a slot: no mark, a free place for the part in the hand, the place below
## the pointer, and a place that refuses the part.
const MARKS: Array[String] = ["", "free", "over", "refused"]
## The order in which `slot_at` looks at the slots: the small parts first.
const PICK_ORDER: Array[String] = ["cpu", "memory", "storage", "gpu", "cooler", "psu", "motherboard", "case"]
## The seconds of the move of a part into its slot.
const SNAP_SECONDS: float = 0.28

var _build: PcBuild
var _model: PcModel
var _free: Array[Part] = []
var _marks: Dictionary[String, String] = {}
var _held: Part
var _hand: Vector2 = Vector2.ZERO
var _snap_slot: String = ""
var _snap_index: int = 0
var _snap_left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_model = PcModel.new()
	_model.set_build(PcBuild.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_model) and not _model.is_inside_tree():
		_model.free()


func _process(delta: float) -> void:
	advance(delta)


# ------------------------------------------------------------------- the case and the parts

## Shows the PC that the player builds. Null is a bench with no case.
func show_build(build: PcBuild) -> void:
	_build = build
	_model.set_build(build if build != null else PcBuild.new())


func shown_build() -> PcBuild:
	return _build


## Shows the free parts on the bench. The part with the number `index` lies at the place
## `index`. The bench has `FREE_PLACES` places, and it shows no part after them.
func show_free(parts: Array[Part]) -> void:
	_free = parts.duplicate()


func free_parts() -> Array[Part]:
	return _free.duplicate()


## The number of places of one slot in this case and on this board.
func slot_count(slot: String) -> int:
	return _model.slot_count(slot)


## The area of one place for a part on the screen. It is also the click area.
func slot_rect(slot: String, index: int = 0) -> Rect2:
	return BenchLayout.box_rect(_model.slot_box(slot, index), size, BenchLayout.case_place(_model.size_m()))


## The slot at a point of the screen, as `gpu/1`, or an empty text. If two slots are at
## the point, the first one of `PICK_ORDER` is the answer: the processor is below its
## cooler, and each part is on the board. Of two places of one slot, the nearer one wins.
func slot_at(point: Vector2) -> String:
	for slot: String in PICK_ORDER:
		var best: int = -1
		var least: float = INF
		for index: int in slot_count(slot):
			var area: Rect2 = slot_rect(slot, index)
			if area.has_point(point) and area.get_center().distance_to(point) < least:
				least = area.get_center().distance_to(point)
				best = index
		if best >= 0:
			return "%s/%d" % [slot, best]
	return ""


## The area of one place for a free part on the screen.
func free_rect(index: int) -> Rect2:
	return BenchLayout.free_rect(index, size)


## The place for a free part at a point of the screen, or -1.
func free_at(point: Vector2) -> int:
	for index: int in FREE_PLACES:
		if free_rect(index).has_point(point):
			return index
	return -1


# ------------------------------------------------------------------- the marks

## Gives one place a mark of `MARKS`. An empty text removes the mark.
func mark_slot(slot: String, index: int, mark: String) -> void:
	var key: String = "%s/%d" % [slot, index]
	if mark.is_empty() or not MARKS.has(mark):
		_marks.erase(key)
	else:
		_marks[key] = mark


func mark_of(slot: String, index: int = 0) -> String:
	return _marks.get("%s/%d" % [slot, index], "")


func clear_marks() -> void:
	_marks.clear()


# ------------------------------------------------------------------- the hand

## Takes a part into the hand. It follows the pointer.
func hold(part: Part) -> void:
	_held = part
	_snap_left = 0.0
	_snap_slot = ""


## The part in the hand, or null.
func held() -> Part:
	return _held


## Tells the bench where the pointer is. The bench also reads the mouse itself in each
## frame, so only a test needs this.
func move_hand(point: Vector2) -> void:
	_hand = point


func hand_point() -> Vector2:
	return _hand


## Moves the part from the hand into a slot, with a short move. `snapped` comes at the
## end, and then the hand is empty. The bench does not check if the part fits.
func drop_into(slot: String, index: int = 0) -> void:
	if _held == null:
		return
	_snap_slot = slot
	_snap_index = index
	_snap_left = SNAP_SECONDS


## Empties the hand. The owner puts the part back to its place.
func put_back() -> void:
	_held = null
	_snap_left = 0.0
	_snap_slot = ""


## True while a part moves into its slot.
func is_snapping() -> bool:
	return _snap_left > 0.0


## Moves the bench by some seconds.
func advance(delta: float) -> void:
	if _snap_left <= 0.0:
		return
	_snap_left -= delta
	if _snap_left <= 0.0:
		var slot: String = _snap_slot
		_held = null
		_snap_slot = ""
		_snap_left = 0.0
		snapped.emit(slot, _snap_index)
