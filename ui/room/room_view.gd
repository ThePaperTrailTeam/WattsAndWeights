class_name RoomView
extends Control
## The garage. It shows the state of the game and never changes it.
##
## Give it the state with `bind`, and the speed of the clock with `set_clock_speed`.
## It fills its parent. The top bar is above it and is not a part of it.

## The player clicked a machine. `selected_machine_id` has the same id.
signal machine_selected(machine_id: int)
signal bench_selected
signal breaker_selected

## The seconds after a reset of the breaker at which the first machine starts.
const RESET_FIRST: float = 0.7
## The seconds between the starts of two machines after a reset.
const RESET_STEP: float = 0.4
## The lamp comes on with a flicker. Each pair is a second and the level from that second.
const FLICKER: Array[Vector2] = [
	Vector2(0.0, 0.7), Vector2(0.07, 0.05), Vector2(0.16, 0.9), Vector2(0.28, 0.25),
	Vector2(0.34, 1.0),
]

## The machine with the outline of a selection, or 0 for none.
var selected_machine_id: int = 0:
	set(value):
		selected_machine_id = value
		for id: int in _spots:
			_spots[id].selected = id == value

## False if a different control tells the player the next step.
var has_bench_sign: bool = true

var _state: GameState
var _speed: float = 1.0
var _backdrop: GarageBackdrop
var _sky: SkyWindow
var _clock: WallClock
var _machine_layer: Control
var _light: RoomLight
var _ui: Control
var _bench_spot: Hotspot
var _breaker_spot: Hotspot
var _bench_hint: PanelContainer
var _breaker_hint: PanelContainer
var _machines: Dictionary[int, MachineView] = {}
var _tags: Dictionary[int, MachineTag] = {}
var _spots: Dictionary[int, Hotspot] = {}
## The index of the place of each machine. A machine keeps its place.
var _places: Dictionary[int, int] = {}
## The ids of the machines that started one time or more.
var _started: Dictionary[int, bool] = {}
var _breaker_shown: bool = true
## The hour of the day that the window and the clock show, from 0 to 24.
var _hour: float = 22.0
var _lamp: float = 1.0
## The seconds since the lamp came on, for the flicker.
var _lamp_seconds: float = 10.0
## The ids of the machines that play their start now.
var _starting: Dictionary[int, bool] = {}


func _init() -> void:
	clip_contents = true
	_backdrop = GarageBackdrop.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_sky = SkyWindow.new()
	add_child(_sky)
	_clock = WallClock.new()
	add_child(_clock)
	_machine_layer = _layer()
	_light = RoomLight.new()
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_light)
	_ui = _layer()
	_bench_spot = _spot("Workbench: build a PC.", bench_selected.emit)
	_breaker_spot = _spot("", breaker_selected.emit)
	_bench_hint = _hint("workbench", "Click the workbench to build your first PC.", Palette.AMBER)
	_breaker_hint = _hint("power", "The breaker is off. Click the panel to reset it.", Palette.BAD)
	_breaker_hint.visible = false
	resized.connect(_layout)
	_layout()


func _ready() -> void:
	_layout()


## Shows this state from now on. The machines of the state are on at once, with no start.
func bind(state: GameState) -> void:
	if _state != null and _state.changed.is_connected(_sync):
		_state.changed.disconnect(_sync)
	for id: int in _machines.keys():
		_remove(id)
	_started.clear()
	_state = state
	_state.changed.connect(_sync)
	_breaker_shown = _state.breaker_on
	_lamp = 1.0 if _state.breaker_on else 0.0
	_lamp_seconds = 10.0
	_hour = fposmod(float(_state.hour), 24.0)
	for machine: Machine in _state.machines:
		_started[machine.id] = true
	_sync()
	for id: int in _machines:
		_machines[id].settle()
	_show_light()


