class_name GarageSpot
extends Control
## An area of the garage that the player clicks: the computer, the rack, a machine, the
## workshop bench, or the breaker panel. The keyboard reaches it too.

signal pressed
## The pointer or the focus came to the area or left it.
signal pointed(is_on: bool)

var is_pointed: bool = false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_point.bind(true))
	mouse_exited.connect(_point.bind(false))
	focus_entered.connect(_point.bind(true))
	focus_exited.connect(_point.bind(false))


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		pressed.emit()


func _point(is_on: bool) -> void:
	is_pointed = is_on or has_focus()
	pointed.emit(is_pointed)
