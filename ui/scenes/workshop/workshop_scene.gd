class_name WorkshopScene
extends GameScene
## The workshop: the workbench of the 3D room, on which the player builds a PC, changes a PC from
## the rack, or repairs the PC of a customer. The topic is the id of a machine, or `repair`.
##
## The player drags a part to its place, or clicks the part and then the place. `BuildDesk` has
## the rules, and `WorldBench` draws the things. All parts stay in the state until the end.

## A part is in its place now, or it does not go there.
signal part_placed
signal part_refused

const REPAIR: String = "repair"
## A pointer that moves less than this between a push and a release makes a click.
const CLICK_MOVE: float = 8.0
## A drop this near to the case is a drop into the case.
const NEAR_CASE: float = 20.0

var desk: BuildDesk = BuildDesk.new()
var sheet: BuildSheet
var list: PartsList
var bench: PowerTest = PowerTest.new()
var switch: Button
## The text with the next step.
var hint_label: Label
var buy_button: Button
var finish_button: Button
## Moves all parts of a new PC off the bench, or leaves the PC from the rack as it was.
var clear_button: Button
## Takes the PC from the rack apart. It asks first.
var apart_button: Button
## Goes to the PC of the customer, or back to the PC of the player.
var other_button: Button
var give_button: Button
## Saves the parts on the bench as a server plan, or shows the plan that has these parts.
var plan_button: Button
## Shows the next free parts, if the bench has no space for all of them.
var more_button: Button
var ask: AskBox
## Why a part does not go to a place. It stands beside the place.
var message_box: PanelContainer
var message_label: Label
## The 3D room. Without it, as in a test, the scene has no areas on the screen.
var stage: WorldStage:
	set(value):
		stage = value
		# The stage gets a new size after this scene.
		stage.bench.resized.connect(_layout)
		stage.bench.snapped.connect(func(_slot: String, _index: int) -> void:
			part_placed.emit()
			_show_bench())

var _state: GameState
var _had_power: bool = true
var _speed_index: int = 2
var _is_named: bool = false
var _hint_type: String = ""
var _strip: PanelContainer
## The paper of the slip is too dark for the ink with no power, so the slip gets its own paper.
var _slip_look: StyleBoxEmpty = StyleBoxEmpty.new()
var _question: PanelContainer
var _over: StatusBar.Value
var _pointer: Vector2 = Vector2(-100.0, -100.0)
## The free parts on the bench, and the number of the first one of all free parts.
var _shown_free: Array[String] = []
var _first_free: int = 0
## What the screen shows. After a change, it shows all again.
var _seen_inventory: Array[String] = []
var _seen_orders: Array[Dictionary] = []
var _push_point: Vector2 = Vector2.ZERO
## The part follows the pointer after a click, with no button down.
var _is_carried: bool = false


