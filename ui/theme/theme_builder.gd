class_name ThemeBuilder
extends RefCounted
## The theme of the root window, from `Palette`: the menu of the game, the tooltips, and the
## popups. The computer has `OsTheme`, and a paper has `PaperTheme`. They take what they do not
## have from this theme.
##
## Type variations (set `theme_type_variation` on the control):
## - Label: TitleLabel, DimLabel
## - Button: PrimaryButton, DangerButton
## - PanelContainer: Well

const REGULAR: FontFile = preload("res://ui/theme/fonts/Inter-Regular.ttf")
const SEMIBOLD: FontFile = preload("res://ui/theme/fonts/Inter-SemiBold.ttf")

const BUTTON_STATES: Array[String] = ["normal", "hover", "pressed", "disabled"]
const CHECK_STATES: Array[String] = [
	"normal", "pressed", "disabled", "hover", "hover_pressed",
]


static func build() -> Theme:
	var theme: Theme = Theme.new()
	fill(theme)
	return theme


## The font for text.
static func regular() -> Font:
	return REGULAR


## The font for titles and strong text.
static func semibold() -> Font:
	return SEMIBOLD


## Puts each style into `theme`.
static func fill(theme: Theme) -> void:
	theme.default_font = regular()
	theme.default_font_size = Palette.FONT_BODY
	_labels(theme)
	_buttons(theme)
	_checks(theme)
	_fields(theme)
	_sliders(theme)
	_scroll_bars(theme)
	_panels(theme)
	_popups(theme)
	_containers(theme)


static func _labels(theme: Theme) -> void:
	for type: String in ["Label", "TooltipLabel"]:
		theme.set_font("font", type, regular())
		theme.set_font_size("font_size", type, Palette.FONT_BODY)
		theme.set_color("font_color", type, Palette.TEXT)
		theme.set_color("font_shadow_color", type, Palette.fade(Palette.SHADOW, 0.0))
		theme.set_color("font_outline_color", type, Palette.BG)
	theme.set_stylebox("normal", "Label", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "Label", _ring())
	theme.set_constant("line_spacing", "Label", 3)
	theme.set_font_size("font_size", "TooltipLabel", Palette.FONT_SMALL + 1)

	_label(theme, "TitleLabel", semibold(), Palette.FONT_TITLE, Palette.TEXT)
	_label(theme, "DimLabel", regular(), Palette.FONT_BODY, Palette.TEXT_DIM)


static func _label(theme: Theme, type: String, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(type, "Label")
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, size)
	theme.set_color("font_color", type, color)


static func _buttons(theme: Theme) -> void:
	_button(theme, "Button", {
		"normal": _flat(Palette.PANEL_HIGH, Palette.LINE_HIGH),
		"hover": _flat(Palette.PANEL_TOP, Palette.AMBER_DEEP),
		"pressed": _flat(Palette.AMBER_SHADE, Palette.AMBER),
		"disabled": _flat(Palette.PANEL, Palette.LINE),
	}, Palette.TEXT, Palette.TEXT, Palette.AMBER_HIGH)

	theme.set_type_variation("PrimaryButton", "Button")
	_button(theme, "PrimaryButton", {
		"normal": _flat(Palette.AMBER, Palette.AMBER_HIGH),
		"hover": _flat(Palette.AMBER_HIGH, Palette.TEXT),
		"pressed": _flat(Palette.AMBER_DEEP, Palette.AMBER_LOW),
		"disabled": _flat(Palette.PANEL, Palette.LINE),
	}, Palette.TEXT_DARK, Palette.TEXT_DARK, Palette.TEXT_DARK)

	theme.set_type_variation("DangerButton", "Button")
	_button(theme, "DangerButton", {
		"normal": _flat(Palette.BAD_LOW, Palette.BAD),
		"hover": _flat(Palette.BAD_LOW, Palette.TEXT),
		"pressed": _flat(Palette.BAD_SHADE, Palette.BAD),
		"disabled": _flat(Palette.PANEL, Palette.LINE),
	}, Palette.TEXT, Palette.TEXT, Palette.TEXT)


