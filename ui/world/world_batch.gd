class_name WorldBatch
extends RefCounted
## Joins many small shapes into one mesh, with one surface for each material. A PC has
## more than one hundred shapes, and one picture of the room must be quick.

var _tools: Dictionary[Material, SurfaceTool] = {}
var _order: Array[Material] = []


func add(mesh: Mesh, material: Material, at: Transform3D = Transform3D.IDENTITY) -> void:
	if not _tools.has(material):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material] = st
		_order.append(material)
	# A shape of `WorldKit` has a copy of its points, so the graphics card gets no question.
	var from: Mesh = WorldKit.source(mesh)
	for surface: int in from.get_surface_count():
		_tools[material].append_from(from, surface, at)


static func place(at: Vector3, turn: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))), at)


func box(size: Vector3, material: Material, at: Vector3, r: float = 0.002, turn: Vector3 = Vector3.ZERO,
		base: Transform3D = Transform3D.IDENTITY) -> void:
	add(WorldKit.bevel_box(size, r), material, base * place(at, turn))


## A rod along the Y axis of its own turn.
func rod(radius: float, height: float, material: Material, at: Vector3, turn: Vector3 = Vector3.ZERO,
		sides: int = 16, base: Transform3D = Transform3D.IDENTITY) -> void:
	add(WorldKit.rod(radius, height, sides), material, base * place(at, turn))


func is_empty() -> bool:
	return _order.is_empty()


## Makes the mesh. The batch is empty after this call.
func commit() -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	for material: Material in _order:
		_tools[material].commit(made)
		made.surface_set_material(made.get_surface_count() - 1, material)
	_tools.clear()
	_order.clear()
	return made


func node(parent: Node3D, shadows: bool = true) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = commit()
	if not shadows:
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made
