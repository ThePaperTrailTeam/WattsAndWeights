class_name OsIcons
extends RefCounted
## The small pictures of the programs and of the items. Each screen draws them with `draw`
## only. A picture is made on a grid of 32 units, with a dark outline and three inks at most.
## Its large shapes are boxes on even units, so they are sharp at 16 and at 32 pixels.

const LINE: Color = Tone.NIGHT_0
const PAPER: Color = Tone.PAPER
const BLUE: Color = Tone.BLUE
const SPOT: Color = Tone.SPOT
const CARD: Color = Color("dcc089")
const CARD_HIGH: Color = Color("ecd9a8")
const CASE: Color = Color("cfc8b2")
const GLASS: Color = Tone.NIGHT_1
const STEEL: Color = Tone.STEEL
const BODY: Color = Tone.GRAPHITE_HIGH
const TEAL: Color = Color("35706f")
const TEAL_LOW: Color = Color("2a5a59")
const GREEN: Color = Color("3f8f5a")
const SKY: Color = Color("4a90c8")
const BRICK: Color = Color("8a4b33")
const HEAT: Color = Color("3b1466")
const POT: Color = Tone.COPPER
const COFFEE: Color = Color("5a3b22")

const IDS: Array[String] = [
	"shop", "inventory", "finances", "models", "chat", "mail", "news", "store", "jobs", "internet", "network", "contracts", "people", "research", "plans", "api", "bank", "rivals", "logbook", "shares", "future", "blueprint", "power", "goals", "display",
	"bin", "shut_down",
	"scheme_slat", "scheme_condiment", "scheme_teal", "scheme_contrast",
	"wall_shutter", "wall_open", "wall_brick", "wall_hill", "wall_gpu",
	"cursor_arrow", "cursor_big", "cursor_screwdriver",
	"saver_none", "saver_slats", "saver_loss",
	"desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor",
	"prog_sell", "prog_power", "prog_news", "joke_memory", "joke_registry", "joke_toolbar",
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch",
]


## Draws on the grid of one picture. In its first pass on a dark scheme, each outer shape
## becomes a little larger and light. This puts a light line around the dark outline.
class Pen:
	var ink: Ink
	var origin: Vector2
	var unit: float
	var is_light: bool = false
	var light: Color
	var more: float = 0.0

	func at(x: float, y: float) -> Vector2:
		return origin + Vector2(x, y) * unit

	func rect(x: float, y: float, w: float, h: float) -> Rect2:
		return Rect2(at(x, y), Vector2(w, h) * unit)

	func points(flat_list: Array) -> PackedVector2Array:
		var made: PackedVector2Array = PackedVector2Array()
		for index: int in range(0, flat_list.size(), 2):
			made.append(at(flat_list[index], flat_list[index + 1]))
		return made

	## A box with the outline.
	func box(x: float, y: float, w: float, h: float, color: Color) -> void:
		if is_light:
			ink.box(rect(x, y, w, h).grow(more), light)
			return
		ink.box(rect(x, y, w, h), OsIcons.LINE)
		ink.box(rect(x + 2.0, y + 2.0, w - 4.0, h - 4.0), color)

	## A dark box at the outside of the picture: a foot, a post, a pin.
	func bar(x: float, y: float, w: float, h: float) -> void:
		ink.box(rect(x, y, w, h).grow(more if is_light else 0.0), light if is_light else OsIcons.LINE)

	## A box inside a shape. It has no outline.
	func flat(x: float, y: float, w: float, h: float, color: Color) -> void:
		if not is_light:
			ink.box(rect(x, y, w, h), color)

	## A shape with the outline.
	func shape(flat_list: Array, color: Color) -> void:
		var made: PackedVector2Array = points(flat_list)
		ink.fill(made, light if is_light else color)
		ink.edge(made, light if is_light else OsIcons.LINE, 2.0 * unit + (more * 2.0 if is_light else 0.0))

	## A shape inside a shape. It has no outline.
	func blob(flat_list: Array, color: Color) -> void:
		if not is_light:
			ink.fill(points(flat_list), color)

	## A line at the outside of the picture: a cable, a handle, a leg.
	func path(flat_list: Array, width: float = 2.0) -> void:
		ink.edge(points(flat_list), light if is_light else OsIcons.LINE,
				width * unit + (more * 2.0 if is_light else 0.0), false)

	## A line inside a shape.
	func mark(flat_list: Array, color: Color, width: float = 2.0) -> void:
		if not is_light:
			ink.edge(points(flat_list), color, width * unit, false)

	func dot(x: float, y: float, radius: float, color: Color) -> void:
		if not is_light:
			ink.disc(at(x, y), radius * unit, color)

	func curve(x: float, y: float, radius: float, from: float, to: float, color: Color,
			width: float) -> void:
		if not is_light:
			ink.arc(at(x, y), radius * unit, from, to, color, width * unit)


