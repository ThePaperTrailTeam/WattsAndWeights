class_name WallClock
extends Control
## The clock on the wall of the garage. It shows the hour of the game.
## Its rectangle is a square around `RoomPlan.CLOCK`.

## The hour of the day, from 0 to 24, with the part of the hour that passed.
var hour: float = 22.0:
	set(value):
		hour = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var pen: PartPen = PartPen.new(self, Vector2.ZERO, 1.0)
	var center: Vector2 = size / 2.0
	var radius: float = minf(size.x, size.y) / 2.0 - 1.0
	pen.disc(center, radius, Palette.STEEL)
	pen.disc(center, radius - 3.0, Palette.PAPER)
	for mark: int in 12:
		var out: Vector2 = Vector2.from_angle(TAU * float(mark) / 12.0)
		var long: float = 5.0 if mark % 3 == 0 else 2.5
		pen.line(
				center + out * (radius - 5.0 - long), center + out * (radius - 5.0), Palette.INK,
				1.5)
	var small: Vector2 = Vector2.from_angle(TAU * fposmod(hour, 12.0) / 12.0 - PI / 2.0)
	var large: Vector2 = Vector2.from_angle(TAU * fposmod(hour, 1.0) - PI / 2.0)
	pen.line(center, center + small * (radius * 0.48), Palette.INK, 2.6)
	pen.line(center, center + large * (radius * 0.72), Palette.INK, 1.6)
	pen.disc(center, 2.2, Palette.AMBER_DEEP)
