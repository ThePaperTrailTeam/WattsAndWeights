class_name GarageScene
extends GameScene
## The garage: the full room, when the player leans back from the desk. It is the only
## place where the player resets the breaker. Each thing in it opens its own scene.

## The stage has the room. `room` is the room of the stage.
var stage: WorldStage
var room: GarageRoom

var _state: GameState


func _init() -> void:
	stage = WorldStage.new()
	room = stage.room
	stage.thing_pressed.connect(_on_thing)
	add_child(stage)


func _notification(what: int) -> void:
	# The room is below the status bar. The scene gives it its place, in a window and in a test.
	if what == NOTIFICATION_RESIZED and stage != null:
		_fit()


## Puts the room below the status bar.
func _fit() -> void:
	stage.position = Vector2(0.0, TOP)
	stage.size = Vector2(size.x, maxf(size.y - TOP, 0.0))
	stage.fit()


func bind(state: GameState) -> void:
	_state = state
	_fit()
	stage.bind(state)


func enter() -> void:
	# The room stood still while a different scene was open. This shows it as it is now.
	_use_settings()
	_fit()
	room.refresh()
	room.settle()


func refresh() -> void:
	_use_settings()
	room.refresh()


## Reads the settings for the motion and for the light quality.
func _use_settings() -> void:
	var settings: GameSettings = GameSettings.active
	if settings == null:
		return
	if room.motion != settings.scene_move:
		room.motion = settings.scene_move
	room.set_low_quality(settings.light_quality == "low")


func set_clock_speed(speed: float) -> void:
	room.set_clock_speed(speed)


func shows_step(step: String) -> bool:
	# The room has its own sign for the breaker.
	return step == "breaker"


## The tags of the events hang at the right, above the large door.
func card_place() -> Rect2:
	var wide: float = minf(EventToast.WIDTH + 40.0, size.x)
	return Rect2(size.x - wide, TOP, wide, size.y - TOP)


## The stage resets the breaker itself. Each other thing is a place to go to.
func _on_thing(path: String) -> void:
	if path != "breaker":
		go_wanted.emit(path)
