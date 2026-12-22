class_name OsTheme
extends RefCounted
## The old controls of Shutters 99 as one theme. `OsDesktop` gives it to all programs, so a
## program uses plain controls and sets no color.
##
## Type variations (set `theme_type_variation` on the control, or use the helpers of `UiKit`):
## - Label: HeadLabel, DimLabel, SmallLabel, NumberLabel, CapsLabel, BadLabel
## - Button: PrimaryButton (the default answer), DangerButton, FlatButton, MenuItem
## - PanelContainer: Well (a low field), Raised, Plain (no surface), Status (the line
##   at the bottom of a window), Picture (the ground of a part)
## - ScrollContainer: PlainScroll (no field)
##
## A list with column heads is a `Tree` with `column_titles_visible`.

const SIZE: int = 14
const SMALL: int = 13
## Black, dark gray, and light steel are all clear on it.
const PICTURE_GROUND: Color = Tone.TINT

static var _made: Dictionary[String, Theme] = {}


## The theme of a scheme. The same scheme always gives the same theme.
static func build(scheme: OsScheme) -> Theme:
	if not _made.has(scheme.id):
		var theme: Theme = Theme.new()
		_fill(theme, scheme)
		_made[scheme.id] = theme
	return _made[scheme.id]


static func _fill(theme: Theme, s: OsScheme) -> void:
	theme.default_font = ArtFonts.sans_medium()
	theme.default_font_size = SIZE
	_labels(theme, s)
	_buttons(theme, s)
	_checks(theme, s)
	_field(theme, s)
	_sliders(theme, s)
	_scroll_bars(theme, s)
	_panels(theme, s)
	_popups(theme, s)
	_tabs(theme, s)
	_lists(theme, s)
	_rich_text(theme, s)


static func _labels(theme: Theme, s: OsScheme) -> void:
	_label(theme, "Label", ArtFonts.sans_medium(), SIZE, s.text)
	theme.set_stylebox("normal", "Label", StyleBoxEmpty.new())
	theme.set_constant("line_spacing", "Label", 1)
	_label(theme, "HeadLabel", ArtFonts.sans_bold(), 16, s.text)
	_label(theme, "DimLabel", ArtFonts.sans_medium(), SIZE, s.quiet())
	_label(theme, "SmallLabel", ArtFonts.sans_medium(), SMALL, s.quiet())
	_label(theme, "NumberLabel", ArtFonts.typed_bold(), SIZE, s.text)
	_label(theme, "CapsLabel", ArtFonts.sans_bold(), SMALL, s.text)
	_label(theme, "BadLabel", ArtFonts.sans_bold(), SIZE, s.bad)


static func _label(theme: Theme, type: String, font: Font, size: int, color: Color) -> void:
	if type != "Label":
		theme.set_type_variation(type, "Label")
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, size)
	theme.set_color("font_color", type, color)


static func _buttons(theme: Theme, s: OsScheme) -> void:
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		_button(theme, type, s, Shutters.Shape.RAISED, ArtFonts.sans_medium())
	for type: String in ["PrimaryButton", "DangerButton", "FlatButton", "MenuItem"]:
		theme.set_type_variation(type, "Button")
	_button(theme, "PrimaryButton", s, Shutters.Shape.STRONG, ArtFonts.sans_bold())
	_button(theme, "DangerButton", s, Shutters.Shape.RAISED, ArtFonts.sans_bold())
	_button(theme, "FlatButton", s, Shutters.Shape.FLAT, ArtFonts.sans_medium())
	# A line of a menu: the selection is a bar of color, with the pointer and the keyboard.
	_button(theme, "MenuItem", s, Shutters.Shape.FLAT, ArtFonts.sans_medium())
	for state: String in ["hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "MenuItem",
				OsBevel.make(Shutters.Shape.FLAT, s, s.select, 10.0, 4.0))
	for name: String in ["hover", "pressed", "hover_pressed"]:
		theme.set_color("font_%s_color" % name, "MenuItem", s.select_text)
	theme.set_icon("arrow", "OptionButton", OsGlyph.make(OsGlyph.Kind.DOWN, s, s.text))
	theme.set_constant("arrow_margin", "OptionButton", 6)
	theme.set_font("font", "LinkButton", ArtFonts.sans_medium())
	theme.set_font_size("font_size", "LinkButton", SIZE)
	theme.set_stylebox("focus", "LinkButton", OsBevel.special(OsBevel.Extra.FOCUS, s, s.text))
	for name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(name, "LinkButton", s.text)


