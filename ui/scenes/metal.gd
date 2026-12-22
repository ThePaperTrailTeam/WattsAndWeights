class_name Metal
extends RefCounted
## The materials of the garage and the rack: steel plates, keys, label tape, and paper.
## All functions draw flat shapes with `Ink`.

const STEEL: Color = Color("2b3138")
const STEEL_LOW: Color = Color("14171b")
const STEEL_HIGH: Color = Color("4b535b")
## A label of an appliance.
const PLATE: Color = Color("ece5d0")
const MASKING: Color = Color("d9c690")
const PEN: Color = Color("1c2c5e")
const KEY: Color = Color("ddd6c2")
const KEY_HIGH: Color = Color("f4efe0")
const KEY_SIDE: Color = Color("8d8773")
const KEY_DOWN: Color = Color("bdb59d")
const TAPE_TEXT: Color = Color("f3efe4")


## A strip of label tape. The spot color is a printed label, with dark letters.
static func label_tape(ink: Ink, rect: Rect2, text: String, size: int, color: Color) -> void:
	var is_print: bool = color == Tone.SPOT
	# The two ends are cut by hand, so they are not square.
	ink.fill(PackedVector2Array([
		rect.position + Vector2(1.0, 0.0), Vector2(rect.end.x, rect.position.y),
		rect.end - Vector2(1.5, 0.0), Vector2(rect.position.x, rect.end.y),
	]), color)
	if not is_print:
		ink.box(Rect2(rect.position + Vector2(1.0, 1.0), Vector2(rect.size.x - 2.0, 1.0)),
				color.lightened(0.18))
	var font: Font = ArtFonts.head()
	var high: float = font.get_ascent(size) - font.get_descent(size)
	ink.text_center(font, Vector2(rect.get_center().x, rect.get_center().y + high / 2.0 - 0.5),
			text, size, Tone.NIGHT_0 if is_print else TAPE_TEXT)


## A key of a machine: a top side, and a side below it. Returns the place of the top side.
static func key(ink: Ink, rect: Rect2, is_down: bool, is_hovered: bool = false) -> Rect2:
	var face: Rect2 = rect
	if is_down:
		face.position.y += 4.0
		ink.box(face, KEY_DOWN)
	else:
		ink.box(Rect2(rect.position + Vector2(0.0, 4.0), rect.size), KEY_SIDE)
		ink.box(rect, KEY_HIGH if is_hovered else KEY)
		ink.box(Rect2(rect.position, Vector2(rect.size.x, 1.0)), KEY_HIGH)
	ink.box(Rect2(rect.position.x, rect.end.y + 4.0, rect.size.x, 2.0), STEEL_LOW)
	return face


static func screw(ink: Ink, at: Vector2, degrees: float) -> void:
	ink.disc(at, 4.5, STEEL_LOW)
	ink.disc(at, 3.5, STEEL_HIGH)
	var arm: Vector2 = Vector2.from_angle(deg_to_rad(degrees)) * 3.2
	ink.line(at - arm, at + arm, STEEL_LOW, 1.4)


## Gives a button the look of a flat key. The main key of a group is yellow.
static func style_key(button: Button, is_main: bool = false) -> void:
	var face: Color = Tone.SPOT if is_main else KEY
	var side: Color = Tone.SPOT_LOW if is_main else KEY_SIDE
	button.add_theme_stylebox_override("normal", _key_box(face, side, 3, 0.0))
	button.add_theme_stylebox_override("hover", _key_box(face.lightened(0.25), side, 3, 0.0))
	button.add_theme_stylebox_override("pressed", _key_box(face.darkened(0.12), side, 0, 3.0))
	button.add_theme_stylebox_override("hover_pressed", _key_box(face.darkened(0.12), side, 0, 3.0))
	button.add_theme_stylebox_override("disabled", _key_box(KEY_DOWN, KEY_SIDE, 0, 0.0))
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Tone.PEN
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2.0)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_override("font", ArtFonts.sans_bold())
	button.add_theme_font_size_override("font_size", 14)
	for name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color", "font_disabled_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color",
			"icon_hover_pressed_color"]:
		button.add_theme_color_override(name, Tone.NIGHT_0)
	button.custom_minimum_size.y = 32.0


## A flat sheet of paper or tape with a dark line around it.
static func sheet(color: Color, margin: float, line: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Tone.NIGHT_0
	box.set_border_width_all(line)
	box.set_content_margin_all(margin)
	box.anti_aliasing = false
	return box


static func _key_box(face: Color, side: Color, low: int, top: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = face
	box.border_color = side
	box.border_width_bottom = low
	box.anti_aliasing = false
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 4.0 + top
	box.content_margin_bottom = 4.0 + 3.0 - top
	return box
