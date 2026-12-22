class_name WorkshopScene
extends GameScene
## The workshop: a blueprint on which the player builds a PC, or changes a PC from the rack.
## The topic is the id of a machine from the rack.
##
## The player drags a part to its place, or clicks the part and then the place. `BuildDesk`
## has the rules. All parts stay in the state until the PC goes to the rack.

const TRAY: Rect2 = Rect2(30.0, 82.0, 270.0, 612.0)
const COLUMN_X: float = 832.0
const LINE: Rect2 = Rect2(326.0, 652.0, 486.0, 42.0)
const BASE: Vector2 = Vector2(1280.0, 720.0)
## A pointer that moves less than this between a push and a release makes a click.
const CLICK_MOVE: float = 8.0

var desk: BuildDesk = BuildDesk.new()
var blueprint: Blueprint
var tray: FreeParts
var table: PartsTable
var bench: BenchBox
var block: TitleBlock
## The line with the next step.
var hint_label: Label
var buy_button: Button
var finish_button: Button
## Moves all parts of a new PC off the blueprint, or leaves the PC from the rack as it was.
var clear_button: Button
## Takes the PC from the rack apart. It asks first.
var apart_button: Button
var ask: AskBox

var _state: GameState
var _had_power: bool = true
var _speed_index: int = 2
var _is_named: bool = false
var _hint_type: String = ""
var _line: PanelContainer
var _question: PanelContainer
var _corner: HBoxContainer
## What the screen shows. After a change, it shows all again.
var _seen_inventory: Array[String] = []
var _seen_orders: Array[Dictionary] = []
var _push_point: Vector2 = Vector2.ZERO
## The part follows the pointer after a click, with no button down.
var _is_carried: bool = false


func _init() -> void:
	blueprint = Blueprint.new()
	blueprint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blueprint.place_pushed.connect(_on_place)
	tray = FreeParts.new()
	tray.picked.connect(_on_picked)
	tray.shop_wanted.connect(func() -> void: go_wanted.emit("computer/shop"))
	table = PartsTable.new()
	table.shop_wanted.connect(func(type: String) -> void: go_wanted.emit("computer/shop/" + type))
	bench = BenchBox.new()
	bench.powered.connect(blueprint.set_power)
	block = TitleBlock.new()
	block.name_field.text_changed.connect(func(_text: String) -> void:
		_is_named = true
		_show_names())
	block.name_field.text_submitted.connect(func(_text: String) -> void:
		block.name_field.release_focus())
	add_child(blueprint)
	# The hand and the message of the blueprint are above the other things.
	for part: Control in [tray, table, bench, block]:
		blueprint.add_child(part)
		blueprint.move_child(part, 1)
	_make_line()
	_make_question()
	resized.connect(_layout)
	_layout()


func skin() -> StatusSkin.Kind:
	return StatusSkin.Kind.PAPER


func bind(state: GameState) -> void:
	_state = state
	_had_power = state.breaker_on
	_is_named = false
	desk.bind(state)
	ask.close()
	_question.visible = false
	blueprint.drop_hand()
	blueprint.hide_message()
	bench.reset()
	_show_all()


func leave() -> bool:
	if ask.is_asking():
		return false
	put_back()
	bench.reset()
	return true


func refresh() -> void:
	if _had_power and not _state.breaker_on:
		put_back()
		bench.reset()
	_had_power = _state.breaker_on
	if desk.has_lost_part():
		desk.clear()
		blueprint.drop_hand()
		_is_named = false
		blueprint.show_desk(desk)
		blueprint.show_message("Something of this PC is not yours any more, so the blueprint is empty.")
		_show_all()
	elif _seen_inventory != _state.inventory or _seen_orders != _state.orders:
		_show_all()
	else:
		_show_values()


func set_clock_speed(speed: float) -> void:
	_speed_index = SimClock.SPEEDS.find(speed)
	if _state != null:
		_show_line()


## Puts a PC from the rack on the blueprint. The parts of a different PC are free again.
func open(topic: String) -> void:
	if not topic.is_valid_int() or is_at(topic) or _state.find_machine(topic.to_int()) == null:
		return
	var had_parts: bool = desk.machine_id == 0 and not desk.build.all_parts().is_empty()
	put_back()
	bench.reset()
	desk.open_machine(topic.to_int())
	_is_named = false
	_show_all()
	if had_parts:
		blueprint.show_message("The parts of the new PC are back with your free parts.")


func is_at(topic: String) -> bool:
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
	return false


func shows_step(step: String) -> bool:
	# The blueprint has its own line for the next part.
	return step != "breaker"


