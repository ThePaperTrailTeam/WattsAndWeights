class_name OsWallpaper
extends Control
## The picture behind the windows: a closed shutter in the color of the scheme. One slat hangs.

const SLAT: float = 27.0

var id: String = "":
	set(value):
		id = value
		queue_redraw()
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	paint(Ink.new(self))


func paint(ink: Ink) -> void:
	var low: Color = scheme.wall.darkened(0.12)
	ink.box(Rect2(Vector2.ZERO, size), scheme.wall)
	var y: float = 20.0
	var row: int = 0
	while y < size.y - 6.0:
		if row == 9:
			ink.fill(PackedVector2Array([
				Vector2(0.0, y), Vector2(size.x, y + 16.0), Vector2(size.x, y + 22.0),
				Vector2(0.0, y + 6.0),
			]), low)
		else:
			ink.box(Rect2(0.0, y, size.x, 6.0), low)
		y += SLAT
		row += 1
	var at: Vector2 = Vector2(216.0, size.y - 54.0)
	Shutters.mark(ink, at, 44.0)
	ink.text(ArtFonts.head_tight(), at + Vector2(44.0, 35.0), Shutters.NAME, 36, scheme.wall_text)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 22.0), "Most of the slats", 13,
			scheme.wall_text)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 37.0), "are there.", 13, scheme.wall_text)
