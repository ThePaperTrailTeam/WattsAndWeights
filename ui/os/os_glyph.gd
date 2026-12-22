class_name OsGlyph
extends Texture2D
## A small picture of an old control: an arrow, a check box, or the knob of a slider. It
## draws itself, so its lines are one pixel of the real screen at each size.

enum Kind {
	NONE, UP, DOWN, LEFT, RIGHT, CHECK_ON, CHECK_OFF, RADIO_ON, RADIO_OFF, KNOB, TICK, CLOSE,
}

var kind: Kind = Kind.NONE
var side: Vector2 = Vector2(16.0, 16.0)
var scheme: OsScheme = OsScheme.standard()
var ink: Color = Color.BLACK
## An arrow with a button around it, as at the end of a scroll bar.
var has_button: bool = false
var is_down: bool = false


static func make(new_kind: Kind, new_scheme: OsScheme, color: Color,
		new_side: Vector2 = Vector2(16.0, 16.0)) -> OsGlyph:
	var made: OsGlyph = OsGlyph.new()
	made.kind = new_kind
	made.scheme = new_scheme
	made.ink = color
	made.side = new_side
	return made


func _get_width() -> int:
	return int(side.x)


func _get_height() -> int:
	return int(side.y)


func _has_alpha() -> bool:
	return true


func _draw(to: RID, at: Vector2, _color: Color, _is_turned: bool) -> void:
	_paint(to, Rect2(at, side))


func _draw_rect(to: RID, rect: Rect2, _is_tiled: bool, _color: Color, _is_turned: bool) -> void:
	_paint(to, rect)


func _paint(to: RID, rect: Rect2) -> void:
	if has_button:
		Shutters.draw(to, Shutters.Shape.GROOVE if is_down else Shutters.Shape.RAISED, rect,
				scheme, scheme.face)
	var middle: Vector2 = rect.get_center().floor()
	if is_down:
		middle += Vector2.ONE
	match kind:
		Kind.UP:
			_shape(to, middle, [Vector2(-4.0, 2.0), Vector2(4.0, 2.0), Vector2(0.0, -2.0)])
		Kind.DOWN:
			_shape(to, middle, [Vector2(-4.0, -2.0), Vector2(4.0, -2.0), Vector2(0.0, 2.0)])
		Kind.LEFT:
			_shape(to, middle, [Vector2(2.0, -4.0), Vector2(2.0, 4.0), Vector2(-2.0, 0.0)])
		Kind.RIGHT:
			_shape(to, middle, [Vector2(-2.0, -4.0), Vector2(-2.0, 4.0), Vector2(2.0, 0.0)])
		Kind.CHECK_ON, Kind.CHECK_OFF:
			Shutters.draw(to, Shutters.Shape.SUNKEN, Rect2(middle - Vector2(7.0, 7.0),
					Vector2(14.0, 14.0)), scheme, scheme.field)
			if kind == Kind.CHECK_ON:
				_line(to, middle, [Vector2(-3.5, -0.5), Vector2(-1.0, 2.5), Vector2(3.5, -3.0)], 2.0)
		Kind.RADIO_ON, Kind.RADIO_OFF:
			RenderingServer.canvas_item_add_circle(to, middle, 7.0, scheme.shadow)
			RenderingServer.canvas_item_add_circle(to, middle, 5.8, scheme.field)
			if kind == Kind.RADIO_ON:
				RenderingServer.canvas_item_add_circle(to, middle, 2.8, ink)
		Kind.KNOB:
			Shutters.draw(to, Shutters.Shape.RAISED, rect, scheme, ink)
		Kind.TICK:
			RenderingServer.canvas_item_add_rect(to, rect, ink)
		Kind.CLOSE:
			_line(to, middle, [Vector2(-3.5, -3.5), Vector2(3.5, 3.5)], 1.8)
			_line(to, middle, [Vector2(3.5, -3.5), Vector2(-3.5, 3.5)], 1.8)


func _shape(to: RID, middle: Vector2, points: Array[Vector2]) -> void:
	var moved: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		moved.append(middle + point)
	RenderingServer.canvas_item_add_polygon(to, moved, PackedColorArray([ink]))


func _line(to: RID, middle: Vector2, points: Array[Vector2], width: float) -> void:
	for index: int in points.size() - 1:
		RenderingServer.canvas_item_add_line(to, middle + points[index], middle + points[index + 1],
				ink, width)
