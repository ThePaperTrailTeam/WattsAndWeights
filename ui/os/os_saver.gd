class_name OsSaver
extends Control
## The screen saver of Shutters 99. Put it above all other things of the screen, with the
## size of the screen. It counts the time with no input itself, and it starts after one
## minute. Each input ends it, and the saver takes this input, so the input does nothing
## else. It counts only while the screen shows: not in a different scene, and not after a
## breaker trip.

signal started
signal ended

## The real seconds with no input before the saver starts.
const WAIT: float = 60.0
## The seconds in which a small move of the hand does not end a saver that the player started.
const CALM: float = 0.7
const NONE: String = "saver_none"
const IDS: Array[String] = ["saver_none", "saver_slats", "saver_loss"]
const K: Color = Tone.NIGHT_0
const SLATS: int = 13
## The loss curve: the steps of one second, the steps that the plot shows, and the steps in
## which the loss becomes ten times smaller.
const STEPS_A_SECOND: float = 180.0
const SHOWN_STEPS: float = 3000.0
const DECADE: float = 2500.0
const POINTS: int = 150

var id: String = NONE:
	set(value):
		if value != id:
			id = value
			stop()
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		queue_redraw()
## True while the saver covers the screen.
var is_on: bool = false
## The seconds since the last input, and the seconds since the saver started.
var idle: float = 0.0
var seconds: float = 0.0

## The seconds that are left of the calm time.
var _calm: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		stop()


func _process(delta: float) -> void:
	advance(delta)


func _input(event: InputEvent) -> void:
	if take(event):
		get_viewport().set_input_as_handled()


func _draw() -> void:
	paint(Ink.new(self))


## Lets the time go on. The engine calls it for each frame.
func advance(delta: float) -> void:
	if not _screen_shows():
		stop()
		return
	if is_on:
		seconds += delta
		_calm -= delta
		queue_redraw()
		return
	if GameSettings.active != null and GameSettings.active.less_motion:
		idle = 0.0
		return
	idle += delta
	if idle >= WAIT and has_picture():
		show_now()
		_calm = 0.0


## Gives an input to the saver. True if the saver took it: then the input ended the saver,
## and no other thing must get it.
func take(event: InputEvent) -> bool:
	if not _is_input(event):
		return false
	idle = 0.0
	if not is_on:
		return false
	if _calm <= 0.0 or not event is InputEventMouseMotion:
		stop()
	return true


## Starts the saver at once. The display settings use it to show a saver.
func show_now() -> void:
	if is_on or not has_picture():
		return
	is_on = true
	seconds = 0.0
	_calm = CALM
	mouse_filter = Control.MOUSE_FILTER_STOP
	if get_parent() != null:
		move_to_front()
	queue_redraw()
	started.emit()


## Ends the saver, and starts the minute again.
func stop() -> void:
	idle = 0.0
	if not is_on:
		return
	is_on = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	ended.emit()


## False for "no saver" and for an unknown id.
func has_picture() -> bool:
	return IDS.has(id) and id != NONE


func paint(ink: Ink) -> void:
	if not is_on:
		return
	match id:
		"saver_slats":
			_slats(ink)
		"saver_loss":
			_loss(ink)


## The loss at a step, as the power of ten: -2 is 0.01. It has noise, and it goes down for
## each step that the plot can show.
static func loss_at(step: float) -> float:
	var grain: float = floorf(step / 20.0)
	return -step / DECADE + 0.06 * sin(step / 900.0) + 0.015 * (_chance(grain) * 2.0 - 1.0)


# ------------------------------------------------------------------- the input

func _is_input(event: InputEvent) -> bool:
	var move: InputEventMouseMotion = event as InputEventMouseMotion
	if move != null:
		return move.relative != Vector2.ZERO
	return event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event is InputEventJoypadButton


## True if each thing that holds the saver shows. It needs no scene tree.
func _screen_shows() -> bool:
	var holder: Node = get_parent()
	while holder != null:
		var item: CanvasItem = holder as CanvasItem
		if item != null and not item.visible:
			return false
		holder = holder.get_parent()
	return visible


# ------------------------------------------------------------------- the falling slats

