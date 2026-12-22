class_name MachineArt
extends Control
## The picture of one machine with its side open, in the flat style of version 0.2.
## It puts each part of a build at its place in the case, with the rules of `PartSizes`.
## Memory, graphics cards, and drives show their thin edge, as in a real case.
##
## The machine makes its pictures after a change of the build or of the scale, and at no
## other time. While it works, only the fans turn and the lights change.

## The length of a start. The sound `pc_start.wav` has this length.
const START_SECONDS: float = 6.0
## The time in which the fans stop.
const STOP_SECONDS: float = 2.7
## The second of a start at which the lights of each type of part come on.
const LIGHT_SECONDS: Dictionary[String, float] = {
	"psu": 1.8, "motherboard": 2.3, "cpu": 2.7, "cooler": 2.7, "memory": 3.1, "storage": 3.5,
	"gpu": 3.9, "case": 4.3,
}
## The turns of a fan in one second with no load and at full load.
const FAN_IDLE: float = 0.6
const FAN_FULL: float = 2.2

## The parts of the machine. Call `refresh` after a change inside the same build.
var build: PcBuild:
	set(value):
		build = value
		refresh()
## Pixels for each millimeter. With 0, the machine fills the control.
var px_per_mm: float = 0.25:
	set(value):
		if px_per_mm != value:
			px_per_mm = value
			refresh()
## True for a machine that is on. A change is at once, with no start and no fans that
## turn down: use `start` and `stop` for those.
var powered: bool = false:
	set(value):
		_starting = false
		set_process(false)
		powered = value
		_apply()
## The machine is too hot. The case shows red lines of hot air.
var hot: bool = false:
	set(value):
		hot = value
		_apply()
## The room has no light. Only the outline of the case shows.
var dark: bool = false:
	set(value):
		dark = value
		_apply()
## The work of the machine, from 0 to 1.
var load: float = 0.0:
	set(value):
		load = clampf(value, 0.0, 1.0)
		_apply()

var _arts: Array[PartArt] = []
var _starting: bool = false
var _seconds: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and px_per_mm <= 0.0:
		refresh()


func _process(delta: float) -> void:
	advance(delta)


## Starts the machine: the fans turn first, then the lights of each part come on in
## order. It takes `START_SECONDS`.
func start() -> void:
	powered = true
	_starting = true
	_seconds = 0.0
	for art: PartArt in _arts:
		art.spin_seconds = PartArt.START_SECONDS
		art.lit = false
	set_process(true)


## Stops the machine: all lights go out at once, and the fans turn down in `STOP_SECONDS`.
func stop() -> void:
	for art: PartArt in _arts:
		art.spin_seconds = STOP_SECONDS
	powered = false


func is_starting() -> bool:
	return _starting


## The pictures of the parts, from the back to the front.
func arts() -> Array[PartArt]:
	return _arts


## The pixels for each millimeter that the machine uses now.
func scale_now() -> float:
	if px_per_mm > 0.0 or build == null or build.parts_in("case").is_empty():
		return maxf(px_per_mm, 0.01)
	var real: Vector2 = PartSizes.size_mm(build.parts_in("case")[0], PartSizes.View.FREE)
	return maxf(minf(size.x / real.x, size.y / real.y), 0.01)


## Moves a start by some seconds.
func advance(delta: float) -> void:
	if not _starting:
		set_process(false)
		return
	_seconds += delta
	for art: PartArt in _arts:
		if not art.lit and _seconds >= float(LIGHT_SECONDS.get(art.part.type, 2.0)):
			art.lit = true
	if _seconds >= START_SECONDS:
		_starting = false
		for art: PartArt in _arts:
			art.lit = true
		set_process(false)


## Makes the pictures of the parts again. Call it after a part goes in or out of the build.
func refresh() -> void:
	for art: PartArt in _arts:
		remove_child(art)
		art.free()
	_arts.clear()
	if build == null or build.parts_in("case").is_empty():
		custom_minimum_size = Vector2.ZERO
		return
	var box: Part = build.parts_in("case")[0]
	var scale_px: float = scale_now()
	if px_per_mm > 0.0:
		size = PartSizes.size_mm(box, PartSizes.View.FREE) * scale_px
		custom_minimum_size = size
	_add(box, PartSizes.View.FREE, Vector2.ZERO, scale_px)
	for supply: Part in build.parts_in("psu"):
		_add(supply, PartSizes.View.FREE, PartSizes.place_in_case(box, "psu", 0).position, scale_px)
	var drives: Array[Part] = build.parts_in("storage")
	for index: int in drives.size():
		_add(drives[index], PartSizes.View.INSTALLED, PartSizes.place_in_case(box, "storage", index).position, scale_px)
	for board: Part in build.parts_in("motherboard"):
		var at: Vector2 = PartSizes.place_in_case(box, "motherboard", 0).position
		_add(board, PartSizes.View.FREE, at, scale_px)
		for chip: Part in build.parts_in("cpu"):
			_add(chip, PartSizes.View.FREE, at + PartSizes.cpu_place(board).position, scale_px)
		# The sticks of all kits together fill the slots in the order of `memory_places`.
		var kits: Array[Part] = build.parts_in("memory")
		var sticks: int = 0
		for kit: Part in kits:
			sticks += PartSizes.stick_count(kit)
		var order: PackedInt32Array = PartSizes.memory_places(board, sticks)
		var next: int = 0
		for kit: Part in kits:
			var used: PackedInt32Array = order.slice(next, next + PartSizes.stick_count(kit))
			next += PartSizes.stick_count(kit)
			if used.is_empty():
				continue
			var art: PartArt = _add(kit, PartSizes.View.INSTALLED,
					at + Vector2(PartSizes.memory_x(board), PartSizes.MEMORY_Y), scale_px)
			art.places = used
			art.size = art.get_minimum_size()
		for cooler: Part in build.parts_in("cooler"):
			_add(cooler, PartSizes.View.FREE, at + PartSizes.cooler_place(board, cooler).position, scale_px)
		var cards: Array[Part] = build.parts_in("gpu")
		for index: int in cards.size():
			_add(cards[index], PartSizes.View.INSTALLED, at + PartSizes.card_slot(board, index), scale_px)
	_apply()
	if _starting:
		for art: PartArt in _arts:
			art.lit = _seconds >= float(LIGHT_SECONDS.get(art.part.type, 2.0))


func _add(part: Part, view: PartSizes.View, at_mm: Vector2, scale_px: float) -> PartArt:
	var art: PartArt = PartArt.new()
	art.part = part
	art.view = view
	art.px_per_mm = scale_px
	art.size = art.get_minimum_size()
	art.position = at_mm * scale_px - Vector2(PartArt.PAD, PartArt.PAD)
	add_child(art)
	_arts.append(art)
	return art


## Gives the state of the machine to each part. A part ignores a value that it has.
func _apply() -> void:
	for art: PartArt in _arts:
		art.dark = dark
		# In the dark, only the outline of the case shows.
		art.visible = not dark or art.part.type == "case"
		art.load = load
		art.fan_speed = lerpf(FAN_IDLE, FAN_FULL, load)
		art.hot = hot and art.part.type == "case"
		art.powered = powered
		if not _starting:
			art.lit = true
