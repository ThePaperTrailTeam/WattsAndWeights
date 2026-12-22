class_name OsWindow
extends Control
## One window of Shutters 99: a title bar, a button that closes it, and one content.

signal close_pressed

const EDGE: float = 4.0
const BAR: float = 24.0

var title: String = ""
var close_button: Button


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	close_button = StatusBar.Item.new()
	close_button.tooltip_text = "Close (Esc)"
	(close_button as StatusBar.Item).paint = _draw_close
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_button.offset_left = -EDGE - 23.0
	close_button.offset_right = -EDGE - 2.0
	close_button.offset_top = EDGE + 2.0
	close_button.offset_bottom = EDGE + BAR - 2.0
	add_child(close_button)
	resized.connect(queue_redraw)


## Puts the content below the title bar.
func hold(content: Control) -> void:
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = EDGE
	content.offset_right = -EDGE
	content.offset_bottom = -EDGE
	content.offset_top = EDGE + BAR
	add_child(content)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	ink.box(Rect2(Vector2(4.0, 4.0), size), Color(Shutters.DARK, 0.35))
	Shutters.raised(ink, Rect2(Vector2.ZERO, size))
	var bar: Rect2 = Rect2(EDGE, EDGE, size.x - EDGE * 2.0, BAR)
	ink.box(bar, Tone.BLUE)
	Shutters.mark(ink, bar.position + Vector2(5.0, 5.0), 14.0)
	ink.text(ArtFonts.sans_bold(), bar.position + Vector2(24.0, 17.0), title, 14, Shutters.LIGHT)


func _draw_close(ink: Ink, me: Button) -> void:
	var is_down: bool = me.get_draw_mode() == BaseButton.DRAW_PRESSED
	Shutters.button(ink, Rect2(Vector2.ZERO, me.size), is_down, me.is_hovered())
	ink.icon("close", (me.size - Vector2(14.0, 14.0)) / 2.0, 14.0, Shutters.TEXT)
	if me.has_focus(true):
		ink.frame(Rect2(3.0, 3.0, me.size.x - 6.0, me.size.y - 6.0), Shutters.TEXT, 1.0)