func _init() -> void:
	_over = StatusBar.Value.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.paint = _paint_over
	list = PartsList.new()
	list.shop_wanted.connect(func(type: String) -> void: go_wanted.emit("computer/shop/" + type))
	add_child(list)
	switch = RackScene.RackSpot.new()
	switch.focus_mode = Control.FOCUS_ALL
	switch.pressed.connect(_on_switch)
	for call: Signal in [switch.focus_entered, switch.focus_exited, switch.mouse_entered, switch.mouse_exited]:
		call.connect(_over.queue_redraw)
	add_child(switch)
	bench.changed.connect(_on_test)
	sheet = BuildSheet.new()
	hint_label = sheet.hint_label
	sheet.name_field.text_changed.connect(func(_text: String) -> void:
		_is_named = true
		_show_names())
	sheet.name_field.text_submitted.connect(func(_text: String) -> void:
		sheet.name_field.release_focus())
	buy_button = _button(sheet.row, func() -> void: go_wanted.emit("computer/shop/" + _hint_type))
	finish_button = _button(sheet.row, func() -> void: finish(), "PrimaryButton")
	add_child(sheet)
	_strip = PanelContainer.new()
	_strip.theme = PaperTheme.build()
	_strip.add_child(UiKit.row(Palette.S8))
	(_strip.get_child(0) as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_strip)
	more_button = _button(_strip.get_child(0), func() -> void:
		_first_free += _shown_free.size()
		_show_bench())
	other_button = _button(_strip.get_child(0), _on_other)
	clear_button = _button(_strip.get_child(0), clear_build)
	apart_button = _button(_strip.get_child(0), _take_apart)
	apart_button.text = "Take it apart"
	apart_button.tooltip_text = "Move all parts of this PC to your free parts."
	plan_button = _button(_strip.get_child(0), _on_plan)
	give_button = _button(_strip.get_child(0), _give_back)
	give_button.text = "Give it back..."
	give_button.tooltip_text = "The customer gets the PC as it was. You get no money."
	message_box = PanelContainer.new()
	message_box.theme = PaperTheme.build()
	message_box.add_theme_stylebox_override("panel", PaperTheme.sheet(9.0))
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_box.visible = false
	message_label = UiKit.paragraph("")
	message_label.custom_minimum_size.x = 250.0
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_box.add_child(message_label)
	add_child(message_box)
	add_child(_over)
	_question = PanelContainer.new()
	_question.theme = PaperTheme.build()
	_question.add_theme_stylebox_override("panel", PaperTheme.sheet(14.0))
	_question.custom_minimum_size.x = 380.0
	_question.visible = false
	ask = AskBox.new()
	ask.no_button.pressed.connect(func() -> void: _question.visible = false)
	_question.add_child(ask)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_question)
	add_child(middle)
	resized.connect(_layout)


func bind(state: GameState) -> void:
	_state = state
	_had_power = state.has_light(site_id)
	desk.site_id = site_id
	_is_named = false
	_first_free = 0
	desk.bind(state)
	ask.close()
	_question.visible = false
	_drop_hand()
	hide_message()
	bench.reset()
	_show_all()


func enter() -> void:
	desk.site_id = site_id
	_layout()
	if not _drop_lost():
		_show_all()


func leave() -> bool:
	if ask.is_asking():
		return false
	put_back()
	hide_message()
	bench.reset()
	return true


func refresh() -> void:
	var has_light: bool = _state.has_light(site_id)
	if _had_power and not has_light:
		put_back()
		bench.reset()
	_had_power = has_light
	var light: Color = PaperTheme.room_light(float(_state.hour % 24), has_light)
	message_box.modulate = light
	_strip.modulate = Color.WHITE if has_light else light
	_strip.add_theme_stylebox_override("panel", _slip_look if has_light else PaperTheme.sheet(4.0))
	sheet.set_dark(not has_light)
	sheet.modulate = Color.WHITE if has_light else light
	list.is_dark = not has_light
	if _drop_lost():
		return
	if _seen_inventory != _state.inventory or _seen_orders != _state.orders:
		_show_all()
	else:
		_show_values()


## A different screen can give the PC of the customer back, or sell a part. True if the bench had
## such a thing. The desk then shows the PC of the player, or nothing.
func _drop_lost() -> bool:
	if not desk.has_lost_part():
		return false
	var was_repair: bool = desk.is_repair
	desk.close_repair()
	var is_empty: bool = desk.has_lost_part()
	if is_empty:
		desk.clear()
	_drop_hand()
	_is_named = false
	bench.reset()
	_show_all()
	if is_empty or not was_repair:
		show_message("Something of this PC is not yours any more, so the bench is empty.")
	return true


func set_clock_speed(speed: float) -> void:
	_speed_index = SimClock.SPEEDS.find(speed)
	if _state != null:
		_show_line()