## True if a program or an item has its own picture.
static func has(id: String) -> bool:
	return IDS.has(id)


## True if the dark outline does not show on this color.
static func needs_light(ground: Color) -> bool:
	return Tone.contrast(LINE, ground) < 3.0


## Draws the picture with this id in `rect`. An id with no picture shows a plain window.
## Give the scheme of the screen: on a dark scheme, the picture gets a light line around it.
## `ground` is the color behind the picture, if it is not the face of a window.
static func draw(ink: Ink, id: String, rect: Rect2, scheme: OsScheme = null,
		ground: Color = Color.TRANSPARENT) -> void:
	var pen: Pen = Pen.new()
	pen.ink = ink
	pen.origin = rect.position
	pen.unit = minf(rect.size.x, rect.size.y) / 32.0
	if scheme != null and needs_light(scheme.face if ground.a == 0.0 else ground):
		pen.is_light = true
		pen.light = scheme.light
		pen.more = maxf(pen.unit, Shutters.pixel)
		_paint(pen, id)
		pen.is_light = false
		pen.more = 0.0
	_paint(pen, id)


static func _paint(p: Pen, id: String) -> void:
	if id.begins_with("scheme_") and has(id):
		_scheme(p, OsScheme.find(id))
		return
	match id:
		"shop":
			p.box(2.0, 11.0, 24.0, 18.0, CARD)
			p.shape([2.0, 11.0, 7.0, 4.0, 21.0, 4.0, 26.0, 11.0], CARD_HIGH)
			p.box(17.0, 17.0, 13.0, 9.0, SPOT)
		"inventory":
			p.box(3.0, 3.0, 26.0, 26.0, PAPER)
			p.flat(5.0, 15.0, 22.0, 2.0, LINE)
			p.flat(7.0, 8.0, 8.0, 7.0, LINE)
			p.flat(8.0, 9.0, 6.0, 6.0, BLUE)
			p.flat(17.0, 10.0, 8.0, 5.0, LINE)
			p.flat(18.0, 11.0, 6.0, 4.0, SPOT)
			p.flat(8.0, 19.0, 14.0, 8.0, LINE)
			p.flat(9.0, 20.0, 12.0, 7.0, SPOT)
		"finances":
			p.box(5.0, 2.0, 22.0, 28.0, PAPER)
			p.flat(9.0, 6.0, 8.0, 2.0, LINE)
			p.flat(9.0, 18.0, 4.0, 8.0, BLUE)
			p.flat(14.0, 13.0, 4.0, 13.0, BLUE)
			p.flat(19.0, 8.0, 4.0, 18.0, SPOT)
		"models":
			var colors: Array[Color] = [BLUE, PAPER, SPOT]
			for layer: int in 3:
				var y: float = 23.0 - float(layer) * 7.0
				p.shape([2.0, y, 16.0, y - 6.0, 30.0, y, 16.0, y + 6.0], colors[layer])
		"chat":
			p.shape([3.0, 5.0, 29.0, 5.0, 29.0, 21.0, 15.0, 21.0, 8.0, 28.0, 9.0, 21.0, 3.0, 21.0], PAPER)
			for x: float in [9.0, 15.0, 21.0]:
				p.flat(x, 11.0, 3.0, 3.0, BLUE)
		"mail":
			p.box(2.0, 7.0, 28.0, 19.0, PAPER)
			p.mark([4.0, 9.0, 16.0, 18.0, 28.0, 9.0], LINE)
		"news":
			p.box(3.0, 3.0, 26.0, 26.0, PAPER)
			p.flat(6.0, 6.0, 20.0, 5.0, LINE)
			p.flat(17.0, 14.0, 9.0, 9.0, BLUE)
			for y: float in [14.0, 18.0, 22.0]:
				p.flat(6.0, y, 8.0, 2.0, LINE)
		"store":
			p.path([11.0, 11.0, 11.0, 4.0, 21.0, 4.0, 21.0, 11.0])
			p.shape([5.0, 10.0, 27.0, 10.0, 29.0, 29.0, 3.0, 29.0], SPOT)
			p.flat(11.0, 16.0, 10.0, 8.0, LINE)
			p.flat(12.0, 17.0, 8.0, 6.0, PAPER)
		"jobs":
			p.path([11.0, 12.0, 11.0, 6.0, 21.0, 6.0, 21.0, 12.0])
			p.box(2.0, 11.0, 28.0, 17.0, BLUE)
			p.flat(4.0, 17.0, 24.0, 2.0, LINE)
			p.flat(13.0, 15.0, 6.0, 6.0, LINE)
			p.flat(14.0, 16.0, 4.0, 4.0, SPOT)
		"internet":
			var globe: Array = []
			for step: int in 24:
				var angle: float = TAU * float(step) / 24.0
				globe.append_array([16.0 + 13.0 * cos(angle), 16.0 + 13.0 * sin(angle)])
			p.shape(globe, SKY)
			p.mark([4.0, 16.0, 28.0, 16.0], LINE, 1.5)
			p.mark([16.0, 4.0, 16.0, 28.0], LINE, 1.5)
			p.mark([6.5, 9.5, 25.5, 9.5], LINE, 1.5)
			p.mark([6.5, 22.5, 25.5, 22.5], LINE, 1.5)
			p.mark([16.0, 4.0, 11.0, 9.5, 9.5, 16.0, 11.0, 22.5, 16.0, 28.0], LINE, 1.5)
			p.mark([16.0, 4.0, 21.0, 9.5, 22.5, 16.0, 21.0, 22.5, 16.0, 28.0], LINE, 1.5)
		"network":
			p.box(4.0, 2.0, 16.0, 28.0, STEEL)
			for shelf: int in 4:
				var top: float = 5.0 + 6.0 * float(shelf)
				p.flat(6.0, top, 12.0, 4.0, LINE)
				p.flat(7.0, top + 1.0, 2.0, 2.0, SPOT)
			p.mark([20.0, 9.0, 27.0, 9.0, 27.0, 23.0, 20.0, 23.0], SKY, 2.0)
			p.flat(24.0, 13.0, 6.0, 6.0, SKY)
		"contracts":
			p.box(5.0, 2.0, 20.0, 28.0, PAPER)
			for y: float in [8.0, 12.0, 16.0]:
				p.mark([9.0, y, 21.0, y], LINE, 1.5)
			p.mark([8.0, 24.0, 11.0, 21.0, 13.0, 25.0, 17.0, 22.0], BLUE, 2.0)
			p.curve(23.0, 24.0, 4.0, 0.0, TAU, SPOT, 3.0)
		"people":
			p.curve(21.5, 11.0, 2.5, 0.0, TAU, TEAL, 5.0)
			p.shape([15.0, 28.0, 16.0, 20.0, 19.0, 17.0, 25.0, 17.0, 28.0, 20.0, 29.0, 28.0], TEAL)
			p.curve(11.5, 9.0, 3.0, 0.0, TAU, SPOT, 6.0)
			p.shape([3.0, 30.0, 4.0, 20.0, 7.5, 16.0, 15.5, 16.0, 19.0, 20.0, 20.0, 30.0], BLUE)
		"research":
			p.shape([13.0, 3.0, 19.0, 3.0, 19.0, 12.0, 28.0, 27.0, 26.0, 30.0, 6.0, 30.0, 4.0, 27.0, 13.0, 12.0], PAPER)
			p.blob([10.5, 19.0, 21.5, 19.0, 26.0, 27.0, 25.0, 28.0, 7.0, 28.0, 6.0, 27.0], TEAL)
			p.bar(11.0, 2.0, 10.0, 3.0)
			p.dot(13.0, 24.0, 1.8, PAPER)
			p.dot(18.5, 22.0, 1.3, PAPER)
		"plans":
			p.box(3.0, 3.0, 26.0, 26.0, BLUE)
			for top: float in [8.0, 14.0, 20.0]:
				p.mark([8.0, top, 24.0, top, 24.0, top + 4.0, 8.0, top + 4.0, 8.0, top], PAPER, 1.5)
				p.flat(20.0, top + 1.2, 2.0, 1.8, SPOT)
		"api":
			p.mark([16.0, 21.0, 16.0, 26.0, 28.0, 26.0], LINE, 2.5)
			p.bar(10.0, 3.0, 3.0, 8.0)
			p.bar(19.0, 3.0, 3.0, 8.0)
			p.shape([6.0, 10.0, 26.0, 10.0, 26.0, 15.0, 21.0, 21.0, 11.0, 21.0, 6.0, 15.0], SPOT)
		"bank":
			p.shape([2.0, 11.0, 16.0, 2.0, 30.0, 11.0], SPOT)
			p.box(3.0, 11.0, 26.0, 3.0, PAPER)
			for x: float in [6.0, 14.0, 22.0]:
				p.bar(x, 14.0, 4.0, 11.0)
			p.box(2.0, 25.0, 28.0, 5.0, STEEL)
		"rivals":
			p.box(3.0, 20.0, 9.0, 10.0, STEEL)
			p.box(12.0, 14.0, 9.0, 16.0, SPOT)
			p.box(21.0, 23.0, 8.0, 7.0, STEEL)
			p.curve(16.5, 7.5, 3.0, 0.0, TAU, BLUE, 5.0)
			p.mark([14.5, 19.0, 17.0, 17.5, 17.0, 26.0], LINE, 1.8)
		"logbook":
			p.box(5.0, 2.0, 22.0, 28.0, TEAL)
			p.flat(9.0, 6.0, 15.0, 20.0, PAPER)
			p.bar(7.0, 2.0, 2.0, 28.0)
			for top: float in [10.0, 14.0, 18.0]:
				p.mark([11.5, top, 21.5, top], LINE, 1.3)
			p.flat(19.0, 20.0, 5.0, 10.0, SPOT)
		"shares":
			p.curve(15.0, 17.0, 9.5, 0.0, TAU, STEEL, 9.0)
			p.shape([18.0, 14.0, 18.0, 1.5, 24.5, 4.0, 29.0, 8.5, 30.5, 14.0], SPOT)
			p.mark([15.0, 17.0, 15.0, 4.0], LINE, 1.6)
			p.mark([15.0, 17.0, 28.0, 17.0], LINE, 1.6)
		"future":
			# A glass ball on a foot, with a star in it.
			p.shape([7.0, 30.0, 10.0, 23.0, 22.0, 23.0, 25.0, 30.0], POT)
			p.shape([28.0, 13.5, 27.1, 18.1, 24.5, 22.0, 20.6, 24.6, 16.0, 25.5, 11.4, 24.6, 7.5, 22.0, 4.9, 18.1, 4.0, 13.5, 4.9, 8.9, 7.5, 5.0, 11.4, 2.4, 16.0, 1.5, 20.6, 2.4, 24.5, 5.0, 27.1, 8.9], SKY)
			p.blob([16.0, 5.5, 18.0, 11.5, 24.0, 13.5, 18.0, 15.5, 16.0, 21.5, 14.0, 15.5, 8.0, 13.5, 14.0, 11.5], PAPER)
		"blueprint":
			p.box(2.0, 4.0, 28.0, 24.0, BLUE)
			p.mark([10.0, 11.0, 10.0, 17.0, 22.0, 17.0, 22.0, 21.0], PAPER, 1.5)
			p.mark([16.0, 17.0, 16.0, 21.0], PAPER, 1.5)
			p.flat(7.0, 8.0, 6.0, 4.0, SPOT)
			p.flat(14.0, 21.0, 4.0, 4.0, PAPER)
			p.flat(20.0, 21.0, 4.0, 4.0, PAPER)
		"power":
			p.box(4.0, 2.0, 24.0, 28.0, STEEL)
			p.flat(8.0, 6.0, 16.0, 8.0, PAPER)
			p.mark([16.0, 13.0, 21.0, 8.0], LINE, 2.0)
			p.blob([18.0, 15.0, 10.0, 23.0, 15.0, 23.0, 13.0, 29.0, 22.0, 20.5, 17.0, 20.5], SPOT)
		"goals":
			p.shape([9.0, 4.0, 28.0, 4.0, 23.0, 10.0, 28.0, 16.0, 9.0, 16.0], SPOT)
			p.bar(7.0, 2.0, 3.0, 26.0)
			p.box(2.0, 26.0, 14.0, 5.0, STEEL)
		"display":
			_monitor(p, BLUE)
			p.flat(16.0, 6.0, 11.0, 15.0, SPOT)
		"bin":
			p.shape([6.0, 10.0, 26.0, 10.0, 24.0, 30.0, 8.0, 30.0], STEEL)
			p.box(13.0, 2.0, 6.0, 6.0, STEEL)
			p.box(4.0, 6.0, 24.0, 5.0, STEEL)
			for x: float in [12.0, 16.0, 20.0]:
				p.mark([x, 14.0, x, 27.0], LINE, 1.5)
		"shut_down":
			p.box(3.0, 4.0, 26.0, 19.0, Tone.NIGHT_2)
			p.bar(12.0, 23.0, 8.0, 4.0)
			p.bar(8.0, 27.0, 16.0, 2.0)
			p.curve(16.0, 13.5, 5.0, -PI * 0.25, PI * 1.25, SPOT, 2.2)
			p.mark([16.0, 7.0, 16.0, 13.0], SPOT, 2.2)
		"wall_shutter":
			_photo(p, TEAL)
			for y: float in [11.0, 16.0, 21.0]:
				p.flat(5.0, y, 22.0, 2.0, TEAL_LOW)
		"wall_open":
			_photo(p, TEAL)
			p.flat(12.0, 10.0, 8.0, 12.0, PAPER)
			p.flat(8.0, 10.0, 3.0, 12.0, SPOT)
			p.flat(21.0, 10.0, 3.0, 12.0, SPOT)
		"wall_brick":
			_photo(p, BRICK)
			for row: int in 3:
				var y: float = 8.0 + float(row) * 6.0
				if row > 0:
					p.flat(5.0, y - 2.0, 22.0, 2.0, PAPER)
				var x: float = 11.0 if row % 2 == 0 else 17.0
				while x < 27.0:
					p.flat(x, y, 2.0, 4.0, PAPER)
					x += 12.0
		"wall_hill":
			_photo(p, SKY)
			p.blob([5.0, 24.0, 5.0, 22.0, 10.0, 18.0, 16.0, 16.0, 22.0, 18.0, 27.0, 22.0, 27.0, 24.0], GREEN)
			p.mark([16.0, 16.0, 16.0, 9.0], LINE, 1.5)
			p.flat(14.0, 10.0, 4.0, 1.0, LINE)
		"wall_gpu":
			_photo(p, HEAT)
			p.flat(8.0, 13.0, 16.0, 7.0, SPOT)
			p.flat(13.0, 15.0, 6.0, 3.0, PAPER)
		"cursor_arrow":
			p.shape([9.0, 5.0, 9.0, 24.0, 14.0, 20.0, 17.0, 27.0, 20.0, 26.0, 17.0, 19.0, 23.0, 19.0], PAPER)
		"cursor_big":
			p.shape([4.0, 2.0, 4.0, 28.0, 11.0, 22.0, 15.0, 30.0, 20.0, 28.0, 16.0, 20.0, 26.0, 20.0], PAPER)
		"cursor_screwdriver":
			p.shape([5.0, 2.0, 2.0, 5.0, 16.0, 19.0, 19.0, 16.0], STEEL)
			p.shape([20.0, 14.0, 30.0, 24.0, 24.0, 30.0, 14.0, 20.0], SPOT)
			p.mark([19.0, 21.0, 25.0, 27.0], LINE, 1.5)
			p.mark([21.0, 19.0, 27.0, 25.0], LINE, 1.5)
		"saver_none":
			_monitor(p, GLASS)
			p.mark([11.0, 10.0, 17.0, 10.0, 11.0, 17.0, 17.0, 17.0], PAPER, 1.5)
			p.mark([20.0, 8.0, 24.0, 8.0, 20.0, 12.0, 24.0, 12.0], PAPER, 1.2)
		"saver_slats":
			_monitor(p, GLASS)
			p.blob([7.0, 8.0, 17.0, 10.0, 17.0, 12.0, 7.0, 10.0], SPOT)
			p.blob([14.0, 14.0, 25.0, 12.0, 25.0, 14.0, 14.0, 16.0], SPOT)
			p.blob([8.0, 17.0, 19.0, 18.0, 19.0, 20.0, 8.0, 19.0], SPOT)
		"saver_loss":
			_monitor(p, GLASS)
			p.mark([7.0, 8.0, 9.0, 13.0, 12.0, 15.0, 16.0, 17.0, 20.0, 18.0, 25.0, 19.0], SPOT)
		"desk_plant":
			p.shape([16.0, 21.0, 5.0, 9.0, 12.0, 11.0], GREEN)
			p.shape([17.0, 21.0, 26.0, 7.0, 23.0, 15.0], GREEN)
			p.shape([16.0, 21.0, 15.0, 3.0, 20.0, 10.0], GREEN)
			p.shape([10.0, 20.0, 22.0, 20.0, 20.0, 30.0, 12.0, 30.0], POT)
		"desk_keyboard":
			p.box(2.0, 12.0, 28.0, 15.0, BODY)
			for row: int in 2:
				for key: int in 5:
					p.flat(5.0 + float(key) * 4.0, 15.0 + float(row) * 5.0, 3.0, 3.0, PAPER)
			p.flat(25.0, 15.0, 3.0, 8.0, SPOT)
			p.mark([21.0, 9.0, 23.0, 4.0], SPOT, 1.5)
			p.mark([26.0, 9.0, 29.0, 5.0], SPOT, 1.5)
		"desk_coffee":
			p.bar(26.0, 17.0, 3.0, 6.0)
			p.box(15.0, 13.0, 12.0, 13.0, PAPER)
			p.flat(17.0, 19.0, 8.0, 5.0, COFFEE)
			p.box(3.0, 2.0, 11.0, 28.0, BLUE)
			p.box(3.0, 2.0, 26.0, 9.0, BLUE)
			p.box(3.0, 24.0, 26.0, 6.0, BLUE)
			p.flat(5.0, 9.0, 7.0, 17.0, BLUE)
			p.flat(20.0, 11.0, 2.0, 2.0, LINE)
		"desk_chair":
			p.path([6.0, 29.0, 16.0, 25.0, 26.0, 29.0])
			p.bar(15.0, 21.0, 2.0, 5.0)
			p.bar(5.0, 28.0, 3.0, 3.0)
			p.bar(24.0, 28.0, 3.0, 3.0)
			p.bar(4.0, 12.0, 2.0, 7.0)
			p.bar(26.0, 12.0, 2.0, 7.0)
			p.box(10.0, 2.0, 12.0, 14.0, BLUE)
			p.box(4.0, 17.0, 24.0, 6.0, BLUE)
		"desk_monitor":
			p.box(1.0, 3.0, 22.0, 16.0, CASE)
			p.flat(3.0, 5.0, 18.0, 12.0, BLUE)
			p.bar(9.0, 19.0, 6.0, 2.0)
			p.bar(6.0, 21.0, 12.0, 2.0)
			p.box(15.0, 13.0, 16.0, 13.0, CASE)
			p.flat(17.0, 15.0, 12.0, 9.0, SPOT)
			p.bar(21.0, 26.0, 4.0, 2.0)
			p.bar(18.0, 28.0, 10.0, 2.0)
		"prog_sell":
			p.shape([3.0, 16.0, 11.0, 6.0, 29.0, 6.0, 29.0, 26.0, 11.0, 26.0], SPOT)
			p.dot(9.0, 16.0, 1.6, LINE)
			p.mark([24.0, 11.0, 17.0, 11.0, 17.0, 16.0, 24.0, 16.0, 24.0, 21.0, 17.0, 21.0], LINE)
			p.mark([20.5, 8.0, 20.5, 24.0], LINE, 1.5)
		"prog_power":
			p.bar(11.0, 2.0, 3.0, 8.0)
			p.bar(18.0, 2.0, 3.0, 8.0)
			p.path([16.0, 24.0, 16.0, 30.0])
			p.box(7.0, 8.0, 18.0, 13.0, SPOT)
			p.box(12.0, 19.0, 8.0, 6.0, SPOT)
			p.blob([17.0, 10.0, 12.0, 15.0, 16.0, 15.0, 14.0, 19.0, 20.0, 13.0, 16.0, 13.0], LINE)
		"prog_news":
			p.shape([7.0, 25.0, 15.0, 3.0, 22.0, 6.0, 18.0, 9.0, 25.0, 25.0], BLUE)
			p.box(2.0, 24.0, 28.0, 6.0, BLUE)
			p.blob([9.0, 19.0, 22.5, 19.0, 23.5, 22.0, 8.0, 22.0], SPOT)
			p.blob([16.0, 10.0, 18.0, 13.0, 16.0, 16.0, 14.0, 13.0], SPOT)
		"joke_memory":
			p.shape([13.0, 2.0, 19.0, 2.0, 19.0, 8.0, 23.0, 8.0, 16.0, 15.0, 9.0, 8.0, 13.0, 8.0], SPOT)
			p.box(2.0, 17.0, 28.0, 11.0, GREEN)
			for chip: int in 3:
				p.flat(5.0 + float(chip) * 8.0, 20.0, 6.0, 3.0, LINE)
			p.flat(4.0, 24.0, 24.0, 2.0, SPOT)
		"joke_registry":
			p.bar(22.0, 5.0, 4.0, 2.0)
			p.box(10.0, 3.0, 12.0, 7.0, BLUE)
			p.box(12.0, 8.0, 6.0, 7.0, PAPER)
			p.box(8.0, 13.0, 14.0, 17.0, BLUE)
			p.flat(11.0, 18.0, 8.0, 7.0, PAPER)
			p.blob([26.0, 10.0, 27.0, 13.0, 30.0, 14.0, 27.0, 15.0, 26.0, 18.0, 25.0, 15.0, 22.0, 14.0, 25.0, 13.0], SPOT)
		"joke_toolbar":
			p.box(2.0, 3.0, 28.0, 26.0, PAPER)
			var bars: Array[Color] = [BLUE, SPOT, BLUE]
			for row: int in 3:
				var y: float = 5.0 + float(row) * 6.0
				p.flat(4.0, y, 24.0, 5.0, bars[row])
				for key: int in 3 + row:
					p.flat(6.0 + float(key) * 4.0, y + 1.0, 2.0, 3.0, LINE if row == 1 else PAPER)
		"garage_fan":
			p.bar(6.0, 28.0, 4.0, 2.0)
			p.bar(22.0, 28.0, 4.0, 2.0)
			p.box(3.0, 2.0, 26.0, 26.0, CASE)
			_fan(p, 16.0, 15.0, 10.0, BLUE)
		"garage_vent":
			p.box(3.0, 2.0, 26.0, 28.0, PAPER)
			p.flat(6.0, 5.0, 20.0, 7.0, SKY)
			p.flat(15.0, 5.0, 2.0, 7.0, PAPER)
			p.flat(5.0, 13.0, 22.0, 2.0, LINE)
			_fan(p, 16.0, 21.5, 6.0, SPOT)
		"garage_rackfans":
			p.box(2.0, 8.0, 28.0, 14.0, STEEL)
			p.bar(4.0, 22.0, 2.0, 5.0)
			p.bar(26.0, 22.0, 2.0, 5.0)
			for x: float in [9.0, 23.0]:
				_fan(p, x, 15.0, 5.5, SPOT)
		"garage_ac":
			p.path([22.0, 8.0, 28.0, 8.0, 28.0, 2.0], 4.0)
			p.box(5.0, 4.0, 18.0, 26.0, PAPER)
			for y: float in [8.0, 11.0, 14.0]:
				p.flat(8.0, y, 12.0, 2.0, BLUE)
			p.flat(8.0, 20.0, 4.0, 3.0, SPOT)
		"garage_circuit":
			p.bar(14.0, 1.0, 4.0, 4.0)
			p.box(5.0, 4.0, 22.0, 26.0, STEEL)
			for x: float in [9.0, 17.0]:
				p.flat(x, 9.0, 6.0, 15.0, LINE)
				p.flat(x + 1.0, 10.0, 4.0, 6.0, SPOT)
		"garage_switch":
			p.path([8.0, 20.0, 8.0, 29.0])
			p.path([16.0, 20.0, 16.0, 29.0])
			p.path([24.0, 20.0, 24.0, 29.0])
			p.box(2.0, 8.0, 28.0, 14.0, STEEL)
			for port: int in 4:
				p.flat(5.0 + float(port) * 6.0, 14.0, 4.0, 5.0, LINE)
				p.flat(6.0 + float(port) * 6.0, 11.0, 2.0, 2.0, SPOT)
		_:
			p.box(3.0, 5.0, 26.0, 22.0, PAPER)
			p.flat(5.0, 7.0, 22.0, 5.0, BLUE)