## The speed of the game clock. With 0, the fans and the dust do not move.
## From 30, the room shows a time-lapse.
func set_clock_speed(speed: float) -> void:
	_speed = maxf(speed, 0.0)
	_light.motion = _speed
	for id: int in _machines:
		_machines[id].set_clock_speed(_speed)


## The picture of one machine, or null.
func machine_view(machine_id: int) -> MachineView:
	return _machines.get(machine_id)


## The tag of one machine, or null.
func machine_tag(machine_id: int) -> MachineTag:
	return _tags.get(machine_id)


## The click area of one machine, or null.
func machine_spot(machine_id: int) -> Hotspot:
	return _spots.get(machine_id)


func bench_spot() -> Hotspot:
	return _bench_spot


func breaker_spot() -> Hotspot:
	return _breaker_spot


## True while the room tells the player to click the workbench.
func shows_bench_hint() -> bool:
	return _bench_hint.visible


## True while the room tells the player to click the breaker panel.
func shows_breaker_hint() -> bool:
	return _breaker_hint.visible


## The index of the place of one machine on the shelves, or -1.
func place_of(machine_id: int) -> int:
	return _places.get(machine_id, -1)


## The lamp above the workbench now, from 0 for off to 1 for on.
func lamp_level() -> float:
	return _lamp


## The hour of the day that the window shows, from 0 to 24.
func shown_hour() -> float:
	return _hour


## The text, the icon, the color, and the progress of the job of a machine, for its tag.
## The progress is negative if the machine has no training run.
static func job_line(machine: Machine, run: TrainingRun, breaker_on: bool) -> Dictionary:
	if not breaker_on:
		return {"text": "No power", "icon": "power", "color": Palette.BAD, "progress": -1.0}
	if not machine.is_on:
		return {"text": "Off", "icon": "warning", "color": Palette.WARN, "progress": -1.0}
	match machine.job:
		Machine.Job.TRAIN:
			var done: float = 0.0 if run == null else run.progress()
			return {
				"text": "Training %d %%" % floori(done * 100.0), "icon": "train",
				"color": Palette.AMBER_HIGH, "progress": done,
			}
		Machine.Job.SERVE:
			return {"text": "Serving", "icon": "users", "color": Palette.GOOD, "progress": -1.0}
	return {"text": "Idle", "icon": "pause", "color": Palette.TEXT_DIM, "progress": -1.0}


func _process(delta: float) -> void:
	_move_hour(delta)
	_lamp_seconds += delta
	if _state != null and _state.breaker_on:
		for step: Vector2 in FLICKER:
			if _lamp_seconds >= step.x:
				_lamp = step.y
	# The tag of a machine says "Starting" until the start ends.
	for id: int in _starting.keys():
		if not _machines.has(id):
			_starting.erase(id)
		elif not _machines[id].is_starting():
			_starting.erase(id)
			_show_tag(_state.find_machine(id))
	_sky.time += delta * minf(_speed, 3.0)
	_sky.hour = _hour
	_clock.hour = _hour
	_show_light()


## Moves the hour of the window to the hour of the game. A fast clock does not move it
## faster than the limit of the time-lapse, so the light does not go on and off.
func _move_hour(delta: float) -> void:
	if _state == null:
		return
	var rate: float = SimClock.HOURS_PER_SECOND * _speed
	if rate >= RoomPlan.HOURS_PER_SECOND_MAX:
		_hour = fposmod(_hour + RoomPlan.HOURS_PER_SECOND_MAX * delta, 24.0)
		return
	var gap: float = wrapf(float(_state.hour) - _hour, -12.0, 12.0)
	_hour = fposmod(_hour + rate * delta + gap * minf(delta * 2.0, 1.0), 24.0)