## Puts a PC from the rack on the bench, or the PC of the customer. The parts of a different PC
## are free again, but the PC of the player comes back after a repair.
func open(topic: String) -> void:
	if topic == REPAIR:
		if _state.repair == null or desk.is_repair:
			return
		put_back()
		bench.reset()
		desk.open_repair()
	elif not topic.is_valid_int() or is_at(topic) or _state.find_machine(topic.to_int()) == null:
		return
	else:
		put_back()
		bench.reset()
		desk.close_repair()
		var had_parts: bool = desk.machine_id == 0 and not desk.build.all_parts().is_empty()
		desk.open_machine(topic.to_int())
		if had_parts:
			show_message("The parts of the new PC are back with your free parts.")
	_is_named = false
	_first_free = 0
	_show_all()


func is_at(topic: String) -> bool:
	if topic == REPAIR:
		return desk.is_repair
	return topic.is_empty() or (desk.machine_id != 0 and topic == str(desk.machine_id))


func is_busy() -> bool:
	return is_dragging() or ask.is_asking()


## True while the player holds a part with the button of the mouse down.
func is_dragging() -> bool:
	return desk.hand != null and not _is_carried


func go_back() -> bool:
	if ask.is_asking():
		ask.close()
		_question.visible = false
		return true
	if desk.hand != null:
		put_back()
		return true
	return false


## The parts with this id on the bench that are in the inventory, for the shop.
func on_bench(part_id: String) -> int:
	return desk.from_inventory(part_id)


## The PC on the bench, for the shop.
func draft_build() -> PcBuild:
	return desk.build


func draft_name() -> String:
	return sheet.name_field.text


# ---------------------------------------------------------------- the commands

## Takes a free part into the hand. False if there is none.
func take(part_id: String) -> bool:
	put_back()
	if not desk.take(part_id):
		return false
	hide_message()
	_after_change()
	return true


## Moves a part from its place into the hand. An empty text on success, or the reason.
func take_out(slot: String, index: int = 0) -> String:
	put_back()
	var reason: String = desk.take_out(slot, index)
	if not reason.is_empty():
		show_message(reason, slot, index)
		part_refused.emit()
		return reason
	hide_message()
	_after_change()
	return ""


## Puts the part from the hand into a place. An empty text on success, or the reason.
func drop_on(slot: String, index: int = 0) -> String:
	if desk.hand == null:
		return "There is no part in your hand."
	var type: String = desk.hand.type
	var reason: String = desk.drop(slot, index)
	if not reason.is_empty():
		_drop_hand()
		_after_change()
		_refuse(type, reason, slot, index)
		return reason
	hide_message()
	if stage != null and stage.bench.held() != null:
		# The part moves into its place first. Then `snapped` shows the PC with it.
		var at: int = desk.build.parts_in(slot).size() - 1
		stage.bench.drop_into(slot, desk.first_place(slot, at))
	else:
		part_placed.emit()
	_after_change()
	return ""


## Moves the part from the hand back to the free parts.
func put_back() -> void:
	if desk.hand == null:
		return
	desk.put_back()
	_drop_hand()
	_after_change()


## Ends the work: the PC goes to the rack, or to the customer. An empty text on success, or the
## reason.
func finish() -> String:
	put_back()
	var pay: float = 0.0 if _state.repair == null else _state.repair.pay
	var is_repair: bool = desk.is_repair
	var problem: String = desk.finish(sheet.name_field.text)
	if not problem.is_empty():
		show_message(problem)
		return problem
	bench.reset()
	hide_message()
	_is_named = false
	_first_free = 0
	_show_all()
	if is_repair:
		told.emit("The customer paid %s." % UiKit.money(pay), false)
	else:
		go_wanted.emit(PowerWords.path(_state.find_machine(desk.finished_id)))
	return ""


## Makes the bench empty. A PC from the rack stays there as it was.
func clear_build() -> void:
	desk.clear()
	_drop_hand()
	hide_message()
	_is_named = false
	_after_change()


func _on_other() -> void:
	put_back()
	if desk.is_repair:
		desk.close_repair()
		_is_named = false
		_after_change()
	else:
		open(REPAIR)


