class_name RackScene
extends MachineScene
## The rack: eight places on two shelves of the 3D room. The stage draws the machines, and this
## scene has the areas for the pointer, the small label, and the papers. A click on a machine
## goes near it, and there a paper has the work for it. The topic is the id of a machine.

const COLUMNS: int = 4

## The number of the selected place, from 0.
var selected: int = 0
var places: Array[RackSpot] = []
## The number of the place below the pointer, or -1. The keyboard shows its place itself.
var _hovered: int = -1
var _is_by_key: bool = false


func _init() -> void:
	_make_content()
	for index: int in GameState.MAX_MACHINES:
		var place: RackSpot = RackSpot.new()
		place.index = index
		place.pressed.connect(_on_place.bind(index))
		place.mouse_entered.connect(_on_hover.bind(index, true))
		place.mouse_exited.connect(_on_hover.bind(index, false))
		place.gui_input.connect(func(_event: InputEvent) -> void: _over.queue_redraw())
		places.append(place)
		_content.add_child(place)
	_make_papers()


# ---------------------------------------------------------------- the scene

func bind(state: GameState) -> void:
	idle.bind(state)
	selected = 0
	super(state)
	refresh()


func enter() -> void:
	_layout()


func refresh() -> void:
	var is_new: bool = false
	for place: RackSpot in places:
		var machine: Machine = _machine_at(place.index)
		var id: int = 0 if machine == null else machine.id
		is_new = is_new or id != place.machine_id
		place.machine_id = id
	if is_new:
		_layout()
	super()
	if _hovered >= 0 or _is_by_key:
		_over.queue_redraw()


func open(topic: String) -> void:
	if not topic.is_valid_int() or is_at(topic):
		return
	var pcs: Array[Machine] = _pcs()
	for index: int in pcs.size():
		if pcs[index].id == topic.to_int():
			_select(index)
			_show(Open.KEYS)


func remember(memory: Dictionary) -> void:
	idle.remember(memory)


## The machine at the selected place, or null for a free one.
func selected_machine() -> Machine:
	return _machine_at(selected)


func is_at(topic: String) -> bool:
	return topic.is_empty() or (_open != Open.NONE and topic == str(selected_id()))


## The arrows move between the places, and Return goes near a machine. While its paper is open,
## up, down, and Return belong to the paper.
func handle_key(event: InputEventKey) -> bool:
	if is_busy() or _open == Open.FORM or _open == Open.RUN:
		return false
	var column: int = selected % COLUMNS
	if event.is_action("ui_left") or event.is_action("ui_right"):
		var step: int = 1 if event.is_action("ui_right") else -1
		if column + step >= 0 and column + step < COLUMNS:
			_move_to(selected + step)
		return true
	if _open == Open.KEYS:
		return keys.catch_focus()
	if event.is_action("ui_up") or event.is_action("ui_down"):
		var step: int = COLUMNS if event.is_action("ui_down") else -COLUMNS
		if selected + step >= 0 and selected + step < places.size():
			_move_to(selected + step)
		return true
	if event.is_action("ui_accept"):
		_on_place(selected)
		if _open == Open.KEYS:
			keys.take_focus(false)
		return true
	return false


func _show_open() -> void:
	_hovered = -1
	if stage != null and stage.size.x > 0.0:
		stage.shelf.look_at(0 if _open == Open.NONE else selected_id())
	_layout()


func _is_beside(point: Vector2) -> bool:
	return not stage.shelf.near_rect().has_point(point)


func _on_place(index: int) -> void:
	if is_busy():
		return
	_select(index)
	if _machine_at(index) == null:
		_show(Open.NONE)
		go_wanted.emit("workshop")
	else:
		_show(Open.KEYS)


## Moves the selection. An open paper follows it to a different machine.
func _move_to(index: int) -> void:
	_select(index)
	_is_by_key = true
	if _open == Open.KEYS:
		_show(Open.NONE if _machine_at(index) == null else Open.KEYS)
	_over.queue_redraw()


func _select(index: int) -> void:
	selected = clampi(index, 0, places.size() - 1)


func _machine_at(index: int) -> Machine:
	var pcs: Array[Machine] = [] if _state == null else _pcs()
	return null if index >= pcs.size() else pcs[index]


## The PCs of the garage, in the order of their places.
func _pcs() -> Array[Machine]:
	return _state.machines_in(Site.GARAGE)


# ---------------------------------------------------------------- the areas and the label

## The areas of the places come from the camera of the stage. In the near view, no place takes
## a click.
func _layout() -> void:
	var has_view: bool = stage != null and stage.size.x > 0.0 and _state != null
	for place: RackSpot in places:
		place.visible = has_view and _open == Open.NONE
		if not place.visible:
			continue
		var rect: Rect2 = stage.shelf.free_rect(place.index) if place.machine_id == 0 \
				else stage.shelf.machine_rect(place.machine_id)
		place.position = rect.position
		place.size = rect.size
	_place_papers()
	_over.queue_redraw()


func _on_hover(index: int, is_over: bool) -> void:
	if is_over:
		_hovered = index
		_is_by_key = false
	elif _hovered == index:
		_hovered = -1
	_over.queue_redraw()


## The name and the state of the place below the pointer, or of the place of the keyboard.
func label_text() -> PackedStringArray:
	var index: int = _hovered if _hovered >= 0 else (selected if _is_by_key else -1)
	if index < 0 or _open != Open.NONE:
		return PackedStringArray()
	var machine: Machine = _machine_at(index)
	if machine == null:
		return PackedStringArray(["Free place", "Build a PC in the workshop"])
	return PackedStringArray([machine.name, RackLabel.of(_state, machine).line()])


func _paint_over(ink: Ink) -> void:
	var texts: PackedStringArray = label_text()
	if texts.is_empty():
		return
	var place: RackSpot = places[_hovered if _hovered >= 0 else selected]
	var at: Vector2 = place.position + Vector2(0.0, -26.0)
	if _hovered >= 0:
		at = _over.get_local_mouse_position() + Vector2(14.0, 18.0)
	else:
		ink.frame(place.get_rect().grow(3.0), Tone.BONE, 2.0)
	SmallLabel.paint(ink, texts, at, size)
