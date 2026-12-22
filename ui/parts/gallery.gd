extends Control
## The reference of the visual style: each part, each icon, and each control in each state.
## Open this scene before you build a screen. Set `page` to show a different page.

const PAGES: Array[String] = ["parts", "states", "machines", "icons", "controls", "surfaces"]
const BUTTON_TYPES: Array[String] = ["Button", "PrimaryButton", "DangerButton", "FlatButton"]
const BUTTON_STATES: Array[String] = ["normal", "hover", "pressed", "focus", "disabled"]
const PART_TYPES: Array[String] = [
	"case", "motherboard", "gpu", "psu", "cooler", "memory", "storage", "cpu",
]
const STATE_TYPES: Array[String] = ["gpu", "cooler", "memory", "psu", "storage", "cpu"]
const PART_STATES: Array[String] = [
	"normal", "hovered", "selected", "powered", "full load", "hot", "refused", "lifted", "dark",
]
## The types that show a different side in a case.
const EDGE_TYPES: Array[String] = ["gpu", "memory", "storage"]
## The parts of each machine on the page of the machines, more than the usual parts.
const MACHINE_EXTRAS: Array[Array] = [
	["gtx_1060_6gb"], ["vengeance_lpx_16gb_3200", "rtx_2060"],
	["vengeance_lpx_16gb_3200", "gtx_1080_ti", "rtx_2060", "samsung_860_evo_500gb"],
]
const MACHINE_PARTS: Array[String] = [
	"meshify_c", "b450_tomahawk_max", "ryzen_5_3600", "hyper_212_black", "corsair_rm750x",
	"samsung_860_evo_500gb", "vengeance_lpx_16gb_3200",
]
const SWATCHES: Dictionary[String, Color] = {
	"BG": Palette.BG, "PANEL_LOW": Palette.PANEL_LOW, "PANEL": Palette.PANEL,
	"PANEL_HIGH": Palette.PANEL_HIGH, "PANEL_TOP": Palette.PANEL_TOP,
	"LINE": Palette.LINE, "LINE_HIGH": Palette.LINE_HIGH,
	"TEXT": Palette.TEXT, "TEXT_DIM": Palette.TEXT_DIM, "TEXT_OFF": Palette.TEXT_OFF,
	"AMBER": Palette.AMBER, "AMBER_HIGH": Palette.AMBER_HIGH, "AMBER_DEEP": Palette.AMBER_DEEP,
	"AMBER_LOW": Palette.AMBER_LOW, "CYAN": Palette.CYAN, "GOOD": Palette.GOOD,
	"WARN": Palette.WARN, "BAD": Palette.BAD, "INFO": Palette.INFO,
}

## The name of the page to show. It is one of `PAGES`.
@export var page: String = "parts":
	set(value):
		page = value
		if is_node_ready():
			_show_page()

var _body: MarginContainer
var _tabs: HBoxContainer


func _ready() -> void:
	# The game sets the theme one time on the root window. This scene does the same,
	# unless a parent gave it the theme.
	if not has_theme_stylebox("panel", "Card"):
		get_window().theme = ThemeBuilder.build()

	var backdrop: PanelContainer = _panel("Backdrop")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	backdrop.add_child(column)

	var bar: PanelContainer = _panel("Bar")
	column.add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.S16)
	bar.add_child(row)
	row.add_child(_label("Watts & Weights", "HeadLabel"))
	row.add_child(_label("Reference of the visual style", "DimLabel"))
	var gap: Control = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", Palette.S4)
	row.add_child(_tabs)
	for name: String in PAGES:
		var tab: Button = Button.new()
		tab.text = name.capitalize()
		tab.theme_type_variation = "FlatButton"
		tab.toggle_mode = true
		tab.pressed.connect(func() -> void: page = name)
		_tabs.add_child(tab)

	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		_body.add_theme_constant_override("margin_" + side, Palette.S24)
	column.add_child(_body)
	_show_page()


func _show_page() -> void:
	for child: Node in _body.get_children():
		child.queue_free()
	for index: int in PAGES.size():
		(_tabs.get_child(index) as Button).set_pressed_no_signal(PAGES[index] == page)
	match page:
		"parts":
			_body.add_child(_parts_page())
		"states":
			_body.add_child(_states_page())
		"machines":
			_body.add_child(_machines_page())
		"icons":
			_body.add_child(_icons_page())
		"controls":
			_body.add_child(_controls_page())
		"surfaces":
			_body.add_child(_surfaces_page())
		_:
			_body.add_child(_label("There is no page with the name %s." % page, "DimLabel"))


