class_name WorldClipboard
extends Node3D
## The clipboard of the menu: a board of pressed wood, a steel clip, and a few sheets. Its
## face looks at the camera, so a page in 2D fits on its top sheet. No hand shows: the
## player holds the board below the picture. All sizes are in meters.

## The place of the clipboard in front of the camera. It is not exactly level, as a
## thing in a hand.
const HOLD: Transform3D = Transform3D(Basis(Vector3(0.9994, -0.0349, 0.0), Vector3(0.0349, 0.9994, 0.0), Vector3(0.0, 0.0, 1.0)), Vector3(0.0, -0.012, -0.56))
const BOARD: Vector2 = Vector2(0.236, 0.336)
const SHEET: Vector2 = Vector2(0.21, 0.297)
## The middle of the top sheet on the board.
const SHEET_AT: Vector3 = Vector3(0.0, -0.012, 0.0075)
## How far the jaw of the clip covers the top of the sheet.
const CLIP_COVER: float = 0.03


## The four corners of the top sheet in the space of the camera: top left, top right,
## bottom right, bottom left.
static func sheet_corners() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		out.append(HOLD * (SHEET_AT + Vector3(corner.x * SHEET.x, corner.y * SHEET.y, 0.0)))
	return out


## Builds the shapes. The owner puts the clipboard at `HOLD` in front of its camera.
func build() -> void:
	var batch: WorldBatch = WorldBatch.new()
	var wood: StandardMaterial3D = WorldMats.scan("plywood", "1k", 0.45, Color(0.5, 0.36, 0.24))
	# The steel is old and dull, so that it does not shine more than the page.
	var steel: StandardMaterial3D = WorldMats.paint(Color(0.43, 0.44, 0.46), 0.46, 0.6, 40.0, 0.0, 9.0, 0.7)
	batch.box(Vector3(BOARD.x, BOARD.y, 0.004), wood, Vector3.ZERO, 0.0018)
	# The clip: a plate on the board, the roll of its spring, the jaw on the paper with
	# its round lip, and the lever that a thumb pushes.
	var top: float = BOARD.y / 2.0
	batch.box(Vector3(0.104, 0.032, 0.003), steel, Vector3(0.0, top - 0.02, 0.0035), 0.001)
	batch.rod(0.0065, 0.098, steel, Vector3(0.0, top - 0.024, 0.0105), Vector3(0.0, 0.0, 90.0))
	batch.box(Vector3(0.1, 0.04, 0.0016), steel, Vector3(0.0, top - 0.044, 0.0142), 0.0006, Vector3(-7.0, 0.0, 0.0))
	batch.rod(0.0026, 0.1, steel, Vector3(0.0, top - 0.0635, 0.0118), Vector3(0.0, 0.0, 90.0))
	batch.box(Vector3(0.05, 0.042, 0.0016), steel, Vector3(0.0, top - 0.006, 0.0172), 0.0006, Vector3(22.0, 0.0, 0.0))
	for x: float in [-0.04, 0.04]:
		batch.rod(0.003, 0.0045, steel, Vector3(x, top - 0.012, 0.0055), Vector3(90.0, 0.0, 0.0))
	# Two older sheets below the top one: their edges show.
	var old: StandardMaterial3D = WorldDoor.paper(Color(0.84, 0.82, 0.74))
	batch.add(WorldDoor.paper_mesh(SHEET, 21, 0.0, 0.0, 0.0003, 0.3), old, WorldBatch.place(SHEET_AT + Vector3(0.003, -0.003, -0.0022), Vector3(0.0, 0.0, -1.1)))
	batch.add(WorldDoor.paper_mesh(SHEET, 22, 0.0, 0.0, 0.0003, 0.3), old, WorldBatch.place(SHEET_AT + Vector3(-0.002, -0.001, -0.0012), Vector3(0.0, 0.0, 0.7)))
	batch.add(WorldDoor.paper_mesh(SHEET, 23, 0.0008, 0.0025, 0.0003, 0.3), WorldDoor.paper(Color(0.9, 0.89, 0.83)), WorldBatch.place(SHEET_AT))
	batch.node(self)
