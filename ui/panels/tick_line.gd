class_name TickLine
extends StatusBar.Item
## One line of a printed form on a paper: a box, and a text. The player sets a tick with the pen
## for "on".

const HIGH: float = 30.0

var caption: String = ""


func _init(text: String = "", tip: String = "") -> void:
	super()
	caption = text
	tooltip_text = tip
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size.y = HIGH
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	paint = _paint


func _paint(ink: Ink, _me: Button) -> void:
	var box: Rect2 = Rect2(12.0, 6.0, 18.0, 18.0)
	ink.box(box, PaperTheme.MARKER.lightened(0.45) if is_hovered() else PaperTheme.SHEET_HIGH)
	ink.frame(box, PaperTheme.INK, 1.5)
	if button_pressed:
		ink.edge(PackedVector2Array([Vector2(15.0, 14.0), Vector2(20.0, 21.0), Vector2(33.0, 3.0)]),
				PaperTheme.FOCUS, 3.0, false)
	ink.text(ArtFonts.sans_medium(), Vector2(42.0, 20.0), caption, 15, PaperTheme.INK)
	if has_focus(true):
		ink.frame(Rect2(Vector2(2.0, 1.0), size - Vector2(4.0, 2.0)), PaperTheme.FOCUS, 3.0)