## Each part of the catalog at one scale, so that the sizes compare as in the real world.
func _parts_page() -> Control:
	var catalog: Catalog = Catalog.load_dir("res://data/parts")
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", Palette.S16)
	flow.add_theme_constant_override("v_separation", Palette.S8)
	for type: String in PART_TYPES:
		var group: VBoxContainer = VBoxContainer.new()
		group.add_theme_constant_override("separation", Palette.S4)
		for part: Part in catalog.of_type(type):
			group.add_child(_captioned(_part(part, 0.8, "normal"), part.name))
			if EDGE_TYPES.has(type):
				group.add_child(_captioned(_part(part, 0.8, "normal", PartArt.View.INSTALLED), "in a case"))
		flow.add_child(group)
	return flow


## Each state of a part, and each part at the small size of the room.
func _states_page() -> Control:
	var catalog: Catalog = Catalog.load_dir("res://data/parts")
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", Palette.S12)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", Palette.S24)
	page.add_child(top)

	var grid: GridContainer = GridContainer.new()
	grid.columns = PART_STATES.size()
	grid.add_theme_constant_override("h_separation", Palette.S4)
	grid.add_theme_constant_override("v_separation", 0)
	top.add_child(grid)
	for state: String in PART_STATES:
		var head: Label = _label(state, "CapsLabel", true)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for type: String in STATE_TYPES:
		var parts: Array[Part] = catalog.of_type(type)
		for state: String in PART_STATES:
			if parts.is_empty():
				grid.add_child(Control.new())
				continue
			var view: PartArt = _part(parts[0], 0.36, state)
			view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			grid.add_child(view)

	var large: VBoxContainer = VBoxContainer.new()
	large.add_theme_constant_override("separation", 0)
	top.add_child(large)
	large.add_child(_label("powered", "CapsLabel", true))
	for type: String in ["motherboard", "case"]:
		for part: Part in catalog.of_type(type):
			large.add_child(_part(part, 0.4, "powered"))

	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", Palette.S32)
	page.add_child(bottom)
	var room: VBoxContainer = _column("At 25 percent, as in the room", bottom)
	var small: HBoxContainer = HBoxContainer.new()
	small.add_theme_constant_override("separation", 0)
	room.add_child(small)
	for type: String in PART_TYPES:
		for part: Part in catalog.of_type(type):
			var view: PartArt = _part(part, 0.25, "powered")
			view.load = 0.5
			view.size_flags_vertical = Control.SIZE_SHRINK_END
			small.add_child(view)

	# With no scale, the picture fills its control. A shop card uses this.
	var shop: VBoxContainer = _column("Fitted to a card, as in the shop", bottom)
	var cards: HBoxContainer = HBoxContainer.new()
	shop.add_child(cards)
	for type: String in ["gpu", "cooler", "cpu", "psu"]:
		for part: Part in catalog.of_type(type).slice(0, 1):
			var card: PanelContainer = _panel("Card")
			card.custom_minimum_size = Vector2(96, 84)
			card.add_child(_part(part, 0.0, "normal"))
			cards.add_child(card)
	return page


