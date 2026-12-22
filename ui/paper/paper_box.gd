class_name PaperBox
extends StyleBox
## A style box of the paper style. It draws a sheet of paper, or a box on a sheet: a box
## that a pen drew, the same box with the stroke of a marker in it, or a thin printed box.
## Its content margins are those of each style box.

enum Kind { SHEET, PEN, MARKER, PRINT }

var kind: Kind = Kind.SHEET
## The color of the paper, or of the marker.
var face: Color = Color.WHITE
## The color of the line of the box.
var line: Color = Color.BLACK
## How far a sheet is from the thing behind it. See `PaperArt.sheet`.
var lift: float = 1.0


static func make(new_kind: Kind, new_face: Color, new_line: Color, margin: float, side_margin: float = -1.0) -> PaperBox:
	var box: PaperBox = PaperBox.new()
	box.kind = new_kind
	box.face = new_face
	box.line = new_line
	box.set_content_margin_all(margin)
	if side_margin >= 0.0:
		box.content_margin_left = side_margin
		box.content_margin_right = side_margin
	return box


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	match kind:
		Kind.SHEET:
			PaperArt.sheet(to_canvas_item, rect, face, lift)
		Kind.PEN:
			PaperArt.pen_frame(to_canvas_item, rect.grow(-0.5), line)
		Kind.MARKER:
			PaperArt.marker(to_canvas_item, rect, face)
			PaperArt.pen_frame(to_canvas_item, rect.grow(-0.5), line)
		Kind.PRINT:
			RenderingServer.canvas_item_add_rect(to_canvas_item, rect, Color(face, face.a * 0.55))
			for side: Rect2 in [Rect2(rect.position, Vector2(rect.size.x, 1.0)), Rect2(rect.position.x, rect.end.y - 1.0, rect.size.x, 1.0),
					Rect2(rect.position, Vector2(1.0, rect.size.y)), Rect2(rect.end.x - 1.0, rect.position.y, 1.0, rect.size.y)]:
				RenderingServer.canvas_item_add_rect(to_canvas_item, side, line)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(18.0) if kind == Kind.SHEET else rect.grow(4.0)
