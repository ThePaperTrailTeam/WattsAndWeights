class_name GameWindow
extends RefCounted
## The window of the game: its mode, its size, and its place on the screen. `Main` makes it only
## on a real screen.
##
## A download starts in the right mode with no window before it. `project.godot` has the full
## screen for a download, and `remember` writes the choice of the player to `START_FILE`, which
## the engine reads before it makes the window. A start from the source begins in a window, so that
## the tools and `--resolution` work. The engine tells nobody about `--resolution`, but the
## window then has a size that is not the size in `project.godot`. No person asks for that size.

## The file that `application/config/project_settings_override` names.
const START_FILE: String = "user://window.cfg"
## The mode for a download only. `.template` is the word of the engine for it.
const MODE_KEY: String = "window/size/mode.template"
const WIDTH_KEY: String = "window/size/window_width_override"
const HEIGHT_KEY: String = "window/size/window_height_override"
const MODES: Dictionary[String, Window.Mode] = {
	"window": Window.MODE_WINDOWED, "full_screen": Window.MODE_FULLSCREEN,
	"exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN,
}
## A window with no size of the player takes at most this part of the free area of the screen.
const PART: float = 0.9
## A window that the system changed is a choice of the player after this time. A move from one mode
## to the next one is shorter.
const FOLLOW_SECONDS: float = 1.0

var _window: Window
var _settings: GameSettings
## The seconds in which the window and the settings do not agree.
var _different: float = 0.0


func _init(window: Window, settings: GameSettings) -> void:
	_window = window
	_settings = settings


## Shows the window of the settings, at the start of the game.
func start() -> void:
	var usual: Vector2i = Vector2i(ProjectSettings.get_setting("display/" + WIDTH_KEY),
			ProjectSettings.get_setting("display/" + HEIGHT_KEY))
	if _window.mode == Window.MODE_WINDOWED and _window.size != usual:
		# The command line has a size. This start uses it, and the file of the settings stays.
		_settings.window_mode = "window"
		return
	if _settings.window_mode == "window" and not is_full(_window.mode):
		_place(_settings.resolution)
	use(_settings.window_mode, _settings.resolution)
	remember()


## Shows a mode and a size. With zero, a window keeps its size, and a full screen becomes a window
## of a good size.
func use(mode: String, wanted: Vector2i) -> void:
	_different = 0.0
	if mode != "window":
		if _window.mode != MODES[mode]:
			_window.mode = MODES[mode]
		return
	var was_full: bool = is_full(_window.mode)
	if was_full:
		_window.mode = Window.MODE_WINDOWED
	if was_full or (wanted != Vector2i.ZERO and wanted != _window.size):
		_place(wanted)


## The size of the window, or the size that it gets after a full screen.
func size() -> Vector2i:
	return _good_size() if is_full(_window.mode) else _window.size


## The player can also use the button of the window or a key of the system. The settings follow.
## `is_trial` is true while a new picture waits for an answer. True if the settings are different now.
func follow(delta: float, mode: Window.Mode, is_trial: bool) -> bool:
	if is_trial or mode == Window.MODE_MINIMIZED or is_full(mode) == _settings.full_screen:
		_different = 0.0
		return false
	_different += delta
	return _different >= FOLLOW_SECONDS and adopt(mode)


## The settings take the mode of the window as it is now.
func adopt(mode: Window.Mode) -> bool:
	_different = 0.0
	if mode == Window.MODE_MINIMIZED or is_full(mode) == _settings.full_screen:
		return false
	_settings.window_mode = "full_screen" if is_full(mode) else "window"
	_settings.save()
	remember()
	return true


## Writes the mode for the next start. The size of a window is not in the file: the system can make
## a large window smaller, and then `start` could not know the size of a command line.
func remember() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.load(START_FILE)
	if file.get_value("display", MODE_KEY, -1) == MODES[_settings.window_mode]:
		return
	file.set_value("display", MODE_KEY, MODES[_settings.window_mode])
	# With no file, the next start only shows a different window for a moment. So a fault needs no message.
	file.save(START_FILE)


## True for Control+Command+F, the key of macOS for the full screen. The engine has no menu line for it,
## so the system does not know the key, and the game uses it.
static func is_swap_key(event: InputEventKey) -> bool:
	return event.pressed and not event.echo and event.keycode == KEY_F and event.ctrl_pressed and event.meta_pressed \
			and not event.alt_pressed and not event.shift_pressed


## Goes from a window to the full screen, or back to a window of a good size. The settings follow.
func swap() -> void:
	use("window" if is_full(_window.mode) else "full_screen", Vector2i.ZERO)


static func is_full(mode: Window.Mode) -> bool:
	return mode == Window.MODE_FULLSCREEN or mode == Window.MODE_EXCLUSIVE_FULLSCREEN


## The largest usual size that leaves some room around the window. `title` is the height of the bar
## with the name.
static func good_size(room: Vector2i, title: int) -> Vector2i:
	var most: Vector2i = Vector2i(Vector2(room) * PART) - Vector2i(0, title)
	var best: Vector2i = Vector2i.ZERO
	for each: Vector2i in GameSettings.resolutions(most):
		if each.x * each.y > best.x * best.y:
			best = each
	return best if best != Vector2i.ZERO else most


## The place of the inner part of the window: in the middle of the room, with its bar on the screen.
static func place_in(room: Rect2i, wanted: Vector2i, title: int) -> Rect2i:
	var fits: Vector2i = wanted.min(room.size - Vector2i(0, title))
	var free: Vector2i = room.size - fits - Vector2i(0, title)
	return Rect2i(room.position + free / 2 + Vector2i(0, title), fits)


func _good_size() -> Vector2i:
	return good_size(_room().size, _title())


func _room() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(_window.current_screen)


## The height of the bar. A full screen has none, so this takes the usual one of the system.
func _title() -> int:
	if is_full(_window.mode):
		return roundi(32.0 * maxf(DisplayServer.screen_get_scale(_window.current_screen), 1.0))
	return _window.get_size_with_decorations().y - _window.size.y


func _place(wanted: Vector2i) -> void:
	var area: Rect2i = place_in(_room(), wanted if wanted != Vector2i.ZERO else _good_size(), _title())
	_window.size = area.size
	_window.position = area.position
