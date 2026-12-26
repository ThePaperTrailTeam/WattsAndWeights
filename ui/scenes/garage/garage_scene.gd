class_name GarageScene
extends GameScene
## The garage: the full room, when the player leans back from the desk. It is the only
## place where the player resets the breaker. Each thing in it opens its own scene.

## The stage has the two rooms. `room` is the garage.
var stage: WorldStage
var room: GarageRoom

var _state: GameState


func _init() -> void:
	stage = WorldStage.new()
	room = stage.room
	stage.thing_pressed.connect(_on_thing)
	add_child(stage)


func _notification(what: int) -> void:
	# The scene gives the stage its size, in a window and in a test.
	if what == NOTIFICATION_RESIZED and stage != null:
		_fit()


## The stage fills the scene.
func _fit() -> void:
	stage.position = Vector2.ZERO
	stage.size = size
	stage.fit()


func bind(state: GameState) -> void:
	_state = state
	_fit()
	stage.bind(state)


func enter() -> void:
	# The room stood still while a different scene was open. This shows it as it is now.
	_use_settings()
	_fit()
	stage.here.refresh()
	stage.here.settle()


func refresh() -> void:
	_use_settings()
	stage.refresh()


## Reads the settings for the motion and for the light quality.
func _use_settings() -> void:
	var settings: GameSettings = GameSettings.active
	if settings != null:
		stage.use_settings(settings.has_motion(), settings.light_quality == "low")


func set_clock_speed(speed: float) -> void:
	stage.set_clock_speed(speed)


## The stage resets the breaker itself. Each other thing is a place to go to.
func _on_thing(path: String) -> void:
	if path != "breaker":
		go_wanted.emit(path)