## Slats fall down the black screen. A slat that goes out at the bottom comes back at the
## top, at a new place.
func _slats(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, size), K)
	var color: Color = _slat_color()
	var long: float = clampf(size.x * 0.2, 110.0, 280.0)
	var way: float = size.y + 120.0
	for index: int in SLATS:
		var number: float = float(index)
		var speed: float = 46.0 + 70.0 * _chance(number + 0.3)
		var fallen: float = way * _chance(number + 0.7) + speed * seconds
		var lap: float = floorf(fallen / way)
		var at: Vector2 = Vector2(
				(size.x + long) * _chance(number * 7.0 + lap * 13.0) - long / 2.0
				+ 18.0 * sin(seconds * (0.5 + _chance(number)) + number),
				fmod(fallen, way) - 60.0)
		var turn: float = (_chance(number + lap) - 0.5) * 0.5 + 0.12 * sin(seconds * 0.8 + number * 2.0)
		var along: Vector2 = Vector2.from_angle(turn) * long / 2.0
		var across: Vector2 = Vector2.from_angle(turn + PI / 2.0) * 10.0
		var ink_color: Color = Tone.SPOT if index == 4 else color
		ink.fill(PackedVector2Array([at - along - across, at + along - across, at + along + across,
				at - along + across]), ink_color)
		ink.fill(PackedVector2Array([at - along - across, at + along - across, at + along - across * 0.4,
				at - along - across * 0.4]), ink_color.lightened(0.3))


## The color of the wall of the scheme, or the first color of the scheme that shows on black.
func _slat_color() -> Color:
	for color: Color in [scheme.wall.lightened(0.15), scheme.title, scheme.face, scheme.shadow]:
		if Tone.contrast(color, K) >= 2.2:
			return color
	return scheme.light


# ------------------------------------------------------------------- the loss curve

## A plot of a loss that goes down for ever. When the curve is at the right side, the plot
## moves with it, and the numbers of the axis become smaller.
func _loss(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, size), K)
	var plot: Rect2 = Rect2(86.0, 46.0, size.x - 140.0, size.y - 116.0)
	var step: float = seconds * STEPS_A_SECOND
	var first: float = maxf(step - SHOWN_STEPS, 0.0)
	# The top of the plot is a little above the loss at its left side.
	var top: float = -first / DECADE + 0.2
	var deep: float = SHOWN_STEPS / DECADE + 0.5
	var font: Font = ArtFonts.typed()
	ink.line(plot.position, Vector2(plot.position.x, plot.end.y), Tone.TINT, 2.0)
	ink.line(Vector2(plot.position.x, plot.end.y), plot.end, Tone.TINT, 2.0)
	var mark: float = floorf(top)
	while mark > top - deep:
		var y: float = plot.position.y + (top - mark) / deep * plot.size.y
		ink.line(Vector2(plot.position.x - 6.0, y), Vector2(plot.position.x, y), Tone.TINT, 2.0)
		ink.dashes(PackedVector2Array([Vector2(plot.position.x + 4.0, y), Vector2(plot.end.x, y)]),
				Tone.NIGHT_2, 1.0, 3.0, 9.0)
		ink.text_right(font, Vector2(plot.position.x - 12.0, y + 5.0), "1e%d" % int(mark), 14, Tone.TINT)
		mark -= 1.0
	ink.text(font, Vector2(plot.position.x - 60.0, plot.position.y - 18.0), "loss", 14, Tone.TINT)
	ink.text_right(font, Vector2(plot.end.x, plot.end.y + 26.0), "step", 14, Tone.TINT)
	ink.text(font, Vector2(plot.position.x, plot.end.y + 26.0), _thousands(int(first)), 14, Tone.TINT)
	# The curve. Its points are at fixed steps, so the curve does not change while it moves.
	var pitch: float = SHOWN_STEPS / float(POINTS)
	var points: PackedVector2Array = PackedVector2Array()
	var at: float = ceilf(first / pitch) * pitch
	while at < step:
		points.append(_plot_point(plot, at, first, top, deep))
		at += pitch
	var head: Vector2 = _plot_point(plot, step, first, top, deep)
	points.append(head)
	if points.size() > 1:
		ink.edge(points, Tone.SPOT, 2.5, false)
	ink.disc(head, 5.0, Tone.SPOT)
	var loss: float = loss_at(step)
	var power: float = floorf(loss)
	ink.text_right(ArtFonts.typed_bold(), Vector2(plot.end.x, plot.position.y - 16.0),
			"step %s   loss %.2fe%d" % [_thousands(int(step)), pow(10.0, loss - power), int(power)], 16,
			Tone.BONE)


func _plot_point(plot: Rect2, step: float, first: float, top: float, deep: float) -> Vector2:
	return Vector2(plot.position.x + (step - first) / SHOWN_STEPS * plot.size.x,
			plot.position.y + clampf((top - loss_at(step)) / deep, 0.0, 1.0) * plot.size.y)


static func _thousands(number: int) -> String:
	var text: String = str(number)
	var out: String = ""
	while text.length() > 3:
		out = "," + text.right(3) + out
		text = text.left(text.length() - 3)
	return text + out


## A number from 0 to 1 that is always the same for the same seed.
static func _chance(seed_number: float) -> float:
	return fposmod(sin(seed_number * 12.9898 + 4.1) * 43758.5453, 1.0)
