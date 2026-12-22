class_name OsButton
extends Button
## A button of the system that draws itself: an icon on the desktop, a small button of a
## title bar, or a window on the task bar. `paint` gets the ink and this button.

var paint: Callable


func _init(new_paint: Callable = Callable()) -> void:
	paint = new_paint
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for name: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(name, StyleBoxEmpty.new())


func is_down() -> bool:
	return get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]


func _draw() -> void:
	if paint.is_valid():
		paint.call(Ink.new(self), self)