## Gives the light of the room the values of this frame.
func _show_light() -> void:
	_light.hour = _hour
	_light.lamp = _lamp
	var places: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var running: bool = false
	for id: int in _machines:
		var cell: Rect2 = RoomPlan.place(_places[id])
		places.append(Vector2(cell.get_center().x, cell.end.y - _machines[id].size.y / 2.0))
		colors.append(_machines[id].wall_light())
		running = running or _machines[id].mode() == MachineView.Mode.ON
	_light.spot_places = places
	_light.spot_colors = colors
	_light.screen = 1.0 if running else 0.0
	if _state != null:
		_light.power = _state.breaker_on
		_light.heat = clampf(_state.power_watts() / RoomPower.LIMIT_W, 0.0, 1.0)


## Makes the room agree with the state. It comes after each change of the state.
func _sync() -> void:
	for id: int in _machines.keys():
		if _state.find_machine(id) == null:
			_remove(id)
	for machine: Machine in _state.machines:
		if not _machines.has(machine.id):
			_add(machine)
	var tripped: bool = _breaker_shown and not _state.breaker_on
	var reset: bool = not _breaker_shown and _state.breaker_on
	_breaker_shown = _state.breaker_on
	_backdrop.breaker_on = _state.breaker_on
	if tripped:
		# All is dark at once. Only the window and the light of the panel stay.
		_lamp = 0.0
	if reset:
		_lamp_seconds = 0.0
	var room_c: float = _state.temperature()
	var order: Array[int] = []
	order.assign(_machines.keys())
	order.sort_custom(func(a: int, b: int) -> bool: return _places[a] < _places[b])
	var rank: int = 0
	for id: int in order:
		var machine: Machine = _state.find_machine(id)
		var view: MachineView = _machines[id]
		view.show_build(machine.build, RoomPlan.CELL - Vector2(10.0, 4.0))
		_place(id)
		var share: float = 0.0
		if machine.supply_watts > 0.0:
			share = machine.watts() / machine.supply_watts
		view.set_work(machine.job, share, clampf(inverse_lerp(
				RoomPower.HOT_C, RoomPower.SLOWEST_C, machine.temperature(room_c)), 0.0, 1.0))
		var is_off: bool = view.mode() == MachineView.Mode.OFF
		if machine.is_on and is_off:
			# After a reset, the machines start one after the other.
			var delay: float = RESET_FIRST + float(rank) * RESET_STEP if reset else 0.0
			view.power_on(not _started.has(id), delay)
			_started[id] = true
			rank += 1
		elif not machine.is_on and not is_off:
			view.power_off(tripped)
		_show_tag(machine)
	_bench_hint.visible = has_bench_sign and _state.machines.is_empty() and _state.breaker_on
	_breaker_hint.visible = not _state.breaker_on
	# The room is dark with no power, so the tags are less bright.
	for id: int in _tags:
		_tags[id].modulate.a = 1.0 if _state.breaker_on else 0.6
	_breaker_spot.tooltip_text = _breaker_text()


func _breaker_text() -> String:
	if not _state.breaker_on:
		return "Breaker panel: the power is off. Click to turn it on."
	return "Breaker panel: the machines use %d W of %d W." % [
		ceili(_state.power_watts()), floori(RoomPower.LIMIT_W),
	]


func _show_tag(machine: Machine) -> void:
	var line: Dictionary = job_line(machine, _state.find_run(machine.id), _state.breaker_on)
	var view: MachineView = _machines[machine.id]
	if machine.is_on and view.is_starting():
		line = {"text": "Starting", "icon": "power", "color": Palette.CYAN, "progress": -1.0}
		_starting[machine.id] = true
	_tags[machine.id].show_job(
			machine.name, line["text"], line["icon"], line["color"], line["progress"])
	_spots[machine.id].tooltip_text = "%s: %s. It uses %d W." % [
		machine.name, (line["text"] as String).to_lower(), ceili(machine.watts()),
	]


