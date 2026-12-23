class_name GameSettings
extends RefCounted
## The choices of the player that are not part of one game. A new game keeps them.

const FILE: String = "settings.cfg"

## The settings that the game uses now, or null before the game read them. A scene reads
## its own values here.
static var active: GameSettings

## True if the picture moves from one scene to the next one. With false, the camera of a
## 3D scene has no sway, and no fan turns.
var scene_move: bool = true
## The quality of the light in the 3D scenes: "high" or "low". The low one costs less than
## half on a slow computer.
var light_quality: String = "high"
## True if the game fills the screen.
var full_screen: bool = false
## The volume of each kind of sound, from 0 to 1. The keys are the ones of `GameSound.BUSES`.
var volumes: Dictionary[String, float] = {"music": 1.0, "effects": 1.0, "machines": 1.0}
## True if the game makes no sound while a different window is in front.
var mute_in_background: bool = false
## The letters of the places that the player used one time, from "awds". `KeyHints` shows the
## others.
var used_keys: String = ""

var _path: String


## Reads the settings in this folder. A value that is absent or wrong keeps its default.
static func open(folder: String) -> GameSettings:
	var made: GameSettings = GameSettings.new()
	made._path = folder.path_join(FILE)
	var file: ConfigFile = ConfigFile.new()
	if file.load(made._path) == OK:
		var value: Variant = file.get_value("game", "scene_move", true)
		if value is bool:
			made.scene_move = value
		var quality: Variant = file.get_value("game", "light_quality", "high")
		if quality is String and ["high", "low"].has(quality):
			made.light_quality = quality
		var full: Variant = file.get_value("game", "full_screen", false)
		if full is bool:
			made.full_screen = full
		for kind: String in made.volumes:
			var volume: Variant = file.get_value("sound", kind, 1.0)
			if (volume is float or volume is int) and is_finite(volume):
				made.volumes[kind] = clampf(volume, 0.0, 1.0)
		var is_muted: Variant = file.get_value("sound", "mute_in_background", false)
		if is_muted is bool:
			made.mute_in_background = is_muted
		var letters: Variant = file.get_value("game", "used_keys", "")
		if letters is String:
			made.used_keys = letters
	active = made
	return made


## The player used the key of a place. Only the first use writes the file.
func learn_key(letter: String) -> void:
	if not used_keys.contains(letter):
		used_keys += letter
		save()


func save() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file: ConfigFile = ConfigFile.new()
	file.set_value("game", "scene_move", scene_move)
	file.set_value("game", "light_quality", light_quality)
	file.set_value("game", "full_screen", full_screen)
	for kind: String in volumes:
		file.set_value("sound", kind, volumes[kind])
	file.set_value("sound", "mute_in_background", mute_in_background)
	file.set_value("game", "used_keys", used_keys)
	var error: Error = file.save(_path)
	if error != OK:
		push_warning("The settings are not saved: %s" % error_string(error))
