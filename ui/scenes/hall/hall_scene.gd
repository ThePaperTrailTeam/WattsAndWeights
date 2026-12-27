class_name HallScene
extends RackRoomScene
## The hall: the full room, the near view of each of its racks, and the control room behind the window.
## `HallRoom` draws all of it. The topic `control` is the control room, and `hall_3` is the third rack.

const CONTROL: String = "control"
## The words for a place of the hall. A rack has its number in its words.
const NAMES: Dictionary[String, String] = {
	"computer": "Work computer", "workshop": "Workbench", "breaker": "Breaker box", "control": "Control room",
	"hall": "To the hall", "office": "To the office",
}

## True while the player is in the control room.
var is_control: bool = false
## True if the next visit starts in the control room. `Main` sets it for a player who comes from the computer.
var starts_in_control: bool = false


func _init() -> void:
	_make_room(Site.HALL)


func bind(state: GameState) -> void:
	is_control = false
	starts_in_control = false
	super(state)


func enter() -> void:
	is_control = starts_in_control
	starts_in_control = false
	super()


func open(topic: String) -> void:
	if topic == CONTROL:
		_go_control(true)
	else:
		super(topic)


func is_at(topic: String) -> bool:
	return is_control if topic == CONTROL else super(topic)


## From the control room, the step back leads through its door to the full hall.
func go_back() -> bool:
	if super():
		return true
	if not is_control:
		return false
	_go_control(false)
	return true


## The control room has no racks to select. Return goes to its computer.
func handle_key(event: InputEventKey) -> bool:
	if not is_control:
		return super(event)
	if event.is_action("ui_accept"):
		go_wanted.emit("computer")
		return true
	return false


func view() -> String:
	return CONTROL if is_control else super()


func _go_control(is_in: bool) -> void:
	if is_control == is_in:
		return
	is_control = is_in
	rack = 0
	_show(Open.NONE)


func _show_open() -> void:
	if rack > 0:
		is_control = false
	super()


func marked() -> RackSpot:
	return _hovered if is_control else super()


func _on_spot(name: String) -> void:
	if name == CONTROL or name == "hall":
		if not is_busy():
			_go_control(name == CONTROL)
	else:
		super(name)


func _is_shown(name: String) -> bool:
	if HallLayout.CONTROL_SPOTS.has(name):
		return is_control
	return not is_control and super(name)


func _spot_names() -> Array[String]:
	return HallLayout.SPOTS + HallLayout.CONTROL_SPOTS


func _name_of(name: String) -> String:
	return NAMES[name]


func _view_of(number: int) -> String:
	return "hall" if number == 0 else "hall_%d" % number


func _rack_of(name: String) -> int:
	return HallLayout.rack_of(name)


func _spot_rect(name: String) -> Rect2:
	return HallLayout.spot_rect(name, size)


func _cell_rect(number: int, place: int) -> Rect2:
	return HallLayout.cell_rect(number, place, size)


func _stage_places() -> Array[String]:
	return WorldStage.HALL_PLACES


func _thing() -> String:
	return "server"