## `looks` has one style for each name in `BUTTON_STATES`.
static func _button(
		theme: Theme, type: String, looks: Dictionary, text: Color, text_hover: Color,
		text_pressed: Color) -> void:
	for state: String in BUTTON_STATES:
		var box: StyleBoxFlat = looks[state]
		_pad(box, Palette.S12, 7)
		# A button that a person can push stands above the surface. A pushed button does not.
		if (state == "normal" or state == "hover") and box.bg_color.a > 0.0:
			box.shadow_color = Palette.fade(Palette.SHADOW, 0.45)
			box.shadow_size = 3
			box.shadow_offset = Vector2(0.0, 2.0)
		theme.set_stylebox(state, type, box)
	theme.set_stylebox("focus", type, _ring())
	theme.set_font("font", type, semibold())
	theme.set_font_size("font_size", type, Palette.FONT_BODY)
	theme.set_color("font_color", type, text)
	theme.set_color("font_hover_color", type, text_hover)
	theme.set_color("font_focus_color", type, text)
	theme.set_color("font_pressed_color", type, text_pressed)
	theme.set_color("font_hover_pressed_color", type, text_pressed)
	theme.set_color("font_disabled_color", type, Palette.TEXT_OFF)
	theme.set_color("icon_normal_color", type, text)
	theme.set_color("icon_hover_color", type, text_hover)
	theme.set_color("icon_focus_color", type, text)
	theme.set_color("icon_pressed_color", type, text_pressed)
	theme.set_color("icon_hover_pressed_color", type, text_pressed)
	theme.set_color("icon_disabled_color", type, Palette.TEXT_OFF)
	theme.set_constant("h_separation", type, Palette.S8)
	theme.set_constant("outline_size", type, 0)


static func _checks(theme: Theme) -> void:
	var on: Texture2D = _check_mark(Palette.AMBER, Palette.AMBER, Palette.TEXT_DARK, true, false)
	var off: Texture2D = _check_mark(
			Palette.PANEL_LOW, Palette.LINE_HIGH, Palette.TEXT_DARK, false, false)
	var on_disabled: Texture2D = _check_mark(
			Palette.PANEL, Palette.LINE, Palette.TEXT_OFF, true, false)
	var off_disabled: Texture2D = _check_mark(
			Palette.PANEL, Palette.LINE, Palette.TEXT_OFF, false, false)
	var radio_on: Texture2D = _check_mark(
			Palette.PANEL_LOW, Palette.AMBER, Palette.AMBER, true, true)
	var radio_off: Texture2D = _check_mark(
			Palette.PANEL_LOW, Palette.LINE_HIGH, Palette.AMBER, false, true)
	var radio_on_disabled: Texture2D = _check_mark(
			Palette.PANEL, Palette.LINE, Palette.TEXT_OFF, true, true)
	var radio_off_disabled: Texture2D = _check_mark(
			Palette.PANEL, Palette.LINE, Palette.TEXT_OFF, false, true)
	theme.set_icon("checked", "PopupMenu", on)
	theme.set_icon("unchecked", "PopupMenu", off)
	theme.set_icon("checked_disabled", "PopupMenu", on_disabled)
	theme.set_icon("unchecked_disabled", "PopupMenu", off_disabled)
	theme.set_icon("radio_checked", "PopupMenu", radio_on)
	theme.set_icon("radio_unchecked", "PopupMenu", radio_off)
	theme.set_icon("radio_checked_disabled", "PopupMenu", radio_on_disabled)
	theme.set_icon("radio_unchecked_disabled", "PopupMenu", radio_off_disabled)

	for mirrored: bool in [false, true]:
		var end: String = "_mirrored" if mirrored else ""
		theme.set_icon("checked" + end, "CheckButton", _switch(true, false, mirrored))
		theme.set_icon("unchecked" + end, "CheckButton", _switch(false, false, mirrored))
		theme.set_icon("checked_disabled" + end, "CheckButton", _switch(true, true, mirrored))
		theme.set_icon("unchecked_disabled" + end, "CheckButton", _switch(false, true, mirrored))

	for state: String in CHECK_STATES:
		theme.set_stylebox(state, "CheckButton", _pad(StyleBoxEmpty.new(), Palette.S4, Palette.S4))
	theme.set_stylebox("focus", "CheckButton", _ring())
	theme.set_font("font", "CheckButton", regular())
	theme.set_font_size("font_size", "CheckButton", Palette.FONT_BODY)
	theme.set_color("font_color", "CheckButton", Palette.TEXT)
	theme.set_color("font_hover_color", "CheckButton", Palette.AMBER_HIGH)
	theme.set_color("font_pressed_color", "CheckButton", Palette.TEXT)
	theme.set_color("font_hover_pressed_color", "CheckButton", Palette.AMBER_HIGH)
	theme.set_color("font_focus_color", "CheckButton", Palette.TEXT)
	theme.set_color("font_disabled_color", "CheckButton", Palette.TEXT_OFF)
	theme.set_constant("h_separation", "CheckButton", Palette.S8)
	theme.set_constant("check_v_offset", "CheckButton", 0)


