class_name Workbench
extends Control
## The place where the player builds a PC: the free parts, the open case, and the values.
##
## The player drags a part to its place, or clicks the part and then the place. The build
## belongs to this screen. The parts stay in the inventory of the state until `finished`.

## The player wants a machine from these parts. Call `show_finished` after a success, and
## `show_message` after a problem.
signal finished(build: PcBuild, name: String)
## The player wants to see this type in the shop. An empty text shows all types.
signal shop_wanted(type: String)
signal room_wanted
## A part went into the build, out of it, or into the hand.
signal build_changed

const SIDE_LEFT_WIDTH: float = 268.0
const SIDE_RIGHT_WIDTH: float = 300.0
const HINT_HEIGHT: float = 56.0
## A part that the player lets go this near to its place goes in, in pixels.
const REACH: float = 44.0
## A pointer that moves less than this between a push and a release makes a click.
const CLICK_MOVE: float = 8.0
const MESSAGE_SECONDS: float = 8.0
const MESSAGE_WIDTH: float = 250.0
## The size of the outline of a case, in millimeters.
const EMPTY_CASE: Vector2 = Vector2(411.0, 451.0)
## The lower side of the contacts of a card in `PartView.slots_mm`, and the height of the slot
## that a card covers.
const CARD_BOTTOM: float = 112.0
const CARD_SLOT: float = 10.5
## The drives that this screen shows in one case.
const MAX_DRIVES: int = 3
const DRIVE_STEP: Vector2 = Vector2(-16.0, 0.0)
const ON_BOARD: Array[String] = ["cpu", "cooler", "memory", "gpu"]
## The order in which a person builds a PC.
const STEPS: Dictionary[String, String] = {
	"case": "Start with the case. All other parts go into it.",
	"motherboard": "Put the motherboard into the case.",
	"cpu": "Put the processor into its socket on the motherboard.",
	"cooler": "Put the cooler on the processor.",
	"memory": "Put the memory into its slots on the motherboard.",
	"storage": "Put a drive into the case.",
	"psu": "Put the power supply into the lower part of the case.",
	"gpu": "Add a graphics card, so that the PC can train models.",
}

var build: PcBuild = PcBuild.new()
## The part that the player moves now, or null.
var hand: Part
var slots: Array[SlotView] = []

var hint_label: Label
var message_box: PanelContainer
var message_label: Label
var name_field: LineEdit
var finish_button: Button
var summary: BuildSummary
## The parts that the player paid and that are not here yet.
var orders_box: PanelContainer
var orders_label: Label

## The speed of the clock, as an index in `SimClock.SPEEDS`. It decides when a delivery comes.
var speed_index: int = 2:
	set(value):
		speed_index = value
		if _state != null:
			_show_finish()

## The pixels on the right side that the shop covers.
var cover_right: float = 0.0:
	set(value):
		cover_right = value
		_arrange()

var _state: GameState
## The PC that the player finished last, until the next build starts. Null if there is none.
var _done: PcBuild
var _done_name: String = ""
## The number of the card slot of each card, in the order of `build.parts_in("gpu")`.
var _card_places: Array[int] = []
## The numbers of the memory slots of each kit, in the order of `build.parts_in("memory")`.
var _kit_places: Array[Array] = []
var _is_named: bool = false
## The inventory that the screen shows.
var _seen: Array[String] = []
var _seen_orders: Array[Dictionary] = []

var _parts: PartsList
var _hint_box: PanelContainer
var _hint_icon: Icon
var _hint_button: Button
var _hint_type: String = ""
var _clear_button: Button
var _again_button: Button
var _room_button: Button
var _mat: BenchMat
var _stage: Control
var _overlay: Control
var _hand_view: PartView
var _message_tween: Tween
## The place that the message is about. The views change with the build, so this is no view.
var _message_slot: String = ""
var _message_index: int = 0
## The middle of the screen between the two panels.
var _middle: Rect2
var _px_per_mm: float = 1.0
var _point: Vector2 = Vector2.ZERO
var _push_point: Vector2 = Vector2.ZERO
## The part follows the pointer after a click, with no button down.
var _is_carried: bool = false


func _init() -> void:
	_mat = BenchMat.new()
	add_child(_mat)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_make_hint()
	_parts = PartsList.new()
	_parts.picked.connect(_on_picked)
	_parts.shop_wanted.connect(func() -> void: shop_wanted.emit(""))
	add_child(_parts)
	_make_orders()
	_make_summary()
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	_make_message()
	resized.connect(_arrange)