func _take_apart() -> void:
	var id: int = desk.machine_id
	_ask("Take %s apart? All of its parts go to your free parts. You lose no money." % \
			_state.find_machine(id).name, "Take it apart", func() -> void:
				desk.clear()
				_state.take_apart(id)
				_is_named = false
				_after_change())


func _give_back() -> void:
	_ask("Give the PC back as it is? You get no money, and you keep your parts.", "Give it back",
			func() -> void:
				desk.close_repair()
				_state.give_back_repair()
				_is_named = false
				_after_change())


func _ask(question: String, yes: String, action: Callable) -> void:
	put_back()
	ask.ask(question, yes, func() -> void:
		_question.visible = false
		action.call())
	_question.visible = true


## The test uses the place where the PC goes, as this place is now.
func _on_switch() -> void:
	if bench.step != PowerTest.Step.WAIT:
		bench.reset()
		_show_values()
	elif bench.problem.is_empty():
		hide_message()
		start_test()
	else:
		show_message(bench.problem)


func start_test() -> void:
	var dead: Array[String] = []
	if desk.is_repair:
		dead = _state.repair.dead_ids()
	var goal: String = desk.goal_id()
	bench.start(desk.build, _state.temperature_without(desk.machine_id, goal), _state.heat_change(goal),
			_state.machine_cut(goal), dead)


func _process(delta: float) -> void:
	bench.advance(delta)


func _on_test() -> void:
	list.test_stamp = bench.stamp
	if bench.stamp == "DEAD PART" and desk.is_repair and _state.repair != null:
		desk.known_dead = _state.repair.dead_ids()
	if stage != null:
		stage.bench.show_test(bench.lamp())
	if _state != null:
		_show_line()


# ---------------------------------------------------------------- the messages

## A reason beside a place, or in the middle of the bench.
func show_message(text: String, slot: String = "", index: int = 0) -> void:
	message_label.text = text
	message_box.visible = true
	message_box.reset_size()
	if stage == null or stage.size.x <= 0.0:
		return
	var place: Rect2 = stage.bench.slot_rect("case" if slot.is_empty() else slot, index)
	var at: Vector2 = Vector2(place.end.x + 12.0, place.position.y)
	if slot.is_empty() or slot == "case":
		at = place.get_center() - message_box.size / 2.0
	message_box.position = at.clamp(Vector2(8.0, BuildSheet.HIGH + 16.0),
			(size - message_box.size - Vector2(8.0, 8.0)).max(Vector2(8.0, 8.0))).round()


func hide_message() -> void:
	message_box.visible = false


## The place gets a red mark, and the reason stands beside it.
func _refuse(type: String, reason: String, slot: String, index: int) -> void:
	# A part with no place needs the motherboard or the case first.
	for name: String in [slot, type, "motherboard", "case"]:
		if desk.places(name) > index or name == "case":
			slot = name
			break
	show_message(reason, slot, index)
	part_refused.emit()
	if stage != null and desk.places(slot) > index:
		stage.bench.mark_slot(slot, index, "refused")


# ---------------------------------------------------------------- the pointer

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = (event as InputEventMouseMotion).position
		_over.queue_redraw()
		return
	var push: InputEventMouseButton = event as InputEventMouseButton
	if push == null or not push.pressed or push.button_index != MOUSE_BUTTON_LEFT \
			or desk.hand != null or stage == null:
		return
	accept_event()
	_push_point = push.position
	var free: int = stage.bench.free_at(push.position)
	if free >= 0 and free < _shown_free.size():
		if take(_shown_free[free]):
			_start_move()
		return
	var slot: String = _part_at(push.position)
	if not slot.is_empty():
		_on_place(slot.get_slice("/", 0), slot.get_slice("/", 1).to_int())