## A small window in the colors of one scheme.
static func _scheme(p: Pen, scheme: OsScheme) -> void:
	p.box(3.0, 5.0, 26.0, 23.0, scheme.face)
	p.flat(5.0, 7.0, 22.0, 5.0, scheme.title)
	p.flat(7.0, 14.0, 12.0, 11.0, scheme.dark)
	p.flat(8.0, 15.0, 10.0, 9.0, scheme.field)
	p.flat(21.0, 19.0, 6.0, 6.0, scheme.dark)
	p.flat(22.0, 20.0, 4.0, 4.0, scheme.light)


## A monitor with a screen of one color. The saver and the display draw on the screen.
static func _monitor(p: Pen, screen: Color) -> void:
	p.box(2.0, 3.0, 28.0, 21.0, CASE)
	p.flat(5.0, 6.0, 22.0, 15.0, screen)
	p.bar(13.0, 24.0, 6.0, 3.0)
	p.bar(8.0, 27.0, 16.0, 3.0)


## A round fan with four blades in a dark hole.
static func _fan(p: Pen, x: float, y: float, radius: float, color: Color) -> void:
	p.dot(x, y, radius, LINE)
	for turn: int in 4:
		var way: Vector2 = Vector2.from_angle(float(turn) * PI / 2.0 + 0.5) * radius * 0.85
		var side: Vector2 = way.rotated(0.8)
		p.blob([x, y, x + way.x, y + way.y, x + side.x, y + side.y], color)


## A photo with a light border. A wallpaper draws on its picture.
static func _photo(p: Pen, ground: Color) -> void:
	p.box(2.0, 5.0, 28.0, 22.0, PAPER)
	p.flat(5.0, 8.0, 22.0, 16.0, ground)
