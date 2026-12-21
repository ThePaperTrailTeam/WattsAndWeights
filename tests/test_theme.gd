extends TestCase

const STATES: Array[String] = ["normal", "hover", "pressed", "focus", "disabled"]

## Each control type that a screen of the plan uses.
const TYPES: Array[String] = [
	"Label", "Button", "LinkButton", "MenuButton", "CheckBox", "CheckButton", "OptionButton",
	"LineEdit", "SpinBox", "HSlider", "VSlider", "ProgressBar", "Panel", "PanelContainer",
	"PopupMenu", "PopupPanel", "TooltipPanel", "TooltipLabel", "HScrollBar", "VScrollBar",
	"ScrollContainer", "TabContainer", "TabBar", "ItemList", "RichTextLabel", "HSeparator",
	"VSeparator",
]

## Each type that shows text on its own background, with the name of that background.
const SURFACES: Dictionary[String, String] = {
	"Panel": "panel", "PanelContainer": "panel", "PopupMenu": "panel", "PopupPanel": "panel",
	"TooltipPanel": "panel", "ItemList": "panel", "TabContainer": "panel",
	"LineEdit": "normal", "Card": "panel", "Well": "panel", "Bar": "panel",
}

const BUTTONS: Array[String] = ["Button", "PrimaryButton", "DangerButton", "OptionButton"]


func test_button_has_a_font_and_five_states() -> void:
	var theme: Theme = ThemeBuilder.build()
	check(theme.has_font("font", "Button"), "font")
	check(theme.has_font_size("font_size", "Button"), "font size")
	for state: String in STATES:
		check(theme.has_stylebox(state, "Button"), state)


func test_each_button_state_has_its_own_look() -> void:
	var theme: Theme = ThemeBuilder.build()
	for type: String in BUTTONS:
		var seen: Dictionary[String, String] = {}
		for state: String in STATES:
			var look: String = _look(theme.get_stylebox(state, type))
			check(not seen.has(look), "%s %s looks the same as %s" % [type, state, seen.get(look)])
			seen[look] = state


func test_each_control_type_replaces_each_default_style() -> void:
	var theme: Theme = ThemeBuilder.build()
	var default: Theme = ThemeDB.get_default_theme()
	for type: String in TYPES:
		for item: String in default.get_stylebox_list(type):
			check(theme.has_stylebox(item, type), "%s has no style %s" % [type, item])
		for item: String in default.get_icon_list(type):
			check(theme.has_icon(item, type), "%s has no icon %s" % [type, item])


