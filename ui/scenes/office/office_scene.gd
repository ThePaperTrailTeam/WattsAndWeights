class_name OfficeScene
extends RackRoomScene
## The office: the full room, and the near view of each of its racks. `OfficeRoom` draws all of it.

## The words for a place of the room. A rack has its number in its words.
const NAMES: Dictionary[String, String] = {
	"computer": "Work computer", "workshop": "Workbench", "breaker": "Breaker box", "garage": "To the garage",
}


func _init() -> void:
	_make_room(Site.OFFICE)


func _spot_names() -> Array[String]:
	return OfficeLayout.SPOTS


func _name_of(name: String) -> String:
	return NAMES[name]


func _view_of(number: int) -> String:
	return "office" if number == 0 else "rack_%d" % number


func _rack_of(name: String) -> int:
	return OfficeLayout.rack_of(name)


func _spot_rect(name: String) -> Rect2:
	return OfficeLayout.spot_rect(name, size)


func _cell_rect(number: int, place: int) -> Rect2:
	return OfficeLayout.cell_rect(number, place, size)


func _stage_places() -> Array[String]:
	return WorldStage.OFFICE_PLACES


func _thing() -> String:
	return "PC"
