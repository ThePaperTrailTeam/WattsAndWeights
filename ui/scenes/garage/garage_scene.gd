class_name GarageScene
extends GameScene
## The garage: the full room, when the player leans back from the desk. It is the only
## place where the player resets the breaker. Each thing in it opens its own scene.

var room: GarageRoom

var _state: GameState


func _init() -> void:
	room = GarageRoom.new()
	room.computer_selected.connect(func() -> void: go_wanted.emit("computer"))
	room.rack_selected.connect(func() -> void: go_wanted.emit("rack"))
	room.bench_selected.connect(func() -> void: go_wanted.emit("workshop"))
	room.machine_selected.connect(func(id: int) -> void: go_wanted.emit("rack/%d" % id))
	room.breaker_selected.connect(_on_breaker)
	add_child(room)


func _notification(what: int) -> void:
	# The room is below the status bar. The scene gives it its place, in a window and in a test.
	if what == NOTIFICATION_RESIZED and room != null:
		room.position = Vector2(0.0, TOP)
		room.size = Vector2(size.x, maxf(size.y - TOP, 0.0))


func bind(state: GameState) -> void:
	_state = state
	room.bind(state)


func enter() -> void:
	# The room stood still while a different scene was open. This shows it as it is now.
	room.refresh()
	room.settle()


func refresh() -> void:
	room.refresh()


func set_clock_speed(speed: float) -> void:
	room.set_clock_speed(speed)


func shows_step(step: String) -> bool:
	# The room has its own sign for the breaker.
	return step == "breaker"


## The tags of the events hang at the right, above the large door.
func card_place() -> Rect2:
	var wide: float = minf(EventToast.WIDTH + 40.0, size.x)
	return Rect2(size.x - wide, TOP, wide, size.y - TOP)


func _on_breaker() -> void:
	if _state != null and not _state.breaker_on:
		_state.reset_breaker()