func test_no_text_uses_the_default_font() -> void:
	var theme: Theme = ThemeBuilder.build()
	check(theme.default_font != null, "default font")
	check(theme.default_font_size >= 12, "default font size")
	for item: String in [
			"normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]:
		check(theme.has_font(item, "RichTextLabel"), item)


func test_normal_text_is_easy_to_read_on_each_panel_color() -> void:
	check(Palette.PANELS.size() >= 3, "the palette lists its panel colors")
	for panel: Color in Palette.PANELS:
		equal(panel.a, 1.0, "a panel color is solid")
		for text: Color in [Palette.TEXT, Palette.TEXT_DIM]:
			check(_contrast(text, panel) >= 4.5, "text %s on panel %s has contrast %.2f" % [
				text.to_html(false), panel.to_html(false), _contrast(text, panel),
			])


func test_each_surface_of_the_theme_uses_a_panel_color() -> void:
	var theme: Theme = ThemeBuilder.build()
	var text: Color = theme.get_color("font_color", "Label")
	for type: String in SURFACES:
		var box: StyleBoxFlat = theme.get_stylebox(SURFACES[type], type) as StyleBoxFlat
		check(box != null, "%s has a flat style" % type)
		if box == null:
			continue
		check(Palette.PANELS.has(box.bg_color), "%s uses a color that is not a panel color" % type)
		check(_contrast(text, box.bg_color) >= 4.5, "label text on %s" % type)


func test_button_text_is_easy_to_read_in_each_state() -> void:
	var theme: Theme = ThemeBuilder.build()
	var colors: Dictionary[String, String] = {
		"normal": "font_color", "hover": "font_hover_color",
		"pressed": "font_pressed_color", "focus": "font_focus_color",
	}
	for type: String in BUTTONS:
		for state: String in colors:
			# The focus style is a ring on top of the normal style.
			var name: String = "normal" if state == "focus" else state
			var box: StyleBoxFlat = theme.get_stylebox(name, type) as StyleBoxFlat
			check(box != null, "%s %s has a flat style" % [type, state])
			if box == null:
				continue
			var text: Color = theme.get_color(colors[state], type)
			check(_contrast(text, box.bg_color) >= 4.5, "%s %s has contrast %.2f" % [
				type, state, _contrast(text, box.bg_color),
			])


func test_disabled_text_is_dim_but_visible() -> void:
	var theme: Theme = ThemeBuilder.build()
	var box: StyleBoxFlat = theme.get_stylebox("disabled", "Button") as StyleBoxFlat
	var text: Color = theme.get_color("font_disabled_color", "Button")
	var ratio: float = _contrast(text, box.bg_color)
	check(ratio >= 2.0 and ratio < 4.5, "contrast %.2f" % ratio)


func test_no_trim_color_of_a_part_looks_like_a_warning() -> void:
	# Red means full load or a refused part. A trim in a near color looks like a warning.
	for trim: Color in Palette.TRIMS:
		var distance: float = absf(trim.h - Palette.BAD.h)
		distance = minf(distance, 1.0 - distance)
		check(distance >= 0.05, "trim %s is too near to red" % trim.to_html(false))
	for id: String in ["hyper_212_black", "gtx_1060_6gb", "a", ""]:
		check(Palette.TRIMS.has(Palette.trim(id)), "the trim of %s is one of the trims" % id)


func test_spacing_has_six_steps() -> void:
	equal(Palette.SPACE, [4, 8, 12, 16, 24, 32] as Array[int], "spacing")


## A text that is different when two styles look different.
func _look(box: StyleBox) -> String:
	var flat: StyleBoxFlat = box as StyleBoxFlat
	if flat == null:
		return box.get_class()
	return "%s %s %d %d %s %d" % [
		flat.bg_color.to_html(), flat.border_color.to_html(), flat.border_width_top,
		flat.border_width_bottom, flat.shadow_color.to_html(), flat.shadow_size,
	]


## The contrast ratio of WCAG 2.1, from 1 to 21.
func _contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


# ---------------------------------------------------------------- icons

## Each icon that the screens of the plan use.
const ICONS: Array[String] = [
	"cash", "power", "temperature", "date", "pause", "play", "fast", "shop", "workbench",
	"train", "model", "chat", "warning", "lock", "close", "search", "settings", "save",
]


func test_each_icon_has_a_picture_of_the_size_that_the_caller_gives() -> void:
	for kind: String in ICONS:
		var picture: Texture2D = Icon.texture(kind, 32)
		check(picture != null, kind)
		if picture != null:
			equal(picture.get_size(), Vector2(32.0, 32.0), kind)


func test_an_unknown_icon_has_no_picture() -> void:
	equal(Icon.texture("no_such_icon"), null, "unknown name")
	equal(Icon.texture("cash", 0), null, "no size")


func test_an_icon_is_not_smaller_than_its_side() -> void:
	var icon: Icon = Icon.new()
	icon.kind = "cash"
	icon.side = 24
	equal(icon.get_minimum_size(), Vector2(24.0, 24.0), "smallest size")
	icon.free()


# ---------------------------------------------------------------- part pictures

const PART_TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]


func test_a_longer_card_has_a_longer_picture() -> void:
	var short: Vector2 = PartView.size_mm(_part("gpu", {"length_mm": 229, "fans": 2}))
	var long: Vector2 = PartView.size_mm(_part("gpu", {"length_mm": 267, "fans": 1}))
	equal(short.x, 229.0, "the length of the short card in millimeters")
	equal(long.x, 267.0, "the length of the long card in millimeters")
	equal(short.y, long.y, "the height does not change")