## The cards hang over the bench, which the player does not use before all parts are there.
## Then they hang over the title block.
func card_place() -> Rect2:
	var wide: float = minf(EventToast.WIDTH + 8.0, size.x - 6.0)
	var top: float = bench.position.y - 22.0
	if not bench.switch.disabled:
		top = bench.position.y + BenchBox.SIZE.y + 4.0
	return Rect2(size.x - wide - 6.0, top, wide, size.y - top)


## The parts with this id on the blueprint that are in the inventory, for the shop.
func on_bench(part_id: String) -> int:
	return desk.from_inventory(part_id)


## A copy of the PC on the blueprint, for the programs of the computer.
func draft_build() -> PcBuild:
	return PartPicks.copy_of(desk.build)


## The name of the PC on the blueprint.
func draft_name() -> String:
	var name: String = block.name_field.text.strip_edges()
	return name if not name.is_empty() else "this PC"


# ---------------------------------------------------------------- what the player does

## Moves a free part into the hand. False if there is none.
func take(part_id: String) -> bool:
	put_back()
	if not desk.take(part_id):
		return false
	blueprint.hide_message()
	_after_change()
	return true


## Moves a part from its place into the hand. An empty text on success, or the reason.
func take_out(slot: String, index: int = 0) -> String:
	put_back()
	var reason: String = desk.take_out(slot, index)
	if not reason.is_empty():
		blueprint.show_message(reason, blueprint.find_place(slot, index))
		return reason
	blueprint.hide_message()
	_after_change()
	return ""


## Puts the part from the hand into a place. An empty text on success, or the reason.
func drop_on(slot: String, index: int = 0) -> String:
	if desk.hand == null:
		return "There is no part in your hand."
	var id: String = desk.hand.id
	var type: String = desk.hand.type
	var reason: String = desk.drop(slot, index)
	if not reason.is_empty():
		_after_change()
		_refuse(id, type, reason, blueprint.find_place(slot, index))
		return reason
	blueprint.drop_hand()
	blueprint.hide_message()
	_after_change()
	blueprint.bounce(slot, index)
	return ""


## Moves the part from the hand back to the free parts.
func put_back() -> void:
	if desk.hand == null:
		return
	var id: String = desk.hand.id
	desk.put_back()
	_after_change()
	blueprint.send_hand(_home_of.bind(id), false)


## Moves the PC to the rack. An empty text on success, or the reason.
func finish() -> String:
	put_back()
	var problem: String = desk.finish(block.name_field.text)
	if not problem.is_empty():
		blueprint.show_message(problem)
		return problem
	bench.reset()
	blueprint.hide_message()
	_is_named = false
	_show_all()
	go_wanted.emit("rack/%d" % desk.finished_id)
	return ""


## Makes the blueprint empty. A PC from the rack stays there as it was.
func clear_build() -> void:
	desk.clear()
	blueprint.drop_hand()
	blueprint.hide_message()
	_is_named = false
	_after_change()


func _take_apart() -> void:
	var id: int = desk.machine_id
	ask.ask("Take %s apart? All of its parts go to your free parts. You lose no money." % \
			_state.find_machine(id).name, "Take it apart", func() -> void:
				desk.clear()
				_state.take_apart(id)
				_question.visible = false
				_is_named = false
				_after_change())
	_question.visible = true
	_layout()


## The part shakes and goes back to the free parts. The reason stands next to the place.
func _refuse(id: String, type: String, reason: String, place: PlaceView) -> void:
	# A part with no place needs the motherboard or the case first.
	for slot: String in [type, "motherboard", "case"]:
		if place == null:
			place = blueprint.find_place(slot)
	blueprint.show_message(reason, place)
	blueprint.send_hand(_home_of.bind(id), true)


func _home_of(part_id: String) -> Vector2:
	return tray.place_of(part_id).get_center() - global_position


# ---------------------------------------------------------------- the pointer

func _on_picked(part_id: String) -> void:
	if take(part_id):
		_start_move()


func _on_place(place: PlaceView) -> void:
	if desk.hand != null:
		return
	if place.part != null:
		if take_out(place.slot, place.index).is_empty():
			_start_move()
		return
	match table.state_of(place.slot):
		"free":
			tray.scroll_to(place.slot)
			blueprint.show_message("You have a part for this place. Drag it here from the free parts.",
					place)
		"on the way":
			blueprint.show_message("A part for this place is on the way.", place)
		"buy":
			go_wanted.emit("computer/shop/" + place.slot)


func _start_move() -> void:
	_is_carried = false
	blueprint.move_hand(_push_point)