## The slot that the player means at a point. The cooler hides the processor. On an empty board of
## an old PC, a click takes the board, because the slots cover most of it.
func _part_at(point: Vector2) -> String:
	var slot: String = stage.bench.slot_at(point)
	if slot == "cpu/0" and desk.part_at("cooler") != null:
		return "cooler/0"
	if (desk.is_repair or desk.machine_id != 0) and BuildDesk.ON_BOARD.has(slot.get_slice("/", 0)) \
			and desk.part_at("motherboard") != null and BuildDesk.ON_BOARD.all(
				func(type: String) -> bool: return desk.build.parts_in(type).is_empty()):
		return "motherboard/0"
	return slot


func _on_place(slot: String, index: int) -> void:
	if desk.places(slot) <= index:
		# The board or the case comes first, so the place does not exist yet.
		slot = "case" if desk.places("case") == 0 or desk.build.parts_in("case").is_empty() else "motherboard"
		index = 0
	if desk.part_at(slot, index) != null:
		if take_out(slot, index).is_empty():
			_start_move()
		return
	match list.state_of(slot):
		"free":
			show_message("You have a part for this place. Drag it here from the free parts.", slot, index)
		"on the way":
			show_message("A part for this place is on the way.", slot, index)
		"buy":
			go_wanted.emit("computer/shop/" + slot)


func _start_move() -> void:
	_is_carried = false
	if stage != null:
		stage.bench.move_hand(_push_point)


func _input(event: InputEvent) -> void:
	if desk.hand == null or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion:
		_pointer = (make_input_local(event) as InputEventMouseMotion).position
		_show_marks()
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
	elif button.button_index != MOUSE_BUTTON_LEFT:
		return
	elif not button.pressed and not _is_carried:
		if point.distance_to(_push_point) < CLICK_MOVE:
			_is_carried = true
		else:
			_drop_at(point)
	elif button.pressed and _is_carried:
		if _is_in_case(point):
			_drop_at(point)
			get_viewport().set_input_as_handled()
			return
		# A click beside the case puts the part back. A click on a control also works.
		put_back()


func _is_in_case(point: Vector2) -> bool:
	return stage != null and stage.bench.slot_rect("case").grow(NEAR_CASE).has_point(point)


## The place for the part in the hand at this point, or -1.
func _target_at(point: Vector2) -> int:
	var slot: String = desk.hand.type
	var at: String = stage.bench.slot_at(point)
	if at.get_slice("/", 0) == slot:
		return at.get_slice("/", 1).to_int()
	for index: int in stage.bench.slot_count(slot):
		if stage.bench.slot_rect(slot, index).has_point(point):
			return index
	return -1


## Lets the part go at a point of the scene.
func _drop_at(point: Vector2) -> void:
	if not _is_in_case(point):
		put_back()
		return
	var slot: String = desk.hand.type
	var index: int = _target_at(point)
	if index >= 0:
		drop_on(slot, index)
		return
	# The player let it go beside its place. The message says where the place is.
	index = 0
	for each: int in desk.places(slot):
		if desk.fits(slot, each):
			index = each
			break
	var reason: String = desk.drop_problem(desk.hand, slot, index)
	put_back()
	if reason.is_empty():
		show_message("This part goes here.", slot, index)
		stage.bench.mark_slot(slot, index, "free")
	else:
		_refuse(slot, reason, slot, index)


# ---------------------------------------------------------------- what the screen shows

## The build or the hand changed. An old test is not correct any more.
func _after_change() -> void:
	bench.reset()
	_show_all()


func _show_all() -> void:
	_seen_inventory = _state.inventory.duplicate()
	_seen_orders = _state.orders.duplicate()
	_show_names()
	_show_values()
	_show_bench()


## The free parts in the order in which a person needs them: first the types that the PC does
## not have. An extra case comes last, because it covers the bench.
func free_order() -> Array[String]:
	var first: Array[String] = []
	var later: Array[String] = []
	for id: String in desk.free_ids():
		var type: String = desk.find(id).type
		(first if desk.build.parts_in(type).is_empty() and not desk.is_closed(type) else later).append(id)
	later.sort_custom(func(a: String, b: String) -> bool:
		return desk.find(a).type != "case" and desk.find(b).type == "case")
	return first + later