func test_the_specifications_set_the_size_of_each_picture() -> void:
	var two: Vector2 = PartView.size_mm(_part("memory", {"sticks": 2}))
	var four: Vector2 = PartView.size_mm(_part("memory", {"sticks": 4}))
	check(four.y > two.y and four.x == two.x, "more sticks make a higher picture")
	var low: Vector2 = PartView.size_mm(_part("cooler", {"height_mm": 120}))
	var high: Vector2 = PartView.size_mm(_part("cooler", {"height_mm": 160}))
	equal(high.y - low.y, 40.0, "the height of a cooler in millimeters")
	var small: Vector2 = PartView.size_mm(_part("psu", {"capacity_w": 450}))
	var large: Vector2 = PartView.size_mm(_part("psu", {"capacity_w": 1200}))
	check(large.x > small.x, "more capacity makes a longer power supply")
	var atx: Vector2 = PartView.size_mm(_part("motherboard", {"form": "ATX"}))
	var itx: Vector2 = PartView.size_mm(_part("motherboard", {"form": "ITX"}))
	check(itx.x < atx.x and itx.y < atx.y, "a small board has a small picture")
	var tight: Vector2 = PartView.size_mm(_part("case", {"forms": ["ATX"], "gpu_max_mm": 300}))
	var roomy: Vector2 = PartView.size_mm(_part("case", {"forms": ["ATX"], "gpu_max_mm": 400}))
	equal(roomy.x - tight.x, 100.0, "the room for a card in millimeters")


func test_a_part_with_no_specifications_has_a_size() -> void:
	for type: String in PART_TYPES + (["no_such_type"] as Array[String]):
		var real: Vector2 = PartView.size_mm(_part(type, {}))
		check(real.x >= 30.0 and real.y >= 30.0 and real.is_finite(), type)
	check(PartView.size_mm(null).x > 0.0, "no part")


func test_the_scale_sets_the_smallest_size_of_the_control() -> void:
	var view: PartView = PartView.new()
	view.part = _part("gpu", {"length_mm": 250, "fans": 2})
	equal(view.get_minimum_size(), Vector2.ZERO, "with no scale, the picture fits the control")
	view.px_per_mm = 0.5
	var pad: Vector2 = Vector2(PartView.PAD, PartView.PAD) * 2.0
	equal(view.get_minimum_size(), Vector2(125.0, 60.0) + pad, "half scale")
	view.px_per_mm = 0.25
	equal(view.get_minimum_size(), Vector2(62.5, 30.0) + pad, "the scale of the room")
	view.selected = true
	view.refused = true
	view.powered = true
	equal(view.get_minimum_size(), Vector2(62.5, 30.0) + pad, "a state does not change the size")
	view.free()


func test_the_values_stay_in_their_range() -> void:
	var view: PartView = PartView.new()
	view.fan_speed = 3.0
	view.load = -1.0
	view.px_per_mm = -2.0
	equal(view.fan_speed, 1.0, "fan speed")
	equal(view.load, 0.0, "load")
	equal(view.px_per_mm, 0.0, "scale")
	view.free()


func test_a_part_with_no_power_stops_its_work() -> void:
	var view: PartView = PartView.new()
	view.part = _part("gpu", {"length_mm": 250, "fans": 2})
	view.fan_speed = 1.0
	view._process(10.0)
	check(not view.is_processing(), "a fan with no power does not turn")
	view.powered = true
	view._process(10.0)
	check(view.is_processing(), "a fan with power turns")
	view.powered = false
	view._process(10.0)
	check(not view.is_processing(), "the fan stops after the power goes off")
	view.free()


func test_a_paused_clock_stops_the_fans() -> void:
	var view: PartView = _running_card()
	view.clock_speed = 0.0
	var before: float = view.fan_angle()
	view._process(0.1)
	equal(view.fan_angle(), before, "the fans do not turn in a pause")
	view.clock_speed = 1.0
	view._process(0.1)
	check(view.fan_angle() != before, "the fans turn at normal speed")
	view.free()


func test_fast_fans_look_less_clear() -> void:
	var view: PartView = _running_card()
	equal(view.fan_blur(), 0.0, "normal speed")
	view.clock_speed = 3.0
	check(view.fan_blur() > 0.0 and view.fan_blur() < 1.0, "three times the speed")
	view.clock_speed = 100.0
	equal(view.fan_blur(), 1.0, "a time-lapse")
	view.clock_speed = 0.0
	equal(view.fan_blur(), 0.0, "a pause")
	view.free()


