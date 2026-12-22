class_name WorkshopScene
extends GameScene
## The workshop: the place where the player builds a PC.
## It shows the workbench of version 0.1 until the blueprint takes its place.

var bench: Workbench

var _state: GameState
var _had_power: bool = true


func _init() -> void:
	bench = Workbench.new()
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bench.offset_top = TOP
	bench.finished.connect(_on_finished)
	bench.shop_wanted.connect(func(type: String) -> void:
		go_wanted.emit("computer/shop" if type.is_empty() else "computer/shop/" + type))
	bench.rack_wanted.connect(func() -> void:
		go_wanted.emit("rack/%d" % _state.machines[-1].id))
	add_child(bench)


func skin() -> StatusSkin.Kind:
	return StatusSkin.Kind.PAPER


func bind(state: GameState) -> void:
	_state = state
	_had_power = state.breaker_on
	bench.bind(state)


func leave() -> bool:
	bench.put_back()
	# The finished PC is in the rack now, so the next build starts with an empty place.
	bench.start_new_build()
	return true


func refresh() -> void:
	if _had_power and not _state.breaker_on:
		bench.put_back()
	_had_power = _state.breaker_on
	bench.refresh()


func set_clock_speed(speed: float) -> void:
	bench.speed_index = SimClock.SPEEDS.find(speed)


func is_busy() -> bool:
	return bench.is_dragging()


func is_at(_topic: String) -> bool:
	return true


func shows_step(step: String) -> bool:
	# The workbench has its own line for the next part.
	return step != "breaker"


## The free parts with this id that are in the PC on the workbench.
func on_bench(part_id: String) -> int:
	return bench.on_bench(part_id)


func _on_finished(build: PcBuild, name: String) -> void:
	var problem: String = _state.assemble(build, name)
	if problem.is_empty():
		bench.show_finished()
	else:
		bench.show_message(problem)
