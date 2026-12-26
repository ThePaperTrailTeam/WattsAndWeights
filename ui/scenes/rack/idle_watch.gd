class_name IdleWatch
extends RefCounted
## Remembers since when each PC has no job. A save keeps it as `rack`.

const KEY: String = "rack"

var _state: GameState
## The hour, by the id of the PC as a text.
var _since: Dictionary = {}


func bind(state: GameState) -> void:
	if _state != null and _state.changed.is_connected(_count):
		_state.changed.disconnect(_count)
	_state = state
	_state.changed.connect(_count)
	var memory: Variant = state.text_memory.get(KEY)
	_since = {}
	if memory is Dictionary:
		for id: Variant in memory:
			if id is String and (memory[id] is float or memory[id] is int):
				_since[id] = int(memory[id])
	_count()


func remember(memory: Dictionary) -> void:
	memory[KEY] = _since.duplicate()


## The hours that a PC has no job.
func hours(machine: Machine) -> int:
	if _state == null or machine.job != Machine.Job.IDLE:
		return 0
	return _state.hour - int(_since.get(str(machine.id), _state.hour))


func _count() -> void:
	var ids: Dictionary[String, bool] = {}
	for machine: Machine in _state.machines:
		var id: String = str(machine.id)
		ids[id] = true
		if machine.job != Machine.Job.IDLE:
			_since.erase(id)
		elif not _since.has(id):
			_since[id] = _state.hour
	if _since.size() > ids.size():
		for id: String in _since.keys():
			if not ids.has(id):
				_since.erase(id)
