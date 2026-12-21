extends Control
## The garage with a state of test values. It needs no save and no other screen.
## Set the properties to see each situation, for example with `tools/shot.gd`:
## `machines=8 hour=22 breaker_on=false speed=1 settle=true`.
## In a window: click the workbench for a new machine, a machine for its next job, and the
## breaker panel to turn the power off and on.

const NAMES: Array[String] = [
	"Old Faithful", "The Heater", "Parrot Farm", "Unit 4", "Brenda", "The Loud One",
	"Spare Parts", "Number 8",
]
const CARDS: Array[String] = ["gtx_1060_6gb", "rtx_2060", "gtx_1080_ti"]

## The number of machines at the start, from 0 to 8.
@export var machines: int = 3
## The hour of the day at the start, from 0 to 23.
@export var hour: int = 22
@export var breaker_on: bool = true
## The speed of the clock: 0, 0.5, 1, 3, 10, 30, or 100.
@export var speed: float = 1.0
## With true, each start and stop is at its end at once. Use it for a still picture.
@export var settle: bool = true
## With true, the room shows two events.
@export var events: bool = false

var _state: GameState
var _room: RoomView
var _toast: EventToast
var _clock: SimClock = SimClock.new()


func _ready() -> void:
	if not has_theme_stylebox("panel", "Card"):
		get_window().theme = ThemeBuilder.build()
	_state = GameState.create(Catalog.load_dir("res://data/parts"), 1)
	_state.hour = hour
	for index: int in clampi(machines, 0, GameState.MAX_MACHINES):
		_add_machine(index)
	if not breaker_on:
		_state.breaker_on = false
		for machine: Machine in _state.machines:
			machine.is_on = false

	var bar: PanelContainer = PanelContainer.new()
	bar.theme_type_variation = "Bar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0, 56)
	add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.S24)
	bar.add_child(row)
	var samples: Dictionary[String, String] = {
		"cash": "$ 1,250", "power": "%d / 3,680 W" % ceili(_state.power_watts()),
		"temperature": "%.1f C" % _state.temperature(), "date": _state.date_text(),
	}
	for kind: String in samples:
		var pair: HBoxContainer = HBoxContainer.new()
		pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var icon: Icon = Icon.new()
		icon.kind = kind
		icon.color = Palette.AMBER
		pair.add_child(icon)
		var label: Label = Label.new()
		label.theme_type_variation = "NumberLabel"
		label.text = samples[kind]
		pair.add_child(label)
		row.add_child(pair)

	_room = RoomView.new()
	_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_room.offset_top = 56.0
	add_child(_room)
	move_child(_room, 0)
	_room.set_clock_speed(speed)
	_room.bind(_state)
	_room.bench_selected.connect(_on_bench)
	_room.breaker_selected.connect(_on_breaker)
	_room.machine_selected.connect(_on_machine)
	_toast = EventToast.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast.offset_top = 56.0
	add_child(_toast)
	if events:
		_toast.show_event(
				"Parrot 0.1 finished training with a quality of 41 of 100.\n"
				+ "The loss curve went down. This is the direction you wanted.", false)
		_toast.show_event(
				"The breaker tripped at 4,840 W. The limit is 3,680 W.\n"
				+ "The garage is quiet enough to hear your doubts.", true)
	_clock.select(SimClock.SPEEDS.find(speed))
	if not settle:
		# A still picture shows the end of each start. A window shows the start itself.
		for machine: Machine in _state.machines:
			_room.machine_view(machine.id).power_off(false)
			_room.machine_view(machine.id).settle()
			_room.machine_view(machine.id).power_on(
					true, 0.5 + float(_room.place_of(machine.id)) * 0.3)


func _process(delta: float) -> void:
	var hours: int = _clock.advance(delta)
	if hours == 0:
		return
	_state.hour += hours
	for run: TrainingRun in _state.runs:
		if _state.find_machine(run.machine_id).is_on:
			run.done_hours = fposmod(run.done_hours + float(hours), run.total_hours)
	_state.changed.emit()


func _add_machine(index: int) -> void:
	var catalog: Catalog = _state.catalog
	var build: PcBuild = PcBuild.new()
	var ids: Array[String] = [
		"meshify_c", "b450_tomahawk_max", "ryzen_5_3600" if index % 2 == 0 else "ryzen_5_1600",
		"hyper_212_black", "vengeance_lpx_16gb_3200", "samsung_860_evo_500gb", "corsair_rm750x",
		CARDS[index % CARDS.size()],
	]
	if index % 3 == 1:
		ids.append(CARDS[(index + 1) % CARDS.size()])
	for id: String in ids:
		build.place(catalog.find(id))
	var machine: Machine = Machine.new()
	machine.id = index + 1
	machine.name = NAMES[index % NAMES.size()]
	machine.build = build
	machine.is_on = _state.breaker_on
	machine.job = [Machine.Job.TRAIN, Machine.Job.SERVE, Machine.Job.IDLE, Machine.Job.TRAIN][
			index % 4]
	_state.machines.append(machine)
	if machine.job == Machine.Job.TRAIN:
		_add_run(machine, 0.18 + 0.23 * float(index % 4))


func _add_run(machine: Machine, share: float) -> void:
	var run: TrainingRun = TrainingRun.new()
	run.model = AiModel.new()
	run.model.name = "Parrot 0.%d" % machine.id
	run.model.params_b = 0.1
	run.model.tokens_b = 1.0
	run.machine_id = machine.id
	run.total_hours = 400.0
	run.done_hours = run.total_hours * share
	_state.runs.append(run)


func _on_bench() -> void:
	if _state.machines.size() < GameState.MAX_MACHINES:
		_add_machine(_state.machines.size())
		_state.changed.emit()


func _on_breaker() -> void:
	_state.breaker_on = not _state.breaker_on
	for machine: Machine in _state.machines:
		machine.is_on = _state.breaker_on
	if not _state.breaker_on:
		_toast.show_event(
				"The breaker tripped. All machines are off.\n"
				+ "The garage is quiet enough to hear your doubts.",
				true)
	_state.changed.emit()


func _on_machine(machine_id: int) -> void:
	var machine: Machine = _state.find_machine(machine_id)
	var run: TrainingRun = _state.find_run(machine_id)
	if run != null:
		_state.runs.erase(run)
	machine.job = ((machine.job + 1) % 3) as Machine.Job
	if machine.job == Machine.Job.TRAIN:
		_add_run(machine, 0.0)
	_state.changed.emit()
