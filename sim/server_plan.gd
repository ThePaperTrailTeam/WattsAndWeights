class_name ServerPlan
extends RefCounted
## A list of parts with a name, from which the player orders copies. It does not know the server that
## it came from, so a later change of that server does not change the plan.

## A name with this length and a number still fits on the tape of a server.
const NAME_LENGTH: int = 16

var id: int = 0
var name: String = ""
## The ids of the parts, in the order of the slots of a PC.
var part_ids: Array[String] = []
## The number of copies that the player ordered from it. The next copy gets the next number.
var ordered: int = 0


## The ids of the parts of a PC. A plan orders new parts, so a used part counts as a new one.
static func ids_of(build: PcBuild) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.origin_id)
	return ids


## The same text for each PC with the same parts, in each order.
static func key_of(ids: Array[String]) -> String:
	var sorted: Array[String] = ids.duplicate()
	sorted.sort()
	return "|".join(sorted)


## The name without spaces at its ends, and not too long.
static func clean(text: String) -> String:
	return text.strip_edges().left(NAME_LENGTH).strip_edges()


func key() -> String:
	return key_of(part_ids)


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "parts": part_ids.duplicate(), "ordered": ordered}


## Null if a value is absent or has the wrong type. The rest of the save stays good.
static func from_dict(d: Dictionary) -> ServerPlan:
	var read: SaveReader = SaveReader.new()
	var plan: ServerPlan = ServerPlan.new()
	plan.id = read.integer(d, "id", 1, GameState.MAX_COUNT)
	plan.name = clean(read.text(d, "name"))
	plan.part_ids = read.texts(d, "parts")
	plan.ordered = read.integer(d, "ordered", 0, GameState.MAX_COUNT)
	return plan if read.ok and not plan.name.is_empty() else null
