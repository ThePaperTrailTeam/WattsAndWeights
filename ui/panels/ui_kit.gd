class_name UiKit
extends RefCounted
## Small helpers that each screen uses: controls with a style of the theme, and numbers as text.


## `variation` is a type of `ThemeBuilder`. A tooltip makes the label react to the pointer.
static func label(text: String, variation: String = "", tooltip: String = "") -> Label:
	var made: Label = Label.new()
	made.text = text
	made.theme_type_variation = variation
	made.uppercase = variation == "CapsLabel"
	if not tooltip.is_empty():
		tip(made, tooltip)
	return made


## A text of more than one line. It needs a width from its parent.
static func paragraph(text: String, variation: String = "") -> Label:
	var made: Label = label(text, variation)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func button(text: String, icon: String = "", variation: String = "") -> Button:
	var made: Button = Button.new()
	made.text = text
	made.theme_type_variation = variation
	made.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	made.custom_minimum_size.y = Palette.CLICK_SIZE
	if not icon.is_empty():
		made.icon = Icon.texture(icon, 18)
	return made


static func icon(kind: String, side: int, color: Color) -> Icon:
	var made: Icon = Icon.new()
	made.kind = kind
	made.side = side
	made.color = color
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return made


static func panel(variation: String = "") -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	made.theme_type_variation = variation
	return made


static func row(separation: int = Palette.S8) -> HBoxContainer:
	var made: HBoxContainer = HBoxContainer.new()
	made.add_theme_constant_override("separation", separation)
	return made


static func column(separation: int = Palette.S8) -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.add_theme_constant_override("separation", separation)
	return made


## An empty control that takes the free space of a row or a column.
static func spring() -> Control:
	var made: Control = Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_vertical = Control.SIZE_EXPAND_FILL
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func tip(control: Control, text: String) -> void:
	control.tooltip_text = text
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS


## Changes the color of a label only if it is a new color, because each change draws again.
static func tint(target: Label, color: Color) -> void:
	if target.get_theme_color("font_color") != color:
		target.add_theme_color_override("font_color", color)


static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# ---------------------------------------------------------------- numbers as text

## Dollars and cents, such as `$1,234.50` or `-$12.00`.
static func money(value: float) -> String:
	var cents: int = roundi(absf(value) * 100.0)
	var sign: String = "-" if value < 0.0 and cents > 0 else ""
	return "%s$%s.%02d" % [sign, count(cents / 100), cents % 100]


## A change of money. It always has a sign, and small values have more digits.
static func rate(value: float) -> String:
	var size: float = absf(value)
	if size < 0.0005:
		return "$0.00"
	var sign: String = "+" if value > 0.0 else "-"
	if size < 1.0:
		return "%s$%.3f" % [sign, size]
	if size < 1000.0:
		return "%s$%.2f" % [sign, size]
	return "%s$%s" % [sign, count(roundi(size))]


## A whole number with a comma after each three digits, such as `3,680`.
static func count(value: int) -> String:
	var digits: String = str(absi(value))
	var text: String = ""
	while digits.length() > 3:
		text = "," + digits.right(3) + text
		digits = digits.left(-3)
	return ("-" if value < 0 else "") + digits + text


## A number with no zeros at its end, such as `4.37` or `6`.
static func number(value: float, decimals: int = 2) -> String:
	var text: String = String.num(value, decimals)
	return text.trim_suffix(".0")
