class_name BasketPage
extends VBoxContainer
## The page of the shop with the parts that a PC still needs. The player can change or remove
## each line, and orders all of them together.

signal closed
signal order_wanted

var basket: PartBasket
var order_button: Button
var sum_label: Label
var short_label: Label
var warning_label: Label
## The box that removes a line, and the choice of the part, by the type.
var boxes: Dictionary[String, CheckBox] = {}
var choices: Dictionary[String, OptionButton] = {}

var _state: GameState
var _head: Label
var _lines: GridContainer
var _states: Dictionary[String, Label] = {}
var _options: Dictionary[String, Array] = {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_head = UiKit.label("", "HeadLabel")
	add_child(_head)
	add_child(UiKit.label("These are the cheapest parts that fit the PC and each other."))
	_lines = GridContainer.new()
	_lines.columns = 3
	_lines.add_theme_constant_override("h_separation", 12)
	_lines.add_theme_constant_override("v_separation", 4)
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = UiKit.scroll(_lines)
	scroll.theme_type_variation = "PlainScroll"
	add_child(scroll)
	warning_label = UiKit.paragraph("", "BadLabel")
	add_child(warning_label)
	add_child(HSeparator.new())
	var row: HBoxContainer = UiKit.row(8)
	add_child(row)
	var sums: VBoxContainer = UiKit.column(0)
	sums.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sums)
	sum_label = UiKit.label("")
	short_label = UiKit.label("", "BadLabel")
	sums.add_child(sum_label)
	sums.add_child(short_label)
	order_button = UiKit.button("", "", "PrimaryButton")
	order_button.pressed.connect(func() -> void: order_wanted.emit())
	row.add_child(order_button)
	var back: Button = UiKit.button("Back to the list")
	back.pressed.connect(func() -> void: closed.emit())
	row.add_child(back)
	for button: Button in [order_button, back]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func show_basket(state: GameState, new_basket: PartBasket, pc_name: String) -> void:
	_state = state
	basket = new_basket
	basket.plan()
	_head.text = "What %s still needs" % pc_name
	_make_lines()
	refresh()


## Shows the cash and the source of each part again.
func refresh() -> void:
	if basket == null:
		return
	basket.refresh()
	for line: PartBasket.Line in basket.lines:
		_states[line.type].text = _state_text(line)
	var ids: Array[String] = basket.ids_to_buy()
	var sum: float = basket.sum()
	sum_label.text = "Sum: %s for %s. Cash after: %s" % [PartPicks.price(sum),
		"1 part" if ids.size() == 1 else "%d parts" % ids.size(), UiKit.cash(_state.cash - sum)]
	var missing: float = sum - _state.cash
	short_label.visible = missing > 0.0
	short_label.text = "You need %s more." % UiKit.money(ceilf(missing * 100.0 - 0.0001) / 100.0)
	order_button.text = "Order all for %s" % PartPicks.price(sum)
	var problem: String = _state.buy_all_problem(ids)
	order_button.disabled = not problem.is_empty()
	order_button.tooltip_text = problem
	var warning: String = basket.warning()
	warning_label.text = warning
	warning_label.visible = not warning.is_empty()


## Puts a different part into a line.
func change(type: String, part: Part) -> void:
	for line: PartBasket.Line in basket.lines:
		if line.type == type:
			line.part = part
	_fill_choices()
	refresh()


func remove(type: String, is_wanted: bool) -> void:
	for line: PartBasket.Line in basket.lines:
		if line.type == type:
			line.is_wanted = is_wanted
	_fill_choices()
	refresh()


func _state_text(line: PartBasket.Line) -> String:
	if not line.is_wanted:
		return "not ordered"
	match line.source:
		PartBasket.Source.FREE:
			return "you own it"
		PartBasket.Source.ON_THE_WAY:
			return "on the way"
		PartBasket.Source.BUY:
			return PartPicks.price(line.part.price)
	return "no part fits"


func _make_lines() -> void:
	UiKit.clear(_lines)
	boxes.clear()
	choices.clear()
	_states.clear()
	for line: PartBasket.Line in basket.lines:
		var box: CheckBox = CheckBox.new()
		box.text = PartFacts.NAMES[line.type]
		box.set_pressed_no_signal(line.part != null)
		box.disabled = line.part == null
		box.tooltip_text = "Take the mark away to order the PC without this part."
		box.toggled.connect(func(is_on: bool) -> void: remove(line.type, is_on))
		_lines.add_child(box)
		var choice: OptionButton = OptionButton.new()
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.fit_to_longest_item = false
		choice.clip_text = true
		choice.item_selected.connect(func(index: int) -> void:
			change(line.type, _options[line.type][index]))
		_lines.add_child(choice)
		var state: Label = UiKit.label("", "NumberLabel")
		state.custom_minimum_size.x = 104.0
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		state.size_flags_vertical = Control.SIZE_FILL
		_lines.add_child(state)
		boxes[line.type] = box
		choices[line.type] = choice
		_states[line.type] = state
	_fill_choices()


## Each line offers the parts that fit the PC and the other lines now.
func _fill_choices() -> void:
	for line: PartBasket.Line in basket.lines:
		var choice: OptionButton = choices[line.type]
		var fitting: Array[Part] = basket.choices_for(line)
		_options[line.type] = fitting
		choice.clear()
		for part: Part in fitting:
			choice.add_item("%s, %s" % [part.name, _price_text(part)])
		choice.select(fitting.find(line.part))
		choice.disabled = not line.is_wanted or fitting.is_empty()


func _price_text(part: Part) -> String:
	match basket.source_of(part):
		PartBasket.Source.FREE:
			return "you own it"
		PartBasket.Source.ON_THE_WAY:
			return "on the way"
	return PartPicks.price(part.price)
