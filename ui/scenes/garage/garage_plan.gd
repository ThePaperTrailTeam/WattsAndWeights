class_name GaragePlan
extends RefCounted
## The places of all things in the garage. All functions are static.
##
## The garage is a block of 1280 x 664 pixels at 1280 x 720, below the top bar.
## A wider window shows more wall on the two sides of the block. A higher window shows
## more wall above it. All places are in pixels from the top left of the block.

const BLOCK: Vector2 = Vector2(1280.0, 664.0)
## The line where the wall meets the floor.
const FLOOR_Y: float = 554.0
## The base of the wall, above the floor.
const BASE_Y: float = 530.0

const WINDOW: Rect2 = Rect2(70.0, 104.0, 120.0, 140.0)
const PEGBOARD: Rect2 = Rect2(206.0, 150.0, 120.0, 112.0)
## The bulb of the lamp above the workbench.
const LAMP: Vector2 = Vector2(196.0, 332.0)
## The workbench with all things on it and below it.
const BENCH: Rect2 = Rect2(56.0, 380.0, 280.0, 174.0)
const BENCH_TOP_Y: float = 446.0
const SCREEN: Rect2 = Rect2(240.0, 390.0, 72.0, 46.0)
const BREAKER: Rect2 = Rect2(14.0, 296.0, 44.0, 72.0)
## The small light of the breaker panel.
const BREAKER_LIGHT: Vector2 = Vector2(48.0, 306.0)
const CLOCK: Vector2 = Vector2(600.0, 148.0)
const CLOCK_RADIUS: float = 26.0
const RACK: Rect2 = Rect2(352.0, 206.0, 496.0, 348.0)
## The top side of each shelf that holds machines.
const SHELVES: Array[float] = [346.0, 518.0]
const SHELF_THICK: float = 10.0
const POST: float = 10.0
const COLUMNS: int = 4
## The room for one machine on a shelf.
const CELL: Vector2 = Vector2(119.0, 126.0)
const TAG: Vector2 = Vector2(111.0, 36.0)
const DOOR: Rect2 = Rect2(910.0, 148.0, 320.0, 406.0)
## The things that open a place. No two of them overlap.
const COMPUTER: Rect2 = Rect2(70.0, 360.0, 270.0, 194.0)
const WORKSHOP: Rect2 = Rect2(912.0, 366.0, 302.0, 190.0)
const BREAKER_SPOT: Rect2 = Rect2(8.0, 290.0, 56.0, 84.0)
## The hours at which the light changes when the game runs fast: night, dawn, morning,
## afternoon, dusk.
const KEY_HOURS: Array[int] = [1, 6, 10, 14, 18]
const SKY_DAWN: Color = Color("8ea3b0")
const SKY_DAY: Color = Color("b9c7cf")
const SKY_DUSK: Color = Color("d98a55")

enum Phase { NIGHT, DAWN, DAY, DUSK }


## The part of the day at an hour.
static func phase(hour: int) -> Phase:
	var time: int = posmod(hour, 24)
	if time >= 5 and time < 8:
		return Phase.DAWN
	if time >= 8 and time < 17:
		return Phase.DAY
	if time >= 17 and time < 21:
		return Phase.DUSK
	return Phase.NIGHT


## The index in `KEY_HOURS` of the step of light that an hour belongs to.
static func key_index(hour: int) -> int:
	var time: int = posmod(hour, 24)
	if time >= 5 and time < 8:
		return 1
	if time >= 8 and time < 12:
		return 2
	if time >= 12 and time < 17:
		return 3
	if time >= 17 and time < 21:
		return 4
	return 0


static func tone_name(hour: int) -> String:
	return ["night", "dawn", "day", "dusk"][phase(hour)]


## The flat color of the sky in the window.
static func sky(hour: int) -> Color:
	return [Tone.NIGHT_2, SKY_DAWN, SKY_DAY, SKY_DUSK][phase(hour)]


