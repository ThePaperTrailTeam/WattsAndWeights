class_name RoomLight
extends Control
## The light of the garage. Put it above the things that it lights.
##
## It draws all lights into a small picture: the lamp, the window, and one spot for each
## machine. Then it multiplies the garage below it by that picture, so a place with no
## light is dark. Above that, it adds the things that shine: the bulb, the dust in the
## light, the small light of the breaker, the screen, and a moth.

## The size of the light picture as a share of the room. Light is soft, so it can be small.
const MAP_SCALE: float = 0.5
const MOTES: int = 34

## The hour of the day, from 0 to 24.
var hour: float = 22.0
## The lamp above the workbench, from 0 for off to 1 for on.
var lamp: float = 1.0
## The heat of the room, from 0 to 1. A hot room has a warm light.
var heat: float = 0.0
## The screen on the workbench, from 0 for off to 1 for on.
var screen: float = 0.0
## The speed of the things that move in the air. 0 stops them.
var motion: float = 1.0
## True while the breaker is on. With false, the small light of the panel is red.
var power: bool = true
## The center of the light of each machine, in pixels of the block.
var spot_places: PackedVector2Array = PackedVector2Array()
## The color of the light of each machine. Its opacity is the level of the light.
var spot_colors: PackedColorArray = PackedColorArray()

var _view: SubViewport
var _shade: Node2D
var _lights: Node2D
var _cover: TextureRect
var _shine: Control
var _time: float = 0.0
var _real_time: float = 0.0
var _moth: Vector2 = RoomPlan.LAMP


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.transparent_bg = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_shade = Node2D.new()
	_shade.draw.connect(_draw_shade)
	_view.add_child(_shade)
	_lights = Node2D.new()
	_lights.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	_lights.draw.connect(_draw_lights)
	_view.add_child(_lights)

	_cover = TextureRect.new()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.texture = _view.get_texture()
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_SCALE
	_cover.material = _blend(CanvasItemMaterial.BLEND_MODE_MUL)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)

	_shine = Control.new()
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	_shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shine.draw.connect(_draw_shine)
	add_child(_shine)
	resized.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	_real_time += delta
	_time += delta * minf(motion, 3.0)
	# The moth goes around the lamp. With the lamp off, it goes to the window.
	var goal: Vector2 = RoomPlan.WINDOW.get_center() + Vector2(
			sin(_time * 1.7) * 30.0, cos(_time * 2.3) * 24.0)
	if lamp > 0.5:
		goal = RoomPlan.LAMP + Vector2(
				cos(_time * 2.3) * 30.0 * (1.0 + 0.3 * sin(_time * 0.7)),
				sin(_time * 3.1) * 13.0 + 4.0)
	_moth = _moth.lerp(goal, clampf(delta * minf(motion, 3.0) * 2.5, 0.0, 1.0))
	_shade.queue_redraw()
	_lights.queue_redraw()
	_shine.queue_redraw()


## The color of the light of the sky that comes through the window.
func sky_light() -> Color:
	return Palette.LIGHT_MOON.lerp(Palette.LIGHT_SUN, RoomPlan.daylight(hour))


## The light that is in each place of the room, with no lamp and no machine.
func shade() -> Color:
	var day: float = RoomPlan.daylight(hour)
	var dark: Color = Palette.SHADE_OFF.lerp(Palette.SHADE_DAY, day)
	var lit: Color = Palette.SHADE_NIGHT.lerp(Palette.SHADE_DAY, day)
	var color: Color = dark.lerp(lit, lamp)
	color.r += 0.1 * heat
	color.g += 0.03 * heat
	return color


func _blend(mode: CanvasItemMaterial.BlendMode) -> CanvasItemMaterial:
	var look: CanvasItemMaterial = CanvasItemMaterial.new()
	look.blend_mode = mode
	return look


func _fit() -> void:
	var wanted: Vector2i = Vector2i((size * MAP_SCALE).ceil()).max(Vector2i(2, 2))
	if _view.size != wanted:
		_view.size = wanted


## A pen that draws into the light picture.
func _map_pen(target: CanvasItem) -> PartPen:
	return PartPen.new(target, RoomPlan.origin(size) * MAP_SCALE, MAP_SCALE)


