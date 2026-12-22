class_name GarageScene
extends GameScene
## The garage: the full room, and the only place where the player resets the breaker.
## It shows the room of version 0.1 until the new garage takes its place.

const ROOM: String = "res://ui/room/room_view.tscn"

var room: RoomView

var _state: GameState


func _init() -> void:
	room = (load(ROOM) as PackedScene).instantiate() as RoomView
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room.offset_top = TOP
	room.has_bench_sign = false
	room.machine_selected.connect(func(id: int) -> void: go_wanted.emit("rack/%d" % id))
	room.bench_selected.connect(func() -> void: go_wanted.emit("workshop"))
	room.breaker_selected.connect(_on_breaker)
	add_child(room)


func bind(state: GameState) -> void:
	_state = state
	room.bind(state)


func enter() -> void:
	# The room stands still while a different scene is open. This shows it as it is now.
	room.bind(_state)


func set_clock_speed(speed: float) -> void:
	room.set_clock_speed(speed)


func shows_step(step: String) -> bool:
	# The room has its own sign for the breaker.
	return step == "breaker"


func _on_breaker() -> void:
	if not _state.breaker_on:
		_state.reset_breaker()
