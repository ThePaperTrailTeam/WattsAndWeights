class_name SkyWindow
extends Control
## The window of the garage. It shows the sky for the hour of the day.
## Its rectangle is `RoomPlan.WINDOW` with `FRAME` more pixels on each side.

const FRAME: float = 10.0
const STARS: int = 16

## The hour of the day, from 0 to 24. A part of an hour moves the sun and the moon.
var hour: float = 22.0:
	set(value):
		hour = value
		queue_redraw()

## The seconds that passed for the clouds and the stars.
var time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	var pen: PartPen = PartPen.new(self, Vector2.ZERO, 1.0)
	var pane: Rect2 = Rect2(Vector2(FRAME, FRAME), RoomPlan.WINDOW.size)
	var day: float = RoomPlan.daylight(hour)
	# The sky is orange at the start and at the end of the day.
	var dusk: float = 4.0 * day * (1.0 - day)
	var top: Color = Palette.SKY_NIGHT_TOP.lerp(Palette.SKY_DAY_TOP, day)
	var low: Color = Palette.SKY_NIGHT_LOW.lerp(Palette.SKY_DAY_LOW, day)
	pen.box(
			pane, 0.0, top.lerp(Palette.SKY_DUSK_TOP, dusk * 0.6),
			low.lerp(Palette.SKY_DUSK_LOW, dusk * 0.85))
	for index: int in STARS:
		var at: Vector2 = pane.position + Vector2(
				RoomPlan.chance(index, 7) * pane.size.x,
				RoomPlan.chance(index, 13) * pane.size.y * 0.7)
		var shine: float = 0.55 + 0.45 * sin(
				time * (1.0 + RoomPlan.chance(index, 3) * 2.0) + float(index))
		pen.disc(at, 0.9, Palette.fade(Palette.MOON, shine * (1.0 - day) * (1.0 - day)))
	# The sun by day, and the moon at night. Each goes from the left to the right.
	var path: float = RoomPlan.sky_path(hour)
	var body: Vector2 = pane.position + Vector2(
			path * pane.size.x, pane.size.y * (0.78 - 0.6 * sin(path * PI)))
	if day > 0.5:
		pen.glow(body, 44.0, Palette.SUN, 0.9)
		pen.disc(body, 9.0, Palette.SUN)
	else:
		pen.glow(body, 30.0, Palette.MOON, 0.35)
		pen.disc(body, 8.0, Palette.MOON)
		pen.disc(body + Vector2(3.5, -2.5), 7.0, top.lerp(Palette.SKY_NIGHT_LOW, 0.3))
	# Two clouds that move with the time.
	var cloud: Color = Palette.fade(
			Palette.PAPER.lerp(Palette.SKY_NIGHT_LOW, 0.75 * (1.0 - day)), 0.5 + 0.3 * day)
	for index: int in 2:
		var moved: float = time * (3.0 + float(index) * 2.0) + float(index) * 90.0
		var x: float = fposmod(moved, pane.size.x + 80.0) - 40.0
		var y: float = 30.0 + float(index) * 34.0
		for puff: int in 3:
			pen.disc(
					pane.position + Vector2(x + float(puff) * 11.0, y - float(puff % 2) * 5.0),
					9.0, cloud)
	# The roof of the next house and a tree.
	var far: Color = Palette.SKY_NIGHT_TOP.lerp(Palette.MOWER_LOW, 0.55 * day)
	pen.shape(PackedVector2Array([
		Vector2(pane.position.x, pane.end.y), Vector2(pane.position.x, pane.end.y - 26.0),
		Vector2(pane.position.x + 34.0, pane.end.y - 48.0),
		Vector2(pane.position.x + 70.0, pane.end.y - 24.0),
		Vector2(pane.position.x + 70.0, pane.end.y),
	]), far.darkened(0.25))
	pen.box(Rect2(pane.end.x - 30.0, pane.end.y - 44.0, 5.0, 44.0), 0.0, far.darkened(0.4))
	for puff: Vector2 in [
			Vector2(-28.0, -54.0), Vector2(-14.0, -66.0), Vector2(-36.0, -70.0),
			Vector2(-22.0, -80.0)]:
		pen.disc(pane.end + puff, 15.0, far)
	# The glass, and the frame with its bars.
	pen.shape(PackedVector2Array([
		pane.position + Vector2(18.0, 0.0), pane.position + Vector2(40.0, 0.0),
		pane.position + Vector2(0.0, 66.0), pane.position + Vector2(0.0, 30.0),
	]), Palette.fade(Palette.GLASS, 0.07))
	var bar: Color = Palette.PAPER_LOW
	pen.box(
			Rect2(pane.get_center().x - 2.0, pane.position.y, 4.0, pane.size.y), 0.0,
			Palette.PAPER, bar)
	pen.box(
			Rect2(pane.position.x, pane.get_center().y - 2.0, pane.size.x, 4.0), 0.0,
			Palette.PAPER, bar)
	pen.frame(pane.grow(3.5), 2.0, Palette.PAPER, 7.0)
	pen.frame(pane.grow(7.0), 2.0, bar, 1.5)
	pen.frame(pane, 0.0, Palette.fade(Palette.SHADOW, 0.4), 1.5)
