class_name RackScene
extends GameScene
## The rack: eight places on two shelves of the 3D room. The stage draws the machines, and this
## scene has the areas for the pointer, the small label, and the papers. A click on a machine
## goes near it, and there a paper has the work for it. The topic is the id of a machine.

## What the player looks at: the full rack, or one machine with one of its papers.
enum Open { NONE, KEYS, FORM, RUN }

const NOTES: String = "res://data/text/rack.json"
const COLUMNS: int = 4
## A machine with no job for this many days gets a note.
const IDLE_DAYS: int = 14
## The distance of a paper from the side of the view.
const SIDE: float = 14.0

## The number of the selected place, from 0.
var selected: int = 0
var places: Array[RackSpot] = []
var keys: JobPaper
var form: TrainForm
var form_paper: PaperSheet
var run_paper: RunPaper
var notes: RackNotes
## The 3D room. Without it, as in a test, the scene has no areas on the screen.
var stage: WorldStage:
	set(value):
		stage = value
		stage.arrived.connect(func(_place: String) -> void: _layout())
		# The stage gets a new size after this scene.
		stage.shelf.resized.connect(_layout)

var _state: GameState
var _open: Open = Open.NONE
## All that the scene shows. It hides while the camera moves.
var _content: Control
var _over: StatusBar.Value
## The number of the place below the pointer, or -1. The keyboard shows its place itself.
var _hovered: int = -1
var _is_by_key: bool = false
## The hour since which each machine has no job, by its id as a text. It is in the save.
var _idle_since: Dictionary = {}


## The area of one place on the screen. The room draws all that the player sees there.
class RackSpot:
	extends Button
	var index: int = 0
	## The machine at this place, or 0.
	var machine_id: int = 0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for name: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(name, StyleBoxEmpty.new())


func _init() -> void:
	notes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	for problem: String in notes.errors:
		push_warning(problem)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	for index: int in GameState.MAX_MACHINES:
		var place: RackSpot = RackSpot.new()
		place.index = index
		place.pressed.connect(_on_place.bind(index))
		place.mouse_entered.connect(_on_hover.bind(index, true))
		place.mouse_exited.connect(_on_hover.bind(index, false))
		place.gui_input.connect(func(_event: InputEvent) -> void: _over.queue_redraw())
		places.append(place)
		_content.add_child(place)
	_over = StatusBar.Value.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.paint = _paint_over
	_content.add_child(_over)
	keys = JobPaper.new()
	keys.train_wanted.connect(_on_train)
	keys.run_wanted.connect(func() -> void: _show(Open.RUN))
	keys.models_wanted.connect(func() -> void: go_wanted.emit("computer/models"))
	keys.workshop_wanted.connect(func() -> void: go_wanted.emit("workshop/%d" % keys.machine_id))
	keys.sale_wanted.connect(_on_sale)
	keys.close_pressed.connect(func() -> void: _show(Open.NONE))
	form_paper = PaperSheet.new()
	form_paper.title_label.text = "Train a model"
	form = TrainForm.new()
	form_paper.body.add_child(form)
	run_paper = RunPaper.new()
	for paper: PaperSheet in [form_paper, run_paper]:
		paper.close_pressed.connect(func() -> void: _show(Open.KEYS))
	for paper: PaperSheet in _papers():
		paper.minimum_size_changed.connect(_place_papers)
		_content.add_child(paper)
	resized.connect(_layout)


func _papers() -> Array[PaperSheet]:
	return [keys, form_paper, run_paper]


# ---------------------------------------------------------------- the scene

func bind(state: GameState) -> void:
	if _state != null and _state.changed.is_connected(_count_idle):
		_state.changed.disconnect(_count_idle)
	_state = state
	_state.changed.connect(_count_idle)
	var memory: Variant = state.text_memory.get("rack")
	_idle_since = {}
	if memory is Dictionary:
		for id: Variant in memory:
			if id is String and (memory[id] is float or memory[id] is int):
				_idle_since[id] = int(memory[id])
	keys.bind(state)
	selected = 0
	_count_idle()
	_show(Open.NONE)
	refresh()


func enter() -> void:
	_layout()


func leave() -> bool:
	return not is_busy()


func refresh() -> void:
	var is_new: bool = false
	for place: RackSpot in places:
		var machine: Machine = _machine_at(place.index)
		var id: int = 0 if machine == null else machine.id
		is_new = is_new or id != place.machine_id
		place.machine_id = id
	if is_new:
		_layout()
	for paper: PaperSheet in _papers():
		paper.modulate = PaperTheme.room_light(float(_state.hour % 24), _state.breaker_on)
	_refresh_open()
	if _hovered >= 0 or _is_by_key:
		_over.queue_redraw()