func bind(state: GameState) -> void:
	_state = state
	hand = null
	_drop_hand_view()
	_reset_build()
	_is_named = false
	_show_all()


## Shows the state again. A part that the player does not own any more leaves the build.
func refresh() -> void:
	if not _is_named:
		var name: String = _free_name()
		if name_field.text != name:
			name_field.text = name
	if _seen != _state.inventory or _seen_orders != _state.orders:
		_remove_lost_parts()
		_show_all()
	else:
		_show_finish()


## The free parts with this id that are on the workbench or in the hand.
func on_bench(part_id: String) -> int:
	var count: int = 1 if hand != null and hand.id == part_id else 0
	for part: Part in build.all_parts():
		if part.id == part_id:
			count += 1
	return count


## The parts with this id that the player can still put into the build.
func free_count(part_id: String) -> int:
	return _state.inventory.count(part_id) - on_bench(part_id)


## The place for a part, or null.
func find_slot(slot: String, index: int = 0) -> SlotView:
	for view: SlotView in slots:
		if view.slot == slot and view.index == index:
			return view
	return null


## The slot of each place that glows.
func glowing() -> Array[String]:
	var found: Array[String] = []
	for view: SlotView in slots:
		if view.fits:
			found.append(view.slot)
	return found


## Moves a part from the inventory into the hand. False if there is no free part.
func take(part_id: String) -> bool:
	if hand != null:
		put_back()
	if free_count(part_id) <= 0:
		return false
	start_new_build()
	hide_message()
	hand = _state.catalog.find(part_id)
	_show_hand()
	return true


## Moves a part from the build into the hand. An empty text on success, or the reason.
func take_out(slot: String, index: int) -> String:
	var view: SlotView = find_slot(slot, index)
	if view == null or view.part == null or _done != null:
		return "There is no part to take out."
	var reason: String = _cover_problem(slot)
	if not reason.is_empty():
		show_message(reason, view)
		return reason
	if hand != null:
		put_back()
	hide_message()
	hand = _remove(view)
	_show_hand()
	return ""


## Puts the part from the hand into a place. An empty text on success, or the reason.
## A refused part goes back to the inventory.
func drop_on(slot: String, index: int = 0) -> String:
	if hand == null:
		return "There is no part in your hand."
	var view: SlotView = find_slot(slot, index)
	var reason: String = _drop_problem(hand, slot, view)
	if not reason.is_empty():
		_refuse(reason, view if view != null else find_slot(slot))
		return reason
	var part: Part = hand
	hand = null
	_place(part, view)
	_drop_hand_view()
	hide_message()
	_show_all()
	for new_view: SlotView in slots:
		if new_view.slot == slot and new_view.part == part \
				and (slot != "gpu" or new_view.index == index):
			new_view.bounce()
	return ""


## Moves the part from the hand back to the inventory.
func put_back() -> void:
	if hand == null:
		return
	var id: String = hand.id
	hand = null
	_fly_home(id)
	_show_all()


## Moves all parts of the build back to the inventory.
func clear_build() -> void:
	put_back()
	hide_message()
	_reset_build()
	_show_all()


## The PC is a machine now. The screen shows it until the next build starts.
func show_finished() -> void:
	_done = build
	_done_name = name_field.text.strip_edges()
	build = PcBuild.new()
	_is_named = false
	if name_field.has_focus():
		name_field.release_focus()
	hide_message()
	_show_all()
	_power_up()


## A text next to a place, or in the middle if `view` is null.
func show_message(text: String, view: SlotView = null) -> void:
	message_label.text = text
	# A short text gets a small box.
	var width: float = ThemeBuilder.regular().get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Palette.FONT_BODY).x
	message_label.custom_minimum_size.x = minf(ceilf(width) + 2.0, MESSAGE_WIDTH)
	message_box.visible = true
	_message_slot = "" if view == null else view.slot
	_message_index = 0 if view == null else view.index
	_place_message()
	if _message_tween != null:
		_message_tween.kill()
	if not is_inside_tree():
		return
	message_box.modulate.a = 0.0
	_message_tween = create_tween()
	_message_tween.tween_property(message_box, "modulate:a", 1.0, 0.12)
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(message_box, "modulate:a", 0.0, 0.4)
	_message_tween.tween_callback(hide_message)


func hide_message() -> void:
	message_box.visible = false


