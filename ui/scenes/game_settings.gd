class_name GameSettings
extends RefCounted
## The choices of the player that are not part of one game. A new game keeps them.
##
## A page of the options needs only this class: `choices` gives the values of a setting,
## `choose` selects one of them, writes the file, and emits `changed`. The game listens to
## `changed`, so each setting works at once. The volumes, the keys, and the events that pause the
## game have their own functions. A new resolution goes through `DisplayTrial`.

## The key of the setting that changed, such as `light_quality`. The volumes use `volumes`, the
## keys use `keys`, and the events use `pauses`.
signal changed(key: String)

const FILE: String = "settings.cfg"
## This mark is in a file that knows the full screen as the usual mode. In a file with no mark,
## the mode "window" is not a choice of the player: the older versions always wrote it.
const FULL_SCREEN_MARK: String = "full_screen_is_usual"

## The values of each setting that has a list. The first one is the usual one.
const CHOICES: Dictionary[String, Array] = {
	# `exclusive` gives the full screen to the game alone, if the system knows this mode.
	"window_mode": ["full_screen", "window", "exclusive"],
	"vertical_sync": [true, false],
	# Frames in a second. 0 is no limit.
	"frame_limit": [0, 30, 60, 90, 120, 144, 165, 240],
	"light_quality": ["high", "low"],
	# Percent of the usual size. `InterfaceSize` has the largest one of each place.
	"interface_size": [100, 75, 90, 110, 125, 150, 175, 200],
	"hints": [true, false],
	"scene_move": [true, false],
	"save_seconds": [30, 60, 120, 300, 600],
	"large_text": [false, true],
	"less_motion": [false, true],
	"mute_in_background": [false, true],
	"temperature": ["celsius", "fahrenheit"],
	# The profit on the task bar is for one real second at 1x, or for one day of the company.
	"profit_time": ["second", "day"],
	"invented_names": [false, true],
	"mods": [true, false],
	"safe_colors": [false, true],
	"no_flashes": [false, true],
	"captions": [false, true],
}
## The part of the file for a setting. All others are in `game`.
const PARTS: Dictionary[String, String] = {"mute_in_background": "sound"}
## The events that can pause the game, and their words for the page. Only the first one does it at
## the start.
const PAUSES: Dictionary[String, String] = {
	"breaker_tripped": "The breaker trips",
	"supply_overload": "A PC shuts down",
	"office_tripped": "A breaker of the office or the hall trips",
	"power_cut": "The office or the hall has a power cut",
	"pc_fault": "A part of a PC dies",
	"used_fault": "A used part dies",
	"world_event": "Something happens in the world",
	"contract_down": "A contract has no service",
	"cash_negative": "The cash goes below zero",
	"share_offer": "An investor makes an offer",
	"line_out": "The internet goes out",
	"training_done": "A model is ready",
	"delivery": "Parts arrive",
	"goal_done": "A goal is complete",
	"record": "You get a record",
}
## The window sizes that a page can show, if the screen has room for them.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160),
]

## The settings that the game uses now, or null before the game read them. A scene reads
## its own values here.
static var active: GameSettings

var window_mode: String = "full_screen"
## The size of the window in pixels. Zero is the size that the system gives. A full screen has the
## size of the screen.
var resolution: Vector2i = Vector2i.ZERO
var vertical_sync: bool = true
var frame_limit: int = 0
## The quality of the light in the 3D scenes: "high" or "low". The low one costs less than
## half on a slow computer.
var light_quality: String = "high"
var interface_size: int = 100
## True if the note shows the first steps, and if the letters of the places show.
var hints: bool = true
## True if the picture moves from one scene to the next one. With false, the
## camera does not move, and no fan turns.
var scene_move: bool = true
## The real seconds between two automatic saves.
var save_seconds: int = 30
var large_text: bool = false
## Stronger than `scene_move`: no screen saver starts too.
var less_motion: bool = false
## The volume of each kind of sound, from 0 to 1. The keys are the ones of `GameSound.BUSES`.
var volumes: Dictionary[String, float] = {"master": 1.0, "music": 1.0, "effects": 1.0, "machines": 1.0}
## True if the game makes no sound while a different window is in front.
var mute_in_background: bool = false
var temperature: String = "celsius"
## The code of the language, such as "sq". The files in `data/languages` give the choices.
var language: String = Language.ENGLISH
var profit_time: String = "second"
## True if the parts and their makers have the names of `PartNames`.
var invented_names: bool = false
## True if the game reads the folder of the mods at its start. See `DataFiles`.
var mods: bool = true
## The colors of `LampLook` for a color-blind player, and lights that never flash.
var safe_colors: bool = false
var no_flashes: bool = false
## True if an important sound also shows its words. See `SoundCaption`.
var captions: bool = false
## The events of `PAUSES` that pause the game.
var pauses: Array[String] = ["breaker_tripped"]
## The keys that the player changed, by the action. See `KeyMap`.
var keys: Dictionary[String, int] = {}
## The letters of the places that the player used one time, from "awds". `KeyHints` shows the
## others.
var used_keys: String = ""

var full_screen: bool:
	get:
		return window_mode != "window"

var _path: String