func _draw_shade() -> void:
	var pen: PartPen = _map_pen(_shade)
	var all: Rect2 = Rect2(-RoomPlan.origin(size), size)
	pen.box(all, 0.0, shade())
	# The ceiling is far from each light.
	var high: float = 190.0 + RoomPlan.origin(size).y
	pen.box(
			Rect2(all.position, Vector2(all.size.x, high)), 0.0,
			Palette.fade(Palette.SHADOW, 0.45), Palette.fade(Palette.SHADOW, 0.0))


func _draw_lights() -> void:
	var pen: PartPen = _map_pen(_lights)
	var day: float = RoomPlan.daylight(hour)
	var bulb: Vector2 = RoomPlan.LAMP
	# The lamp: a wide soft light, a cone to the floor, and a pool on the workbench.
	if lamp > 0.0:
		pen.glow(bulb + Vector2(0.0, 70.0), 440.0, Palette.LIGHT_LAMP, 0.8 * lamp)
		_cone(pen, bulb, 0.6 * lamp, 0.0)
		pen.glow(Vector2(bulb.x, RoomPlan.BENCH_TOP_Y), 190.0, Palette.LIGHT_LAMP, 0.55 * lamp)
		pen.glow_oval(
				Vector2(bulb.x, 612.0), Vector2(330.0, 74.0), Palette.LIGHT_LAMP, 0.55 * lamp)
	# The window: the sky lights the wall around it, and a patch on the floor moves with the sun.
	var sky: Color = sky_light()
	var strength: float = lerpf(0.3, 0.9, day)
	pen.glow(RoomPlan.WINDOW.get_center(), 230.0, sky, strength * 0.8)
	var lean: float = lerpf(-150.0, 330.0, RoomPlan.sky_path(hour))
	var window: Rect2 = RoomPlan.WINDOW
	var top: float = window.get_center().x + lean * 0.25
	var low: float = window.get_center().x + lean + 40.0
	var near: Color = Palette.fade(sky, strength * 0.8)
	var far: Color = Palette.fade(sky, strength * 0.5)
	var none: Color = Palette.fade(sky, 0.0)
	for side: float in [-1.0, 1.0]:
		var patch: PackedVector2Array = PackedVector2Array([
			Vector2(top, RoomPlan.FLOOR_Y), Vector2(top + side * 80.0, RoomPlan.FLOOR_Y),
			Vector2(low + side * 130.0, RoomPlan.BLOCK.y), Vector2(low, RoomPlan.BLOCK.y),
		])
		_lights.draw_polygon(_to_map(pen, patch), PackedColorArray([far, none, none, near]))
	# One light for each machine. It lights the wall behind the machine.
	for index: int in spot_places.size():
		var color: Color = spot_colors[index]
		if color.a > 0.0:
			pen.glow(spot_places[index], 170.0, color, 0.6 * color.a)
			pen.glow(spot_places[index], 80.0, color, 0.55 * color.a)
	if screen > 0.0:
		pen.glow(RoomPlan.SCREEN.get_center(), 110.0, Palette.LIGHT_SCREEN, 0.5 * screen)
	pen.glow(RoomPlan.BREAKER_LIGHT, 60.0, _panel_color(), 0.7 * _panel_level())


## The light of the lamp from the shade to the floor. It is strong in the middle and
## has soft sides.
func _cone(pen: PartPen, bulb: Vector2, top_level: float, low_level: float) -> void:
	var top: Color = Palette.fade(Palette.LIGHT_LAMP, top_level)
	var low: Color = Palette.fade(Palette.LIGHT_LAMP, low_level)
	var none: Color = Palette.fade(Palette.LIGHT_LAMP, 0.0)
	for side: float in [-1.0, 1.0]:
		var points: PackedVector2Array = PackedVector2Array([
			bulb + Vector2(0.0, -4.0), bulb + Vector2(side * 40.0, -4.0),
			Vector2(bulb.x + side * 330.0, RoomPlan.BLOCK.y), Vector2(bulb.x, RoomPlan.BLOCK.y),
		])
		pen.item.draw_polygon(_to_map(pen, points), PackedColorArray([top, none, none, low]))