# ---------------------------------------------------------------- rules of this screen

## Why this part cannot go to this place, or an empty text.
func _drop_problem(part: Part, slot: String, view: SlotView) -> String:
	if slot != part.type:
		return "This place is for another part: %s." % PartFacts.NAMES[slot].to_lower()
	if part.type != "case" and build.parts_in("case").is_empty():
		return STEPS["case"]
	if ON_BOARD.has(part.type) and build.parts_in("motherboard").is_empty():
		return "Put the motherboard into the case first. This part goes on it."
	var is_many: bool = PcBuild.MANY.has(part.type)
	if not is_many and not build.parts_in(part.type).is_empty():
		var cover: String = _cover_problem(part.type)
		if not cover.is_empty():
			return cover
	var issue: BuildIssue = _copy_build().place(part)
	if issue != null:
		return issue.message
	if view == null:
		return "The case has no free place for this part."
	if is_many and view.part != null:
		return "%s is in this place. Use a free place." % view.part.name
	return ""


## Why the part in this slot cannot come out, or an empty text.
func _cover_problem(slot: String) -> String:
	match slot:
		"case":
			if build.all_parts().size() > 1:
				return "The case is not empty. Take the other parts out first."
		"motherboard":
			for name: String in ON_BOARD:
				if not build.parts_in(name).is_empty():
					return "Other parts are on the motherboard. Take them off first."
		"cpu":
			if not build.parts_in("cooler").is_empty():
				return "The cooler is on top of the processor. Take the cooler off first."
	return ""


func _copy_build() -> PcBuild:
	var copy: PcBuild = PcBuild.new()
	for part: Part in build.all_parts():
		copy.place(part)
	return copy


## Puts a part into the build. `_drop_problem` was empty for this place.
func _place(part: Part, view: SlotView) -> void:
	build.place(part)
	if part.type == "gpu":
		_card_places.append(view.index)
	elif part.type == "memory":
		_kit_places.append(_free_sticks().slice(0, int(part.num("sticks"))))


## Takes the part of a place out of the build.
func _remove(view: SlotView) -> Part:
	var at: int = view.index
	if view.slot == "gpu":
		at = _card_places.find(view.index)
		_card_places.remove_at(at)
	elif view.slot == "memory":
		_kit_places.remove_at(at)
	return build.remove(view.slot, at)


## The free memory slots. A board wants the second and the fourth slot first.
func _free_sticks() -> Array[int]:
	var boards: Array[Part] = build.parts_in("motherboard")
	var count: int = 0 if boards.is_empty() else int(boards[0].num("memory_slots"))
	var free: Array[int] = []
	for start: int in [1, 0]:
		for stick: int in range(start, count, 2):
			if not _kit_places.any(func(used: Array) -> bool: return used.has(stick)):
				free.append(stick)
	return free


func _reset_build() -> void:
	build = PcBuild.new()
	_done = null
	_card_places.clear()
	_kit_places.clear()


## Removes the picture of a finished PC. A build that is not complete stays.
func start_new_build() -> void:
	if _done != null:
		_reset_build()
		_show_all()


## Another screen can sell a part. Then the build starts again without it.
func _remove_lost_parts() -> void:
	if hand != null and _state.inventory.count(hand.id) < on_bench(hand.id):
		hand = null
		_drop_hand_view()
	for part: Part in build.all_parts():
		if free_count(part.id) < 0:
			_reset_build()
			show_message("A part of this PC is not yours any more, so the workbench is empty.")
			return


## The first name of the form "Rig 1" that no machine has.
func _free_name() -> String:
	var number: int = 1
	while _state.machines.any(
			func(machine: Machine) -> bool: return machine.name == "Rig %d" % number):
		number += 1
	return "Rig %d" % number


# ---------------------------------------------------------------- the pointer

func _on_picked(part_id: String) -> void:
	if take(part_id):
		_start_move()


func _on_slot_pressed(view: SlotView) -> void:
	if _done != null:
		return
	if view.part != null:
		if take_out(view.slot, view.index).is_empty():
			_start_move()
	elif _owned_types().has(view.slot):
		show_message("You have a part for this place. Drag it here from your parts.", view)
	elif _ordered_types().has(view.slot):
		show_message("A part for this place is on the way.", view)
	else:
		shop_wanted.emit(view.slot)


func _start_move() -> void:
	_is_carried = false
	_move_hand(_push_point)


