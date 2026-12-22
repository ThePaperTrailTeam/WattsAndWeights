class_name ShopCard
extends PanelContainer
## One part in the shop: the picture, the name, the values, the price, and the buttons.
## The card has two sizes: small in the list, and large on the page with all details.

signal buy_pressed(part_id: String)
signal sell_pressed(part_id: String)
signal details_pressed(part_id: String)

var part: Part
var buy_button: Button
var sell_button: Button
## Null on the page with all details.
var details_button: LinkButton
var owned_label: Label
var order_label: Label
var reason_label: Label

var _picture: PartArt
var _price_label: Label
var _owned: int = -1


static func make(new_part: Part, is_large: bool) -> ShopCard:
	var card: ShopCard = ShopCard.new()
	card.part = new_part
	if is_large:
		card._build_large()
	else:
		card._build_small()
	return card


## `owned` is the number of free parts, and `on_bench` is how many of them are in the build.
func refresh(state: GameState, on_bench: int) -> void:
	var problem: String = state.buy_problem(part.id)
	if buy_button.disabled == problem.is_empty():
		buy_button.disabled = not problem.is_empty()
	buy_button.tooltip_text = problem if not problem.is_empty() else (
			"%s - %s = %s left" % [
				UiKit.money(state.cash), UiKit.money(part.price),
				UiKit.money(state.cash - part.price)])
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	UiKit.tint(_price_label, Palette.AMBER_HIGH if problem.is_empty() else Palette.TEXT_DIM)

	var owned: int = state.inventory.count(part.id)
	if owned > _owned and _owned >= 0 and is_inside_tree():
		_flash()
	_owned = owned
	owned_label.visible = owned > 0
	owned_label.text = "You own %d" % owned
	UiKit.tip(owned_label, "Parts that are not in a finished PC.\nIn the workshop: %d" % on_bench)
	var ordered: int = state.ordered_count(part.id)
	order_label.visible = ordered > 0
	order_label.text = "%d on the way" % ordered
	sell_button.visible = owned > 0
	sell_button.disabled = on_bench >= owned
	sell_button.tooltip_text = "This part is in the PC that you build. Take it out first." \
			if sell_button.disabled else "%d percent of %s = %s" % [
				roundi(GameState.SELL_SHARE * 100.0), UiKit.money(part.price), UiKit.money(sale())]


## The money that the player gets for this part.
func sale() -> float:
	return part.price * GameState.SELL_SHARE


## A short light on the number of parts after a purchase.
func _flash() -> void:
	owned_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	UiKit.tint(owned_label, Palette.GOOD)
	var tween: Tween = create_tween()
	tween.tween_property(owned_label, "modulate:a", 1.0, 0.25)
	tween.tween_interval(0.6)
	tween.tween_callback(UiKit.tint.bind(owned_label, Palette.TEXT_DIM))


func _build_small() -> void:
	theme_type_variation = "Card"
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	var top: HBoxContainer = UiKit.row(Palette.S12)
	body.add_child(top)
	top.add_child(_make_picture(Vector2(108.0, 88.0)))
	var texts: VBoxContainer = UiKit.column(Palette.S8)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(texts)
	var names: VBoxContainer = UiKit.column(0)
	texts.add_child(names)
	var name_label: Label = UiKit.paragraph(part.name, "HeadLabel")
	name_label.add_theme_font_size_override("font_size", Palette.FONT_BODY)
	names.add_child(name_label)
	var kind: HBoxContainer = UiKit.row()
	names.add_child(kind)
	kind.add_child(UiKit.label("%s, %s" % [PartFacts.NAMES[part.type], part.maker], "SmallLabel"))
	kind.add_child(UiKit.spring())
	texts.add_child(_make_values())
	details_button = LinkButton.new()
	details_button.text = "All details"
	details_button.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	details_button.add_theme_font_size_override("font_size", Palette.FONT_SMALL)
	details_button.tooltip_text = "See each value of this part"
	details_button.pressed.connect(func() -> void: details_pressed.emit(part.id))
	kind.add_child(details_button)
	body.add_child(_make_trade(""))
	_add_reason(body)


func _build_large() -> void:
	theme_type_variation = "Card"
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	body.add_child(_make_picture(Vector2(0.0, 180.0)))
	var names: VBoxContainer = UiKit.column(Palette.S4)
	body.add_child(names)
	names.add_child(UiKit.paragraph(part.name, "HeadLabel"))
	names.add_child(UiKit.paragraph(PartFacts.PURPOSES[part.type], "DimLabel"))
	body.add_child(_make_trade("PrimaryButton"))
	_add_reason(body)


func _make_picture(smallest: Vector2) -> Control:
	var well: PanelContainer = UiKit.panel("Well")
	well.custom_minimum_size = smallest
	well.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_picture = PartArt.new()
	_picture.part = part
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_picture)
	return well


## Three small columns with the most important values.
func _make_values() -> Control:
	var values: HBoxContainer = UiKit.row(Palette.S8)
	var facts: Array[PartFacts.Fact] = PartFacts.main(part)
	for fact: PartFacts.Fact in facts:
		var pair: VBoxContainer = UiKit.column(0)
		# The speed of a card is long, so its column is wide on each card.
		if part.type == "gpu" and fact == facts[1]:
			pair.size_flags_stretch_ratio = 1.8
		pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(UiKit.label(fact.name, "SmallLabel", fact.help))
		pair.add_child(UiKit.label(fact.value, "NumberLabel", fact.help))
		values.add_child(pair)
	return values


## The price, the number of parts that the player owns, and the buttons.
func _make_trade(buy_look: String) -> Control:
	var line: HBoxContainer = UiKit.row(Palette.S8)
	_price_label = UiKit.label(UiKit.money(part.price), "NumberLabel", "The price of one new part.")
	_price_label.add_theme_font_size_override("font_size", Palette.FONT_HEAD)
	line.add_child(_price_label)
	owned_label = UiKit.label("", "SmallLabel")
	line.add_child(owned_label)
	order_label = UiKit.label("", "SmallLabel",
			"You paid for these parts. They arrive at %02d:00." % GameState.DELIVERY_HOUR)
	UiKit.tint(order_label, Palette.AMBER_HIGH)
	line.add_child(order_label)
	line.add_child(UiKit.spring())
	sell_button = UiKit.button("Sell %s" % UiKit.money(sale()))
	sell_button.pressed.connect(func() -> void: sell_pressed.emit(part.id))
	line.add_child(sell_button)
	buy_button = UiKit.button("Buy", "", buy_look)
	buy_button.custom_minimum_size.x = 64.0
	buy_button.pressed.connect(func() -> void: buy_pressed.emit(part.id))
	line.add_child(buy_button)
	return line


func _add_reason(body: Container) -> void:
	reason_label = UiKit.paragraph("", "SmallLabel")
	UiKit.tint(reason_label, Palette.WARN)
	body.add_child(reason_label)