static func _button(theme: Theme, type: String, s: OsScheme, shape: Shutters.Shape,
		font: Font) -> void:
	theme.set_stylebox("normal", type, OsBevel.make(shape, s, s.face, 10.0, 4.0))
	theme.set_stylebox("hover", type, OsBevel.make(shape, s, s.face_high, 10.0, 4.0))
	theme.set_stylebox("disabled", type, OsBevel.make(shape, s, s.face, 10.0, 4.0))
	for state: String in ["pressed", "hover_pressed"]:
		var low: OsBevel = OsBevel.make(Shutters.Shape.SUNKEN, s, s.face_high, 10.0, 4.0)
		# The text goes down with the button.
		low.content_margin_left += 1.0
		low.content_margin_right -= 1.0
		low.content_margin_top += 1.0
		low.content_margin_bottom -= 1.0
		theme.set_stylebox(state, type, low)
	theme.set_stylebox("focus", type, OsBevel.special(OsBevel.Extra.FOCUS, s, s.text))
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, SIZE)
	for name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_focus_color", "icon_hover_pressed_color"]:
		theme.set_color(name, type, s.text)
	theme.set_color("font_disabled_color", type, s.quiet())
	theme.set_color("icon_disabled_color", type, s.quiet())
	theme.set_constant("h_separation", type, 6)


static func _checks(theme: Theme, s: OsScheme) -> void:
	for type: String in ["CheckBox", "PopupMenu"]:
		for end: String in ["", "_disabled"]:
			var color: Color = s.text if end.is_empty() else s.quiet()
			theme.set_icon("checked" + end, type, OsGlyph.make(OsGlyph.Kind.CHECK_ON, s, color))
			theme.set_icon("unchecked" + end, type, OsGlyph.make(OsGlyph.Kind.CHECK_OFF, s, color))
			theme.set_icon("radio_checked" + end, type, OsGlyph.make(OsGlyph.Kind.RADIO_ON, s, color))
			theme.set_icon("radio_unchecked" + end, type,
					OsGlyph.make(OsGlyph.Kind.RADIO_OFF, s, color))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckBox", OsBevel.make(Shutters.Shape.FLAT, s, s.face, 4.0, 3.0))
	theme.set_stylebox("focus", "CheckBox", OsBevel.special(OsBevel.Extra.FOCUS, s, s.text))
	theme.set_font("font", "CheckBox", ArtFonts.sans_medium())
	theme.set_font_size("font_size", "CheckBox", SIZE)
	for name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		theme.set_color(name, "CheckBox", s.text)
	theme.set_color("font_disabled_color", "CheckBox", s.quiet())
	theme.set_constant("h_separation", "CheckBox", 6)


static func _field(theme: Theme, s: OsScheme) -> void:
	theme.set_stylebox("normal", "LineEdit",
			OsBevel.make(Shutters.Shape.SUNKEN, s, s.field, 6.0, 4.0))
	theme.set_stylebox("read_only", "LineEdit",
			OsBevel.make(Shutters.Shape.SUNKEN, s, s.face, 6.0, 4.0))
	theme.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	theme.set_font("font", "LineEdit", ArtFonts.sans_medium())
	theme.set_font_size("font_size", "LineEdit", SIZE)
	theme.set_color("font_color", "LineEdit", s.text)
	theme.set_color("font_uneditable_color", "LineEdit", s.quiet())
	theme.set_color("font_placeholder_color", "LineEdit", s.quiet())
	theme.set_color("font_selected_color", "LineEdit", s.select_text)
	theme.set_color("selection_color", "LineEdit", s.select)
	theme.set_color("caret_color", "LineEdit", s.text)
	theme.set_color("clear_button_color", "LineEdit", s.text)
	theme.set_color("clear_button_color_pressed", "LineEdit", s.text)
	theme.set_icon("clear", "LineEdit", OsGlyph.make(OsGlyph.Kind.CLOSE, s, s.text))

	theme.set_stylebox("background", "ProgressBar",
			OsBevel.make(Shutters.Shape.SUNKEN, s, s.field, 2.0, 2.0))
	theme.set_stylebox("fill", "ProgressBar", OsBevel.special(OsBevel.Extra.BLOCKS, s, s.select))
	theme.set_font("font", "ProgressBar", ArtFonts.sans_bold())
	theme.set_font_size("font_size", "ProgressBar", SMALL)
	theme.set_color("font_color", "ProgressBar", s.text)
	# The outline keeps the number clear on the blocks.
	theme.set_color("font_outline_color", "ProgressBar", s.field)
	theme.set_constant("outline_size", "ProgressBar", 6)