func _input(event: InputEvent) -> void:
	# This comes before the control below the pointer gets the push and gives a part.
	if hand == null and event is InputEventMouseButton and event.pressed:
		_push_point = (make_input_local(event) as InputEventMouseButton).position
	if hand == null or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion:
		_move_hand((make_input_local(event) as InputEventMouseMotion).position)
		return
	if event.is_action_pressed("ui_cancel"):
		put_back()
		get_viewport().set_input_as_handled()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null:
		return
	var point: Vector2 = (make_input_local(button) as InputEventMouseButton).position
	if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		put_back()
		get_viewport().set_input_as_handled()
	elif button.button_index == MOUSE_BUTTON_LEFT and not button.pressed and not _is_carried:
		if point.distance_to(_push_point) < CLICK_MOVE:
			_is_carried = true
		else:
			_drop_at(point)
	elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed and _is_carried:
		if _middle.has_point(point):
			_drop_at(point)
			get_viewport().set_input_as_handled()
			return
		# A click on the row of this part puts it back. A click on another control also works.
		var is_own_row: bool = _parts.place_of(hand.id).has_point(button.global_position)
		put_back()
		if is_own_row:
			get_viewport().set_input_as_handled()


## Lets the part go at a point of the screen.
func _drop_at(point: Vector2) -> void:
	var view: SlotView = _target(point)
	if view != null:
		drop_on(view.slot, view.index)
	elif not _middle.has_point(point):
		put_back()
	else:
		var free: SlotView = _free_slot(hand.type)
		var reason: String = _drop_problem(hand, hand.type, free)
		if reason.is_empty():
			reason = "This part goes here."
		_refuse(reason, free if free != null else find_slot(hand.type))


## The place that gets the part at this point, or null.
func _target(point: Vector2) -> SlotView:
	if hand.type == "case" and build.parts_in("case").is_empty() and _middle.has_point(point):
		return find_slot("case")
	var best: SlotView = null
	var best_distance: float = INF
	for view: SlotView in slots:
		if view.slot != hand.type:
			continue
		var distance: float = view.distance_to(point)
		if distance > REACH:
			continue
		# A place that takes the part is better than a place that is full.
		if not view.fits:
			distance += REACH * 2.0
		if distance < best_distance:
			best = view
			best_distance = distance
	return best


func _free_slot(slot: String) -> SlotView:
	for view: SlotView in slots:
		if view.slot == slot and view.part == null:
			return view
	return null


func _move_hand(point: Vector2) -> void:
	_point = point
	if _hand_view != null:
		_hand_view.position = (point - _hand_view.size / 2.0).round()
	var target: SlotView = _target(point)
	for view: SlotView in slots:
		view.is_target = view == target and view.fits


# ---------------------------------------------------------------- the part in the hand

func _show_hand() -> void:
	_drop_hand_view()
	_hand_view = PartView.new()
	_hand_view.part = hand
	_hand_view.px_per_mm = _px_per_mm
	_hand_view.selected = true
	_hand_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_view.modulate.a = 0.92
	_overlay.add_child(_hand_view)
	# A message stays on top of the part.
	_overlay.move_child(_hand_view, 0)
	_hand_view.size = _hand_view.get_combined_minimum_size()
	_show_all()


func _drop_hand_view() -> void:
	if _hand_view != null:
		_hand_view.queue_free()
		_hand_view = null


## The part shows red and shakes, and then it goes back to the inventory.
func _refuse(reason: String, view: SlotView) -> void:
	var id: String = hand.id
	hand = null
	# A part with no place needs the motherboard or the case first.
	var place: SlotView = view
	for name: String in ["motherboard", "case"]:
		if place == null:
			place = find_slot(name)
	show_message(reason, place)
	if _hand_view != null and is_inside_tree():
		_hand_view.refused = true
		var from: Vector2 = _hand_view.position
		var shake: Tween = _hand_view.create_tween()
		for step: float in [-9.0, 8.0, -6.0, 4.0, 0.0]:
			shake.tween_property(_hand_view, "position:x", from.x + step, 0.05)
		shake.tween_interval(0.12)
	_fly_home(id, 0.37)
	_show_all()


