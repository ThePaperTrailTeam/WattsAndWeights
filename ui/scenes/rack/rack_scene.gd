class_name RackScene
extends GameScene
## The rack: the machines and the panel of one machine. The topic is the id of a machine.
## It shows the room and the machine panel of version 0.1 until the new rack takes their place.

const ROOM: String = "res://ui/room/room_view.tscn"

var room: RoomView
var panel: MachinePanel

var _state: GameState


func _init() -> void:
	room = (load(ROOM) as PackedScene).instantiate() as RoomView
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room.offset_top = TOP
	room.has_bench_sign = false
	room.machine_selected.connect(_show_machine)
	room.bench_selected.connect(func() -> void: go_wanted.emit("workshop"))
	room.breaker_selected.connect(func() -> void: go_wanted.emit("garage"))
	add_child(room)
	panel = MachinePanel.new()
	panel.visible = false
	panel.close_pressed.connect(close_panel)
	panel.told.connect(func(text: String) -> void: told.emit(text, false))
	panel.models_wanted.connect(func() -> void: go_wanted.emit("computer/models"))
	add_child(panel)
	resized.connect(_layout)
	_layout()


func bind(state: GameState) -> void:
	_state = state
	room.bind(state)
	panel.bind(state)
	close_panel()


func enter() -> void:
	# The room stands still while a different scene is open. This shows it as it is now.
	room.bind(_state)
	if panel.visible and _state.find_machine(panel.machine_id) != null:
		# The form keeps what the player wrote before they left.
		room.selected_machine_id = panel.machine_id
	elif _state.find_machine(panel.machine_id) != null:
		_show_machine(panel.machine_id)
	elif not _state.machines.is_empty():
		_show_machine(_state.machines[0].id)
	else:
		close_panel()


func leave() -> bool:
	return not is_busy()


func refresh() -> void:
	if not panel.visible:
		return
	if _state.find_machine(panel.machine_id) == null:
		close_panel()
	else:
		panel.refresh()


func set_clock_speed(speed: float) -> void:
	room.set_clock_speed(speed)


func open(topic: String) -> void:
	if topic.is_valid_int():
		_show_machine(topic.to_int())


func is_at(topic: String) -> bool:
	return topic.is_empty() or (panel.visible and topic == str(panel.machine_id))


func is_busy() -> bool:
	return panel.visible and panel.ask.is_asking()


func go_back() -> bool:
	if is_busy():
		panel.ask.close()
		return true
	if panel.visible:
		close_panel()
		return true
	return false


func close_panel() -> void:
	panel.visible = false
	panel.ask.close()
	room.selected_machine_id = 0
	view_changed.emit()


func guide_place() -> Rect2:
	return _free()


func card_place() -> Rect2:
	return _free()


func _show_machine(id: int) -> void:
	if _state.find_machine(id) == null:
		return
	room.selected_machine_id = id
	panel.show_machine(id)
	panel.visible = true
	view_changed.emit()


## The area next to the panel.
func _free() -> Rect2:
	var right: float = panel.offset_left if panel.visible else size.x
	return Rect2(0.0, TOP, right, size.y - TOP)


func _layout() -> void:
	panel.offset_left = size.x - roundf(size.x / 3.0)
	panel.offset_top = TOP
	panel.offset_right = size.x
	panel.offset_bottom = size.y
