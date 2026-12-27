class_name PaperChoice
extends BaseButton
## One line of a page that the player can select: typed words on the paper. The line with
## the keyboard has the stroke of a marker, and the line below the pointer takes the
## keyboard. A choice can have a small box with a cross (`tick`), a second, smaller line
## (`detail`), or a reason why it does not work.

## The height of the letters of a main choice, and of a small one.
const LETTER: int = 22
const SMALL_LETTER: int = 15
const DETAIL_LETTER: int = 13

var caption: String = "":
	set(value):
		caption = value
		_fit()
## A second line in small letters: what the choice is about.
var detail: String = "":
	set(value):
		detail = value
		_fit()
## Why the choice does not work now. With a reason, the player cannot select it.
var reason: String = "":
	set(value):
		reason = value
		disabled = not value.is_empty()
		_fit()
## -1: no box. 0: an empty box. 1: a box with a cross.
var tick: int = -1:
	set(value):
		tick = value
		_fit()
## True for a line of a list with many lines: its letters are smaller.
var is_small: bool = false:
	set(value):
		is_small = value
		_fit()


func _init(text: String = "") -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		if not disabled:
			take_keyboard(self))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	caption = text


## Gives the keyboard to the part below the pointer. A person who writes in a text field
## keeps the keyboard there.
static func take_keyboard(part: Control) -> void:
	if not part.is_visible_in_tree():
		return
	var field: LineEdit = part.get_viewport().gui_get_focus_owner() as LineEdit
	if field == null or not field.is_editing():
		part.grab_focus()


## The height of the letters of the caption now.
func letter() -> int:
	return TextSize.px(SMALL_LETTER) if is_small or tick >= 0 else LETTER


func _second() -> String:
	return Language.of(reason if not reason.is_empty() else detail)


## The height of the second line. A long text has more than one line.
func _second_high() -> float:
	var small: int = TextSize.px(DETAIL_LETTER)
	var room: float = maxf(size.x - _text_left() - 4.0, 80.0)
	return ArtFonts.sans_medium().get_multiline_string_size(_second(), HORIZONTAL_ALIGNMENT_LEFT, room, small).y + 2.0


## Where the text starts, after the box.
func _text_left() -> float:
	return 8.0 + (float(letter()) * 0.95 + 10.0 if tick >= 0 else 0.0)


func _fit() -> void:
	var high: float = float(letter()) * 1.55 + 6.0
	if not _second().is_empty():
		high += _second_high()
	custom_minimum_size = Vector2(0.0, ceilf(high))
	update_minimum_size()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or (what == NOTIFICATION_RESIZED and not _second().is_empty()):
		_fit()


func _draw() -> void:
	var item: RID = get_canvas_item()
	var px: int = letter()
	var font: Font = ArtFonts.sans_medium() if tick >= 0 else ArtFonts.typed_bold()
	var left: float = 8.0
	var base: float = float(px) * 1.2 + 2.0
	var ink: Color = PaperTheme.FAINT if disabled else PaperTheme.INK
	var wide: float = font.get_string_size(Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var box: float = float(px) * 0.95 if tick >= 0 else 0.0
	if has_focus() and not disabled:
		var stroke: Rect2 = Rect2(left - 6.0, base - float(px) * 1.02, minf(wide + box + (10.0 if tick >= 0 else 0.0) + 14.0, size.x - 2.0), float(px) * 1.36)
		PaperArt.marker(item, stroke, PaperTheme.MARKER.darkened(0.1) if get_draw_mode() == DRAW_PRESSED else PaperTheme.MARKER)
	if tick >= 0:
		# A box that a pen drew, and a cross in it.
		var square: Rect2 = Rect2(left, base - box * 0.92, box, box)
		PaperArt.pen_frame(item, square, ink, 1.3)
		if tick > 0:
			draw_line(square.position + Vector2(1.5, 2.0), square.end + Vector2(1.0, -0.5), PaperTheme.FOCUS, 2.0, true)
			draw_line(Vector2(square.end.x - 0.5, square.position.y + 1.0), Vector2(square.position.x + 1.0, square.end.y), PaperTheme.FOCUS, 2.0, true)
		left += box + 10.0
	draw_string(font, Vector2(left, base), Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 4.0, px, ink)
	if not _second().is_empty():
		var small: int = TextSize.px(DETAIL_LETTER)
		draw_multiline_string(ArtFonts.sans_medium(), Vector2(left, base + float(small) * 1.4), _second(), HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - left - 4.0, 80.0), small, -1,
				PaperTheme.BAD if not reason.is_empty() else PaperTheme.FAINT)