static func _fields(theme: Theme) -> void:
	var focus: StyleBoxFlat = _flat(Palette.PANEL_LOW, Palette.AMBER)
	focus.draw_center = false
	theme.set_stylebox("normal", "LineEdit",
			_pad(_flat(Palette.PANEL_LOW, Palette.LINE_HIGH), Palette.S8, 6))
	theme.set_stylebox("focus", "LineEdit", _pad(focus, Palette.S8, 6))
	theme.set_stylebox("read_only", "LineEdit",
			_pad(_flat(Palette.PANEL, Palette.LINE), Palette.S8, 6))
	theme.set_font("font", "LineEdit", regular())
	theme.set_font_size("font_size", "LineEdit", Palette.FONT_BODY)
	theme.set_color("font_color", "LineEdit", Palette.TEXT)
	theme.set_color("font_selected_color", "LineEdit", Palette.TEXT)
	theme.set_color("font_uneditable_color", "LineEdit", Palette.TEXT_OFF)
	theme.set_color("font_placeholder_color", "LineEdit", Palette.TEXT_OFF)
	theme.set_color("caret_color", "LineEdit", Palette.AMBER_HIGH)
	theme.set_color("selection_color", "LineEdit", Palette.fade(Palette.AMBER, 0.35))
	theme.set_color("clear_button_color", "LineEdit", Palette.TEXT_DIM)
	theme.set_color("clear_button_color_pressed", "LineEdit", Palette.AMBER)
	theme.set_constant("caret_width", "LineEdit", 2)
	theme.set_icon(
			"clear", "LineEdit", _glyph("M4.5 4.5 L11.5 11.5 M11.5 4.5 L4.5 11.5", Palette.TEXT))


static func _sliders(theme: Theme) -> void:
	var track: StyleBoxFlat = _flat(Palette.PANEL_LOW, Palette.LINE_HIGH, 3)
	var done: StyleBoxFlat = _flat(Palette.AMBER_DEEP, Palette.AMBER_DEEP, 3)
	var done_high: StyleBoxFlat = _flat(Palette.AMBER, Palette.AMBER, 3)
	_pad(track, 0, 3)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", done)
	theme.set_stylebox("grabber_area_highlight", "HSlider", done_high)
	theme.set_icon("grabber", "HSlider", _knob(Palette.TEXT, Palette.PANEL_LOW))
	theme.set_icon("grabber_highlight", "HSlider", _knob(Palette.AMBER_HIGH, Palette.PANEL_LOW))
	theme.set_icon("grabber_disabled", "HSlider", _knob(Palette.TEXT_OFF, Palette.PANEL_LOW))
	theme.set_icon("tick", "HSlider", _svg(2, 8,
			'<rect x="0" y="0" width="2" height="8" fill="%s"/>' % _hex(Palette.LINE_HIGH)))
	theme.set_constant("center_grabber", "HSlider", 0)
	theme.set_constant("grabber_offset", "HSlider", 0)


static func _scroll_bars(theme: Theme) -> void:
	for type: String in ["HScrollBar", "VScrollBar"]:
		var track: StyleBoxFlat = _flat(
				Palette.fade(Palette.PANEL_LOW, 0.6), Palette.fade(Palette.LINE, 0.0), 4)
		if type == "HScrollBar":
			_pad(track, 0, 4)
		else:
			_pad(track, 4, 0)
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("scroll_focus", type, track)
		theme.set_stylebox("grabber", type,
				_flat(Palette.LINE_HIGH, Palette.fade(Palette.LINE, 0.0), 4))
		theme.set_stylebox("grabber_highlight", type,
				_flat(Palette.TEXT_OFF, Palette.fade(Palette.LINE, 0.0), 4))
		theme.set_stylebox("grabber_pressed", type,
				_flat(Palette.AMBER_DEEP, Palette.fade(Palette.LINE, 0.0), 4))
		for icon: String in [
			"increment", "increment_highlight", "increment_pressed",
			"decrement", "decrement_highlight", "decrement_pressed",
		]:
			theme.set_icon(icon, type, ImageTexture.new())
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "ScrollContainer", _ring())
	theme.set_icon("scroll_hint_vertical", "ScrollContainer", _fade_edge(true))
	theme.set_icon("scroll_hint_horizontal", "ScrollContainer", _fade_edge(false))
	theme.set_color("scroll_hint_vertical_color", "ScrollContainer", Palette.SHADOW)
	theme.set_color("scroll_hint_horizontal_color", "ScrollContainer", Palette.SHADOW)


