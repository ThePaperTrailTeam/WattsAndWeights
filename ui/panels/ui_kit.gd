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


## A list that scrolls down. The content keeps a distance from the scroll bar.
static func scroll(content: Control) -> ScrollContainer:
	var made: ScrollContainer = ScrollContainer.new()
	made.size_flags_vertical = Control.SIZE_EXPAND_FILL
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", Palette.S8)
	margin.add_theme_constant_override("margin_bottom", Palette.S8)
	margin.add_child(content)
	made.add_child(margin)
	return made


## A name on the left side and a number on the right side. The number is the last child.
static func value_row(name: String) -> HBoxContainer:
	var line: HBoxContainer = row()
	line.add_child(label(name, "DimLabel"))
	line.add_child(spring())
	line.add_child(label("", "NumberLabel"))
	return line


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


## The cash of the player, rounded down. The shop compares a price with this value, so each
## screen shows the same one.
static func cash(value: float) -> String:
	return money(floorf(value * 100.0 + 0.0001) / 100.0)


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


## Game hours as days, such as `10.5 days`. Less than two days show as hours.
static func game_time(hours: float) -> String:
	if not is_finite(hours):
		return "never"
	if hours < 48.0:
		return "%d hours" % ceili(hours)
	return "%s days" % count(roundi(hours / 24.0)) if hours >= 2400.0 \
			else "%.1f days" % (hours / 24.0)


## The time that a person waits at 1x for these game hours, such as `1 min 45 s`.
static func real_time(hours: float, speed: float = 1.0) -> String:
	if not is_finite(hours) or speed <= 0.0:
		return "never"
	var seconds: int = roundi(hours / SimClock.HOURS_PER_SECOND / speed)
	if seconds < 60:
		return "%d s" % seconds
	if seconds < 3600:
		return "%d min %d s" % [seconds / 60, seconds % 60]
	return "%d h %d min" % [seconds / 3600, seconds % 3600 / 60]