## Gives the 3D bench the PC, the free parts, and the part in the hand. While a part moves into
## its place, the PC waits for the end of this move.
func _show_bench() -> void:
	var all: Array[String] = free_order()
	if _first_free >= all.size():
		_first_free = 0
	var parts: Array[Part] = []
	var absent: int = -1
	if desk.hand != null and _shown_free.has(desk.hand.id):
		# The other parts stay where they are while the player holds one of them.
		for id: String in _shown_free:
			parts.append(desk.find(id))
		if desk.free_count(desk.hand.id) <= 0:
			absent = _shown_free.find(desk.hand.id)
	else:
		for id: String in all.slice(_first_free, _first_free + WorldBench.FREE_PLACES):
			var part: Part = desk.find(id)
			if part.type == "case" and not parts.is_empty():
				break
			parts.append(part)
			if part.type == "case":
				# A case fills the bench, so it lies there alone.
				break
	if stage != null:
		# The case comes first, because a long one leaves less room for the free parts.
		if not stage.bench.is_snapping() or desk.hand != null:
			stage.bench.show_build(null if desk.build.parts_in("case").is_empty() else desk.build)
		stage.bench.show_free(parts, absent)
		# A large part takes two places, so the last parts can have none.
		while not parts.is_empty() and stage.size.x > 0.0 \
				and not stage.bench.free_rect(parts.size() - 1).has_area():
			parts.pop_back()
			stage.bench.show_free(parts, absent)
		if desk.hand != null and stage.bench.held() != desk.hand and stage.size.x > 0.0:
			stage.bench.hold(desk.hand)
	_shown_free.clear()
	for part: Part in parts:
		_shown_free.append(part.id)
	more_button.visible = parts.size() < all.size() and desk.hand == null
	more_button.text = "More parts: %d of %d" % [_first_free + parts.size(), all.size()]
	_show_marks()
	_layout()


func _show_marks() -> void:
	if stage == null:
		return
	stage.bench.clear_marks()
	_over.queue_redraw()
	if desk.hand == null or stage.size.x <= 0.0:
		return
	var slot: String = desk.hand.type
	for index: int in desk.places(slot):
		if desk.fits(slot, index):
			stage.bench.mark_slot(slot, index, "free")
	var over: int = _target_at(_pointer)
	if over >= 0 and over < maxi(desk.places(slot), 1):
		stage.bench.mark_slot(slot, over, "over" if desk.fits(slot, over) else "refused")


func _drop_hand() -> void:
	if stage != null and stage.bench.held() != null:
		stage.bench.put_back()


func _show_names() -> void:
	sheet.name_field.editable = not desk.is_repair
	if not _is_named or desk.is_repair:
		var name: String = _free_name()
		if desk.is_repair:
			name = "Customer"
		elif desk.machine_id != 0:
			name = _state.find_machine(desk.machine_id).name
		if sheet.name_field.text != name:
			sheet.name_field.text = name
	var shown: String = sheet.name_field.text.strip_edges()
	list.show_desk(_state, desk, "This PC" if shown.is_empty() else shown)


func _show_values() -> void:
	if not _is_named and not desk.is_repair and desk.machine_id == 0 \
			and sheet.name_field.text != _free_name():
		_show_names()
	sheet.show_desk(desk)
	bench.look_at(desk.build,
			"" if _state.has_light(site_id) else "%s The bench has no power." % PowerWords.of_place(_state, site_id))
	_show_line()


