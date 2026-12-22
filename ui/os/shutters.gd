class_name Shutters
extends RefCounted
## The plain shapes of Shutters 99, the system of the work computer. It has the bevels of a
## PC from about 2000. Its own things are the name, the mark of a window shutter with one
## loose slat, and the wallpaper of a closed shutter.
##
## Each line of a bevel is one pixel of the real screen. `measure` finds the size of this
## pixel. Call it when a window opens and each time that its size changes.

## The glass of a screen that has no power.
const GLASS_OFF: Color = Color("0d1116")
const NAME: String = "Shutters 99"
## The colors of the standard scheme, for a small picture of the computer in the room.
const GRAY: Color = Color("c6c3b8")
const WALL: Color = Color("35706f")
const WALL_LOW: Color = Color("2c6362")
const LIGHT: Color = Color("f6f3e8")
const TEXT: Color = Color("14151a")
const FIELD: Color = Color("fbf9f1")

## The shapes. STRONG is a raised button with a dark line around it: the default answer.
## GROOVE is a low frame of one line, and EDGE is a flat box with a dark line.
enum Shape { RAISED, SUNKEN, STRONG, GROOVE, EDGE, FLAT }

## The size of one real pixel in the units of the game.
static var pixel: float = 1.0


## One flat box. A shape is a small number of boxes, from the back to the front.
class Layer:
	var rect: Rect2
	var color: Color


## True if the size of a real pixel changed. Then draw all again.
static func measure(view: Viewport) -> bool:
	var zoom: float = view.get_final_transform().get_scale().x
	var new_pixel: float = 1.0 / zoom if zoom > 0.01 else 1.0
	if is_equal_approx(new_pixel, pixel):
		return false
	pixel = new_pixel
	return true


static func layers(shape: Shape, rect: Rect2, scheme: OsScheme, face: Color) -> Array[Layer]:
	var made: Array[Layer] = []
	match shape:
		Shape.RAISED:
			_add(made, rect, 0.0, 0.0, scheme.dark)
			_add(made, rect, 0.0, 1.0, scheme.light)
			_add(made, rect, 1.0, 1.0, scheme.shadow)
			_add(made, rect, 1.0, 2.0, face)
		Shape.SUNKEN:
			_add(made, rect, 0.0, 0.0, scheme.light)
			_add(made, rect, 0.0, 1.0, scheme.shadow)
			_add(made, rect, 1.0, 1.0, scheme.face)
			_add(made, rect, 1.0, 2.0, scheme.dark)
			_add(made, rect, 2.0, 2.0, face)
		Shape.STRONG:
			_add(made, rect, 0.0, 0.0, scheme.dark)
			made.append_array(layers(Shape.RAISED, rect.grow(-pixel), scheme, face))
		Shape.GROOVE:
			_add(made, rect, 0.0, 0.0, scheme.light)
			_add(made, rect, 0.0, 1.0, scheme.shadow)
			_add(made, rect, 1.0, 1.0, face)
		Shape.EDGE:
			_add(made, rect, 0.0, 0.0, scheme.dark)
			_add(made, rect, 1.0, 1.0, face)
		Shape.FLAT:
			_add(made, rect, 0.0, 0.0, face)
	return made


## Draws a shape on a canvas item. Use it in the drawing call of this item only.
static func draw(target: RID, shape: Shape, rect: Rect2, scheme: OsScheme, face: Color) -> void:
	for layer: Layer in layers(shape, rect, scheme, face):
		RenderingServer.canvas_item_add_rect(target, layer.rect, layer.color)


static func paint(ink: Ink, shape: Shape, rect: Rect2, scheme: OsScheme, face: Color) -> void:
	for layer: Layer in layers(shape, rect, scheme, face):
		ink.box(layer.rect, layer.color)


## A part that stands out: a button, a window, a bar.
static func raised(ink: Ink, rect: Rect2, scheme: OsScheme = OsScheme.standard()) -> void:
	paint(ink, Shape.RAISED, rect, scheme, scheme.face)


## A part that lies low: a field, a list.
static func sunken(ink: Ink, rect: Rect2, scheme: OsScheme = OsScheme.standard()) -> void:
	paint(ink, Shape.SUNKEN, rect, scheme, scheme.field)


## The plain face of a button.
static func button(ink: Ink, rect: Rect2, is_down: bool, is_hovered: bool = false,
		scheme: OsScheme = OsScheme.standard()) -> void:
	paint(ink, Shape.SUNKEN if is_down else Shape.RAISED, rect, scheme,
			scheme.face_high if is_down or is_hovered else scheme.face)


## The dotted frame of the control that has the keyboard.
static func dots(ink: Ink, rect: Rect2, color: Color) -> void:
	var frame: PackedVector2Array = Ink.corners(rect)
	frame.append(frame[0])
	ink.dashes(frame, color, 1.0, 1.0, 1.0)


## The sign of a warning. The light line and the dark line around the red keep it clear on
## each color, also on a red title.
static func warning(ink: Ink, at: Vector2, side: float, color: Color = Tone.RED) -> void:
	var unit: float = side / 16.0
	var outer: PackedVector2Array = PackedVector2Array([
		at + Vector2(8.0, -0.6) * unit, at + Vector2(17.4, 16.0) * unit,
		at + Vector2(-1.4, 16.0) * unit,
	])
	var middle: PackedVector2Array = PackedVector2Array([
		at + Vector2(8.0, 1.2) * unit, at + Vector2(15.9, 15.2) * unit,
		at + Vector2(0.1, 15.2) * unit,
	])
	var inner: PackedVector2Array = PackedVector2Array([
		at + Vector2(8.0, 3.6) * unit, at + Vector2(13.9, 14.1) * unit,
		at + Vector2(2.1, 14.1) * unit,
	])
	ink.fill(outer, Tone.PAPER)
	ink.fill(middle, Tone.NIGHT_0)
	ink.fill(inner, color)
	ink.box(Rect2(at + Vector2(7.2, 6.8) * unit, Vector2(1.6, 4.0) * unit), Tone.NIGHT_0)
	ink.box(Rect2(at + Vector2(7.2, 11.6) * unit, Vector2(1.6, 1.6) * unit), Tone.NIGHT_0)


## The mark of the system: a window shutter. One slat came loose.
static func mark(ink: Ink, at: Vector2, side: float) -> void:
	var unit: float = side / 14.0
	ink.box(Rect2(at, Vector2(side * 0.8, side)), Tone.NIGHT_0)
	ink.box(Rect2(at + Vector2(unit, unit), Vector2(side * 0.8 - unit * 2.0, side - unit * 2.0)),
			Tone.PAPER)
	var left: float = at.x + unit * 2.0
	var right: float = at.x + side * 0.8 - unit * 2.0
	for slat: int in 4:
		var y: float = at.y + unit * (2.0 + float(slat) * 2.9)
		if slat == 2:
			ink.fill(PackedVector2Array([
				Vector2(left, y), Vector2(right, y + unit * 2.2),
				Vector2(right, y + unit * 4.0), Vector2(left, y + unit * 1.8),
			]), Tone.SPOT)
		else:
			ink.box(Rect2(left, y, right - left, unit * 1.8), Tone.SPOT)


## `first` and `last` are the pixels that the box loses at its first and at its last sides.
static func _add(made: Array[Layer], rect: Rect2, first: float, last: float, color: Color) -> void:
	var layer: Layer = Layer.new()
	layer.rect = Rect2(rect.position + Vector2(first, first) * pixel,
			(rect.size - Vector2(first + last, first + last) * pixel).max(Vector2.ZERO))
	layer.color = color
	made.append(layer)