## Reads the settings in this folder. A value that is absent or wrong keeps its default.
static func open(folder: String) -> GameSettings:
	var made: GameSettings = GameSettings.new()
	made._path = folder.path_join(FILE)
	var file: ConfigFile = ConfigFile.new()
	if file.load(made._path) == OK:
		made._read(file)
	active = made
	made._share()
	return made


## Gives the values to the classes that know nothing of the settings.
func _share() -> void:
	Units.is_fahrenheit = temperature == "fahrenheit"
	PartNames.is_invented = invented_names
	LampLook.is_safe = safe_colors
	LampLook.is_steady = no_flashes
	Language.use(language)


func _read(file: ConfigFile) -> void:
	for key: String in CHOICES:
		var value: Variant = file.get_value(PARTS.get(key, "game"), key, get(key))
		if is_choice(key, value):
			set(key, value)
	var chosen: Variant = file.get_value("game", "language", language)
	# A mod can have this language, and the game reads the mods later. `Main` looks at it again.
	if chosen is String and (chosen as String).is_valid_identifier():
		language = chosen
	if window_mode == "window" and not file.has_section_key("game", FULL_SCREEN_MARK):
		window_mode = "full_screen"
	var size: Variant = file.get_value("game", "resolution", Vector2i.ZERO)
	if size is Vector2i and is_resolution(size):
		resolution = size
	for kind: String in volumes:
		var volume: Variant = file.get_value("sound", kind, 1.0)
		if (volume is float or volume is int) and is_finite(volume):
			volumes[kind] = clampf(volume, 0.0, 1.0)
	var events: Variant = file.get_value("game", "pauses", pauses.duplicate())
	if events is Array:
		pauses.clear()
		for type: String in PAUSES:
			if (events as Array).has(type):
				pauses.append(type)
	for action: String in KeyMap.ACTIONS:
		var code: Variant = file.get_value("keys", action, KEY_NONE)
		if code is int and KeyMap.problem(action, code, keys).is_empty():
			keys[action] = code
	var letters: Variant = file.get_value("game", "used_keys", "")
	if letters is String:
		used_keys = letters


# ---------------------------------------------------------------- the choices

static func is_choice(key: String, value: Variant) -> bool:
	if key == "language":
		return value is String and Language.codes().has(value)
	return CHOICES.has(key) and CHOICES[key].any(
			func(each: Variant) -> bool: return typeof(each) == typeof(value) and each == value)


## The values for a page, in the order of their size.
static func choices(key: String) -> Array:
	var values: Array = (Language.codes() as Array) if key == "language" else CHOICES.get(key, []).duplicate()
	if key == "interface_size":
		values.sort()
	return values


## Selects a value, and writes the file. False if the setting does not have this value.
func choose(key: String, value: Variant) -> bool:
	if not is_choice(key, value):
		return false
	if get(key) != value:
		set(key, value)
		_share()
		save()
		changed.emit(key)
	return true


## `DisplayTrial` calls this after the player keeps a new picture.
func choose_display(mode: String, size: Vector2i) -> bool:
	if not is_choice("window_mode", mode) or not is_resolution(size):
		return false
	window_mode = mode
	resolution = size
	save()
	changed.emit("window_mode")
	return true


static func is_resolution(size: Vector2i) -> bool:
	return size == Vector2i.ZERO or RESOLUTIONS.has(size)


## The window sizes that a screen has room for.
static func resolutions(screen: Vector2i) -> Array[Vector2i]:
	return RESOLUTIONS.filter(
			func(size: Vector2i) -> bool: return size.x <= screen.x and size.y <= screen.y)


func choose_volume(kind: String, volume: float) -> bool:
	if not volumes.has(kind) or not is_finite(volume):
		return false
	volumes[kind] = clampf(volume, 0.0, 1.0)
	save()
	changed.emit("volumes")
	return true


## Selects if an event of `PAUSES` pauses the game.
func choose_pause(type: String, is_on: bool) -> bool:
	if not PAUSES.has(type):
		return false
	pauses.erase(type)
	if is_on:
		pauses.append(type)
	save()
	changed.emit("pauses")
	return true


## Gives an action of `KeyMap.ACTIONS` a new key. An empty text on success, or the reason.
func choose_key(action: String, code: int) -> String:
	var reason: String = KeyMap.problem(action, code, keys)
	if reason.is_empty():
		keys[action] = code
		save()
		changed.emit("keys")
	return reason


func reset_keys() -> void:
	keys.clear()
	save()
	changed.emit("keys")


## True if the view and the things in it move.
func has_motion() -> bool:
	return scene_move and not less_motion


## The player used the key of a place. Only the first use writes the file.
func learn_key(letter: String) -> void:
	if not used_keys.contains(letter):
		used_keys += letter
		save()


func save() -> void:
	if _path.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file: ConfigFile = ConfigFile.new()
	for key: String in CHOICES:
		file.set_value(PARTS.get(key, "game"), key, get(key))
	file.set_value("game", FULL_SCREEN_MARK, true)
	file.set_value("game", "resolution", resolution)
	file.set_value("game", "language", language)
	for kind: String in volumes:
		file.set_value("sound", kind, volumes[kind])
	file.set_value("game", "pauses", pauses)
	for action: String in keys:
		file.set_value("keys", action, keys[action])
	file.set_value("game", "used_keys", used_keys)
	var error: Error = file.save(_path)
	if error != OK:
		push_warning("The settings are not saved: %s" % error_string(error))
