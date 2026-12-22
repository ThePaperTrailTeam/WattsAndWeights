class_name PaperButton
extends StatusBar.Item
## A printed line on a paper that the player can choose, with a thin box around it. The usual
## choice has the yellow of a marker. A choice that is not possible has its reason below it, in
## short words. The tooltip has the full reason.

const HIGH: float = 34.0
const HIGH_WITH_REASON: float = 42.0

var caption: String = "":
	set(value):
		if value != caption:
			caption = value
			queue_redraw()
## A short value at the right end.
var detail: String = "":
	set(value):
		if value != detail:
			detail = value
			queue_redraw()
## The reason. With a reason, the button does not work.
var reason: String = "":
	set(value):
		if value != reason or disabled == value.is_empty():
			reason = value
			disabled = not value.is_empty()
			custom_minimum_size.y = HIGH if reason.is_empty() else HIGH_WITH_REASON
			queue_redraw()
## The usual choice.
var is_main: bool = false


func _init() -> void:
	super()
	custom_minimum_size = Vector2(0.0, HIGH)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint = _paint


func _paint(ink: Ink, _me: Button) -> void:
	var is_down: bool = get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var box: Rect2 = Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0)
	if not disabled:
		# A box that a pen drew. The usual choice, and the choice below the pointer, have
		# the stroke of a marker.
		if is_main or is_hovered() or is_down:
			PaperArt.marker(get_canvas_item(), box, PaperTheme.MARKER.darkened(0.12) if is_down or (is_main and is_hovered())
					else (PaperTheme.MARKER if is_main else PaperTheme.MARKER.lightened(0.45)))
		PaperArt.pen_frame(get_canvas_item(), box, PaperTheme.INK, 1.5)
	else:
		ink.frame(box, PaperTheme.LINE, 1.0)
	var color: Color = PaperTheme.INK if not disabled else PaperTheme.FAINT
	var base: float = 22.0 if reason.is_empty() else 17.0
	var room: float = size.x - 24.0
	if not detail.is_empty() and reason.is_empty():
		var wide: float = Ink.width_of(ArtFonts.typed_bold(), detail, 13)
		ink.text(ArtFonts.typed_bold(), Vector2(size.x - 12.0 - wide, base), detail, 13, color)
		room -= wide + 8.0
	ink.text(ArtFonts.sans_bold(), Vector2(12.0, base), caption,
			StatusSkin.fit(ArtFonts.sans_bold(), caption, 15, room), color)
	if not reason.is_empty():
		ink.text(ArtFonts.sans_medium(), Vector2(12.0, 34.0), reason, 13, PaperTheme.BAD)
	if has_focus(true):
		ink.frame(box.grow(1.0), PaperTheme.FOCUS, 3.0)