func _process(_delta: float) -> void:
	var is_still: bool = stage == null or not stage.is_moving()
	if _content.visible == is_still:
		return
	_content.visible = is_still
	if is_still:
		_layout()
		if _open == Open.KEYS:
			keys.take_focus(true)


func open(topic: String) -> void:
	if not topic.is_valid_int() or is_at(topic):
		return
	var pcs: Array[Machine] = _pcs()
	for index: int in pcs.size():
		if pcs[index].id == topic.to_int():
			_select(index)
			_show(Open.KEYS)


func is_at(topic: String) -> bool:
	return topic.is_empty() or (_open != Open.NONE and topic == str(selected_id()))


func is_busy() -> bool:
	return keys.visible and keys.ask.is_asking()


func go_back() -> bool:
	if is_busy():
		keys.ask.close()
		return true
	if _open == Open.NONE:
		return false
	_show(Open.NONE if _open == Open.KEYS else Open.KEYS)
	return true


## The arrows move between the places, and Return goes near a machine. While its paper is open,
## up, down, and Return belong to the paper.
func handle_key(event: InputEventKey) -> bool:
	if is_busy() or _open == Open.FORM or _open == Open.RUN:
		return false
	var column: int = selected % COLUMNS
	if event.is_action("ui_left") or event.is_action("ui_right"):
		var step: int = 1 if event.is_action("ui_right") else -1
		if column + step >= 0 and column + step < COLUMNS:
			_move_to(selected + step)
		return true
	if _open == Open.KEYS:
		return keys.catch_focus()
	if event.is_action("ui_up") or event.is_action("ui_down"):
		var step: int = COLUMNS if event.is_action("ui_down") else -COLUMNS
		if selected + step >= 0 and selected + step < places.size():
			_move_to(selected + step)
		return true
	if event.is_action("ui_accept"):
		_on_place(selected)
		if _open == Open.KEYS:
			keys.take_focus(false)
		return true
	return false


## A click beside the machine and its paper is a step back. A form that is open stays.
func _gui_input(event: InputEvent) -> void:
	var push: InputEventMouseButton = event as InputEventMouseButton
	if push == null or not push.pressed or push.button_index != MOUSE_BUTTON_LEFT:
		return
	if _open == Open.KEYS and _content.visible and not is_busy() \
			and not stage.shelf.near_rect().has_point(push.position):
		accept_event()
		_show(Open.NONE)


func remember(memory: Dictionary) -> void:
	memory["rack"] = _idle_since.duplicate()


## The id of the selected machine, or 0 for a free place.
func selected_id() -> int:
	var machine: Machine = _machine_at(selected)
	return 0 if machine == null else machine.id


## The kind of the note on this machine, or an empty text.
func note_kind(machine: Machine) -> String:
	if not _state.breaker_on:
		return ""
	if not machine.is_on:
		return "off"
	if machine.temperature(_state.room_of(machine)) > RoomPower.HOT_C:
		return "hot"
	if machine.job == Machine.Job.IDLE \
			and _state.hour - int(_idle_since.get(str(machine.id), _state.hour)) >= IDLE_DAYS * 24:
		return "idle"
	return ""


# ---------------------------------------------------------------- what is open

func _show(what: Open) -> void:
	_open = what
	var machine: Machine = _machine_at(selected)
	keys.visible = what == Open.KEYS
	form_paper.visible = what == Open.FORM
	run_paper.visible = what == Open.RUN
	_hovered = -1
	if what != Open.KEYS:
		keys.ask.close()
	if machine != null and what == Open.KEYS:
		keys.show_machine(machine.id)
		_show_note(machine)
		if is_visible_in_tree():
			keys.take_focus(true)
	elif machine != null and what == Open.RUN:
		run_paper.show_run(_state, machine, _state.find_run(machine.id))
	if stage != null and stage.size.x > 0.0:
		stage.shelf.look_at(0 if what == Open.NONE else selected_id())
	_layout()
	view_changed.emit()


## Follows the job of the selected machine. A machine that is gone closes all.
func _refresh_open() -> void:
	if _open == Open.NONE:
		return
	var machine: Machine = _machine_at(selected)
	if machine == null or (keys.machine_id != machine.id):
		_show(Open.NONE)
		return
	var run: TrainingRun = _state.find_run(machine.id)
	if _open == Open.FORM and machine.job != Machine.Job.IDLE:
		_show(Open.KEYS if run == null else Open.RUN)
	elif _open == Open.RUN and run == null:
		_show(Open.KEYS)
	match _open:
		Open.KEYS:
			keys.refresh()
			_show_note(machine)
		Open.FORM:
			form.refresh()
		Open.RUN:
			run_paper.show_run(_state, machine, run)


