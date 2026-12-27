class_name ModelLogo
extends Control
## The logo of a model: a light sign on a square of its color. All of them look like the logo of a real AI company,
## because all of those look the same too.

var model: AiModel:
	set(value):
		model = value
		queue_redraw()


func _init(side: float = 40.0) -> void:
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if model != null:
		paint(self, Rect2(Vector2.ZERO, custom_minimum_size), model.card.logo_of(model.id), ModelCard.COLORS[model.card.color_of(model.id)])


static func paint(to: CanvasItem, area: Rect2, logo: int, color: Color) -> void:
	to.draw_rect(area, Tone.NIGHT_0)
	to.draw_rect(area.grow(-1.0), color)
	var middle: Vector2 = area.get_center()
	var unit: float = area.size.x / 2.0
	var ink: Color = Tone.PAPER
	var thick: float = maxf(unit * 0.16, 1.5)
	match logo:
		0: # A star with four long arms.
			for turn: int in 4:
				to.draw_colored_polygon(_shape(middle, unit, turn * TAU / 4.0, [0.0, 0.78, 0.16, 0.16, 0.0, 0.0, -0.16, 0.16]), ink)
		1: # A ring that is not closed.
			to.draw_arc(middle, unit * 0.52, 0.6, TAU - 0.6, 32, ink, thick, true)
			to.draw_circle(middle, unit * 0.16, ink)
		2: # A knot of three loops.
			for turn: int in 3:
				to.draw_arc(middle + Vector2.from_angle(turn * TAU / 3.0 - PI / 2.0) * unit * 0.28, unit * 0.34, 0.0, TAU, 28, ink, thick * 0.8, true)
		3: # An eye that never closes.
			to.draw_arc(middle + Vector2(0.0, unit * 0.42), unit * 0.78, PI * 1.2, PI * 1.8, 24, ink, thick, true)
			to.draw_arc(middle - Vector2(0.0, unit * 0.42), unit * 0.78, PI * 0.2, PI * 0.8, 24, ink, thick, true)
			to.draw_circle(middle, unit * 0.2, ink)
		4: # A bolt.
			to.draw_colored_polygon(_shape(middle, unit, 0.0, [0.12, -0.7, -0.4, 0.1, -0.04, 0.1, -0.12, 0.7, 0.4, -0.1, 0.04, -0.1]), ink)
		5: # Rays, as many as the money allows.
			for turn: int in 12:
				var way: Vector2 = Vector2.from_angle(turn * TAU / 12.0)
				to.draw_line(middle + way * unit * 0.24, middle + way * unit * 0.68, ink, thick * 0.7, true)
		6: # A cube.
			var corners: PackedVector2Array = PackedVector2Array()
			for turn: int in 7:
				corners.append(middle + Vector2.from_angle(turn * TAU / 6.0 + PI / 6.0) * unit * 0.62)
			to.draw_polyline(corners, ink, thick * 0.8, true)
			for turn: int in [0, 2, 4]:
				to.draw_line(middle, corners[turn], ink, thick * 0.8, true)
		_: # A smile with no eyes.
			to.draw_arc(middle, unit * 0.58, 0.25, PI - 0.25, 24, ink, thick, true)
			to.draw_line(middle + Vector2(-0.3, -0.32) * unit, middle + Vector2(0.3, -0.32) * unit, ink, thick, true)


## The points of a flat list, turned around the middle.
static func _shape(middle: Vector2, unit: float, turn: float, flat: Array) -> PackedVector2Array:
	var made: PackedVector2Array = PackedVector2Array()
	for index: int in range(0, flat.size(), 2):
		made.append(middle + Vector2(flat[index], flat[index + 1]).rotated(turn) * unit)
	return made