static func _sliders(theme: Theme, s: OsScheme) -> void:
	var groove: OsBevel = OsBevel.make(Shutters.Shape.SUNKEN, s, s.dark, 0.0, 2.0)
	theme.set_stylebox("slider", "HSlider", groove)
	theme.set_stylebox("grabber_area", "HSlider", StyleBoxEmpty.new())
	theme.set_stylebox("grabber_area_highlight", "HSlider", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "HSlider", OsBevel.special(OsBevel.Extra.FOCUS, s, s.text))
	var knob: Vector2 = Vector2(11.0, 20.0)
	theme.set_icon("grabber", "HSlider", OsGlyph.make(OsGlyph.Kind.KNOB, s, s.face, knob))
	theme.set_icon("grabber_highlight", "HSlider",
			OsGlyph.make(OsGlyph.Kind.KNOB, s, s.face_high, knob))
	theme.set_icon("grabber_disabled", "HSlider", OsGlyph.make(OsGlyph.Kind.KNOB, s, s.shadow, knob))
	theme.set_icon("tick", "HSlider", OsGlyph.make(OsGlyph.Kind.TICK, s, s.text, Vector2(1.0, 4.0)))


static func _scroll_bars(theme: Theme, s: OsScheme) -> void:
	for type: String in ["HScrollBar", "VScrollBar"]:
		var is_down: bool = type == "VScrollBar"
		var track: OsBevel = OsBevel.make(Shutters.Shape.FLAT, s, s.face.lerp(s.light, 0.5),
				8.0 if is_down else 0.0, 0.0 if is_down else 8.0)
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("scroll_focus", type, track)
		theme.set_stylebox("grabber", type, OsBevel.make(Shutters.Shape.RAISED, s, s.face, 8.0, 8.0))
		for name: String in ["grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(name, type,
					OsBevel.make(Shutters.Shape.RAISED, s, s.face_high, 8.0, 8.0))
		for way: String in ["decrement", "increment"]:
			var kind: OsGlyph.Kind = OsGlyph.Kind.UP if way == "decrement" else OsGlyph.Kind.DOWN
			if not is_down:
				kind = OsGlyph.Kind.LEFT if way == "decrement" else OsGlyph.Kind.RIGHT
			for end: String in ["", "_highlight", "_pressed"]:
				var arrow: OsGlyph = OsGlyph.make(kind, s, s.text)
				arrow.has_button = true
				arrow.is_down = end == "_pressed"
				theme.set_icon(way + end, type, arrow)
	theme.set_stylebox("panel", "ScrollContainer",
			OsBevel.make(Shutters.Shape.SUNKEN, s, s.field, 2.0, 2.0))
	theme.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_type_variation("PlainScroll", "ScrollContainer")
	theme.set_stylebox("panel", "PlainScroll", StyleBoxEmpty.new())


static func _panels(theme: Theme, s: OsScheme) -> void:
	theme.set_stylebox("panel", "Panel", OsBevel.make(Shutters.Shape.GROOVE, s, s.face))
	theme.set_stylebox("panel", "PanelContainer",
			OsBevel.make(Shutters.Shape.GROOVE, s, s.face, 8.0, 8.0))
	for type: String in ["Well", "Raised", "Plain", "Status", "Picture"]:
		theme.set_type_variation(type, "PanelContainer")
	theme.set_stylebox("panel", "Well", OsBevel.make(Shutters.Shape.SUNKEN, s, s.field, 8.0, 6.0))
	theme.set_stylebox("panel", "Raised", OsBevel.make(Shutters.Shape.RAISED, s, s.face, 4.0, 4.0))
	theme.set_stylebox("panel", "Picture",
			OsBevel.make(Shutters.Shape.SUNKEN, s, PICTURE_GROUND, 4.0, 4.0))
	theme.set_stylebox("panel", "Status", OsBevel.make(Shutters.Shape.GROOVE, s, s.face, 6.0, 2.0))
	theme.set_stylebox("panel", "Plain", StyleBoxEmpty.new())
	theme.set_stylebox("separator", "HSeparator",
			OsBevel.special(OsBevel.Extra.LINE_ACROSS, s, s.shadow))
	theme.set_stylebox("separator", "VSeparator",
			OsBevel.special(OsBevel.Extra.LINE_DOWN, s, s.shadow))
	for type: String in ["HSeparator", "VSeparator"]:
		theme.set_constant("separation", type, 8)