static func _panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "Panel", _flat(Palette.PANEL, Palette.LINE))
	var panel: StyleBoxFlat = _flat(Palette.PANEL, Palette.LINE, Palette.CORNER_LARGE)
	theme.set_stylebox("panel", "PanelContainer", _pad(panel, Palette.S16, Palette.S16))

	# A sunk surface for a value, a chart, or a picture.
	_surface(theme, "Well", _pad(
			_flat(Palette.PANEL_LOW, Palette.LINE, Palette.CORNER), Palette.S12, Palette.S8))

	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Palette.LINE
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", Palette.S8)


static func _surface(theme: Theme, type: String, box: StyleBox) -> void:
	theme.set_type_variation(type, "PanelContainer")
	theme.set_stylebox("panel", type, box)


static func _popups(theme: Theme) -> void:
	var menu: StyleBoxFlat = _flat(Palette.PANEL_TOP, Palette.LINE_HIGH, Palette.CORNER)
	theme.set_stylebox("panel", "PopupMenu", _pad(menu, Palette.S4, Palette.S4))
	var popup: StyleBoxFlat = _flat(Palette.PANEL_TOP, Palette.LINE_HIGH, Palette.CORNER)
	theme.set_stylebox("panel", "PopupPanel", _pad(popup, Palette.S12, Palette.S12))
	theme.set_stylebox("hover", "PopupMenu",
			_flat(Palette.AMBER_SHADE, Palette.AMBER_LOW, Palette.CORNER_SMALL))
	for item: String in ["separator", "labeled_separator_left", "labeled_separator_right"]:
		var line: StyleBoxLine = StyleBoxLine.new()
		line.color = Palette.LINE_HIGH
		line.grow_begin = -Palette.S4
		line.grow_end = -Palette.S4
		theme.set_stylebox(item, "PopupMenu", line)
	theme.set_icon("submenu", "PopupMenu", _chevron("right", Palette.TEXT_DIM))
	theme.set_icon("submenu_mirrored", "PopupMenu", _chevron("left", Palette.TEXT_DIM))
	theme.set_icon("search", "PopupMenu", _glyph(
			"M10.6 10.6 L13.5 13.5 M11.5 7 A4.5 4.5 0 1 1 2.5 7 A4.5 4.5 0 1 1 11.5 7",
			Palette.TEXT_DIM))
	theme.set_font("font", "PopupMenu", regular())
	theme.set_font("font_separator", "PopupMenu", semibold())
	theme.set_font_size("font_size", "PopupMenu", Palette.FONT_BODY)
	theme.set_font_size("font_separator_size", "PopupMenu", Palette.FONT_SMALL)
	theme.set_color("font_color", "PopupMenu", Palette.TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Palette.AMBER_HIGH)
	theme.set_color("font_disabled_color", "PopupMenu", Palette.TEXT_OFF)
	theme.set_color("font_accelerator_color", "PopupMenu", Palette.TEXT_DIM)
	theme.set_color("font_separator_color", "PopupMenu", Palette.TEXT_DIM)
	theme.set_constant("h_separation", "PopupMenu", Palette.S8)
	theme.set_constant("v_separation", "PopupMenu", Palette.S8)
	theme.set_constant("item_start_padding", "PopupMenu", Palette.S8)
	theme.set_constant("item_end_padding", "PopupMenu", Palette.S8)

	var tip: StyleBoxFlat = _flat(Palette.PANEL_TOP, Palette.AMBER_LOW, Palette.CORNER)
	theme.set_stylebox("panel", "TooltipPanel", _pad(tip, Palette.S8, 6))


