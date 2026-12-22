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
