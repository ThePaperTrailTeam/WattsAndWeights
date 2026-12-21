class_name EdgeView
extends Control
## A graphics card or a memory kit in its slot. In a real case, a person sees only the edge
## of these parts, so `PartView`, which shows the flat side, does not fit here.
## `PartView` shows them in the shop, in the inventory, and in the hand.

const PAD: float = PartView.PAD
## The distance between two memory slots, and the size of a stick from above.
const STICK_PITCH: float = 9.5
const STICK: Vector2 = Vector2(6.4, 133.35)
const STICK_TOP: float = 4.3
## The height of one card slot at the back of a case.
const SLOT_MM: float = 20.32

var part: Part
## The memory slots that the kit uses, from the left.
var sticks: Array[int] = []
var px_per_mm: float = 1.0:
	set(value):
		px_per_mm = value
		queue_redraw()
var hovered: bool = false:
	set(value):
		hovered = value
		queue_redraw()
var powered: bool = false:
	set(value):
		powered = value
		set_process(true)
var load: float = 0.0
var fan_speed: float = 0.0

## The level of the lights. It moves to its goal in `_process`.
var _lit: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## The size of the edge of a card.
static func card_mm(card: Part) -> Vector2:
	return Vector2(PartView.size_mm(card).x, maxf(card.num("slots"), 1.0) * SLOT_MM - 3.0)


## The place of one memory stick, from the top left of the memory slots.
static func stick_rect(index: int) -> Rect2:
	return Rect2(Vector2(float(index) * STICK_PITCH, STICK_TOP), STICK)


func _process(delta: float) -> void:
	var goal: float = 1.0 if powered else 0.0
	_lit = move_toward(_lit, goal, delta * 3.0)
	queue_redraw()
	if _lit == goal:
		set_process(false)


func _draw() -> void:
	if part == null:
		return
	var pen: PartPen = PartPen.new(self, Vector2(PAD, PAD), px_per_mm)
	if part.type == "gpu":
		_draw_card(pen)
	else:
		for index: int in sticks:
			_draw_stick(pen, stick_rect(index))


func _draw_card(pen: PartPen) -> void:
	var real: Vector2 = card_mm(part)
	var trim: Color = Palette.trim(part.id)
	var color: Color = Palette.load_color(load)
	pen.box(Rect2(3.0, 1.5, real.x - 6.0, 3.0), 0.6, Palette.BOARD_LINE, Palette.BOARD_HIGH)
	var cover: Rect2 = Rect2(5.0, 4.5, real.x - 5.0, real.y - 4.5)
	pen.box(cover, 3.0, Palette.STEEL_EDGE, Palette.STEEL_DARK)
	pen.box(cover.grow_individual(-1.0, -1.2, -1.0, -1.0), 2.4, Palette.STEEL_HIGH, Palette.STEEL)
	# The fins show at the end of the card, where the warm air comes out.
	var fins: Rect2 = Rect2(real.x * 0.62, 11.0, real.x * 0.38 - 34.0, real.y - 19.0)
	pen.box(fins, 2.0, Palette.PLASTIC)
	pen.columns(fins.grow(-1.5), 3.2, Palette.ALU_LOW, 1.1)
	# The power sockets are on this edge.
	for index: int in PartView._card_plugs(part):
		var socket: Rect2 = Rect2(real.x - 28.0, 9.0 + float(index) * 12.0, 20.0, 9.0)
		pen.box(socket, 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
		if pen.detail:
			pen.dots(socket.grow(-1.6), 4.0, 1.0, Palette.GOLD_LOW)
	for index: int in 2:
		var x: float = 17.0 + float(index) * 6.5
		pen.shape(PackedVector2Array([
			Vector2(x + 4.5, 13.0), Vector2(x + 8.5, 13.0), Vector2(x + 4.0, 25.0), Vector2(x, 25.0),
		]), trim)
	var width: float = real.x * 0.62 - 42.0
	var height: float = minf(6.0, width / float(part.name.length()) / 0.84)
	pen.text(Vector2(36.0 + width / 2.0, 19.0), part.name, height, Palette.ALU_HIGH)
	var bar: Rect2 = Rect2(17.0, real.y - 6.5, real.x * 0.62 - 25.0, 1.8)
	pen.box(bar, 0.9, Palette.mix(Palette.PLASTIC, color, _lit * (0.6 + 0.4 * load)))
	pen.glow(bar.get_center(), 46.0, color, 0.35 * _lit)
	pen.frame(cover, 3.0, Palette.STEEL_EDGE)
	pen.box(Rect2(0.0, 0.0, 3.6, real.y), 0.6, Palette.ALU_HIGH, Palette.ALU_LOW)
	if hovered:
		_outline(pen, Rect2(Vector2.ZERO, real))


func _draw_stick(pen: PartPen, place: Rect2) -> void:
	var trim: Color = Palette.trim(part.id)
	var color: Color = Palette.load_color(load)
	pen.box(place.grow(0.5), 1.2, Palette.STEEL_EDGE, Palette.STEEL_HIGH)
	pen.box(place.grow(-0.5), 1.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	if pen.detail:
		pen.rows(place.grow_individual(-0.8, -6.0, -0.8, -6.0), 8.0, Palette.STEEL_EDGE, 1.4)
	var middle: float = place.get_center().x
	var light: Rect2 = Rect2(middle - 0.9, place.position.y + 8.0, 1.8, place.size.y - 16.0)
	pen.box(light, 0.9, Palette.mix(trim, color, _lit))
	pen.glow(light.get_center(), 34.0, color, 0.4 * _lit)
	if hovered:
		_outline(pen, place)


## The same look as the outline of a `PartView` under the pointer.
func _outline(pen: PartPen, bounds: Rect2) -> void:
	var unit: float = 1.0 / pen.scale
	pen.frame(bounds.grow(4.0 * unit), 5.0 * unit, Palette.fade(Palette.AMBER_HIGH, 0.2), 4.0 * unit)
	pen.frame(bounds.grow(4.0 * unit), 5.0 * unit, Palette.fade(Palette.AMBER_HIGH, 0.9), 1.25 * unit)
