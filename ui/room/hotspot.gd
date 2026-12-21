class_name Hotspot
extends Control
## A place in the room that a person can click: a machine, the workbench, or the breaker.
## It shows an outline when the pointer is on it, when it has the focus, or with `selected`.

signal pressed

var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

var _hovered: bool = false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	var is_click: bool = click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	if is_click or event.is_action_pressed("ui_accept"):
		accept_event()
		pressed.emit()


func _draw() -> void:
	var all: Rect2 = Rect2(Vector2.ZERO, size)
	if selected:
		draw_style_box(_outline(Palette.fade(Palette.AMBER, 0.18), 7.0), all.grow(3.0))
		draw_style_box(_outline(Palette.AMBER, 2.0), all)
	elif _hovered or has_focus():
		draw_style_box(_outline(Palette.fade(Palette.AMBER_HIGH, 0.2), 5.0), all.grow(2.0))
		draw_style_box(_outline(Palette.AMBER_HIGH, 1.5), all)


func _set_hovered(value: bool) -> void:
	_hovered = value
	queue_redraw()


func _outline(color: Color, thick: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(ceili(thick))
	box.set_corner_radius_all(Palette.CORNER + ceili(thick))
	return box
