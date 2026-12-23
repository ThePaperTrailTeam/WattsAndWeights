class_name DisplayTrial
extends RefCounted
## Shows a new window mode or a new resolution before the settings keep it. With no answer, the
## old picture comes back, so a picture that a person cannot see is not for ever.
##
## `Main` gives the functions of the window, and it calls `advance` in each frame.

## A trial started or ended.
signal changed

const SECONDS: float = 15.0

## Shows a mode and a size: `func(mode: String, size: Vector2i) -> void`.
var apply: Callable
## The size of the window now, as a `Vector2i`. The settings do not know the size that a player
## gave the window with the pointer.
var measure: Callable

var _settings: GameSettings
var _mode: String = ""
var _size: Vector2i = Vector2i.ZERO
var _left: float = 0.0
var _old_size: Vector2i = Vector2i.ZERO


func _init(settings: GameSettings, how: Callable, size_of_now: Callable) -> void:
	_settings = settings
	apply = how
	measure = size_of_now


## Shows the new picture and starts the wait. False if the mode or the size does not exist.
func start(mode: String, size: Vector2i) -> bool:
	if not GameSettings.is_choice("window_mode", mode) or not GameSettings.is_resolution(size):
		return false
	if not is_waiting():
		_old_size = _settings.resolution if _settings.full_screen else measure.call()
	_mode = mode
	_size = size
	_left = SECONDS
	apply.call(mode, size)
	changed.emit()
	return true


func is_waiting() -> bool:
	return _left > 0.0


## The whole seconds until the old picture comes back.
func seconds_left() -> int:
	return ceili(_left)


## The player sees the new picture and keeps it.
func keep() -> void:
	if not is_waiting():
		return
	_left = 0.0
	_settings.choose_display(_mode, _size)
	changed.emit()


func take_back() -> void:
	if not is_waiting():
		return
	_left = 0.0
	apply.call(_settings.window_mode, _old_size)
	changed.emit()


func advance(delta: float) -> void:
	if is_waiting() and _left - delta <= 0.0:
		take_back()
	elif is_waiting():
		_left -= delta