func _show_note(machine: Machine) -> void:
	var kind: String = note_kind(machine)
	keys.note_label.text = "" if kind.is_empty() else notes.text(kind, machine.id)
	keys.note_label.visible = not kind.is_empty()


func _on_train() -> void:
	var machine: Machine = _machine_at(selected)
	form_paper.detail_label.text = "%s: %s TFLOPS, %s GB for models" % [
		machine.name, UiKit.number(machine.work_tflops()), UiKit.number(machine.usable_memory_gb())]
	form.show_machine(_state, machine.id)
	_show(Open.FORM)
	if is_inside_tree():
		form.start_button.grab_focus(true)


## The camera goes back before the machine is gone, because it looks at this machine.
func _on_sale() -> void:
	var id: int = keys.machine_id
	_show(Open.NONE)
	_state.sell_machine(id)


func _on_place(index: int) -> void:
	if is_busy():
		return
	_select(index)
	if _machine_at(index) == null:
		_show(Open.NONE)
		go_wanted.emit("workshop")
	else:
		_show(Open.KEYS)


## Moves the selection. An open paper follows it to a different machine.
func _move_to(index: int) -> void:
	_select(index)
	_is_by_key = true
	if _open == Open.KEYS:
		_show(Open.NONE if _machine_at(index) == null else Open.KEYS)
	_over.queue_redraw()


func _select(index: int) -> void:
	selected = clampi(index, 0, places.size() - 1)


func _machine_at(index: int) -> Machine:
	var pcs: Array[Machine] = [] if _state == null else _pcs()
	return null if index >= pcs.size() else pcs[index]


## The PCs of the garage, in the order of their places.
func _pcs() -> Array[Machine]:
	return _state.machines_in(Site.GARAGE)


## Remembers since when each machine has no job.
func _count_idle() -> void:
	var ids: Dictionary[String, bool] = {}
	for machine: Machine in _state.machines:
		var id: String = str(machine.id)
		ids[id] = true
		if machine.job != Machine.Job.IDLE:
			_idle_since.erase(id)
		elif not _idle_since.has(id):
			_idle_since[id] = _state.hour
	if _idle_since.size() > ids.size():
		for id: String in _idle_since.keys():
			if not ids.has(id):
				_idle_since.erase(id)


# ---------------------------------------------------------------- the areas and the label

## The areas of the places come from the camera of the stage. In the near view, no place takes
## a click.
func _layout() -> void:
	var has_view: bool = stage != null and stage.size.x > 0.0 and _state != null
	for place: RackSpot in places:
		place.visible = has_view and _open == Open.NONE
		if not place.visible:
			continue
		var rect: Rect2 = stage.shelf.free_rect(place.index) if place.machine_id == 0 \
				else stage.shelf.machine_rect(place.machine_id)
		place.position = rect.position
		place.size = rect.size
	_place_papers()
	_over.queue_redraw()


## The papers hang at the right of the machine, in the middle of the height.
func _place_papers() -> void:
	for paper: PaperSheet in _papers():
		if paper == null:
			continue
		paper.reset_size()
		paper.position = Vector2(size.x - paper.size.x - SIDE,
				maxf((size.y - paper.size.y) / 2.0, SIDE)).round()


func _on_hover(index: int, is_over: bool) -> void:
	if is_over:
		_hovered = index
		_is_by_key = false
	elif _hovered == index:
		_hovered = -1
	_over.queue_redraw()


## The name and the state of the place below the pointer, or of the place of the keyboard.
func label_text() -> PackedStringArray:
	var index: int = _hovered if _hovered >= 0 else (selected if _is_by_key else -1)
	if index < 0 or _open != Open.NONE:
		return PackedStringArray()
	var machine: Machine = _machine_at(index)
	if machine == null:
		return PackedStringArray(["Free place", "Build a PC in the workshop"])
	return PackedStringArray([machine.name, RackLabel.of(_state, machine).line()])


func _paint_over(ink: Ink) -> void:
	var texts: PackedStringArray = label_text()
	if texts.is_empty():
		return
	var place: RackSpot = places[_hovered if _hovered >= 0 else selected]
	var at: Vector2 = place.position + Vector2(0.0, -26.0)
	if _hovered >= 0:
		at = _over.get_local_mouse_position() + Vector2(14.0, 18.0)
	else:
		ink.frame(place.get_rect().grow(3.0), Tone.BONE, 2.0)
	SmallLabel.paint(ink, texts, at, size)