static func _popups(theme: Theme, s: OsScheme) -> void:
	theme.set_stylebox("panel", "PopupMenu", OsBevel.make(Shutters.Shape.RAISED, s, s.face, 3.0, 3.0))
	theme.set_stylebox("panel", "PopupPanel", OsBevel.make(Shutters.Shape.RAISED, s, s.face, 8.0, 8.0))
	theme.set_stylebox("hover", "PopupMenu", OsBevel.make(Shutters.Shape.FLAT, s, s.select))
	for item: String in ["separator", "labeled_separator_left", "labeled_separator_right"]:
		theme.set_stylebox(item, "PopupMenu",
				OsBevel.special(OsBevel.Extra.LINE_ACROSS, s, s.shadow))
	theme.set_icon("submenu", "PopupMenu", OsGlyph.make(OsGlyph.Kind.RIGHT, s, s.text))
	theme.set_font("font", "PopupMenu", ArtFonts.sans_medium())
	theme.set_font_size("font_size", "PopupMenu", SIZE)
	theme.set_color("font_color", "PopupMenu", s.text)
	theme.set_color("font_hover_color", "PopupMenu", s.select_text)
	theme.set_color("font_disabled_color", "PopupMenu", s.quiet())
	theme.set_color("font_accelerator_color", "PopupMenu", s.quiet())
	theme.set_color("font_separator_color", "PopupMenu", s.quiet())
	theme.set_constant("v_separation", "PopupMenu", 5)
	theme.set_constant("item_start_padding", "PopupMenu", 6)
	theme.set_constant("item_end_padding", "PopupMenu", 6)
	theme.set_stylebox("panel", "TooltipPanel",
			OsBevel.make(Shutters.Shape.EDGE, s, s.field, 6.0, 4.0))
	theme.set_font("font", "TooltipLabel", ArtFonts.sans_medium())
	theme.set_font_size("font_size", "TooltipLabel", SMALL)
	theme.set_color("font_color", "TooltipLabel", s.text)
	theme.set_color("font_shadow_color", "TooltipLabel", Color(s.text, 0.0))


## A tab is a button that stays down.
static func _tabs(theme: Theme, s: OsScheme) -> void:
	for type: String in ["TabBar", "TabContainer"]:
		theme.set_stylebox("tab_selected", type,
				OsBevel.make(Shutters.Shape.SUNKEN, s, s.face_high, 10.0, 4.0))
		theme.set_stylebox("tab_hovered", type,
				OsBevel.make(Shutters.Shape.RAISED, s, s.face_high, 10.0, 4.0))
		theme.set_stylebox("tab_unselected", type,
				OsBevel.make(Shutters.Shape.RAISED, s, s.face, 10.0, 4.0))
		theme.set_stylebox("tab_disabled", type,
				OsBevel.make(Shutters.Shape.RAISED, s, s.face, 10.0, 4.0))
		theme.set_stylebox("tab_focus", type, OsBevel.special(OsBevel.Extra.FOCUS, s, s.text))
		theme.set_font("font", type, ArtFonts.sans_medium())
		theme.set_font_size("font_size", type, SIZE)
		theme.set_constant("tab_separation", type, 3)
		for name: String in ["selected", "hovered", "unselected"]:
			theme.set_color("font_%s_color" % name, type, s.text)
		theme.set_color("font_disabled_color", type, s.quiet())
		theme.set_icon("increment", type, OsGlyph.make(OsGlyph.Kind.RIGHT, s, s.text))
		theme.set_icon("increment_highlight", type, OsGlyph.make(OsGlyph.Kind.RIGHT, s, s.text))
		theme.set_icon("decrement", type, OsGlyph.make(OsGlyph.Kind.LEFT, s, s.text))
		theme.set_icon("decrement_highlight", type, OsGlyph.make(OsGlyph.Kind.LEFT, s, s.text))
	theme.set_stylebox("panel", "TabContainer",
			OsBevel.make(Shutters.Shape.GROOVE, s, s.face, 8.0, 8.0))