## The distance between the children of each container is one spacing step.
static func _containers(theme: Theme) -> void:
	for type: String in ["BoxContainer", "HBoxContainer", "VBoxContainer"]:
		theme.set_constant("separation", type, Palette.S8)
	for type: String in ["GridContainer", "FlowContainer", "HFlowContainer", "VFlowContainer"]:
		theme.set_constant("h_separation", type, Palette.S8)
		theme.set_constant("v_separation", type, Palette.S8)


static func _flat(fill: Color, line: Color, corner: int = Palette.CORNER) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(1)
	box.set_corner_radius_all(corner)
	box.corner_detail = 6
	return box


## Sets the space between the border of a style and its content.
static func _pad(box: StyleBox, across: int, down: int) -> StyleBox:
	box.content_margin_left = across
	box.content_margin_right = across
	box.content_margin_top = down
	box.content_margin_bottom = down
	return box


## The focus ring. It goes around a control and does not cover it.
static func _ring() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat(Palette.AMBER_HIGH, Palette.AMBER_HIGH, Palette.CORNER + 2)
	box.draw_center = false
	box.set_border_width_all(2)
	box.set_expand_margin_all(3)
	return box


## A picture that stays sharp at each screen size.
static func _svg(width: int, height: int, body: String) -> Texture2D:
	var source: String = (
			'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>'
			% [width, height, width, height, body])
	return DPITexture.create_from_string(source)


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)


static func _stroke(path: String, color: Color, width: float) -> String:
	return (
			'<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>'
			% [path, _hex(color), width])


## A small line picture of 16 x 16.
static func _glyph(path: String, color: Color) -> Texture2D:
	return _svg(16, 16, _stroke(path, color, 1.75))


static func _chevron(direction: String, color: Color) -> Texture2D:
	var paths: Dictionary[String, String] = {
		"right": "M6.5 4 L10.5 8 L6.5 12",
		"left": "M9.5 4 L5.5 8 L9.5 12",
	}
	return _glyph(paths[direction], color)


## The box of a check box, or the circle of a radio button.
static func _check_mark(
		fill: Color, line: Color, mark: Color, checked: bool, radio: bool) -> Texture2D:
	var body: String
	if radio:
		body = '<circle cx="9" cy="9" r="7.25" fill="%s" stroke="%s" stroke-width="1.5"/>' % [
			_hex(fill), _hex(line),
		]
		if checked:
			body += '<circle cx="9" cy="9" r="3.5" fill="%s"/>' % _hex(mark)
	else:
		body = (
				'<rect x="1.75" y="1.75" width="14.5" height="14.5" rx="4" fill="%s" stroke="%s" stroke-width="1.5"/>'
				% [_hex(fill), _hex(line)])
		if checked:
			body += _stroke("M5.2 9.3 L8 12 L12.9 6.3", mark, 2.0)
	return _svg(18, 18, body)


## The switch of a check button.
static func _switch(on: bool, disabled: bool, mirrored: bool) -> Texture2D:
	var fill: Color = Palette.AMBER if on else Palette.PANEL_LOW
	var line: Color = Palette.AMBER_HIGH if on else Palette.LINE_HIGH
	var knob: Color = Palette.TEXT_DARK if on else Palette.TEXT_DIM
	if disabled:
		fill = Palette.PANEL
		line = Palette.LINE
		knob = Palette.TEXT_OFF
	var x: int = 26 if on != mirrored else 10
	return _svg(36, 20, (
			'<rect x="1" y="1" width="34" height="18" rx="9" fill="%s" stroke="%s" stroke-width="1.5"/>'
			+ '<circle cx="%d" cy="10" r="5.5" fill="%s"/>'
	) % [_hex(fill), _hex(line), x, _hex(knob)])


## The part of a slider that a person moves.
static func _knob(fill: Color, line: Color) -> Texture2D:
	return _svg(18, 18, '<circle cx="9" cy="9" r="7" fill="%s" stroke="%s" stroke-width="2"/>' % [
		_hex(fill), _hex(line),
	])


## A shadow at the edge of a list that has more content.
static func _fade_edge(vertical: bool) -> Texture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Palette.fade(Palette.SHADOW, 0.6))
	gradient.set_color(1, Palette.fade(Palette.SHADOW, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 16
	texture.height = 16
	texture.fill_to = Vector2(0.0, 1.0) if vertical else Vector2(1.0, 0.0)
	return texture
