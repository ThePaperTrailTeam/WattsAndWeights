class_name RackScene
extends GameScene
## The rack: eight places on two shelves. Each machine has a label with the same values. The
## selected machine has a box of keys, and two papers: the training form and the live run.
## The topic is the id of a machine.

## What is open on top of the machines.
enum Open { NONE, KEYS, FORM, RUN }

const NOTES: String = "res://data/text/rack.json"
const COLUMNS: int = 4
## The top side of the two shelves, in a window of 1280 x 720.
const SHELVES: Array[float] = [280.0, 576.0]
const FIRST_X: float = 44.0
const STEP_X: float = 298.0
const BASE: Vector2 = Vector2(1280.0, 720.0)
## The line of the guide stands below the labels of the lower shelf.
const LINE_ROOM: float = 58.0
## A machine with no job for this many days gets a note.
const IDLE_DAYS: int = 14

## The number of the selected place, from 0.
var selected: int = 0
var places: Array[RackPlace] = []
var keys: KeyBox
var form: TrainForm
var form_paper: RackPaper
var run_paper: RunPaper
## It shows while the rack has no machine.
var empty_sign: PanelContainer
var notes: RackNotes

var _state: GameState
var _back: RackBack
var _cable: StatusBar.Value
var _open: Open = Open.NONE
## The hour since which each machine has no job, by its id as a text. It is in the save.
var _idle_since: Dictionary = {}
## The machines that started one time or more.
var _known: Dictionary[int, bool] = {}
var _is_running: bool = true


func _init() -> void:
	notes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	for problem: String in notes.errors:
		push_warning(problem)
	_back = RackBack.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	for index: int in GameState.MAX_MACHINES:
		var place: RackPlace = RackPlace.new()
		place.index = index
		place.pressed.connect(_on_place.bind(index))
		places.append(place)
		add_child(place)
	_make_sign()
	_cable = StatusBar.Value.new()
	_cable.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cable.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cable.paint = _paint_cable
	add_child(_cable)
	keys = KeyBox.new()
	keys.visible = false
	keys.train_wanted.connect(_on_train)
	keys.run_wanted.connect(func() -> void: _show(Open.RUN))
	keys.models_wanted.connect(func() -> void: go_wanted.emit("computer/models"))
	keys.workshop_wanted.connect(func() -> void: go_wanted.emit("workshop/%d" % keys.machine_id))
	add_child(keys)
	form_paper = RackPaper.new()
	form_paper.title_label.text = "Training form"
	form = TrainForm.new()
	form_paper.body.add_child(form)
	run_paper = RunPaper.new()
	for paper: RackPaper in [form_paper, run_paper]:
		paper.close_pressed.connect(func() -> void: _show(Open.KEYS))
		paper.minimum_size_changed.connect(_layout)
		add_child(paper)
	resized.connect(_layout)
	_layout()


# ---------------------------------------------------------------- the places

## The top left of the picture of 1280 x 720 in a larger window.
static func origin(room: Vector2) -> Vector2:
	return ((room - BASE) / 2.0).max(Vector2.ZERO).floor()


## The machine and the label of one place.
static func place_rect(index: int, room: Vector2) -> Rect2:
	return Rect2(origin(room) + Vector2(FIRST_X + float(index % COLUMNS) * STEP_X,
			SHELVES[index / COLUMNS] - RackPlace.MACHINE_HIGH), RackPlace.SIZE)


static func machine_rect(index: int, room: Vector2) -> Rect2:
	return Rect2(place_rect(index, room).position + Vector2(14.0, 0.0),
			Vector2(RackPlace.MACHINE_ROOM.x, RackPlace.MACHINE_HIGH))


static func label_rect(index: int, room: Vector2) -> Rect2:
	return Rect2(place_rect(index, room).position + RackPlace.LABEL.position, RackPlace.LABEL.size)


## The box of keys is next to its machine: at the right, or at the left in the last column.
## It is as high as a machine, so it covers no label.
static func key_rect(index: int, room: Vector2) -> Rect2:
	var place: Rect2 = place_rect(index, room)
	var x: float = 306.0 if index % COLUMNS < COLUMNS - 1 else -KeyBox.SIZE.x - 14.0
	return Rect2(place.position + Vector2(x, 3.0), KeyBox.SIZE)


## The area for a paper, on the side of the rack where the machine is not.
static func paper_rect(index: int, room: Vector2) -> Rect2:
	var start: Vector2 = origin(room)
	var x: float = 28.0
	if index % COLUMNS < COLUMNS / 2:
		x = BASE.x - 28.0 - RackPaper.WIDTH
	return Rect2(start + Vector2(x, TOP + 8.0), Vector2(RackPaper.WIDTH, BASE.y - TOP - 20.0))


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
	_known.clear()
	for machine: Machine in state.machines:
		_known[machine.id] = true
	keys.bind(state)
	selected = 0
	_count_idle()
	_show(Open.NONE)
	refresh()


func leave() -> bool:
	return not is_busy()


func refresh() -> void:
	var lit: Array[bool] = []
	for index: int in places.size():
		var machine: Machine = _machine_at(index)
		if machine == null:
			places[index].show_free()
			lit.append(false)
			continue
		var kind: String = note_kind(machine)
		places[index].show_machine(_state, machine,
				"" if kind.is_empty() else notes.text(kind, machine.id), not _known.has(machine.id))
		_known[machine.id] = true
		lit.append(machine.is_on and machine.job != Machine.Job.IDLE)
	_back.lit = lit
	empty_sign.visible = _state.machines.is_empty()
	_refresh_open()
	_show_selection()