## A list with column heads, and a list with no heads.
static func _lists(theme: Theme, s: OsScheme) -> void:
	var picked: OsBevel = OsBevel.make(Shutters.Shape.FLAT, s, s.select)
	for type: String in ["Tree", "ItemList"]:
		theme.set_stylebox("panel", type, OsBevel.make(Shutters.Shape.SUNKEN, s, s.field, 2.0, 2.0))
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		for name: String in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
			theme.set_stylebox(name, type, picked)
		theme.set_stylebox("cursor", type, OsBevel.special(OsBevel.Extra.FOCUS, s, s.select_text))
		theme.set_stylebox("cursor_unfocused", type, StyleBoxEmpty.new())
		theme.set_stylebox("hovered", type, OsBevel.make(Shutters.Shape.FLAT, s, _hover(s)))
		theme.set_font("font", type, ArtFonts.sans_medium())
		theme.set_font_size("font_size", type, SIZE)
		theme.set_color("font_color", type, s.text)
		theme.set_color("font_hovered_color", type, s.text)
		theme.set_color("font_selected_color", type, s.select_text)
		theme.set_color("font_hovered_selected_color", type, s.select_text)
		theme.set_color("font_disabled_color", type, s.quiet())
		theme.set_color("guide_color", type, Color(s.shadow, 0.0))
	theme.set_stylebox("hovered_dimmed", "Tree", OsBevel.make(Shutters.Shape.FLAT, s, _hover(s)))
	for state: String in ["normal", "hover", "pressed"]:
		theme.set_stylebox("title_button_" + state, "Tree", OsBevel.make(
				Shutters.Shape.SUNKEN if state == "pressed" else Shutters.Shape.RAISED, s,
				s.face if state == "normal" else s.face_high, 6.0, 3.0))
	theme.set_font("title_button_font", "Tree", ArtFonts.sans_medium())
	theme.set_font_size("title_button_font_size", "Tree", SIZE)
	theme.set_color("title_button_color", "Tree", s.text)
	theme.set_color("font_hovered_dimmed_color", "Tree", s.text)
	theme.set_constant("draw_guides", "Tree", 0)
	theme.set_constant("draw_relationship_lines", "Tree", 0)
	theme.set_constant("v_separation", "Tree", 3)
	theme.set_constant("item_margin", "Tree", 0)
	theme.set_constant("inner_item_margin_left", "Tree", 6)
	theme.set_constant("inner_item_margin_right", "Tree", 6)
	theme.set_icon("arrow", "Tree", OsGlyph.make(OsGlyph.Kind.DOWN, s, s.text))
	theme.set_icon("arrow_collapsed", "Tree", OsGlyph.make(OsGlyph.Kind.RIGHT, s, s.text))
	theme.set_icon("checked", "Tree", OsGlyph.make(OsGlyph.Kind.CHECK_ON, s, s.text))
	theme.set_icon("unchecked", "Tree", OsGlyph.make(OsGlyph.Kind.CHECK_OFF, s, s.text))


## The ground of a row below the pointer: the color of the field with a little of the selection.
static func _hover(s: OsScheme) -> Color:
	return s.field.lerp(s.select, 0.12)


static func _rich_text(theme: Theme, s: OsScheme) -> void:
	theme.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())
	theme.set_font("normal_font", "RichTextLabel", ArtFonts.sans_medium())
	theme.set_font("bold_font", "RichTextLabel", ArtFonts.sans_bold())
	theme.set_font("mono_font", "RichTextLabel", ArtFonts.typed_bold())
	for name: String in ["normal_font_size", "bold_font_size", "mono_font_size"]:
		theme.set_font_size(name, "RichTextLabel", SIZE)
	theme.set_constant("line_separation", "RichTextLabel", 3)
	theme.set_color("default_color", "RichTextLabel", s.text)
	theme.set_color("font_selected_color", "RichTextLabel", s.select_text)
	theme.set_color("selection_color", "RichTextLabel", s.select)
