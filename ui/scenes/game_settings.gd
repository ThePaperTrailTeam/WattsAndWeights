class_name GameSettings
extends RefCounted
## The choices of the player that are not part of one game. A new game keeps them.

const FILE: String = "settings.cfg"

## True if the picture moves from one scene to the next one.
var scene_move: bool = true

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
	return made


func save() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file: ConfigFile = ConfigFile.new()
	file.set_value("game", "scene_move", scene_move)
	var error: Error = file.save(_path)
	if error != OK:
		push_warning("The settings are not saved: %s" % error_string(error))