## The picture moves to the row of the part and disappears.
func _fly_home(part_id: String, delay: float = 0.0) -> void:
	var flying: PartView = _hand_view
	_hand_view = null
	if flying == null:
		return
	if not is_inside_tree():
		flying.queue_free()
		return
	flying.pivot_offset = flying.size / 2.0
	var tween: Tween = flying.create_tween()
	tween.tween_interval(maxf(delay, 0.02))
	tween.tween_callback(func() -> void:
		# The list has its new rows now, so the place of the row is correct.
		var home: Vector2 = _parts.place_of(part_id).get_center() - global_position
		var move: Tween = flying.create_tween().set_parallel()
		move.tween_property(flying, "position", home - flying.size / 2.0, 0.28) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		move.tween_property(flying, "scale", Vector2(0.25, 0.25), 0.28)
		move.tween_property(flying, "modulate:a", 0.0, 0.1).set_delay(0.2)
		move.chain().tween_callback(flying.queue_free))


# ---------------------------------------------------------------- what the screen shows

func _show_all() -> void:
	_seen = _state.inventory.duplicate()
	_seen_orders = _state.orders.duplicate()
	_show_orders()
	_make_slots()
	_arrange()
	_show_parts()
	var shown: PcBuild = build if _done == null else _done
	summary.title_label.text = "New PC" if _done == null else _done_name
	var owned: Array[String] = _owned_types()
	if hand != null:
		owned.append(hand.type)
	summary.show_build(shown, owned, _ordered_types())
	_show_finish()
	build_changed.emit()


func _show_parts() -> void:
	var counts: Dictionary[String, int] = {}
	var list: Array[Part] = []
	for slot: String in PcBuild.SLOTS:
		for part: Part in _state.catalog.of_type(slot):
			var count: int = free_count(part.id)
			if count > 0 or (hand != null and hand.id == part.id):
				counts[part.id] = count
				list.append(part)
	_parts.show_parts(list, counts, "" if hand == null else hand.id)


## The types of which the player has a free part.
func _owned_types() -> Array[String]:
	var types: Array[String] = []
	for id: String in _state.inventory:
		var type: String = _state.catalog.find(id).type
		if not types.has(type) and free_count(id) > 0:
			types.append(type)
	return types


func _ordered_types() -> Array[String]:
	var types: Array[String] = []
	for order: Dictionary in _state.orders:
		types.append(_state.catalog.find(order["part_id"]).type)
	return types


## One line for each part that is on the way.
func _show_orders() -> void:
	var lines: PackedStringArray = PackedStringArray()
	var ids: Array[String] = []
	for order: Dictionary in _state.orders:
		var id: String = order["part_id"]
		if ids.has(id):
			continue
		ids.append(id)
		var count: int = _state.ordered_count(id)
		var name: String = _state.catalog.find(id).name
		lines.append(name if count == 1 else "%d x %s" % [count, name])
	orders_label.text = "\n".join(lines)
	orders_box.visible = not lines.is_empty()


## The hint at the top, and the controls below the values.
func _show_finish() -> void:
	var problem: String = _state.assemble_problem(build)
	finish_button.disabled = not problem.is_empty()
	finish_button.tooltip_text = problem if not problem.is_empty() else \
			"Put this PC on a shelf in the garage"
	var is_done: bool = _done != null
	name_field.get_parent().visible = not is_done
	finish_button.visible = not is_done
	_clear_button.visible = not is_done and not build.all_parts().is_empty()
	_again_button.visible = is_done
	_room_button.visible = is_done
	_show_hint(problem)


func _show_hint(problem: String) -> void:
	var text: String = "All parts are in place. Give the PC a name and finish it."
	var icon: String = "check"
	_hint_type = ""
	if _done != null:
		text = "%s is ready. It stands in the garage now." % _done_name
	elif hand != null:
		icon = "info"
		text = "Put it on the place that glows. A right click puts it back." \
				if not glowing().is_empty() else "This part has no place here now."
	else:
		for slot: String in STEPS:
			if build.parts_in(slot).is_empty():
				icon = "info"
				text = STEPS[slot]
				if not _owned_types().has(slot):
					if _ordered_types().has(slot):
						text = GuideLine.delivery_text(_state, speed_index)
					else:
						_hint_type = slot
				break
		if icon == "check" and not problem.is_empty():
			icon = "warning"
			text = problem
		var issues: Array[BuildIssue] = build.issues()
		if icon == "check" and not issues.is_empty():
			icon = "warning"
			text = issues[0].message
	hint_label.text = text
	_hint_icon.kind = icon
	_hint_icon.color = Palette.WARN if icon == "warning" else (
			Palette.GOOD if icon == "check" else Palette.AMBER)
	_hint_button.visible = not _hint_type.is_empty()
	if _hint_button.visible:
		_hint_button.text = "See %s" % PartFacts.PLURALS[_hint_type].to_lower()