func _icons_page() -> Control:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", Palette.S16)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", Palette.S8)
	grid.add_theme_constant_override("v_separation", Palette.S16)
	page.add_child(grid)
	for kind: String in Icon.KINDS:
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(92, 0)
		cell.add_theme_constant_override("separation", Palette.S8)
		var icon: Icon = _icon(kind, 28, Palette.TEXT)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var name: Label = _label(kind, "SmallLabel")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name)
		grid.add_child(cell)

	var rows: HBoxContainer = HBoxContainer.new()
	rows.add_theme_constant_override("separation", Palette.S32)
	page.add_child(rows)
	var sizes: VBoxContainer = _column("Sizes", rows)
	var size_row: HBoxContainer = HBoxContainer.new()
	size_row.add_theme_constant_override("separation", Palette.S16)
	sizes.add_child(size_row)
	for side: int in [16, 20, 24, 32, 48]:
		var icon: Icon = _icon("power", side, Palette.TEXT)
		icon.size_flags_vertical = Control.SIZE_SHRINK_END
		size_row.add_child(icon)
	var colors: VBoxContainer = _column("Colors", rows)
	var color_row: HBoxContainer = HBoxContainer.new()
	color_row.add_theme_constant_override("separation", Palette.S16)
	colors.add_child(color_row)
	for color: Color in [
		Palette.TEXT, Palette.TEXT_DIM, Palette.AMBER, Palette.CYAN, Palette.GOOD,
		Palette.WARN, Palette.BAD, Palette.INFO,
	]:
		color_row.add_child(_icon("temperature", 32, color))

	var uses: VBoxContainer = _column("On buttons", rows)
	var use_row: HBoxContainer = HBoxContainer.new()
	uses.add_child(use_row)
	for kind: String in ["pause", "play", "fast"]:
		var speed: Button = Button.new()
		speed.icon = Icon.texture(kind)
		speed.theme_type_variation = "FlatButton"
		speed.toggle_mode = true
		speed.button_pressed = kind == "play"
		speed.tooltip_text = kind.capitalize()
		use_row.add_child(speed)
	for kind: String in ["shop", "train"]:
		var action: Button = Button.new()
		action.text = kind.capitalize()
		action.icon = Icon.texture(kind)
		if kind == "train":
			action.theme_type_variation = "PrimaryButton"
		use_row.add_child(action)

	page.add_child(_label("In a top bar", "HeadLabel"))
	var bar: PanelContainer = _panel("Card")
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(bar)
	var values: HBoxContainer = HBoxContainer.new()
	values.add_theme_constant_override("separation", Palette.S24)
	bar.add_child(values)
	var samples: Dictionary[String, String] = {
		"cash": "$ 1,250", "power": "412 / 3,680 W", "temperature": "24.5 C",
		"date": "2019-03-14",
	}
	for kind: String in samples:
		var pair: HBoxContainer = HBoxContainer.new()
		pair.add_child(_icon(kind, 20, Palette.AMBER))
		pair.add_child(_label(samples[kind], "NumberLabel"))
		values.add_child(pair)
	return page


## Three machines with their parts in place, at the size of the workshop, the rack, and
## the garage. The buttons play the start and the stop.
func _machines_page() -> Control:
	var catalog: Catalog = Catalog.load_dir("res://data/parts")
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", Palette.S12)
	var keys: HBoxContainer = HBoxContainer.new()
	keys.add_theme_constant_override("separation", Palette.S8)
	page.add_child(keys)
	var machines: Array[MachineArt] = []
	for scale: float in [0.5, 0.47, 0.25]:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", Palette.S24)
		page.add_child(row)
		for index: int in MACHINE_EXTRAS.size():
			var build: PcBuild = PcBuild.new()
			for id: String in MACHINE_PARTS:
				build.place(catalog.find(id))
			for id: String in MACHINE_EXTRAS[index]:
				build.place(catalog.find(id))
			var machine: MachineArt = MachineArt.new()
			machine.px_per_mm = scale
			machine.build = build
			machine.load = [0.4, 0.8, 1.0][index]
			machine.powered = true
			machine.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(machine)
			machines.append(machine)
		if scale == 0.25:
			var off: MachineArt = MachineArt.new()
			off.px_per_mm = scale
			off.build = machines[machines.size() - 1].build
			off.dark = true
			off.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(off)
	var start: Button = Button.new()
	start.text = "Start"
	start.pressed.connect(func() -> void:
		for machine: MachineArt in machines:
			machine.start())
	keys.add_child(start)
	var stop: Button = Button.new()
	stop.text = "Stop"
	stop.pressed.connect(func() -> void:
		for machine: MachineArt in machines:
			machine.stop())
	keys.add_child(stop)
	return page


## One part at one scale in one state of `PART_STATES`.
func _part(part: Part, px_per_mm: float, state: String, view_of: PartArt.View = PartArt.View.FREE) -> PartArt:
	var view: PartArt = PartArt.new()
	view.part = part
	view.view = view_of
	view.px_per_mm = px_per_mm
	view.tooltip_text = part.name
	match state:
		"hovered":
			view.hovered = true
		"selected":
			view.selected = true
		"refused":
			view.refused = true
		"powered":
			view.powered = true
			view.fan_speed = 0.3
		"full load":
			view.powered = true
			view.fan_speed = 1.0
			view.load = 1.0
		"hot":
			view.powered = true
			view.fan_speed = 1.0
			view.load = 0.8
			view.hot = true
		"lifted":
			view.lifted = true
		"dark":
			view.dark = true
	return view