func _input(event: InputEvent) -> void:
	# This comes before the control below the pointer gets the push and gives a part.
	if desk.hand == null and event is InputEventMouseButton and event.pressed:
		_push_point = (make_input_local(event) as InputEventMouseButton).position
	if desk.hand == null or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion:
		blueprint.move_hand((make_input_local(event) as InputEventMouseMotion).position)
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
		if blueprint.case_area().grow(20.0).has_point(point):
			_drop_at(point)
			get_viewport().set_input_as_handled()
			return
		# A click on the row of this part puts it back. A click on another control also works.
		var is_own_row: bool = tray.place_of(desk.hand.id).has_point(button.global_position)
		put_back()
		if is_own_row:
			get_viewport().set_input_as_handled()


## Lets the part go at a point of the scene.
func _drop_at(point: Vector2) -> void:
	var place: PlaceView = blueprint.target_at(point)
	if place != null:
		drop_on(place.slot, place.index)
		return
	if not blueprint.case_area().grow(20.0).has_point(point):
		put_back()
		return
	# The player let it go beside its place. The message says where the place is.
	var part: Part = desk.hand
	var goal: PlaceView = null
	for each: PlaceView in blueprint.places:
		if each.slot == part.type and (goal == null or (each.fits and not goal.fits)):
			goal = each
	var reason: String = desk.drop_problem(part, part.type, 0 if goal == null else goal.index)
	desk.put_back()
	_after_change()
	_refuse(part.id, part.type, "This part goes here." if reason.is_empty() else reason,
			blueprint.find_place(part.type, 0 if goal == null else goal.index))


# ---------------------------------------------------------------- what the screen shows

## The build or the hand changed. An old test is not correct any more.
func _after_change() -> void:
	bench.reset()
	_show_all()


func _show_all() -> void:
	_seen_inventory = _state.inventory.duplicate()
	_seen_orders = _state.orders.duplicate()
	blueprint.show_desk(desk)
	tray.show_parts(_state, desk)
	_show_names()
	_show_values()


func _show_names() -> void:
	if not _is_named:
		var name: String = _free_name()
		if desk.machine_id != 0:
			name = _state.find_machine(desk.machine_id).name
		if block.name_field.text != name:
			block.name_field.text = name
			block.fit_name()
	var shown: String = block.name_field.text.strip_edges()
	if shown.is_empty():
		shown = "This PC"
	blueprint.title = "%s  ·  %s" % [shown.to_upper(),
		"CASE OPEN, SEEN FROM ABOVE" if desk.machine_id == 0 else "FROM THE RACK"]
	table.show_desk(_state, desk, shown)


func _show_values() -> void:
	if not _is_named and desk.machine_id == 0 and block.name_field.text != _free_name():
		_show_names()
	block.show_desk(_state, desk)
	var own: Machine = _state.find_machine(desk.machine_id)
	var watts: float = _state.power_watts() - (0.0 if own == null else own.watts())
	bench.show_build(desk.build, _state.temperature_at(watts),
			"" if _state.breaker_on else "The breaker is off, so the bench has no power.",
			_state.buff("room_heat"))
	_show_line()


## The line with the next step, and the keys.
func _show_line() -> void:
	var problem: String = desk.finish_problem()
	var is_from_rack: bool = desk.machine_id != 0
	finish_button.text = "Back to the rack" if is_from_rack else "To the rack"
	finish_button.disabled = not problem.is_empty()
	finish_button.tooltip_text = problem if not problem.is_empty() else (
			"The rack gets the PC with these parts." if is_from_rack else "Put this PC into the rack.")
	clear_button.visible = is_from_rack or not desk.build.all_parts().is_empty()
	clear_button.text = "Leave it as it was" if is_from_rack else "Take all out"
	clear_button.tooltip_text = "The PC stays in the rack with its old parts." if is_from_rack \
			else "Move all parts back to your free parts."
	apart_button.visible = is_from_rack
	_corner.reset_size()
	_place_corner()
	_hint_type = ""
	var text: String = "All parts are in place. Test the PC, or take it to the rack."
	if desk.hand != null:
		text = "Put it where the lines lead. A right click puts it back."
		if not blueprint.places.any(func(place: PlaceView) -> bool: return place.fits):
			text = "This part has no place here now. Let it go to see the reason."
	elif not desk.next_type().is_empty():
		var type: String = desk.next_type()
		text = BuildDesk.STEPS[type]
		match table.state_of(type):
			"on the way":
				text = GuideLine.delivery_text(_state, _speed_index)
				_hint_type = _type_to_buy()
			"buy":
				_hint_type = type
	elif not problem.is_empty():
		text = problem
	elif is_from_rack and not desk.is_changed():
		text = "Drag a part out to change it, or put a new part in."
	if hint_label.text != text:
		hint_label.text = text
	buy_button.visible = not _hint_type.is_empty()
	if buy_button.visible:
		buy_button.text = "Buy one" if _hint_type == desk.next_type() else "Buy the next part"
		buy_button.tooltip_text = "See %s in the shop" % PartFacts.PLURALS[_hint_type].to_lower()
	# Two keys leave no space for the text. The rack is not the next step while a part is absent.
	finish_button.visible = not buy_button.visible or problem.is_empty()


