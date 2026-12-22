class_name OsBevel
extends StyleBox
## The surface of an old control: one shape of `Shutters` in the colors of a scheme. Its
## lines are one pixel of the real screen.

## Some surfaces are more than one shape.
enum Extra { NONE, FOCUS, BLOCKS, LINE_ACROSS, LINE_DOWN }

var shape: Shutters.Shape = Shutters.Shape.RAISED
var scheme: OsScheme = OsScheme.standard()
var face: Color = Color.WHITE
var extra: Extra = Extra.NONE


static func make(new_shape: Shutters.Shape, new_scheme: OsScheme, new_face: Color,
		across: float = 0.0, down: float = 0.0) -> OsBevel:
	var made: OsBevel = OsBevel.new()
	made.shape = new_shape
	made.scheme = new_scheme
	made.face = new_face
	made.content_margin_left = across
	made.content_margin_right = across
	made.content_margin_top = down
	made.content_margin_bottom = down
	return made


## A dotted frame, a row of blocks, or a line that is cut into the surface.
static func special(new_extra: Extra, new_scheme: OsScheme, color: Color) -> OsBevel:
	var made: OsBevel = make(Shutters.Shape.FLAT, new_scheme, color)
	made.extra = new_extra
	return made


func _draw(to: RID, rect: Rect2) -> void:
	var one: float = Shutters.pixel
	match extra:
		Extra.NONE:
			Shutters.draw(to, shape, rect, scheme, face)
		Extra.FOCUS:
			_draw_dots(to, rect.grow(-3.0))
		Extra.BLOCKS:
			var x: float = rect.position.x + 2.0
			while x < rect.end.x - 2.0:
				RenderingServer.canvas_item_add_rect(to, Rect2(x, rect.position.y + 2.0,
						minf(8.0, rect.end.x - 2.0 - x), rect.size.y - 4.0), face)
				x += 10.0
		Extra.LINE_ACROSS:
			var y: float = rect.get_center().y
			RenderingServer.canvas_item_add_rect(to,
					Rect2(rect.position.x, y - one, rect.size.x, one), scheme.shadow)
			RenderingServer.canvas_item_add_rect(to,
					Rect2(rect.position.x, y, rect.size.x, one), scheme.light)
		Extra.LINE_DOWN:
			var middle: float = rect.get_center().x
			RenderingServer.canvas_item_add_rect(to,
					Rect2(middle - one, rect.position.y, one, rect.size.y), scheme.shadow)
			RenderingServer.canvas_item_add_rect(to,
					Rect2(middle, rect.position.y, one, rect.size.y), scheme.light)


func _draw_dots(to: RID, rect: Rect2) -> void:
	var x: float = rect.position.x
	while x < rect.end.x:
		for y: float in [rect.position.y, rect.end.y - 1.0]:
			RenderingServer.canvas_item_add_rect(to, Rect2(x, y, 1.0, 1.0), face)
		x += 2.0
	var row: float = rect.position.y + 2.0
	while row < rect.end.y - 1.0:
		for side: float in [rect.position.x, rect.end.x - 1.0]:
			RenderingServer.canvas_item_add_rect(to, Rect2(side, row, 1.0, 1.0), face)
		row += 2.0
