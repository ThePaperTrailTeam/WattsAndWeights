@abstract
class_name RackRoomScene
extends MachineScene
## A room of the company with racks: the office, or the hall. It has the full room, and the near view of each
## rack. The room on the stage draws all of it, and this scene has the areas for the pointer, the small label,
## and the papers of a PC. A topic is `rack` (the last rack), the name of the view of a rack, or the id of a
## machine. With no topic, the full room shows. The child tells the names and the places of its room.

## The player turned the power on, and the PCs need more than a breaker holds.
signal overloaded

## The number of the rack that shows, from 1, or 0 for the full room.
var rack: int = 0
## The number of the selected place in the rack, from 0. The place 0 is the lowest one.
var selected: int = 0
## The areas of the full room, by the names of `_spot_names`.
var spots: Dictionary[String, RackSpot] = {}
## The areas of the places in the rack.
var places: Array[RackSpot] = []
## The text of the paper note, which hangs only in the garage. The label of the computer tells it here.
var note_text: String = ""

var _last_rack: int = 1
var _hovered: RackSpot
var _is_by_key: bool = false
var _racks: int = 0


## The things of the full room that take a click. The first one is above the others.
@abstract func _spot_names() -> Array[String]


## The words for a place of the room that is not a rack.
@abstract func _name_of(name: String) -> String


## The place of the stage for a rack, from 1, or for the full room with 0.
@abstract func _view_of(number: int) -> String


## The number of the rack of a view, from 0, or -1.
@abstract func _rack_of(name: String) -> int


@abstract func _spot_rect(name: String) -> Rect2


@abstract func _cell_rect(number: int, place: int) -> Rect2


## The places of the stage that belong to this scene.
@abstract func _stage_places() -> Array[String]


## The word for one machine in a rack.
@abstract func _thing() -> String


## Makes the areas and the papers for a room of `Site`. The child calls this one time.
func _make_room(id: String) -> void:
	site_id = id
	_make_content()
	# The first area of the list is above the others.
	var names: Array[String] = _spot_names()
	for index: int in range(names.size() - 1, -1, -1):
		spots[names[index]] = _spot(index, _on_spot.bind(names[index]))
	for index: int in SiteKind.of(id).rack_places:
		places.append(_spot(index, _on_place.bind(index)))
	_make_papers()


func _site() -> Site:
	return _state.find_site(site_id) if _state != null else null


func _spot(index: int, press: Callable) -> RackSpot:
	var made: RackSpot = RackSpot.new()
	made.index = index
	made.pressed.connect(press)
	made.mouse_entered.connect(_on_hover.bind(made, true))
	made.mouse_exited.connect(_on_hover.bind(made, false))
	made.gui_input.connect(func(_event: InputEvent) -> void: _over.queue_redraw())
	_content.add_child(made)
	return made


# ---------------------------------------------------------------- the scene

func bind(state: GameState) -> void:
	rack = 0
	selected = 0
	_last_rack = 1
	_racks = 0
	super(state)


func enter() -> void:
	rack = 0
	_show(Open.NONE)


func refresh() -> void:
	var is_new: bool = _racks != _rack_count()
	_racks = _rack_count()
	for place: RackSpot in places:
		var machine: Machine = _state.machine_at(rack, place.index + 1, site_id)
		var id: int = 0 if machine == null else machine.id
		is_new = is_new or id != place.machine_id
		place.machine_id = id
	if is_new:
		_layout()
	super()
	if _hovered != null or _is_by_key:
		_over.queue_redraw()


func open(topic: String) -> void:
	if is_at(topic):
		return
	if topic == "rack":
		_go_near(_last_rack)
	elif _rack_of(topic) >= 0:
		_go_near(_rack_of(topic) + 1)
	elif topic.is_valid_int():
		var machine: Machine = _state.find_machine(topic.to_int())
		if machine != null and machine.site_id == site_id:
			rack = machine.rack
			selected = machine.slot - 1
			_show(Open.KEYS)


func is_at(topic: String) -> bool:
	if topic.is_empty():
		return true
	if topic == "rack" or _rack_of(topic) >= 0:
		return rack > 0 and _open == Open.NONE and (topic == "rack" or topic == _view_of(rack))
	return _open != Open.NONE and topic == str(selected_id())