## The place of the sun in the window, from 0 to 1 across and down. No sun gives (-1, -1).
static func sun(hour: int) -> Vector2:
	var time: int = posmod(hour, 24)
	if time < 5 or time >= 21 or (time >= 9 and time < 17):
		return Vector2(-1.0, -1.0)
	if time < 9:
		return Vector2(0.2 + 0.1 * float(time - 5), 0.5 - 0.1 * float(time - 5))
	return Vector2(0.55 + 0.08 * float(time - 17), 0.2 + 0.1 * float(time - 17))


## By day, the sun is stronger than the lamp, so the lamp makes no shape of light.
static func has_lamp_cone(hour: int) -> bool:
	return phase(hour) != Phase.DAY


## The light of the sun from the window: one hard shape. It is long at dawn, short at
## noon, and it leans to the other side at dusk. The night has none.
static func sun_beam(hour: int) -> PackedVector2Array:
	var time: int = posmod(hour, 24)
	if phase(hour) == Phase.NIGHT:
		return PackedVector2Array()
	var lean: float = lerpf(560.0, 60.0, clampf(float(time - 5) / 8.0, 0.0, 1.0))
	if time > 13:
		lean = lerpf(60.0, -28.0, clampf(float(time - 13) / 7.0, 0.0, 1.0))
	return PackedVector2Array([
		Vector2(WINDOW.position.x, WINDOW.end.y), Vector2(WINDOW.end.x, WINDOW.end.y),
		Vector2(WINDOW.end.x + lean + 20.0, BLOCK.y), Vector2(WINDOW.position.x + lean - 20.0, BLOCK.y),
	])


## The shape of the light of the lamp above the desk.
static func lamp_cone() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(162.0, 333.0), Vector2(230.0, 333.0), Vector2(378.0, 664.0), Vector2(22.0, 664.0),
	])


## The light of the small lamp on the workshop bench.
static func bench_cone() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1104.0, 404.0), Vector2(1128.0, 400.0), Vector2(1196.0, 476.0), Vector2(1040.0, 476.0),
	])


## The light of the moon on the floor, after a breaker trip.
static func moon_patch() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(96.0, 598.0), Vector2(226.0, 598.0), Vector2(322.0, 664.0), Vector2(160.0, 664.0),
	])


## The small light of the breaker panel on the wall around it.
static func panel_light() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(40.0, 296.0), Vector2(60.0, 296.0), Vector2(92.0, 380.0), Vector2(8.0, 380.0),
	])


## The light that a machine at work puts on the wall behind it.
static func halo(cell: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(cell.position.x + 16.0, cell.end.y), Vector2(cell.position.x + 2.0, cell.position.y - 6.0),
		Vector2(cell.end.x - 2.0, cell.position.y - 6.0), Vector2(cell.end.x - 16.0, cell.end.y),
	])


## The number of places for machines.
static func place_count() -> int:
	return COLUMNS * SHELVES.size()


## The room for the machine with this index. The machine stands on the bottom side.
## Index 0 is the top left place.
static func place(index: int) -> Rect2:
	var safe: int = clampi(index, 0, place_count() - 1)
	var column: int = safe % COLUMNS
	var shelf: float = SHELVES[safe / COLUMNS]
	var x: float = RACK.position.x + POST + float(column) * CELL.x
	return Rect2(x, shelf - CELL.y, CELL.x, CELL.y)


## The place of the name tag of one machine. It hangs on the front of the shelf.
static func tag(index: int) -> Rect2:
	var cell: Rect2 = place(index)
	return Rect2(
			cell.position.x + (CELL.x - TAG.x) / 2.0, cell.end.y + SHELF_THICK + 3.0,
			TAG.x, TAG.y)


## The pixel position of the top left of the block in a control of this size.
static func origin(size: Vector2) -> Vector2:
	return Vector2(maxf((size.x - BLOCK.x) / 2.0, 0.0), size.y - BLOCK.y).round()


## A number from 0 to 1 that is always the same for the same two numbers.
static func chance(a: int, b: int) -> float:
	var value: int = (a * 73856093) ^ (b * 19349663)
	value = (value ^ (value >> 13)) * 1274126177
	return float(absi(value) % 1000) / 1000.0
