class_name MachineView
extends Control
## The picture of one machine on its shelf. The side of the case is open, so the real
## parts show. It plays the start, the stop, and the loss of power of the machine.

enum Mode { OFF, WAITING, STARTING, ON }

## The largest scale of a machine in the room, in pixels for each millimeter.
const SCALE: float = 0.25
## The length of the first start. The sound of a start has this length.
const START_SECONDS: float = 6.0
## The length of a start after the first one.
const RESTART_SECONDS: float = 1.5
## The time in which the fans stop after the breaker trips.
const TRIP_SECONDS: float = 2.7
## The second of the first start at which the lights of each type of part come on.
const LIGHT_SECONDS: Dictionary[String, float] = {
	"psu": 1.8, "motherboard": 2.3, "cpu": 2.7, "cooler": 2.7, "memory": 3.1, "storage": 3.5,
	"gpu": 3.9, "case": 4.3,
}
## The second of the first start at which the light on the wall starts to grow.
const WALL_SECONDS: float = 4.6
## The picture of a card lies this many millimeters below its place on the board. Thus it
## does not cover the cooler.
const CARD_DROP: float = 90.5
## The load of each type of part for each job: idle, train, serve.
const LOADS: Dictionary[String, Array] = {
	"gpu": [0.06, 0.8, 0.5], "cpu": [0.06, 0.5, 0.35], "memory": [0.06, 0.7, 0.45],
	"storage": [0.0, 0.25, 0.5], "motherboard": [0.06, 0.6, 0.4], "case": [0.06, 0.7, 0.45],
	"cooler": [0.06, 0.5, 0.35],
}
const FANS: Array[float] = [0.3, 1.0, 0.6]

var _views: Array[PartView] = []
## The ids of the parts of the build that the picture shows.
var _shown: PackedStringArray = PackedStringArray()
var _scale: float = SCALE
var _mode: Mode = Mode.OFF
## The seconds since the start began.
var _seconds: float = 0.0
## The seconds until a start begins.
var _wait: float = 0.0
## The length of the start that plays now.
var _length: float = START_SECONDS
var _job: Machine.Job = Machine.Job.IDLE
## The load of the power supply, from 0 to 1.
var _supply: float = 0.0
## How much the heat of the machine adds to the load of the cards, from 0 to 1.
var _heat: float = 0.0
## The light on the wall behind the machine, from 0 to 1.
var _wall: float = 0.0
var _clock: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Shows the parts of this build. It makes new pictures only after a change of the parts.
## `room` is the largest size of the picture in pixels.
func show_build(build: PcBuild, room: Vector2) -> void:
	var ids: PackedStringArray = PackedStringArray()
	for part: Part in build.all_parts():
		ids.append(part.id)
	if ids == _shown and not _views.is_empty():
		return
	_shown = ids
	for view: PartView in _views:
		remove_child(view)
		view.queue_free()
	_views.clear()
	var cases: Array[Part] = build.parts_in("case")
	if cases.is_empty():
		return
	var real: Vector2 = PartView.size_mm(cases[0])
	_scale = minf(SCALE, minf(room.x / real.x, room.y / real.y))
	size = real * _scale
	var in_case: Dictionary[String, Rect2] = PartView.slots_mm(cases[0])
	_add(cases[0], Vector2.ZERO)
	for board: Part in build.parts_in("motherboard"):
		var at: Vector2 = in_case["motherboard"].position
		var on_board: Dictionary[String, Rect2] = PartView.slots_mm(board)
		_add(board, at)
		var kits: Array[Part] = build.parts_in("memory")
		for index: int in kits.size():
			# The sticks stand in their slots, so the picture of the kit turns.
			var high: float = PartView.size_mm(kits[index]).y
			var view: PartView = _add(
					kits[index],
					at + on_board["memory"].position + Vector2(high + float(index) * 19.0, 0.0))
			view.pivot_offset = Vector2(PartView.PAD, PartView.PAD)
			view.rotation = PI / 2.0
		for chip: Part in build.parts_in("cpu"):
			_add(chip, at + on_board["cpu"].position)
		for cooler: Part in build.parts_in("cooler"):
			_add(cooler, at + on_board["cooler"].get_center() - PartView.size_mm(cooler) / 2.0)
		var cards: Array[Part] = build.parts_in("gpu")
		for index: int in cards.size():
			var slot: String = "gpu_%d" % index
			var place: Vector2 = on_board.get(slot, on_board.get("gpu_0", Rect2())).position
			# A card with no slot of its own lies a small distance below the card before it.
			var drop: float = CARD_DROP + (0.0 if on_board.has(slot) else float(index) * 20.0)
			_add(cards[index], at + place + Vector2(0.0, drop))
	for supply: Part in build.parts_in("psu"):
		_add(supply, in_case["psu"].position)
	var drives: Array[Part] = build.parts_in("storage")
	for index: int in drives.size():
		_add(
				drives[index],
				in_case["storage"].position + Vector2(float(index) * 8.0, float(index) * -9.0))
	_apply_work()
	_apply_clock()
	queue_redraw()


