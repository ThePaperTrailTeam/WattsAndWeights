class_name BenchMat
extends Control
## The mat below the PC. Its lines show the real size of the parts: one box is 50 mm.

const LIGHT: Vector2 = Vector2(0.5, 0.12)

## Pixels for each millimeter, the same as the PC.
var px_per_mm: float = 1.0
## The top left of the case, in pixels of this control.
var origin: Vector2 = Vector2.ZERO
## The PC on the mat, in pixels of this control. It has a shadow.
var shadow: Rect2 = Rect2()

var _corners: StyleBoxFlat


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corners = StyleBoxFlat.new()
	_corners.bg_color = Palette.PANEL_LOW
	_corners.border_color = Palette.LINE
	_corners.set_border_width_all(1)
	_corners.set_corner_radius_all(Palette.CORNER_LARGE)


func _draw() -> void:
	draw_style_box(_corners, Rect2(Vector2.ZERO, size))
	_lines(10.0, Palette.fade(Palette.LINE, 0.28))
	_lines(50.0, Palette.fade(Palette.LINE, 0.75))
	# The light of the lamp above the bench.
	var pen: PartPen = PartPen.new(self, Vector2.ZERO, 1.0)
	pen.glow(size * LIGHT, size.x * 0.8, Palette.AMBER, 0.13)
	if shadow.has_area():
		for step: int in 6:
			var soft: StyleBoxFlat = StyleBoxFlat.new()
			soft.bg_color = Palette.fade(Palette.SHADOW, 0.13)
			soft.set_corner_radius_all(Palette.CORNER_LARGE + step * 3)
			var box: Rect2 = shadow.grow(float(step) * 4.0 - 2.0)
			box.position.y += 8.0
			draw_style_box(soft, box)
	_numbers()


## Lines with a distance of `step` millimeters. One line goes through the corner of the case.
func _lines(step: float, color: Color) -> void:
	var gap: float = step * px_per_mm
	if gap < 3.0:
		return
	var x: float = fposmod(origin.x, gap)
	while x < size.x - 1.0:
		draw_line(Vector2(x, 1.0), Vector2(x, size.y - 1.0), color)
		x += gap
	var y: float = fposmod(origin.y, gap)
	while y < size.y - 1.0:
		draw_line(Vector2(1.0, y), Vector2(size.x - 1.0, y), color)
		y += gap


## Centimeters along the lower side, from the left side of the case.
func _numbers() -> void:
	var font: Font = ThemeBuilder.mono()
	var gap: float = 100.0 * px_per_mm
	if gap < 40.0:
		return
	var step: int = ceili((Palette.S16 - origin.x) / gap)
	while origin.x + float(step) * gap < size.x - 48.0:
		var at: Vector2 = Vector2(origin.x + float(step) * gap, size.y)
		draw_line(at, at - Vector2(0.0, 8.0), Palette.LINE_HIGH)
		draw_string(font, at + Vector2(4.0, -5.0), "%d cm" % (step * 10),
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, Palette.FONT_SMALL - 2, Palette.TEXT_OFF)
		step += 1