func test_the_fans_can_turn_before_the_lights_come_on() -> void:
	var view: PartView = PartView.new()
	view.part = _part("gpu", {"length_mm": 250, "fans": 2})
	view.fan_speed = 1.0
	view.lit = false
	view.powered = true
	view._process(10.0)
	equal(view.light_level(), 0.0, "the lights are off")
	equal(view.fan_spin(), 1.0, "the fans turn")
	view.lit = true
	view._process(10.0)
	equal(view.light_level(), 1.0, "the lights are on")
	view.free()


func test_settle_ends_each_change_at_once() -> void:
	var view: PartView = PartView.new()
	view.part = _part("gpu", {"length_mm": 250, "fans": 2})
	view.fan_speed = 0.7
	view.powered = true
	view.settle()
	equal(view.light_level(), 1.0, "the lights")
	equal(view.fan_spin(), 0.7, "the fans")
	view.free()


func test_the_fans_turn_down_in_the_time_that_the_caller_gives() -> void:
	var view: PartView = _running_card()
	view.spin_seconds = 2.7
	view.powered = false
	view.go_dark()
	equal(view.light_level(), 0.0, "the lights go out at once")
	view._process(1.35)
	near(view.fan_spin(), 0.5, 0.001, "half of the time")
	check(view.is_processing(), "the fans turn down")
	view._process(1.35)
	equal(view.fan_spin(), 0.0, "all of the time")
	view.free()


## A card with power, at full fan speed, with all changes at their end.
func _running_card() -> PartView:
	var view: PartView = PartView.new()
	view.part = _part("gpu", {"length_mm": 250, "fans": 2})
	view.fan_speed = 1.0
	view.powered = true
	view.settle()
	return view


func test_a_case_has_a_place_for_each_part_that_goes_into_it() -> void:
	var case: Part = _part("case", {"forms": ["ATX", "ITX"], "gpu_max_mm": 315})
	var bounds: Rect2 = Rect2(Vector2.ZERO, PartView.size_mm(case))
	var slots: Dictionary[String, Rect2] = PartView.slots_mm(case)
	for name: String in ["motherboard", "psu", "storage"]:
		check(slots.has(name), name)
		if slots.has(name):
			check(bounds.encloses(slots[name]), "%s is in the case" % name)
	equal(
			slots["motherboard"].size, PartView.size_mm(_part("motherboard", {"form": "ATX"})),
			"the largest board fits")
	check(
			not slots["psu"].intersects(slots["storage"]),
			"the power supply and the drive do not overlap")
	check(
			not slots["psu"].intersects(slots["motherboard"]),
			"the power supply and the board do not overlap")


func test_a_motherboard_has_a_place_for_each_part_that_goes_onto_it() -> void:
	var board: Part = _part("motherboard", {"form": "ATX", "pcie_slots": 2, "memory_slots": 4})
	var bounds: Rect2 = Rect2(Vector2.ZERO, PartView.size_mm(board))
	var slots: Dictionary[String, Rect2] = PartView.slots_mm(board)
	for name: String in ["cpu", "cooler", "memory", "gpu_0", "gpu_1"]:
		check(slots.has(name), name)
	check(not slots.has("gpu_2"), "no third slot")
	check(bounds.encloses(slots["cpu"]), "the processor is on the board")
	check(bounds.encloses(slots["memory"]), "the memory is on the board")
	check(
			not slots["cpu"].intersects(slots["memory"]),
			"the processor and the memory do not overlap")
	equal(
			slots["cooler"].get_center(), slots["cpu"].get_center(),
			"the cooler is on the processor")
	# A card is two slots high, so the second card starts below the first card.
	check(
			slots["gpu_1"].position.y - slots["gpu_0"].position.y >= 40.0,
			"two cards do not overlap")
	check(PartView.slots_mm(_part("gpu", {})).is_empty(), "a card has no place for a part")


func _part(type: String, specs: Dictionary) -> Part:
	return Part.from_dict({
		"id": "test_" + type, "type": type, "name": "Test", "maker": "Maker",
		"launch": "2020-01-01", "source": "https://example.com", "price": 100, "watts": 150,
		"specs": specs,
	})