## The next step, and the buttons.
func _show_line() -> void:
	if desk.has_lost_part():
		# The state tells that a repair is complete before the desk takes its PC away.
		return
	var problem: String = desk.finish_problem()
	var is_from_rack: bool = desk.machine_id != 0
	finish_button.text = "Back to the rack" if is_from_rack else "To the rack"
	finish_button.tooltip_text = problem if not problem.is_empty() else (
			"The rack gets the PC with these parts." if is_from_rack else "Put this PC into the rack.")
	if desk.is_repair:
		finish_button.text = "Finish for %s" % UiKit.money(_state.repair.pay)
		finish_button.tooltip_text = "The customer takes the PC and pays."
	finish_button.disabled = not problem.is_empty()
	clear_button.visible = not desk.is_repair and (is_from_rack or not desk.build.all_parts().is_empty())
	clear_button.text = "Leave it as it was" if is_from_rack else "Take all out"
	clear_button.tooltip_text = "The PC stays in the rack with its old parts." if is_from_rack \
			else "Move all parts back to your free parts."
	apart_button.visible = is_from_rack
	give_button.visible = desk.is_repair
	_show_plan()
	other_button.visible = _state.repair != null
	other_button.text = "Your own PC" if desk.is_repair else "The customer's PC"
	other_button.tooltip_text = "Your PC is as you left it." if desk.is_repair \
			else "Your PC waits, and it comes back as it is now."
	_hint_type = ""
	var text: String = _hint(problem, is_from_rack)
	if hint_label.text != text:
		hint_label.text = text
	buy_button.visible = not _hint_type.is_empty()
	if buy_button.visible:
		buy_button.text = "Buy one" if _hint_type == desk.next_type() or desk.is_repair else "Buy the next part"
		buy_button.tooltip_text = "See %s in the shop" % PartFacts.PLURALS[_hint_type].to_lower()
	# The rack is not the next step while a part is absent.
	finish_button.visible = not buy_button.visible or problem.is_empty()
	switch.tooltip_text = ""


## A complete PC that can stand in the hall can be a plan, also before it goes to the rack.
func _show_plan() -> void:
	plan_button.visible = _state.has_hall() and not desk.is_repair and desk.build.can_start() and GameState.needs_rack(desk.build)
	if not plan_button.visible:
		return
	var plan: ServerPlan = _state.plan_book.find_parts(ServerPlan.ids_of(desk.build))
	plan_button.text = "Save as a plan" if plan == null else "Show the plan"
	var problem: String = "" if plan != null else _state.save_plan_problem(desk.build, _state.plan_book.free_name(sheet.name_field.text))
	plan_button.disabled = not problem.is_empty()
	plan_button.tooltip_text = problem if not problem.is_empty() else (
			"Order copies of this server in the program Server plans." if plan == null else "The plan has the name %s." % plan.name)


func _on_plan() -> void:
	var plan: ServerPlan = _state.plan_book.find_parts(ServerPlan.ids_of(desk.build))
	if plan == null:
		_state.save_plan(desk.build, _state.plan_book.free_name(sheet.name_field.text))
	else:
		go_wanted.emit("computer/plans/%d" % plan.id)


func _hint(problem: String, is_from_rack: bool) -> String:
	if desk.is_repair and desk.hand == null and desk.next_type().is_empty() and not problem.is_empty():
		var wanted: String = _state.repair_wanted_type(desk.build)
		var has_one: bool = desk.free_ids().any(func(id: String) -> bool: return desk.find(id).type == wanted)
		if not has_one:
			_hint_type = wanted
	if bench.step != PowerTest.Step.WAIT:
		var end: String = ""
		if bench.stamp in ["HOT", "TOO WEAK"] and not desk.is_repair:
			end = " It can still go to the rack."
		elif bench.stamp == "HOT":
			end = " The customer does not mind."
		elif bench.stamp == "PASSED" and desk.is_repair and not problem.is_empty():
			return "The PC works, but the job is not complete. " + problem
		elif bench.stamp == "PASSED" and desk.build.parts_in("gpu").is_empty():
			return "The PC works. With no graphics card, it cannot train or serve."
		return bench.note + end
	if desk.hand != null:
		var slot: String = desk.hand.type
		for index: int in desk.places(slot):
			if desk.fits(slot, index):
				return "Put it into the green place. A right click puts it back."
		return "This part has no place here now. Let it go to see the reason."
	if not desk.next_type().is_empty() and not (desk.is_repair and problem.is_empty()):
		var type: String = desk.next_type()
		match list.state_of(type):
			"on the way":
				_hint_type = _type_to_buy()
				return GuideLine.delivery_text(_state, _speed_index)
			"buy":
				_hint_type = type
			"free":
				if type == "case":
					# The first move of a new player on the bench.
					return "Start with the case. Drag it to the right, or click it and then the green place."
		return BuildDesk.STEPS[type]
	if desk.is_repair:
		return problem if not problem.is_empty() else "The PC works. The customer can have it back."
	if not problem.is_empty():
		return problem
	if is_from_rack and not desk.is_changed():
		return "Drag a part out to change it, or put a new part in."
	return "All parts are in place. Test the PC with the red switch, or take it to the rack."


