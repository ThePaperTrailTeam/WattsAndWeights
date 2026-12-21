class_name RoomPlan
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
## The time-lapse does not show more hours than this in one second.
const HOURS_PER_SECOND_MAX: float = 8.0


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


## The share of daylight from 0 at night to 1 by day, for an hour from 0 to 24.
static func daylight(hour: float) -> float:
	var time: float = fposmod(hour, 24.0)
	return smoothstep(5.5, 8.5, time) * (1.0 - smoothstep(17.5, 20.5, time))


## The path of the sun or the moon in the window, from 0 at the left to 1 at the right.
static func sky_path(hour: float) -> float:
	var time: float = fposmod(hour, 24.0)
	if time >= 6.0 and time < 19.0:
		return (time - 6.0) / 13.0
	return fposmod(time - 19.0, 24.0) / 11.0


## A number from 0 to 1 that is always the same for the same two numbers.
static func chance(a: int, b: int) -> float:
	var value: int = (a * 73856093) ^ (b * 19349663)
	value = (value ^ (value >> 13)) * 1274126177
	return float(absi(value) % 1000) / 1000.0