func selected_machine() -> Machine:
	return null if _state == null or rack == 0 else _state.machine_at(rack, selected + 1, site_id)


## First from a paper to the rack, and then to the full room.
func go_back() -> bool:
	if super():
		return true
	if rack == 0:
		return false
	_last_rack = rack
	rack = 0
	_show(Open.NONE)
	return true


## In the full room, left and right select a rack. At a rack, the arrows move between its places and to
## the next rack. While the paper of a PC is open, up, down, and Return belong to the paper.
func handle_key(event: InputEventKey) -> bool:
	if is_busy() or _open == Open.FORM or _open == Open.RUN:
		return false
	if event.is_action("ui_left") or event.is_action("ui_right"):
		_step_rack(1 if event.is_action("ui_right") else -1)
		return true
	if _open == Open.KEYS:
		return keys.catch_focus()
	if event.is_action("ui_up") or event.is_action("ui_down"):
		if rack > 0:
			_is_by_key = true
			selected = clampi(selected + (1 if event.is_action("ui_up") else -1), 0, places.size() - 1)
			_over.queue_redraw()
		return true
	if event.is_action("ui_accept"):
		if rack == 0:
			_go_near(_last_rack)
			_is_by_key = true
		else:
			_on_place(selected)
			if _open == Open.KEYS:
				keys.take_focus(false)
		return true
	return false


func _has_light() -> bool:
	return _state.has_light(site_id)


func _rack_count() -> int:
	var site: Site = _site()
	return 0 if site == null else site.racks.size()


## The place of the stage that shows what is open.
func view() -> String:
	return _view_of(rack)


## True if the place of the stage belongs to this scene.
func has_view(place: String) -> bool:
	return _stage_places().has(place)


## The stage goes along only while the player is in this scene. `Main` starts the way to it.
func _show_open() -> void:
	_hovered = null
	if stage != null and stage.size.x > 0.0 and has_view(stage.place) \
			and stage.place != view():
		stage.go_to(view(), not is_inside_tree())
	_layout()


## A click beside the PC and its paper closes the paper.
func _is_beside(point: Vector2) -> bool:
	return not _cell_rect(rack - 1, selected).has_point(point)


## Goes to a rack that is there.
func _go_near(number: int) -> void:
	if number < 1 or number > _rack_count():
		return
	if rack != number:
		selected = 0
	rack = number
	_last_rack = number
	refresh()
	_show(Open.NONE)


## The next rack at the side. The full room only marks it.
func _step_rack(step: int) -> void:
	var next: int = (rack if rack > 0 else _last_rack) + step
	_is_by_key = true
	if rack == 0:
		_last_rack = clampi(next, 1, maxi(_rack_count(), 1))
		_over.queue_redraw()
	elif next >= 1 and next <= _rack_count():
		var place: int = selected
		_go_near(next)
		selected = place


func _on_spot(name: String) -> void:
	if is_busy():
		return
	if name == "breaker":
		reset_breakers()
	elif _rack_of(name) >= 0:
		_is_by_key = false
		_go_near(_rack_of(name) + 1)
	else:
		go_wanted.emit(name)


## A free place leads to the workshop, where the player builds a PC for it. A place that waits for a copy
## leads to the program with the plans.
func _on_place(index: int) -> void:
	if is_busy():
		return
	selected = index
	if selected_machine() == null:
		_show(Open.NONE)
		go_wanted.emit("workshop" if _order_at(index) == null else "computer/plans")
	else:
		_show(Open.KEYS)


## The order whose copy comes to this place of the rack that shows, or null.
func _order_at(index: int) -> CopyOrder:
	return _state.plan_book.order_at(rack, index + 1) if site_id == Site.HALL else null


## The breaker box has the main breaker and one breaker for each rack. One click turns all of them on.
func reset_breakers() -> void:
	var site: Site = _site()
	var is_reset: bool = false
	for number: int in range(0, site.racks.size() + 1):
		var is_on: bool = site.breaker_on if number == 0 else site.rack(number).breaker_on
		if not is_on:
			_state.reset_breaker(site_id, number)
			is_reset = true
	if not is_reset:
		return
	refresh()
	for number: int in range(1, site.racks.size() + 1):
		if _state.rack_watts(number, site_id) > site.kind.rack_limit_w:
			overloaded.emit()
			return
	if _state.power_watts(site_id) > site.kind.limit_w:
		overloaded.emit()