## Makes one place for each part and for each outline.
func _make_slots() -> void:
	UiKit.clear(_stage)
	slots.clear()
	var shown: PcBuild = build if _done == null else _done
	var boxes: Array[Part] = shown.parts_in("case")
	if boxes.is_empty():
		_add_slot("case", 0, Rect2(Vector2.ZERO, EMPTY_CASE), null)
	else:
		_add_slot("case", 0, Rect2(Vector2.ZERO, PartView.size_mm(boxes[0])), boxes[0])
		var places: Dictionary[String, Rect2] = PartView.slots_mm(boxes[0])
		_add_drives(shown, places["storage"])
		_add_single(shown, "psu", places["psu"])
		_add_single(shown, "motherboard", places["motherboard"])
		var boards: Array[Part] = shown.parts_in("motherboard")
		if not boards.is_empty():
			_add_board_slots(shown, boards[0], boxes[0], places["motherboard"].position)
	for view: SlotView in slots:
		view.pressed.connect(_on_slot_pressed)
		if _done == null and hand != null and view.slot == hand.type:
			view.fits = _drop_problem(hand, view.slot, view).is_empty()
		if hand != null and view.part == null and not view.fits:
			# The other outlines step back, so that the glow is easy to find.
			view.modulate.a = 0.35


func _add_board_slots(shown: PcBuild, board: Part, box: Part, corner: Vector2) -> void:
	var places: Dictionary[String, Rect2] = PartView.slots_mm(board)
	for name: String in places:
		places[name].position += corner
	# An empty cooler place is below the processor, so that the pointer finds the processor.
	var has_cooler: bool = not shown.parts_in("cooler").is_empty()
	if not has_cooler:
		_add_single(shown, "cooler", places["cooler"])
	_add_single(shown, "cpu", places["cpu"])
	if has_cooler:
		_add_single(shown, "cooler", places["cooler"])
	_add_memory(shown, board, places["memory"])
	var cards: Array[Part] = shown.parts_in("gpu")
	var index: int = 0
	while places.has("gpu_%d" % index):
		var flat: Rect2 = places["gpu_%d" % index]
		# A person sees the edge of a card in its slot, so the place starts at the slot.
		var top: Vector2 = flat.position + Vector2(0.0, CARD_BOTTOM - CARD_SLOT)
		var at: int = _card_places.find(index)
		var card: Part = null if at < 0 else cards[at]
		var real: Vector2 = Vector2(
				minf(flat.size.x, box.num("gpu_max_mm")), 2.0 * EdgeView.SLOT_MM - 3.0)
		if card != null:
			real = EdgeView.card_mm(card)
		var view: SlotView = _add_slot("gpu", index, Rect2(top, real), card)
		view.has_name = index == 0 or not cards.is_empty()
		index += 1


func _add_memory(shown: PcBuild, board: Part, area: Rect2) -> void:
	var kits: Array[Part] = shown.parts_in("memory")
	for index: int in kits.size():
		var view: SlotView = _new_slot("memory", index, area, kits[index])
		view.boxes = _stick_boxes(_kit_places[index])
		var sticks: Array[int] = []
		sticks.assign(_kit_places[index])
		view.show_picture(sticks)
	var free: Array[int] = _free_sticks()
	if free.is_empty() or not (kits.is_empty() or _is_moving("memory")):
		return
	var empty: SlotView = _add_slot("memory", kits.size(), area, null)
	empty.is_upright = true
	if not kits.is_empty():
		empty.boxes = _stick_boxes(free)
		empty.has_name = false


func _stick_boxes(sticks: Array) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for stick: int in sticks:
		boxes.append(EdgeView.stick_rect(stick))
	return boxes


## Drives stand one behind the other.
func _add_drives(shown: PcBuild, place: Rect2) -> void:
	var drives: Array[Part] = shown.parts_in("storage")
	if drives.size() < MAX_DRIVES and (drives.is_empty() or _is_moving("storage")):
		var free: SlotView = _add_slot("storage", drives.size(),
				Rect2(place.position + DRIVE_STEP * float(drives.size()), place.size), null)
		free.has_name = drives.is_empty()
	for index: int in range(drives.size() - 1, -1, -1):
		_add_slot("storage", index,
				Rect2(place.position + DRIVE_STEP * float(index), place.size), drives[index])