## The first type of part that the player does not have and does not expect, or an empty text.
func _type_to_buy() -> String:
	for type: String in BuildDesk.ORDER:
		if table.state_of(type) == "buy":
			return type
	return ""


## The first name of the form "Rig 1" that no machine has.
func _free_name() -> String:
	var number: int = 1
	while _state.machines.any(
			func(machine: Machine) -> bool: return machine.name == "Rig %d" % number):
		number += 1
	return "Rig %d" % number


# ---------------------------------------------------------------- the controls

func _make_line() -> void:
	_line = PanelContainer.new()
	_line.theme = PaperTheme.build()
	_line.add_theme_stylebox_override("panel", Metal.sheet(Tone.PAPER, 5.0))
	var row: HBoxContainer = UiKit.row(Palette.S8)
	_line.add_child(row)
	var space: MarginContainer = MarginContainer.new()
	space.add_theme_constant_override("margin_left", 6)
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	hint_label = UiKit.paragraph("")
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.max_lines_visible = 2
	hint_label.add_theme_constant_override("line_spacing", -3)
	hint_label.custom_minimum_size = Vector2(200.0, 34.0)
	space.add_child(hint_label)
	buy_button = UiKit.button("")
	buy_button.pressed.connect(func() -> void: go_wanted.emit("computer/shop/" + _hint_type))
	row.add_child(buy_button)
	finish_button = UiKit.button("", "", "PrimaryButton")
	finish_button.pressed.connect(func() -> void: finish())
	row.add_child(finish_button)
	for button: Button in [buy_button, finish_button]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	blueprint.add_child(_line)
	blueprint.move_child(_line, 1)
	_corner = UiKit.row(Palette.S16)
	clear_button = _link()
	clear_button.pressed.connect(clear_build)
	apart_button = _link()
	apart_button.text = "Take it apart"
	apart_button.tooltip_text = "Move all parts of this PC to your free parts."
	apart_button.pressed.connect(_take_apart)
	blueprint.add_child(_corner)
	blueprint.move_child(_corner, 1)


## A small text on the paper that works as a button.
func _link() -> Button:
	var made: Button = Button.new()
	made.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = Tone.SPOT if name == "hover" or name == "focus" else Tone.PAPER
		box.border_width_bottom = 1
		made.add_theme_stylebox_override(name, box)
	made.add_theme_font_override("font", ArtFonts.sans_medium())
	made.add_theme_font_size_override("font_size", 13)
	made.add_theme_color_override("font_color", Tone.PAPER)
	made.add_theme_color_override("font_focus_color", Tone.PAPER)
	made.add_theme_color_override("font_hover_color", Tone.SPOT)
	made.add_theme_color_override("font_pressed_color", Tone.SPOT)
	_corner.add_child(made)
	return made


func _make_question() -> void:
	_question = PanelContainer.new()
	_question.theme = PaperTheme.build()
	_question.add_theme_stylebox_override("panel", Metal.sheet(Metal.PLATE, 12.0))
	_question.custom_minimum_size.x = 360.0
	_question.visible = false
	ask = AskBox.new()
	ask.no_button.pressed.connect(func() -> void: _question.visible = false)
	_question.add_child(ask)
	_question.minimum_size_changed.connect(_layout)
	add_child(_question)


func _layout() -> void:
	var extra: Vector2 = (size - BASE).max(Vector2.ZERO)
	_put(tray, Rect2(TRAY.position, TRAY.size + Vector2(0.0, extra.y)))
	table.position = Vector2(COLUMN_X + extra.x, 82.0)
	bench.position = Vector2(COLUMN_X + extra.x, 330.0 + extra.y)
	block.position = Vector2(COLUMN_X + extra.x, 524.0 + extra.y)
	_put(_line, Rect2(LINE.position + Vector2(extra.x / 2.0, extra.y), LINE.size))
	# The blueprint finds the place of the case first.
	if _state != null:
		blueprint.show_desk(desk)
	_place_corner()
	if _question != null:
		_question.reset_size()
		_question.position = (blueprint.case_area().get_center() - _question.size / 2.0).round()


func _place_corner() -> void:
	_corner.position = Vector2(blueprint.case_box().end.x - _corner.size.x, 73.0)


func _put(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
