@abstract
class_name MachineScene
extends GameScene
## A scene where the player goes near one PC: the rack of the garage, or the office. The papers for the
## work of this PC are at its side.

## What the player looks at: the full room or rack, or one machine with one of its papers.
enum Open { NONE, KEYS, FORM, RUN }

const NOTES: String = "res://data/text/rack.json"
## A machine with no job for this many days gets a note.
const IDLE_DAYS: int = 14
## The distance of a paper from the side of the view.
const SIDE: float = 14.0

var keys: JobPaper
var form: TrainForm
var form_paper: PaperSheet
var run_paper: RunPaper
var notes: RackNotes
## Since when each PC has no job. The two scenes share one.
var idle: IdleWatch = IdleWatch.new()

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
## The small label and the frame of the keyboard.
var _over: StatusBar.Value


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


## The PC that the papers are for, or null.
@abstract func selected_machine() -> Machine


## What is open changed: moves the camera, and lays out the areas.
@abstract func _show_open() -> void


## True if a click at this point is beside the PC and its paper.
@abstract func _is_beside(point: Vector2) -> bool


## Puts the areas and the papers at their places.
@abstract func _layout() -> void


@abstract func _paint_over(ink: Ink) -> void


func _make_content() -> void:
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	resized.connect(_layout)


## Makes the papers. The scene calls this after it has all things that lie below them.
func _make_papers() -> void:
	_over = StatusBar.Value.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.paint = _paint_over
	_content.add_child(_over)
	notes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	for problem: String in notes.errors:
		push_warning(problem)
	keys = JobPaper.new()
	keys.train_wanted.connect(_on_train)
	keys.run_wanted.connect(func() -> void: _show(Open.RUN))
	keys.models_wanted.connect(func() -> void: go_wanted.emit("computer/models"))
	keys.workshop_wanted.connect(func() -> void: go_wanted.emit("workshop/%d" % keys.machine_id))
	keys.plan_wanted.connect(func(id: int) -> void: go_wanted.emit("computer/plans/%d" % id))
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


func _papers() -> Array[PaperSheet]:
	return [keys, form_paper, run_paper]


# ---------------------------------------------------------------- the scene

func bind(state: GameState) -> void:
	_state = state
	keys.bind(state)
	_show(Open.NONE)


## Shows the papers again, in the light of the room.
func refresh() -> void:
	for paper: PaperSheet in _papers():
		paper.modulate = PaperTheme.room_light(float(_state.hour % 24), _has_light())
	_refresh_open()


func _process(_delta: float) -> void:
	var is_still: bool = stage == null or not stage.is_moving()
	if _content.visible == is_still:
		return
	_content.visible = is_still
	if is_still:
		_layout()
		if _open == Open.KEYS:
			keys.take_focus(true)


func leave() -> bool:
	return not is_busy()


func is_busy() -> bool:
	return keys.visible and keys.ask.is_asking()


func go_back() -> bool:
	if is_busy():
		keys.ask.close()
		return true
	if _open == Open.NONE:
		return false
	if _open == Open.FORM and form.go_back():
		return true
	_show(Open.NONE if _open == Open.KEYS else Open.KEYS)
	return true


## A click beside the machine and its paper is a step back. A form that is open stays.
func _gui_input(event: InputEvent) -> void:
	var push: InputEventMouseButton = event as InputEventMouseButton
	if push == null or not push.pressed or push.button_index != MOUSE_BUTTON_LEFT:
		return
	if _open == Open.KEYS and _content.visible and not is_busy() \
			and _is_beside(push.position):
		accept_event()
		_show(Open.NONE)


## The id of the selected machine, or 0 for a free place.
func selected_id() -> int:
	var machine: Machine = selected_machine()
	return 0 if machine == null else machine.id


## The kind of the note on this machine, or an empty text.
func note_kind(machine: Machine) -> String:
	if not _state.has_power(machine):
		return ""
	if not machine.is_on:
		return "off"
	if machine.temperature(_state.room_of(machine)) > RoomPower.HOT_C:
		return "hot"
	return "idle" if idle.hours(machine) >= IDLE_DAYS * 24 else ""


## True if the lamps of the room have power.
func _has_light() -> bool:
	return _state.breaker_on


# ---------------------------------------------------------------- what is open

func _show(what: Open) -> void:
	_open = what
	var machine: Machine = selected_machine()
	keys.visible = what == Open.KEYS
	form_paper.visible = what == Open.FORM
	run_paper.visible = what == Open.RUN
	if what != Open.KEYS:
		keys.ask.close()
	if machine != null and what == Open.KEYS:
		keys.show_machine(machine.id)
		_show_note(machine)
		if is_visible_in_tree():
			keys.take_focus(true)
	elif machine != null and what == Open.RUN:
		run_paper.show_run(_state, machine, _state.find_run(machine.id))
	_show_open()
	view_changed.emit()


## Follows the job of the selected machine. A machine that is gone closes all.
func _refresh_open() -> void:
	if _open == Open.NONE:
		return
	var machine: Machine = selected_machine()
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
	var machine: Machine = selected_machine()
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


## The papers hang at the right of the machine, in the middle of the height.
func _place_papers() -> void:
	for paper: PaperSheet in _papers():
		if paper == null:
			continue
		paper.reset_size()
		paper.position = Vector2(size.x - paper.size.x - SIDE,
				maxf((size.y - paper.size.y) / 2.0, SIDE)).round()
