class_name UsedPage
extends VBoxContainer
## The page of the shop with the adverts for used parts. The player sees the seller, the hours, and the text of the
## advert, but not the true state of the part.

signal closed
signal buy_wanted(part_id: String)

const SIDE: float = 226.0

var list: OsList
var name_label: Label
var advert_label: Label
var seller_label: Label
var price_label: Label
var reason_label: Label
var buy_button: Button

var _state: GameState
var _picture: PartView
var _side: Control
var _key: String = "?"


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var head: HBoxContainer = UiKit.row(8)
	add_child(head)
	head.add_child(UiKit.label("Used parts", "HeadLabel"))
	head.add_child(UiKit.spring())
	var back: Button = UiKit.button("Back to the new parts")
	back.pressed.connect(func() -> void: closed.emit())
	head.add_child(back)
	add_child(UiKit.paragraph("Other people sell these. They cost less and die sooner. Test a part in the Inventory before you build it in.", "DimLabel"))
	var middle: HBoxContainer = UiKit.row(6)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(middle)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Part", 150.0, 1.2), OsList.Column.make("Seller", 100.0, 0.8),
		OsList.Column.make("Hours", 76.0, 0.0, true), OsList.Column.make("Price", 70.0, 0.0, true),
	]
	list.empty_text = "Nobody sells a used part today. Look again in some days."
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.picked.connect(func(_id: String) -> void: _show_side())
	list.activated.connect(func(id: String) -> void: buy_wanted.emit(id))
	middle.add_child(list)
	var frame: PanelContainer = UiKit.panel()
	frame.custom_minimum_size.x = SIDE
	middle.add_child(frame)
	_side = UiKit.column(6)
	frame.add_child(_side)
	var well: PanelContainer = UiKit.panel("Picture")
	well.custom_minimum_size.y = 110.0
	_picture = PartView.new()
	well.add_child(_picture)
	name_label = UiKit.paragraph("", "HeadLabel")
	advert_label = UiKit.paragraph("")
	seller_label = UiKit.paragraph("", "DimLabel")
	price_label = UiKit.paragraph("")
	reason_label = UiKit.paragraph("", "BadLabel")
	buy_button = UiKit.button("", "", "PrimaryButton")
	buy_button.pressed.connect(func() -> void: buy_wanted.emit(list.selected))
	for each: Control in [well, name_label, advert_label, seller_label, price_label, UiKit.spring(), reason_label, buy_button]:
		_side.add_child(each)


func bind(state: GameState) -> void:
	_state = state
	_key = "?"
	list.selected = ""


func refresh() -> void:
	var adverts: Array[UsedShop.Advert] = _state.used().adverts
	var key: String = "%d" % (_state.hour / 24)
	for one: UsedShop.Advert in adverts:
		key += " %s %s" % [one.part_id, _state.catalog.find(one.part_id).price <= _state.cash]
	if key != _key:
		_key = key
		var rows: Array[OsList.Row] = []
		for one: UsedShop.Advert in adverts:
			var part: Part = _state.catalog.find(one.part_id)
			rows.append(OsList.Row.make(one.part_id, PackedStringArray([
				_new_part(part).name, _state.used().book.find(one.seller).name, UiKit.count(roundi(part.used_hours)),
				PartPicks.price(part.price)]), part.price > _state.cash))
		list.show_rows(rows)
		if list.selected.is_empty() and not rows.is_empty():
			list.select(rows[0].id)
	_show_side()


func _show_side() -> void:
	var one: UsedShop.Advert = _state.used().find(list.selected)
	_side.visible = one != null
	if one == null:
		return
	var part: Part = _state.catalog.find(one.part_id)
	var seller: UsedBook.Seller = _state.used().book.find(one.seller)
	_picture.part = part
	name_label.text = _new_part(part).name
	advert_label.text = "\"%s\"" % seller.adverts[one.text]
	seller_label.text = "%s. %s %s" % [seller.name, seller.about,
		"You can give the part back for %d days." % seller.return_days if seller.return_days > 0 else "No returns."]
	price_label.text = "A new one costs %s. This one has %s hours. The advert ends on %s." % [
		PartPicks.price(_new_part(part).price), UiKit.count(roundi(part.used_hours)), GameState.date_of(one.until)]
	var problem: String = _state.used().buy_problem(_state, one.part_id)
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	buy_button.text = "Buy for %s" % PartPicks.price(part.price)
	buy_button.disabled = not problem.is_empty()


func _new_part(part: Part) -> Part:
	return _state.catalog.find(part.origin_id)