func _add(machine: Machine) -> void:
	var taken: Array[int] = []
	taken.assign(_places.values())
	var index: int = 0
	while taken.has(index) and index < RoomPlan.place_count() - 1:
		index += 1
	_places[machine.id] = index
	var view: MachineView = MachineView.new()
	view.set_clock_speed(_speed)
	_machine_layer.add_child(view)
	_machines[machine.id] = view
	var tag: MachineTag = MachineTag.new()
	_ui.add_child(tag)
	_tags[machine.id] = tag
	var id: int = machine.id
	var spot: Hotspot = Hotspot.new()
	spot.selected = id == selected_machine_id
	spot.pressed.connect(func() -> void:
		selected_machine_id = id
		machine_selected.emit(id))
	_ui.add_child(spot)
	_spots[id] = spot


func _remove(id: int) -> void:
	for node: Node in [_machines[id], _tags[id], _spots[id]]:
		node.get_parent().remove_child(node)
		node.queue_free()
	_machines.erase(id)
	_tags.erase(id)
	_spots.erase(id)
	_places.erase(id)
	if selected_machine_id == id:
		selected_machine_id = 0


## Puts one machine, its tag, and its click area on their place.
func _place(id: int) -> void:
	var origin: Vector2 = RoomPlan.origin(size)
	var cell: Rect2 = RoomPlan.place(_places[id])
	var view: MachineView = _machines[id]
	var corner: Vector2 = Vector2(cell.get_center().x - view.size.x / 2.0, cell.end.y - view.size.y)
	view.position = (origin + corner).round()
	var tag: Rect2 = RoomPlan.tag(_places[id])
	_tags[id].position = origin + tag.position
	_tags[id].size = tag.size
	var top: float = cell.end.y - view.size.y - 5.0
	_spots[id].position = origin + Vector2(cell.position.x + 2.0, top)
	_spots[id].size = Vector2(cell.size.x - 4.0, tag.end.y + 3.0 - top)


func _layout() -> void:
	var origin: Vector2 = RoomPlan.origin(size)
	var frame: Vector2 = Vector2(SkyWindow.FRAME, SkyWindow.FRAME)
	_sky.position = origin + RoomPlan.WINDOW.position - frame
	_sky.size = RoomPlan.WINDOW.size + frame * 2.0
	var radius: Vector2 = Vector2(RoomPlan.CLOCK_RADIUS, RoomPlan.CLOCK_RADIUS)
	_clock.position = origin + RoomPlan.CLOCK - radius
	_clock.size = radius * 2.0
	_bench_spot.position = origin + RoomPlan.BENCH.position
	_bench_spot.size = RoomPlan.BENCH.size
	_breaker_spot.position = origin + RoomPlan.BREAKER.position - Vector2(4.0, 4.0)
	_breaker_spot.size = RoomPlan.BREAKER.size + Vector2(8.0, 8.0)
	_bench_hint.reset_size()
	_breaker_hint.reset_size()
	_bench_hint.position = origin + Vector2(RoomPlan.BENCH.position.x, 616.0)
	_breaker_hint.position = origin + Vector2(
			RoomPlan.BREAKER.end.x + 12.0, RoomPlan.BREAKER.position.y + 34.0)
	for id: int in _machines:
		_place(id)


## A layer that fills the room and lets each click through.
func _layer() -> Control:
	var layer: Control = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func _spot(tip: String, action: Callable) -> Hotspot:
	var spot: Hotspot = Hotspot.new()
	spot.tooltip_text = tip
	spot.pressed.connect(action)
	_ui.add_child(spot)
	return spot


## A short line that says what to do next.
func _hint(icon_kind: String, text: String, color: Color) -> PanelContainer:
	var hint: PanelContainer = PanelContainer.new()
	hint.theme_type_variation = "Tag"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(row)
	var icon: Icon = Icon.new()
	icon.kind = icon_kind
	icon.color = color
	icon.side = 16
	row.add_child(icon)
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = "SmallLabel"
	label.add_theme_color_override("font_color", Palette.TEXT)
	row.add_child(label)
	_ui.add_child(hint)
	return hint
