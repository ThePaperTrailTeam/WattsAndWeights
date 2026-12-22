class_name GarageTone
extends RefCounted
## The flat colors of the garage for one part of the day, inside or outside a shape of light.

const DAY_WALL: Color = Color("5a7388")
const DUSK_TOP: Color = Color("e9b98a")

var wall: Color
var wall_line: Color
var floor: Color
var floor_line: Color
## The side of an object.
var body: Color
## The side of an object that the light falls on.
var top: Color
## A shadow shape.
var shade: Color
## The outline of an object.
var edge: Color = Tone.NIGHT_0
## A detail of an object.
var fine: Color
## A small thing on a dark object, such as a tool on the board.
var tool: Color
var light: Color = Tone.BONE
var spot: Color = Tone.SPOT
## Always false in the garage. The printed page of the workshop draws a shadow as a hatch.
var hatched: bool = false
var shift: Vector2 = Vector2.ZERO


static func _make(colors: Array[Color]) -> GarageTone:
	var tone: GarageTone = GarageTone.new()
	tone.wall = colors[0]
	tone.wall_line = colors[1]
	tone.floor = colors[2]
	tone.floor_line = colors[3]
	tone.body = colors[4]
	tone.top = colors[5]
	tone.shade = colors[6]
	tone.fine = colors[7]
	tone.tool = colors[8]
	return tone


## The room where no light falls, for an hour of the day.
static func base(hour: int) -> GarageTone:
	if GaragePlan.phase(hour) == GaragePlan.Phase.DAY:
		return _make([Tone.NIGHT_2, Tone.NIGHT_1, Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1, Tone.TINT,
				Tone.NIGHT_1, Tone.NIGHT_0, Tone.TINT])
	return _make([Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_0, Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_0,
			Tone.NIGHT_0, Tone.NIGHT_2, Tone.NIGHT_2])


## The room inside a shape of light, for an hour of the day.
static func lit(hour: int) -> GarageTone:
	match GaragePlan.phase(hour):
		GaragePlan.Phase.DAY:
			return _make([DAY_WALL, Tone.NIGHT_2, Tone.NIGHT_2, Tone.NIGHT_1, Tone.NIGHT_2, Tone.BONE,
					Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_2])
		GaragePlan.Phase.DUSK:
			return _make([Tone.NIGHT_2, Tone.NIGHT_1, Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1, DUSK_TOP,
					Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1])
		GaragePlan.Phase.DAWN:
			return _make([Tone.NIGHT_2, Tone.NIGHT_1, Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1, Tone.TINT,
					Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1])
	return _make([Tone.NIGHT_2, Tone.NIGHT_1, Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1, Tone.BONE,
			Tone.NIGHT_1, Tone.NIGHT_0, Tone.NIGHT_1])


## The color of the light of a machine on the wall.
static func halo(hour: int) -> Color:
	return DAY_WALL if GaragePlan.phase(hour) == GaragePlan.Phase.DAY else Tone.NIGHT_2
