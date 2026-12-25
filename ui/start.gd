class_name StartScreen
extends Control
## The first scene of the program. It shows the flat picture of the door, and then it loads the game.
## The game needs some seconds for its scenes, and at the first start many more. Thus the picture is on
## the screen before the game starts to load. The screen of the game shows the same picture, so the
## player sees no change.

const GAME: String = "res://ui/main.tscn"
## The folder where the engine keeps the programs of the graphics card.
const CACHE: String = "user://shader_cache"
## The frames that the engine draws before the work starts. The second one is on the screen for sure.
const FRAMES: int = 2

var loading: LoadingScreen
var _frame: DrawnFrame = DrawnFrame.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading = LoadingScreen.new()
	add_child(loading)
	LoadingScreen.is_first_start = has_new_file(CACHE, Time.get_unix_time_from_system() - float(Time.get_ticks_msec()) / 1000.0)
	loading.open()


func _ready() -> void:
	_frame.ask()


func _process(delta: float) -> void:
	loading.advance(delta, false)
	if _frame.is_drawn(FRAMES):
		set_process(false)
		open_game(load(GAME) as PackedScene)


## Puts the game in the place of this screen, in one step. No frame is empty between the two.
func open_game(game: PackedScene) -> Node:
	var made: Node = game.instantiate()
	var tree: SceneTree = get_tree()
	tree.root.add_child(made)
	tree.current_scene = made
	queue_free()
	return made


## True if a file in the folder is younger than a time in seconds. The engine fills its cache before the
## first script runs, so a file that this start made tells that the cache had no use before.
static func has_new_file(folder: String, since: float) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return false
	for file: String in DirAccess.get_files_at(folder):
		if FileAccess.get_modified_time(folder.path_join(file)) >= floori(since):
			return true
	for name: String in DirAccess.get_directories_at(folder):
		if has_new_file(folder.path_join(name), since):
			return true
	return false