## A control with a small name below it.
func _captioned(control: Control, text: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(control)
	var caption: Label = _label(text, "SmallLabel")
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.custom_minimum_size = Vector2(maxf(control.get_combined_minimum_size().x, 120.0), 0)
	box.add_child(caption)
	return box


func _icon(kind: String, side: int, color: Color) -> Icon:
	var icon: Icon = Icon.new()
	icon.kind = kind
	icon.side = side
	icon.color = color
	return icon


func _controls_page() -> Control:
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", Palette.S24)

	var left: VBoxContainer = _column("Buttons", columns)
	var grid: GridContainer = GridContainer.new()
	grid.columns = BUTTON_STATES.size() + 1
	grid.add_theme_constant_override("h_separation", Palette.S12)
	grid.add_theme_constant_override("v_separation", Palette.S12)
	left.add_child(grid)
	grid.add_child(Control.new())
	for state: String in BUTTON_STATES:
		grid.add_child(_label(state, "CapsLabel", true))
	for type: String in BUTTON_TYPES:
		grid.add_child(_label(type, "SmallLabel"))
		for state: String in BUTTON_STATES:
			grid.add_child(_frozen_button(type, state))

	left.add_child(_head("Choices"))
	var checks: GridContainer = GridContainer.new()
	checks.columns = 4
	checks.add_theme_constant_override("h_separation", Palette.S16)
	left.add_child(checks)
	for radio: bool in [false, true]:
		var group: ButtonGroup = ButtonGroup.new()
		for index: int in 4:
			var box: CheckBox = CheckBox.new()
			box.text = ["Off", "On", "Off, disabled", "On, disabled"][index]
			box.button_pressed = index % 2 == 1
			box.disabled = index >= 2
			if radio and index < 2:
				box.button_group = group
			elif radio:
				box.button_group = ButtonGroup.new()
			checks.add_child(box)
	for index: int in 4:
		var switch: CheckButton = CheckButton.new()
		switch.text = ["Off", "On", "Off, disabled", "On, disabled"][index]
		switch.button_pressed = index % 2 == 1
		switch.disabled = index >= 2
		checks.add_child(switch)

	left.add_child(_head("Values"))
	var values: GridContainer = GridContainer.new()
	values.columns = 2
	values.add_theme_constant_override("h_separation", Palette.S16)
	values.add_theme_constant_override("v_separation", Palette.S12)
	left.add_child(values)
	for share: float in [0.35, 1.0]:
		var slider: HSlider = HSlider.new()
		slider.custom_minimum_size = Vector2(220, 0)
		slider.value = share * 100.0
		slider.editable = share < 1.0
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		values.add_child(slider)
	for share: float in [0.35, 1.0]:
		var progress: ProgressBar = ProgressBar.new()
		progress.custom_minimum_size = Vector2(220, 20)
		progress.value = share * 100.0
		values.add_child(progress)

	var right: VBoxContainer = _column("Fields", columns)
	var fields: GridContainer = GridContainer.new()
	fields.columns = 2
	fields.add_theme_constant_override("h_separation", Palette.S12)
	fields.add_theme_constant_override("v_separation", Palette.S12)
	right.add_child(fields)
	for look: String in ["empty", "text", "focus", "read only"]:
		var field: LineEdit = LineEdit.new()
		field.custom_minimum_size = Vector2(190, 0)
		field.placeholder_text = "Name of the model"
		if look != "empty":
			field.text = "Parrot 0.1"
		if look == "focus":
			field.add_theme_stylebox_override(
					"normal", _stack(field, "normal", "focus", "LineEdit"))
		field.editable = look != "read only"
		fields.add_child(field)
	var option: OptionButton = OptionButton.new()
	for item: String in ["All parts", "Graphics cards", "Power supplies"]:
		option.add_item(item)
	fields.add_child(option)
	var spin: SpinBox = SpinBox.new()
	spin.value = 12
	spin.suffix = "tokens"
	fields.add_child(spin)

	right.add_child(_head("Lists"))
	var lists: HBoxContainer = HBoxContainer.new()
	lists.add_theme_constant_override("separation", Palette.S12)
	right.add_child(lists)
	var list: ItemList = ItemList.new()
	list.custom_minimum_size = Vector2(190, 132)
	for item: String in [
			"GeForce GTX 1060 6GB", "GeForce RTX 2060", "GeForce GTX 1080 Ti", "CX450"]:
		list.add_item(item)
	list.select(1)
	lists.add_child(list)
	var tabs: TabContainer = TabContainer.new()
	tabs.custom_minimum_size = Vector2(190, 132)
	for name: String in ["Scores", "Chat"]:
		var text: Label = _label("The content of the tab.", "DimLabel")
		text.name = name
		tabs.add_child(text)
	lists.add_child(tabs)

	right.add_child(_head("Text"))
	var rich: RichTextLabel = RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.custom_minimum_size = Vector2(392, 0)
	rich.text = (
			"Normal text, [b]strong text[/b], [i]text with a slope[/i], and "
			+ "[code]numbers 3,680 W[/code].\n[url]A link in the text[/url]")
	right.add_child(rich)
	var tip: PanelContainer = PanelContainer.new()
	tip.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "TooltipPanel"))
	tip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tip_text: Label = Label.new()
	tip_text.theme_type_variation = "TooltipLabel"
	tip_text.text = "A tooltip: 450 W x 0.8 = 360 W"
	tip.add_child(tip_text)
	right.add_child(tip)
	return columns