# ---------------------------------------------------------------- the areas and the label

func _layout() -> void:
	var has_view: bool = size.x > 0.0 and _state != null
	for name: String in spots:
		var spot: RackSpot = spots[name]
		spot.visible = has_view and _is_shown(name)
		if spot.visible:
			_put(spot, _spot_rect(name))
	for place: RackSpot in places:
		place.visible = has_view and rack > 0 and _open == Open.NONE
		if place.visible:
			_put(place, _cell_rect(rack - 1, place.index))
	_place_papers()
	_over.queue_redraw()


## True if the view that is open has this thing of the full room.
func _is_shown(name: String) -> bool:
	return rack == 0 and _rack_of(name) < _rack_count()


func _put(spot: RackSpot, rect: Rect2) -> void:
	spot.position = rect.position
	spot.size = rect.size


func _on_hover(spot: RackSpot, is_over: bool) -> void:
	if is_over:
		_hovered = spot
		_is_by_key = false
	elif _hovered == spot:
		_hovered = null
	_over.queue_redraw()


## The area that the label is for: the one below the pointer, or the one of the keyboard. Null for none.
func marked() -> RackSpot:
	if _open != Open.NONE:
		return null
	if _hovered != null or not _is_by_key:
		return _hovered
	return places[selected] if rack > 0 else spots[_view_of(_last_rack)]


func label_text() -> PackedStringArray:
	var spot: RackSpot = marked()
	if spot == null or _state == null:
		return PackedStringArray()
	if spots.find_key(spot) != null:
		return _room_text(spots.find_key(spot) as String)
	var machine: Machine = _state.machine_at(rack, spot.index + 1, site_id)
	var order: CopyOrder = _order_at(spot.index)
	if machine == null and order != null:
		return PackedStringArray([order.name_of(order.places.find(Vector2i(rack, spot.index + 1))), "Ordered. It comes on day %d." % (order.hour / 24 + 1)])
	if machine == null:
		return PackedStringArray(["Free place", "Build a %s in the workshop" % _thing()])
	return PackedStringArray([machine.name, RackLabel.of(_state, machine).line()])


func _room_text(name: String) -> PackedStringArray:
	var site: Site = _site()
	var number: int = _rack_of(name) + 1
	if number > 0:
		var count: int = _state.machines_in(site_id).filter(
				func(machine: Machine) -> bool: return machine.rack == number).size()
		var watts: String = "%s of %s W" % [UiKit.count(roundi(_state.rack_watts(number, site_id))), UiKit.count(roundi(site.kind.rack_limit_w))]
		return PackedStringArray(["Rack %d" % number, "%d of %d %ss  %s" % [count, site.kind.rack_places, _thing(),
				watts if site.rack(number).breaker_on else "breaker off"]])
	var line: String = ""
	if name == "computer":
		line = note_text if not note_text.is_empty() else ("On" if _has_light() else "No power")
	elif name == "breaker":
		var is_off: bool = not site.breaker_on or site.racks.any(
				func(one: Site.Rack) -> bool: return not one.breaker_on)
		if is_off:
			line = "Tripped. Click to reset it."
		elif site.is_cut():
			line = PowerWords.cut(site)
		else:
			line = "%s of %s W" % [UiKit.count(roundi(_state.power_watts(site_id))), UiKit.count(roundi(site.kind.limit_w))]
	return PackedStringArray([_name_of(name), line])


func _paint_over(ink: Ink) -> void:
	var texts: PackedStringArray = label_text()
	if texts.is_empty():
		return
	var spot: RackSpot = marked()
	var at: Vector2 = spot.position + Vector2(0.0, -26.0)
	if _hovered != null:
		at = _over.get_local_mouse_position() + Vector2(14.0, 18.0)
	else:
		ink.frame(spot.get_rect().grow(3.0), Tone.BONE, 2.0)
	SmallLabel.paint(ink, texts, at, size)