func _to_map(pen: PartPen, points: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(pen.px(point))
	return out


func _panel_color() -> Color:
	return Palette.GOOD if power else Palette.BAD


## The small light of the breaker panel is steady with power. With no power, it goes on and off.
func _panel_level() -> float:
	if power:
		return 0.6
	return 1.0 if fposmod(_real_time, 1.0) < 0.6 else 0.15


func _draw_shine() -> void:
	var pen: PartPen = PartPen.new(_shine, RoomPlan.origin(size), 1.0)
	var bulb: Vector2 = RoomPlan.LAMP
	if lamp > 0.0:
		_cone(pen, bulb, 0.1 * lamp, 0.0)
		pen.glow(bulb, 150.0, Palette.LIGHT_LAMP, 0.22 * lamp)
		pen.glow(bulb, 46.0, Palette.LIGHT_LAMP, 0.8 * lamp)
		pen.disc(bulb, 6.0, Palette.fade(Palette.SUN, lamp))
		# The dust in the light of the lamp.
		for index: int in MOTES:
			var fall: float = fposmod(
					RoomPlan.chance(index, 1) + _time * (0.012 + 0.02 * RoomPlan.chance(index, 2)),
					1.0)
			var spread: float = (RoomPlan.chance(index, 3) - 0.5) * 2.0
			var drift: float = sin(_time * (0.4 + RoomPlan.chance(index, 4)) + float(index)) * 9.0
			var at: Vector2 = bulb + Vector2(
					spread * (30.0 + 200.0 * fall) + drift, 4.0 + fall * 300.0)
			var level: float = lamp * (1.0 - absf(spread)) * sin(fall * PI) * 0.5
			pen.disc(
					at, 0.8 + RoomPlan.chance(index, 5) * 0.8,
					Palette.fade(Palette.LIGHT_LAMP, level))
	# The window shines a little into the room.
	var day: float = RoomPlan.daylight(hour)
	pen.glow(RoomPlan.WINDOW.get_center(), 120.0, sky_light(), lerpf(0.1, 0.3, day))
	for index: int in spot_places.size():
		var color: Color = spot_colors[index]
		pen.glow(spot_places[index], 95.0, color, 0.3 * color.a)
		# Warm air goes up from a machine that works hard.
		if color.a > 0.75:
			_warm_air(pen, spot_places[index], index, color)
	if screen > 0.0:
		_screen_text(pen)
	pen.disc(RoomPlan.BREAKER_LIGHT, 2.4, Palette.fade(_panel_color(), _panel_level()))
	pen.glow(RoomPlan.BREAKER_LIGHT, 18.0, _panel_color(), 0.9 * _panel_level())
	# The moth.
	var wing: float = 1.3 + 0.7 * absf(sin(_time * 31.0))
	var pale: Color = Palette.fade(Palette.PAPER, 0.75 * maxf(lamp, 0.35))
	pen.disc(_moth + Vector2(-1.2, 0.0), wing, pale)
	pen.disc(_moth + Vector2(1.2, 0.0), wing, pale)


## Soft warm spots that go up and move from side to side, above one machine.
func _warm_air(pen: PartPen, from: Vector2, seed_value: int, color: Color) -> void:
	for puff: int in 3:
		var rise: float = fposmod(_time * 0.22 + RoomPlan.chance(seed_value, puff), 1.0)
		var sway: float = sin(_time * 1.3 + float(seed_value * 3 + puff)) * 7.0
		var at: Vector2 = from + Vector2(float(puff - 1) * 26.0 + sway, -66.0 - rise * 70.0)
		var level: float = 0.2 * sin(rise * PI) * (color.a - 0.75) * 4.0
		pen.glow_oval(at, Vector2(13.0, 20.0), Palette.LIGHT_LAMP, level)


## Lines of text on the screen of the workbench. They move up while a machine works.
func _screen_text(pen: PartPen) -> void:
	var glass: Rect2 = RoomPlan.SCREEN.grow(-4.0)
	pen.glow(glass.get_center(), 60.0, Palette.LIGHT_SCREEN, 0.3 * screen)
	pen.box(glass.grow(4.0), 1.0, Palette.fade(Palette.LIGHT_SCREEN, 0.1 * screen))
	var step: int = floori(_time * 3.0)
	for line: int in 6:
		var wide: float = (0.25 + 0.7 * RoomPlan.chance(step + line, 9)) * glass.size.x
		var y: float = glass.position.y + 3.0 + float(line) * 6.5
		pen.line(
				Vector2(glass.position.x, y), Vector2(glass.position.x + wide, y),
				Palette.fade(Palette.LIGHT_SCREEN, 0.8 * screen), 1.6)