func _surfaces_page() -> Control:
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", Palette.S24)

	var left: VBoxContainer = _column("Text", columns)
	for type: String in [
		"TitleLabel", "HeadLabel", "Label", "DimLabel", "SmallLabel", "CapsLabel",
		"NumberLabel", "BigNumberLabel",
	]:
		var sample: Label = _label(type, type, type == "CapsLabel")
		if type.contains("Number"):
			sample.text = "$ 1,234.50  3,680 W"
		left.add_child(sample)

	var middle: VBoxContainer = _column("Surfaces", columns)
	for type: String in ["PanelContainer", "Card", "Well", "Toast"]:
		var surface: PanelContainer = _panel(type)
		surface.custom_minimum_size = Vector2(260, 0)
		var text: VBoxContainer = VBoxContainer.new()
		text.add_theme_constant_override("separation", Palette.S4)
		text.add_child(_label(type, "HeadLabel"))
		text.add_child(_label("Normal text on this surface.", ""))
		text.add_child(_label("Dim text on this surface.", "DimLabel"))
		surface.add_child(text)
		middle.add_child(surface)

	var right: VBoxContainer = _column("Palette", columns)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", Palette.S12)
	grid.add_theme_constant_override("v_separation", Palette.S12)
	right.add_child(grid)
	for name: String in SWATCHES:
		var item: VBoxContainer = VBoxContainer.new()
		item.add_theme_constant_override("separation", Palette.S4)
		var color: Panel = Panel.new()
		color.custom_minimum_size = Vector2(104, 40)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = SWATCHES[name]
		box.border_color = Palette.LINE_HIGH
		box.set_border_width_all(1)
		box.set_corner_radius_all(Palette.CORNER)
		color.add_theme_stylebox_override("panel", box)
		item.add_child(color)
		item.add_child(_label(name, "SmallLabel"))
		grid.add_child(item)
	right.add_child(_head("Spacing"))
	var steps: HBoxContainer = HBoxContainer.new()
	steps.add_theme_constant_override("separation", Palette.S12)
	steps.alignment = BoxContainer.ALIGNMENT_BEGIN
	right.add_child(steps)
	for step: int in Palette.SPACE:
		var item: VBoxContainer = VBoxContainer.new()
		var block: ColorRect = ColorRect.new()
		block.color = Palette.AMBER
		block.custom_minimum_size = Vector2(step, step)
		block.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		block.size_flags_vertical = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
		item.add_child(block)
		item.add_child(_label(str(step), "SmallLabel"))
		steps.add_child(item)
	return columns


## A column with a head. It goes into `parent`.
func _column(title: String, parent: Control) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", Palette.S12)
	column.add_child(_label(title, "HeadLabel"))
	parent.add_child(column)
	return column


func _head(title: String) -> Control:
	var box: MarginContainer = MarginContainer.new()
	box.add_theme_constant_override("margin_top", Palette.S12)
	box.add_child(_label(title, "HeadLabel"))
	return box


func _label(text: String, variation: String, uppercase: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.uppercase = uppercase
	if variation != "Label":
		label.theme_type_variation = variation
	return label


func _panel(variation: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	if variation != "PanelContainer":
		panel.theme_type_variation = variation
	return panel


## A button that always shows one state, so that a picture can show all states.
func _frozen_button(type: String, state: String) -> Button:
	var button: Button = Button.new()
	button.text = "Build"
	button.icon = Icon.texture("workbench")
	if type != "Button":
		button.theme_type_variation = type
	button.disabled = state == "disabled"
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.focus_mode = Control.FOCUS_NONE
	if state == "hover" or state == "pressed":
		button.add_theme_stylebox_override("normal", get_theme_stylebox(state, type))
		var color: Color = get_theme_color("font_%s_color" % state, type)
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("icon_normal_color", color)
	if state == "focus":
		button.add_theme_stylebox_override("normal", _stack(button, "normal", "focus", type))
	return button


## A style that draws two styles of the theme, one on top of the other.
func _stack(owner: Control, below: String, above: String, type: String) -> StyleBox:
	var ring: Panel = Panel.new()
	ring.add_theme_stylebox_override("panel", get_theme_stylebox(above, type))
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner.add_child(ring)
	return get_theme_stylebox(below, type)