## The job, the load of the power supply from 0 to 1, and the heat of the machine from 0 to 1.
func set_work(job: Machine.Job, supply_share: float, heat: float) -> void:
	_job = job
	_supply = clampf(supply_share, 0.0, 1.0)
	_heat = clampf(heat, 0.0, 1.0)
	_apply_work()


## Starts the machine after `delay` seconds. The first start is long and plays in order:
## the fans, the lights of each part, and then the light on the wall.
func power_on(first: bool, delay: float = 0.0) -> void:
	_length = START_SECONDS if first else RESTART_SECONDS
	_wait = maxf(delay, 0.0)
	_mode = Mode.WAITING
	set_process(true)


## Stops the machine. With `tripped`, all lights go out at once and the fans turn down
## in `TRIP_SECONDS`.
func power_off(tripped: bool) -> void:
	_mode = Mode.OFF
	for view: PartView in _views:
		if tripped:
			view.spin_seconds = TRIP_SECONDS / maxf(view.fan_spin(), 0.05)
			view.go_dark()
		else:
			view.spin_seconds = 1.6
		view.powered = false
	if tripped:
		_wall = 0.0
	set_process(true)


## Ends each change at once. A machine that starts is on, with no sequence.
func settle() -> void:
	if _mode == Mode.WAITING or _mode == Mode.STARTING:
		_finish_start()
	_wall = 1.0 if _mode == Mode.ON else 0.0
	for view: PartView in _views:
		view.settle()


func set_clock_speed(speed: float) -> void:
	_clock = speed
	_apply_clock()


func mode() -> Mode:
	return _mode


## True from the start of the machine until all its lights are on.
func is_starting() -> bool:
	return _mode == Mode.WAITING or _mode == Mode.STARTING


## The pictures of the parts, from the back to the front.
func part_views() -> Array[PartView]:
	return _views


## The color of the light that the machine puts on the wall. Its opacity is the level.
func wall_light() -> Color:
	var load: float = _card_load()
	return Palette.fade(Palette.load_color(load), _wall * (0.5 + 0.5 * load))


func _process(delta: float) -> void:
	match _mode:
		Mode.WAITING:
			_wait -= delta
			if _wait <= 0.0:
				_begin_start()
		Mode.STARTING:
			_seconds += delta
			var pace: float = _length / START_SECONDS
			for view: PartView in _views:
				var at: float = LIGHT_SECONDS.get(view.part.type, 2.0)
				if not view.lit and _seconds >= at * pace:
					view.lit = true
			var grown: float = inverse_lerp(WALL_SECONDS * pace, _length, _seconds)
			_wall = maxf(_wall, clampf(grown, 0.0, 1.0))
			if _seconds >= _length:
				_finish_start()
		Mode.OFF:
			_wall = move_toward(_wall, 0.0, delta * 2.5)
			if _wall == 0.0:
				set_process(false)
		Mode.ON:
			_wall = move_toward(_wall, 1.0, delta * 2.5)
			if _wall == 1.0:
				set_process(false)


func _draw() -> void:
	# The power cable goes from the back of the case to the strip on the wall.
	var from: Vector2 = Vector2(2.0, size.y - 38.0)
	var cable: PackedVector2Array = PackedVector2Array([
		from, from + Vector2(-6.0, 3.0), from + Vector2(-8.0, 13.0), from + Vector2(-5.0, 21.0),
	])
	draw_polyline(cable, Palette.RUBBER, 2.0, true)
	draw_rect(Rect2(from + Vector2(-8.0, 19.0), Vector2(6.0, 5.0)), Palette.RUBBER)


## The fans start. The lights stay off until their time comes.
func _begin_start() -> void:
	_mode = Mode.STARTING
	_seconds = 0.0
	_apply_work()
	for view: PartView in _views:
		view.spin_seconds = 2.4 * _length / START_SECONDS
		view.lit = false
		view.powered = true


func _finish_start() -> void:
	_mode = Mode.ON
	_wall = 1.0
	for view: PartView in _views:
		view.spin_seconds = 1.6
		view.lit = true
		view.powered = true
	_apply_work()


func _add(part: Part, at_mm: Vector2) -> PartView:
	var view: PartView = PartView.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.part = part
	view.px_per_mm = _scale
	view.size = PartView.size_mm(part) * _scale + Vector2(PartView.PAD, PartView.PAD) * 2.0
	view.position = at_mm * _scale - Vector2(PartView.PAD, PartView.PAD)
	add_child(view)
	_views.append(view)
	return view


## The load of the cards now. A hot room makes the cards work harder for the same result.
func _card_load() -> float:
	var loads: Array = LOADS["gpu"]
	var base: float = loads[_job]
	return base if _job == Machine.Job.IDLE else minf(base + 0.2 * _heat, 1.0)


func _apply_work() -> void:
	for view: PartView in _views:
		var type: String = view.part.type
		view.fan_speed = FANS[_job]
		if type == "psu":
			view.load = _supply
		elif type == "gpu":
			view.load = _card_load()
		elif LOADS.has(type):
			var loads: Array = LOADS[type]
			view.load = loads[_job]


func _apply_clock() -> void:
	for view: PartView in _views:
		view.clock_speed = _clock
