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
## The shift of the rack that shows. It hangs beside the rack while no server is open.
var shift_paper: ShiftPaper
## True while the form is for the night of the full rack, and not for one server.
var is_night_form: bool = false
## True if the next visit starts in the control room. `Main` sets it for a player who comes from the computer.
var starts_in_control: bool = false


func _init() -> void:
	shift_paper = ShiftPaper.new()
	shift_paper.night_wanted.connect(_on_night)
	shift_paper.close_pressed.connect(go_back)
	_make_room(Site.HALL)


func bind(state: GameState) -> void:
	is_control = false
	starts_in_control = false
	super(state)


func refresh() -> void:
	super()
	if shift_paper.visible:
		shift_paper.refresh()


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
	if _is_shift_question():
		shift_paper.ask.close()
		return true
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


func is_busy() -> bool:
	return super() or _is_shift_question()


func _is_shift_question() -> bool:
	return shift_paper.visible and shift_paper.ask.is_asking()


func view() -> String:
	return CONTROL if is_control else super()


func _go_control(is_in: bool) -> void:
	if is_control == is_in:
		return
	is_control = is_in
	rack = 0
	_show(Open.NONE)


# ---------------------------------------------------------------- the shift of a rack

func _papers() -> Array[PaperSheet]:
	return super() + ([shift_paper] as Array[PaperSheet])


## The form for the night has no server below it, so the step back leads to the rack.
func _show(what: Open) -> void:
	if is_night_form and what != Open.FORM:
		is_night_form = false
		what = Open.NONE
	shift_paper.visible = what == Open.NONE and rack > 0
	if shift_paper.visible:
		shift_paper.show_rack(_state, rack)
	else:
		shift_paper.ask.close()
	super(what)


## The form for the night closes when the rack has its model, or no shift.
func _refresh_open() -> void:
	if not is_night_form:
		super()
		return
	var shift: ShiftPlan.Shift = _state.shift_plan.find(rack)
	if shift == null or shift.run != null:
		_show(Open.NONE)
	else:
		form.refresh()


func _on_night() -> void:
	var ids: Array[int] = _state.shift_plan.crew(_state, rack, TrainForm.SIZE_MIN, TrainForm.TOKENS_MIN)
	form_paper.title_label.text = "Train at night"
	form_paper.detail_label.text = "Rack %d: %d servers, from %02d:00 to %02d:00" % [
		rack, ids.size(), ShiftPlan.night_start(), ShiftPlan.night_end()]
	form.show_rack(_state, rack)
	is_night_form = true
	_show(Open.FORM)
	if is_inside_tree():
		form.start_button.grab_focus(true)


func _on_train() -> void:
	form_paper.title_label.text = "Train a model"
	super()


# ---------------------------------------------------------------- the room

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


## The label of a rack names the model that it trains at night.
func _room_text(name: String) -> PackedStringArray:
	var texts: PackedStringArray = super(name)
	var shift: ShiftPlan.Shift = _state.shift_plan.find(_rack_of(name) + 1)
	if shift != null:
		texts[1] += "  " + ("day and night" if shift.run == null else "at night %s, %d %%" % [
			shift.run.model.name, floori(shift.run.progress() * 100.0)])
	return texts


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