func set_clock_speed(speed: float) -> void:
	_is_running = speed > 0.0
	for place: RackPlace in places:
		place.set_running(_is_running)


func open(topic: String) -> void:
	if not topic.is_valid_int() or is_at(topic):
		return
	for index: int in _state.machines.size():
		if _state.machines[index].id == topic.to_int():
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


## The arrows move between the places, and Return opens the keys. While the keys are open,
## up, down, and Return belong to them.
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


func guide_place() -> Rect2:
	var area: Rect2 = super()
	area.end.y = origin(size).y + BASE.y
	return _beside_paper(area)


func card_place() -> Rect2:
	var area: Rect2 = super()
	if _open == Open.KEYS and selected < COLUMNS:
		# The keys of the upper shelf are at the height of the cards.
		var box: Rect2 = key_rect(selected, size)
		if box.get_center().x < size.x / 2.0:
			return Rect2(box.end.x, area.position.y, size.x - box.end.x, area.size.y)
		return Rect2(area.position, Vector2(box.position.x, area.size.y))
	return _beside_paper(area)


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
	if machine.temperature(_state.temperature()) > RoomPower.HOT_C:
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
	if what != Open.KEYS:
		keys.ask.close()
	if machine != null and what == Open.KEYS:
		keys.show_machine(machine.id)
		if is_visible_in_tree():
			keys.take_focus(true)
	elif machine != null and what == Open.RUN:
		run_paper.show_run(_state, machine, _state.find_run(machine.id))
	_layout()
	_show_selection()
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
		Open.FORM:
			form.refresh()
		Open.RUN:
			run_paper.show_run(_state, machine, run)


func _on_train() -> void:
	var machine: Machine = _machine_at(selected)
	form_paper.detail_label.text = "%s: %s TFLOPS, %s GB of card memory" % [
		machine.name, UiKit.number(machine.speed_tflops), UiKit.number(machine.memory_gb)]
	form.show_machine(_state, machine.id)
	_show(Open.FORM)
	if is_inside_tree():
		form.start_button.grab_focus(true)


func _on_place(index: int) -> void:
	if is_busy():
		return
	var was_open: bool = _open != Open.NONE and index == selected
	_select(index)
	if _machine_at(index) == null:
		_show(Open.NONE)
		go_wanted.emit("workshop")
	else:
		_show(Open.NONE if was_open else Open.KEYS)


## Moves the selection. Open keys follow it to a different machine.
func _move_to(index: int) -> void:
	_select(index)
	if _open == Open.KEYS:
		_show(Open.NONE if _machine_at(index) == null else Open.KEYS)


func _select(index: int) -> void:
	selected = clampi(index, 0, places.size() - 1)
	_show_selection()


func _show_selection() -> void:
	for place: RackPlace in places:
		place.is_selected = place.index == selected and not _state.machines.is_empty()


func _machine_at(index: int) -> Machine:
	return null if _state == null or index >= _state.machines.size() else _state.machines[index]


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


# ---------------------------------------------------------------- the picture

func _beside_paper(area: Rect2) -> Rect2:
	if _open != Open.FORM and _open != Open.RUN:
		return area
	var paper: Rect2 = paper_rect(selected, size)
	if paper.get_center().x > size.x / 2.0:
		area.size.x = paper.position.x
	else:
		area.position.x = paper.end.x
		area.size.x = size.x - paper.end.x
	return area


func _layout() -> void:
	for place: RackPlace in places:
		var rect: Rect2 = place_rect(place.index, size)
		place.position = rect.position
		place.size = rect.size
	keys.position = key_rect(selected, size).position
	keys.size = KeyBox.SIZE
	for paper: RackPaper in [form_paper, run_paper]:
		if paper == null:
			continue
		paper.reset_size()
		var area: Rect2 = paper_rect(selected, size)
		paper.position = area.position + Vector2(0.0, maxf((area.size.y - paper.size.y) / 2.0, 0.0)).floor()
	empty_sign.reset_size()
	empty_sign.position = (origin(size) + Vector2(BASE.x / 2.0 - empty_sign.size.x / 2.0, 104.0)).round()
	_cable.queue_redraw()


## The cable from the machine to its box of keys.
func _paint_cable(ink: Ink) -> void:
	if _open != Open.KEYS:
		return
	var box: Rect2 = key_rect(selected, size)
	var machine: Rect2 = machine_rect(selected, size)
	var is_right: bool = box.position.x > machine.position.x
	var from: Vector2 = Vector2(machine.end.x - 18.0 if is_right else machine.position.x + 4.0,
			machine.position.y + 64.0)
	var to: Vector2 = Vector2(box.position.x + 4.0 if is_right else box.end.x - 4.0,
			box.position.y + 40.0)
	var wide: float = to.x - from.x
	ink.edge(PackedVector2Array([
		from, from + Vector2(wide * 0.3, -9.0), from + Vector2(wide * 0.65, 8.0), to,
	]), Tone.NIGHT_0, 5.0, false)


func _make_sign() -> void:
	empty_sign = PanelContainer.new()
	empty_sign.theme = PaperTheme.build()
	empty_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_sign.add_theme_stylebox_override("panel", Metal.sheet(Metal.PLATE, 18.0))
	var body: VBoxContainer = UiKit.column(Palette.S8)
	empty_sign.add_child(body)
	body.add_child(UiKit.label("The rack is empty", "HeadLabel"))
	var text: Label = UiKit.paragraph("Each PC that you finish stands here. Buy its parts at the "
			+ "computer, and build it in the workshop. Then give it a job at the rack.")
	text.custom_minimum_size.x = 380.0
	body.add_child(text)
	# The places below the sign still get each click.
	for part: Control in [body, text]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(empty_sign)