## True if the hand holds a part of this type. A second free place shows only then.
func _is_moving(type: String) -> bool:
	return hand != null and hand.type == type


func _add_single(shown: PcBuild, slot: String, place: Rect2) -> void:
	var parts: Array[Part] = shown.parts_in(slot)
	if parts.is_empty():
		_add_slot(slot, 0, place, null)
	else:
		_add_slot(slot, 0, Rect2(place.position, PartView.size_mm(parts[0])), parts[0])


## A finished PC has no outlines, so its free places are not on the screen.
func _add_slot(slot: String, index: int, place: Rect2, part: Part) -> SlotView:
	var view: SlotView = _new_slot(slot, index, place, part)
	if part != null:
		view.show_picture()
	view.visible = part != null or _done == null
	return view


func _new_slot(slot: String, index: int, place: Rect2, part: Part) -> SlotView:
	var view: SlotView = SlotView.make(slot, index, place, part)
	if _done != null:
		view.mouse_filter = Control.MOUSE_FILTER_PASS
		view.mouse_default_cursor_shape = Control.CURSOR_ARROW
		view.tooltip_text = part.name if part != null else ""
	elif part != null:
		view.tooltip_text = "%s\nClick it or drag it to take it out." % part.name
	else:
		view.tooltip_text = "%s\n%s" % [view.title, PartFacts.PURPOSES[slot]]
	_stage.add_child(view)
	slots.append(view)
	return view


## Puts the panels, the mat, and the PC on the screen.
func _arrange() -> void:
	var gap: float = Palette.S12
	var high: float = size.y - gap * 2.0
	var low: float = 0.0
	if orders_box.visible:
		low = minf(orders_box.get_combined_minimum_size().y, high / 2.0)
		_put(orders_box, Rect2(gap, size.y - gap - low, SIDE_LEFT_WIDTH, low))
		low += gap
	_put(_parts, Rect2(gap, gap, SIDE_LEFT_WIDTH, high - low))
	_put(summary, Rect2(size.x - gap - SIDE_RIGHT_WIDTH, gap, SIDE_RIGHT_WIDTH, high))
	var left: float = gap * 2.0 + SIDE_LEFT_WIDTH
	var right: float = size.x - gap - maxf(cover_right, SIDE_RIGHT_WIDTH + gap)
	_middle = Rect2(left, gap, maxf(right - left, 1.0), maxf(high, 1.0))
	_put(_hint_box, Rect2(_middle.position, Vector2(_middle.size.x, HINT_HEIGHT)))
	var area: Rect2 = _middle.grow_individual(0.0, -HINT_HEIGHT - gap, 0.0, 0.0)
	_put(_mat, area)
	var real: Vector2 = EMPTY_CASE
	if not slots.is_empty():
		real = slots[0].place.size
	# The numbers of the mat stand below the case.
	var room: Vector2 = area.size - Vector2(Palette.S32, Palette.S32 + Palette.S12)
	_px_per_mm = maxf(minf(room.x / real.x, room.y / real.y), 0.1)
	var origin: Vector2 = area.position + (Vector2(area.size.x, area.size.y - Palette.S12)
			- real * _px_per_mm) / 2.0
	origin = origin.round()
	for view: SlotView in slots:
		view.set_scale_px(_px_per_mm, origin)
	_mat.px_per_mm = _px_per_mm
	_mat.origin = origin - area.position
	var has_case: bool = not slots.is_empty() and slots[0].part != null
	_mat.shadow = Rect2(_mat.origin, real * _px_per_mm) if has_case else Rect2()
	_mat.queue_redraw()


## The offsets keep the rectangle also if the content is too large for a moment.
func _put(panel: Control, place: Rect2) -> void:
	panel.offset_left = place.position.x
	panel.offset_top = place.position.y
	panel.offset_right = place.end.x
	panel.offset_bottom = place.end.y


## The lights and the fans of a finished PC start in order, from the supply to the card.
func _power_up() -> void:
	var delay: float = 0.15
	for name: String in ["psu", "case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu"]:
		for view: SlotView in slots:
			if view.slot != name or view.picture == null:
				continue
			view.picture.set("load", 0.05)
			view.picture.set("fan_speed", 0.45)
			if is_inside_tree():
				var tween: Tween = view.create_tween()
				tween.tween_interval(delay)
				tween.tween_callback(view.picture.set.bind("powered", true))
		delay += 0.11