## The first type of part that the player does not have and does not expect, or an empty text.
func _type_to_buy() -> String:
	for type: String in BuildDesk.ORDER:
		if list.state_of(type) == "buy":
			return type
	return ""


## The first name of the form "Rig 1" that no machine has.
func _free_name() -> String:
	var number: int = 1
	while _state.machines.any(
			func(machine: Machine) -> bool: return machine.name == "Rig %d" % number):
		number += 1
	return "Rig %d" % number


# ---------------------------------------------------------------- the small label

## The name and the state of the thing below the pointer.
func label_text() -> PackedStringArray:
	if stage == null or desk.hand != null or _state == null:
		return PackedStringArray()
	if switch.is_hovered() or switch.has_focus(true):
		var state: String = "Tests the PC at full load"
		if bench.step != PowerTest.Step.WAIT:
			state = "Turns the PC off"
		elif not bench.problem.is_empty():
			state = bench.problem
		return PackedStringArray(["Power switch", state])
	var free: int = stage.bench.free_at(_pointer)
	if free >= 0 and free < _shown_free.size():
		if desk.known_dead.has(_shown_free[free]):
			return PackedStringArray([desk.find(_shown_free[free]).name, "Dead"])
		var count: int = desk.free_count(_shown_free[free])
		return PackedStringArray([desk.find(_shown_free[free]).name, "" if count < 2 else "%d of them" % count])
	var slot: String = _part_at(_pointer)
	if slot.is_empty():
		return PackedStringArray()
	var type: String = slot.get_slice("/", 0)
	var part: Part = desk.part_at(type, slot.get_slice("/", 1).to_int())
	if part != null:
		var is_kept: bool = desk.is_closed(type)
		return PackedStringArray([part.name, "The customer keeps it" if is_kept else "Drag it out"])
	var words: Dictionary[String, String] = {"free": "You have one", "on the way": "Ordered", "buy": "Click to buy one"}
	return PackedStringArray([PartFacts.NAMES[type], words.get(list.state_of(type), "A free place")])


func _paint_over(ink: Ink) -> void:
	if switch.has_focus(true):
		ink.frame(switch.get_rect(), Tone.BONE, 2.0)
	var texts: PackedStringArray = label_text()
	if texts.is_empty() or message_box.visible:
		return
	var at: Vector2 = _over.get_local_mouse_position() + Vector2(14.0, 18.0)
	if switch.has_focus(true) and not switch.is_hovered():
		at = switch.position + Vector2(0.0, -26.0)
	SmallLabel.paint(ink, texts, at, size)


# ---------------------------------------------------------------- the controls

func _button(parent: Node, action: Callable, look: String = "") -> Button:
	var made: Button = UiKit.button("", "", look)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.pressed.connect(action)
	parent.add_child(made)
	return made


func _layout() -> void:
	if stage == null or stage.size.x <= 0.0:
		return
	list.lay(stage.bench.size)
	var key: Rect2 = stage.bench.switch_rect()
	switch.position = key.position
	switch.size = key.size
	sheet.lay(stage.bench.sheet_rect(), stage.bench.tape_room())
	var slip: Rect2 = stage.bench.slip_rect()
	_strip.position = slip.position.round()
	_strip.size = slip.size.round()
