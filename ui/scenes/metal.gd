class_name Metal
extends RefCounted
## The materials of the garage and the rack: steel plates, keys, label tape, and paper.
## All functions draw flat shapes with `Ink`.

const STEEL: Color = Color("2b3138")
const STEEL_LOW: Color = Color("14171b")
const STEEL_HIGH: Color = Color("4b535b")
const MASKING: Color = Color("d9c690")
const PEN: Color = Color("1c2c5e")
const KEY: Color = Color("ddd6c2")
const KEY_HIGH: Color = Color("f4efe0")
const KEY_SIDE: Color = Color("8d8773")
const KEY_DOWN: Color = Color("bdb59d")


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


## A flat sheet of paper or tape with a dark line around it.
static func sheet(color: Color, margin: float, line: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Tone.NIGHT_0
	box.set_border_width_all(line)
	box.set_content_margin_all(margin)
	box.anti_aliasing = false
	return box