## Puts the message next to its place. The height of the text is known only after a layout,
## so this function runs again when the box gets its height.
func _place_message() -> void:
	var view: SlotView = find_slot(_message_slot, _message_index)
	message_box.reset_size()
	var box: Vector2 = message_box.get_combined_minimum_size()
	var at: Vector2 = _middle.get_center() - box / 2.0
	if view != null:
		var place: Rect2 = Rect2(view.position, view.size)
		at = Vector2(place.end.x + Palette.S16, place.get_center().y - box.y / 2.0)
		if at.x + box.x > _middle.end.x - Palette.S8:
			at = Vector2(place.get_center().x - box.x / 2.0, place.end.y + Palette.S16)
		if at.y + box.y > _middle.end.y - Palette.S8:
			at.y = place.position.y - box.y - Palette.S16
		if view.slot == "case" and view.part == null:
			# The middle of the empty outline has its own text.
			at = Vector2(place.get_center().x - box.x / 2.0, place.get_center().y + 72.0)
	var low: Vector2 = _middle.position + Vector2(Palette.S8, Palette.S8)
	message_box.position = at.clamp(low, (_middle.end - box - Vector2(8.0, 8.0)).max(low)).round()


# ---------------------------------------------------------------- the controls

func _make_hint() -> void:
	_hint_box = UiKit.panel("Card")
	add_child(_hint_box)
	var line: HBoxContainer = UiKit.row(Palette.S12)
	_hint_box.add_child(line)
	_hint_icon = UiKit.icon("info", 20, Palette.AMBER)
	line.add_child(_hint_icon)
	hint_label = UiKit.label("")
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(hint_label)
	_hint_button = UiKit.button("", "shop")
	_hint_button.pressed.connect(func() -> void: shop_wanted.emit(_hint_type))
	line.add_child(_hint_button)
	_clear_button = UiKit.button("Take all out", "", "FlatButton")
	_clear_button.tooltip_text = "Move all parts of this PC back to your parts"
	_clear_button.pressed.connect(clear_build)
	line.add_child(_clear_button)


func _make_orders() -> void:
	orders_box = UiKit.panel()
	var body: VBoxContainer = UiKit.column(Palette.S8)
	orders_box.add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("date", 18, Palette.TEXT_DIM))
	head.add_child(UiKit.label("On the way", "HeadLabel"))
	orders_label = UiKit.label("", "DimLabel")
	orders_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	orders_label.tooltip_text = "You paid for these parts. They arrive at %02d:00." % \
			GameState.DELIVERY_HOUR
	orders_label.mouse_filter = Control.MOUSE_FILTER_STOP
	body.add_child(orders_label)
	add_child(orders_box)


func _make_summary() -> void:
	summary = BuildSummary.new()
	summary.shop_wanted.connect(func(type: String) -> void: shop_wanted.emit(type))
	add_child(summary)
	var name_row: HBoxContainer = UiKit.row()
	summary.footer.add_child(name_row)
	name_row.add_child(UiKit.label("Name", "DimLabel"))
	name_field = LineEdit.new()
	name_field.placeholder_text = "Name of the PC"
	name_field.max_length = 20
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.text_changed.connect(func(_text: String) -> void: _is_named = true)
	name_field.text_submitted.connect(func(_text: String) -> void: _finish())
	name_row.add_child(name_field)
	finish_button = UiKit.button("Finish the PC", "", "PrimaryButton")
	finish_button.pressed.connect(_finish)
	summary.footer.add_child(finish_button)
	_room_button = UiKit.button("See it in the garage", "", "PrimaryButton")
	_room_button.pressed.connect(func() -> void: room_wanted.emit())
	summary.footer.add_child(_room_button)
	_again_button = UiKit.button("Build another PC")
	_again_button.pressed.connect(start_new_build)
	summary.footer.add_child(_again_button)


func _finish() -> void:
	if not finish_button.disabled and _done == null:
		finished.emit(build, name_field.text)


func _make_message() -> void:
	message_box = UiKit.panel("Toast")
	message_box.visible = false
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line: HBoxContainer = UiKit.row(Palette.S12)
	message_box.add_child(line)
	line.add_child(UiKit.icon("warning", 20, Palette.WARN))
	message_label = UiKit.paragraph("")
	line.add_child(message_label)
	message_box.minimum_size_changed.connect(_place_message)
	_overlay.add_child(message_box)
