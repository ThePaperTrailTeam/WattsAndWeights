class_name PaperTheme
extends RefCounted
## The paper style: the colors, the sheet, and the look of each control on it. Text is dark ink,
## a text field is a line to write on, a slider is a ruler with a mark, and a button is a printed
## box. Give the theme to the root of a paper. The helpers of `UiKit` then make controls with
## this look. `PaperSheet` and `PaperButton` are the other parts of the style.

const INK: Color = Tone.NIGHT_0
const FAINT: Color = Color("5b5545")
const SHEET: Color = Color("f1ecdd")
const SHEET_HIGH: Color = Color("fbf8ee")
const LINE: Color = Color("a89f88")
## The light on a paper while the garage has no power. Each text still has enough contrast.
const DARK_ROOM: Color = Color(0.72, 0.73, 0.78)
const MARKER: Color = Color("f7cf4a")
## A reason or a warning, and the frame of the control that has the keyboard.
const BAD: Color = Color("a3281c")
const FOCUS: Color = Color("1d3f8f")

static var _made: Theme
static var _blue: Theme


static func build() -> Theme:
	if _made == null:
		_made = Theme.new()
		_fill(_made)
	return _made


## The same controls on the blueprint of the workshop: cream text and thin cream lines.
static func blueprint() -> Theme:
	if _blue == null:
		_blue = Theme.new()
		_fill(_blue)
		for type: String in ["Label", "DimLabel", "SmallLabel", "NumberLabel", "HeadLabel",
				"CapsLabel"]:
			_blue.set_color("font_color", type, Tone.PAPER)
		var track: StyleBoxFlat = StyleBoxFlat.new()
		track.bg_color = Tone.BLUE_HIGH
		track.content_margin_left = 4.0
		track.content_margin_right = 4.0
		_blue.set_stylebox("scroll", "VScrollBar", track)
		var line: StyleBoxLine = StyleBoxLine.new()
		line.color = Tone.PAPER
		_blue.set_stylebox("separator", "HSeparator", line)
		_blue.set_stylebox("scroll_focus", "VScrollBar", track)
		for name: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grabber: StyleBoxFlat = StyleBoxFlat.new()
			grabber.bg_color = Tone.PAPER_OLD if name == "grabber" else Tone.SPOT
			_blue.set_stylebox(name, "VScrollBar", grabber)
	return _blue


## The sheet itself, with a soft shadow on the thing behind it.
static func sheet(margin: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = SHEET
	box.set_content_margin_all(margin)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	box.shadow_size = 9
	box.shadow_offset = Vector2(3.0, 6.0)
	return box


static func _fill(theme: Theme) -> void:
	theme.default_font = ArtFonts.sans_medium()
	theme.default_font_size = 14
	_label(theme, "Label", ArtFonts.sans_medium(), 14, INK)
	_label(theme, "DimLabel", ArtFonts.typed(), 14, INK)
	_label(theme, "SmallLabel", ArtFonts.sans_medium(), 13, FAINT)
	_label(theme, "NumberLabel", ArtFonts.typed_bold(), 14, INK)
	_label(theme, "HeadLabel", ArtFonts.head_tight(), 26, INK)
	_label(theme, "CapsLabel", ArtFonts.head(), 12, INK)
	_label(theme, "TitleLabel", ArtFonts.hand(), 28, FOCUS)
	_label(theme, "BadLabel", ArtFonts.sans_medium(), 13, BAD)
	_button(theme, "Button", SHEET_HIGH)
	_button(theme, "PrimaryButton", MARKER)
	_button(theme, "DangerButton", MARKER)
	for type: String in ["PrimaryButton", "DangerButton"]:
		theme.set_type_variation(type, "Button")
	theme.set_type_variation("Well", "PanelContainer")
	theme.set_stylebox("panel", "Well", _box(SHEET_HIGH, LINE, 1, 9.0))
	_field(theme)
	_slider(theme)


static func _label(theme: Theme, type: String, font: Font, size: int, color: Color) -> void:
	if type != "Label":
		theme.set_type_variation(type, "Label")
	theme.set_font("font", type, font)
	theme.set_font_size("font_size", type, size)
	theme.set_color("font_color", type, color)


static func _button(theme: Theme, type: String, face: Color) -> void:
	theme.set_stylebox("normal", type, _box(face, INK, 1, 6.0))
	theme.set_stylebox("hover", type, _box(MARKER.lightened(0.45) if face != MARKER else MARKER.darkened(0.12), INK, 1, 6.0))
	theme.set_stylebox("pressed", type, _box(MARKER.darkened(0.12), INK, 1, 6.0))
	theme.set_stylebox("disabled", type, _box(SHEET, LINE, 1, 6.0))
	theme.set_stylebox("focus", type, _focus())
	theme.set_font("font", type, ArtFonts.sans_bold())
	theme.set_font_size("font_size", type, 14)
	for name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(name, type, INK)
	theme.set_color("font_disabled_color", type, FAINT)


## A line to write on.
static func _field(theme: Theme) -> void:
	for state: String in ["normal", "focus", "read_only"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = SHEET_HIGH
		box.border_color = Metal.PEN if state == "focus" else INK
		box.border_width_bottom = 3 if state == "focus" else 2
		box.set_content_margin_all(5.0)
		box.anti_aliasing = false
		theme.set_stylebox(state, "LineEdit", box)
	theme.set_font("font", "LineEdit", ArtFonts.hand())
	theme.set_font_size("font_size", "LineEdit", 19)
	theme.set_color("font_color", "LineEdit", Metal.PEN)
	theme.set_color("font_selected_color", "LineEdit", Metal.PEN)
	theme.set_color("font_placeholder_color", "LineEdit", FAINT)
	theme.set_color("caret_color", "LineEdit", Metal.PEN)
	theme.set_color("selection_color", "LineEdit", Color(Tone.SPOT, 0.6))


## A ruler, and a yellow mark that the player moves.
static func _slider(theme: Theme) -> void:
	var line: StyleBoxFlat = StyleBoxFlat.new()
	line.bg_color = INK
	line.content_margin_top = 1.5
	line.content_margin_bottom = 1.5
	line.anti_aliasing = false
	theme.set_stylebox("slider", "HSlider", line)
	theme.set_stylebox("grabber_area", "HSlider", line)
	theme.set_stylebox("grabber_area_highlight", "HSlider", line)
	theme.set_stylebox("focus", "HSlider", _focus())
	theme.set_icon("grabber", "HSlider", _mark(Tone.SPOT))
	theme.set_icon("grabber_highlight", "HSlider", _mark(Tone.SPOT.lightened(0.3)))
	theme.set_icon("grabber_disabled", "HSlider", _mark(Metal.KEY_DOWN))


static func _box(face: Color, line: Color, wide: int, margin: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = face
	box.border_color = line
	box.set_border_width_all(wide)
	box.set_content_margin_all(margin)
	box.content_margin_left = margin + 4.0
	box.content_margin_right = margin + 4.0
	box.anti_aliasing = false
	return box


static func _focus() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = FOCUS
	box.set_border_width_all(3)
	box.set_expand_margin_all(2.0)
	return box


static func _mark(color: Color) -> Texture2D:
	return DPITexture.create_from_string(
			'<svg xmlns="http://www.w3.org/2000/svg" width="16" height="20" viewBox="0 0 16 20">'
			+ '<path d="M2 1.5h12v11l-6 6-6-6z" fill="#%s" stroke="#%s" stroke-width="2"/></svg>' % [
				color.to_html(false), INK.to_html(false)])
