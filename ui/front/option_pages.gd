class_name OptionPages
extends RefCounted
## The pages of the options on the clipboard. Each setting of `GameSettings` has one line here.
## A line works at once. Only the window mode and the resolution wait for the line that uses them,
## and then for an answer, see `DisplayTrial`.

## The pages with the words on their marks and their titles.
const PAGES: Dictionary[String, String] = {
	"video": "Video", "game": "Game", "controls": "Controls", "access": "Access",
	"sound": "Sound", "privacy": "Privacy",
}
const MODES: Dictionary[String, String] = {
	"full_screen": "Full screen", "window": "Window", "exclusive": "Exclusive",
}
const SOUNDS: Dictionary[String, String] = {
	"master": "All sound", "music": "Music", "effects": "Effects", "machines": "Machines",
}
## The start of the name of a line for an event that pauses the game, and for a key.
const PAUSE: String = "pause:"
const KEY: String = "key:"

## The window mode and the resolution on the page, before the player uses them.
var mode: String = "full_screen"
var resolution: Vector2i = Vector2i.ZERO

var _page: ClipPage
var _settings: GameSettings
var _display: DisplayTrial


func _init(page: ClipPage, settings: GameSettings, display: DisplayTrial) -> void:
	_page = page
	_settings = settings
	_display = display
	forget_display()


## The page shows the picture that the player has now.
func forget_display() -> void:
	mode = _settings.window_mode
	resolution = Vector2i.ZERO


func build(id: String) -> void:
	var words: PackedStringArray = PackedStringArray()
	for name: String in PAGES.values():
		words.append(name.to_upper())
	_page.marks(PackedStringArray(PAGES.keys()), words, id)
	_page.title(PAGES[id])
	match id:
		"video":
			_video()
		"game":
			_game()
		"controls":
			_controls()
		"access":
			_access()
		"sound":
			for kind: String in SOUNDS:
				_page.ruler(kind, SOUNDS[kind], _settings.volumes[kind])
			_page.space(6.0)
			_tick("mute_in_background", "Mute in the background")
		"privacy":
			_page.text("The game uses no network. It sends no data to anyone.")
			_page.space(6.0)
			_page.text("Your saves and your settings are files in a folder on this computer.")
	_page.space(10.0)
	_page.line("back", "Back")


## Uses a new value of a line. True if the page must show itself again.
func use(id: String, value: Variant) -> bool:
	if id == "window_mode":
		mode = value
		return true
	if id == "resolution":
		resolution = value
		return true
	if SOUNDS.has(id):
		_settings.choose_volume(id, value)
	elif id.begins_with(PAUSE):
		_settings.choose_pause(id.trim_prefix(PAUSE), value)
	else:
		_settings.choose(id, value)
	return id in ["large_text", "less_motion", "language"]


## True if the player selected a different picture and does not use it yet.
func has_new_display() -> bool:
	return mode != _settings.window_mode or (mode == "window" and resolution != Vector2i.ZERO)


func use_display() -> void:
	_display.start(mode, resolution if mode == "window" else _settings.resolution)


## The question while a new picture waits. The seconds go down.
func question() -> String:
	var left: int = _display.seconds_left()
	return "Keep this picture? The old one comes back in %d %s." % [left, "second" if left == 1 else "seconds"]


# ---------------------------------------------------------------- the pages

func _video() -> void:
	_page.value("window_mode", "Window", MODES.keys(), PackedStringArray(MODES.values()), mode)
	if mode == "window":
		var now: Vector2i = _window_size()
		var sizes: Array = [Vector2i.ZERO]
		var words: PackedStringArray = PackedStringArray(["%dx%d" % [now.x, now.y]])
		for size: Vector2i in GameSettings.resolutions(_screen_size()):
			if size != now:
				sizes.append(size)
				words.append("%dx%d" % [size.x, size.y])
		_page.value("resolution", "Resolution", sizes, words, resolution)
	else:
		_page.text("The game has the size of the screen." if mode == "exclusive"
				else "A borderless full screen, with the size of the screen.", true)
	var use_line: PaperChoice = _page.line("use_display", "Use this picture")
	use_line.disabled = not has_new_display()
	_page.space(6.0)
	_tick("vertical_sync", "Vertical sync")
	_value("frame_limit", "Frame limit", func(value: int) -> String:
		return "None" if value == 0 else str(value))
	_value("light_quality", "Light", func(value: String) -> String: return value.capitalize())
	_value("interface_size", "Interface size", func(value: int) -> String: return "%d %%" % value)
	_page.text("A place with little room, such as the PC or this paper, stops at a smaller size.", true)


func _game() -> void:
	_value("language", "Language", Language.title_of)
	_tick("hints", "Show the first steps and the key letters")
	_value("save_seconds", "Save every", func(value: int) -> String:
		return "%d seconds" % value if value < 60 else ("1 minute" if value == 60 else "%d minutes" % (value / 60)))
	_value("temperature", "Temperature", func(value: String) -> String: return "°F" if value == "fahrenheit" else "°C")
	_value("profit_time", "Profit on the bar", func(value: String) -> String: return "Each " + value)
	_tick("invented_names", "Invented names for the parts")
	_page.space(8.0)
	_page.head("The game pauses when")
	for type: String in GameSettings.PAUSES:
		_page.tick(PAUSE + type, GameSettings.PAUSES[type], _settings.pauses.has(type))
	_mods()


## The mods are only read at the start of the game, so a change here is for the next start.
func _mods() -> void:
	_page.space(8.0)
	_page.head("Mods")
	_tick("mods", "Use the mods in the folder")
	var count: int = DataFiles.mods.size()
	if count == 0:
		_page.text("No mod is in use now.", true)
	else:
		_page.text("In use: %s." % ", ".join(DataFiles.mods), true)
	for problem: String in DataFiles.problems.slice(0, 3):
		_page.text("Not used: " + problem, true)
	_page.text("A change needs a new start of the game.", true)
	_page.line("mods_folder", "Open the folder")


func _controls() -> void:
	_page.text("Select a line, and then press the new key.", true)
	for action: String in KeyMap.ACTIONS:
		_page.line(KEY + action, "%s  %s" % [KeyMap.label(action), KeyMap.ACTIONS[action]])
	_page.space(6.0)
	var reset: PaperChoice = _page.line("reset_keys", "Use the standard keys")
	reset.disabled = _settings.keys.is_empty()


func _access() -> void:
	_tick("large_text", "Large text")
	_tick("less_motion", "Less motion")
	_page.text("No walk, no moving door, and no screen saver. The fans stand still.", true)
	var move: PaperChoice = _tick("scene_move", "Motion of the view")
	if _settings.less_motion:
		move.reason = "Less motion is on."
	_tick("no_flashes", "No flashes")
	_tick("safe_colors", "Colors for color-blind players")
	_page.text("The lights use blue, yellow, white, and orange, and not red and green.", true)
	_tick("captions", "Captions for important sounds")


func _tick(id: String, words: String) -> PaperChoice:
	return _page.tick(id, words, _settings.get(id))


func _value(id: String, words: String, text_of: Callable) -> void:
	var values: Array = GameSettings.choices(id)
	var texts: PackedStringArray = PackedStringArray()
	for value: Variant in values:
		texts.append(text_of.call(value))
	_page.value(id, words, values, texts, _settings.get(id))


func _window_size() -> Vector2i:
	var size: Vector2i = _display.measure.call()
	return size if size != Vector2i.ZERO else Vector2i(1280, 720)


func _screen_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size(_page.get_window().current_screen if _page.is_inside_tree() else DisplayServer.SCREEN_PRIMARY)
