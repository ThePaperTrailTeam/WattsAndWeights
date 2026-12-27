class_name GameFront
extends RefCounted
## The commands of the title and of the menu in the game. A screen reads the slots here and calls
## a command. It never reads a file itself.
##
## Each command returns an empty text on success, or a sentence that says why not. A refused
## command changes nothing. The commands that a person cannot take back are `delete_slot`,
## `replace_game`, and `load_game` and `quit` with `without_save`. The screen asks before them.
##
## The player is at the door or in a game. At the door, the time of the game does not run, and
## the game does not save itself. The last game stands behind the door.

## The list of the slots is different now.
signal slots_changed
## True when the player comes to the door, and false when a game goes on or starts.
signal door_changed(is_at_door: bool)

const NO_SAVE: String = "There is no save that the game can read."
const NO_SLOT: String = "All five slots are full, so the game does not save this garage. Delete a slot first."
const IN_PLAY: String = "This game is in play. Go to the door first."

## The achievements of all games.
var records: RecordStore

var _main: Main
var _slots: SaveSlots
var _slot: int = 0
var _is_at_door: bool = false


func _init(main: Main, slots: SaveSlots) -> void:
	records = RecordStore.open(main.save_folder)
	_main = main
	_slots = slots


# ---------------------------------------------------------------- what a screen reads

## The five slots, from 1 to 5.
func slots() -> Array[SaveSlots.Info]:
	return _slots.list()


## True if Continue can work.
func has_save() -> bool:
	return not _slots.newest().is_empty()


## The PCs of the newest good save, for the light below the door. It is 0 with no save.
func last_pc_count() -> int:
	var good: Array[SaveSlots.Info] = _slots.newest()
	return 0 if good.is_empty() else good[0].pcs


## The slot of the game in play, or 0 if the game has none.
func current_slot() -> int:
	return _slot


## The first slot with no save, for a new game, or 0.
func first_empty_slot() -> int:
	return _slots.first_empty()


func is_at_door() -> bool:
	return _is_at_door


## True if the game in play has no progress that a save does not have.
func is_saved() -> bool:
	return _is_at_door or (_slot > 0 and not _main.is_unsaved)


# ---------------------------------------------------------------- the commands

## Goes on with the newest good save. A save that does not load gives its place to the next one.
func continue_game() -> String:
	var reason: String = NO_SAVE
	for info: SaveSlots.Info in _slots.newest():
		reason = load_game(info.number)
		if reason.is_empty():
			return ""
	return reason


## Starts a new game in an empty slot. The game in play is saved first. An empty name gives the
## usual one. `setup` is null for the story.
func new_game(number: int, name: String = "", setup: GameSetup = null) -> String:
	if not SaveSlots.is_slot(number):
		return "There is no slot %d." % number
	if not _slots.look(number).is_empty:
		return "Slot %d has a game. Delete it first." % number
	return _start_new(number, name, setup)


## Starts a new game in the place of a game. The old game goes away for ever, so the screen asks
## first. If the new game cannot save itself, the old one stays.
func replace_game(number: int, name: String = "", setup: GameSetup = null) -> String:
	if not SaveSlots.is_slot(number):
		return "There is no slot %d." % number
	if number == _slot and not _is_at_door:
		return IN_PLAY
	return _start_new(number, name, setup)


func _start_new(number: int, name: String, setup: GameSetup) -> String:
	var was_empty: bool = _slots.look(number).is_empty
	var problem: String = _save_before_change()
	if not problem.is_empty():
		return problem
	# The first save comes before the player goes in, so a disk that is full changes nothing.
	var store: SaveStore = _slots.store(number)
	var state: GameState = _main.make_game(setup)
	problem = store.save(state)
	if not problem.is_empty():
		if was_empty:
			# A part of a file must not take the place of the empty slot.
			_slots.delete(number)
		return problem
	problem = _slots.rename(number, name)
	_enter(number, store, state)
	_main.set_speed(Main.NORMAL_SPEED)
	if not problem.is_empty():
		_main.tell(problem, true)
	slots_changed.emit()
	return ""


## Loads a slot. A different game in play is saved first. For the slot in play, this goes back to
## its last save, or behind the door it only opens the door. After a question, `without_save` drops
## the game in play.
func load_game(number: int, without_save: bool = false) -> String:
	if not SaveSlots.is_slot(number):
		return "There is no slot %d." % number
	if number == _slot and _is_at_door:
		_set_door(false)
		return ""
	var info: SaveSlots.Info = _slots.look(number)
	if info.is_empty:
		return "Slot %d is empty." % number
	if not info.is_good:
		return info.reason
	var store: SaveStore = _slots.store(number)
	var state: GameState = store.load_latest(_main.catalog)
	if state == null:
		return store.notice if not store.lost_part.is_empty() else "The game cannot use this save."
	if number != _slot and not without_save:
		var problem: String = _save_before_change()
		if not problem.is_empty():
			return problem
	_enter(number, store, state)
	if not store.notice.is_empty():
		_main.tell(store.notice, true)
	return ""


func rename_slot(number: int, name: String) -> String:
	var problem: String = _slots.rename(number, name)
	if problem.is_empty():
		slots_changed.emit()
	return problem


## Deletes a slot for ever. The screen asks first.
func delete_slot(number: int) -> String:
	if number == _slot and _slot > 0 and not _is_at_door:
		return IN_PLAY
	var problem: String = _slots.delete(number)
	if not problem.is_empty():
		return problem
	if number == _slot:
		# The game stands behind the door, but it has no place any more.
		_slot = 0
	slots_changed.emit()
	return ""


## Saves the game in play.
func save_now() -> String:
	var problem: String = _main.save_now()
	if problem.is_empty():
		slots_changed.emit()
	return problem


## Saves the game and goes to the door. With a save that fails, the player stays in the game.
func to_door() -> String:
	if _is_at_door:
		return ""
	if not _main.can_leave():
		return "Answer the question first."
	var problem: String = save_now()
	if problem.is_empty():
		_set_door(true)
	return problem


## Saves the game and ends the program. With a save that fails, the program goes on. After a
## question, `without_save` ends it at once.
func quit(without_save: bool = false) -> String:
	var problem: String = "" if without_save or _is_at_door else _main.save_now()
	if problem.is_empty() and _main.is_inside_tree():
		_main.get_tree().quit()
	return problem


# ---------------------------------------------------------------- the start

## The first game after the start of the program: the newest save, or a new game in the first
## empty slot. At the door, a new game has no slot until the player selects one.
func start(is_at_door: bool) -> void:
	_is_at_door = is_at_door
	var bad: Array[SaveSlots.Info] = _slots.list().filter(
			func(info: SaveSlots.Info) -> bool: return not info.is_empty and not info.is_good)
	for info: SaveSlots.Info in _slots.newest():
		var store: SaveStore = _slots.store(info.number)
		var state: GameState = store.load_latest(_main.catalog)
		if state != null:
			_take(info.number, store, state)
			# At the door, the player can go on with an older game and not know why.
			_tell([_slots.notice, store.notice] + (_reasons(bad) if is_at_door else []))
			return
		if not store.lost_part.is_empty():
			info.reason = store.notice
		bad.append(info)
	var number: int = 0 if is_at_door else _slots.first_empty()
	_take(number, _slots.store(maxi(number, 1)), _main.make_game())
	var reasons: Array = _reasons(bad)
	if not is_at_door and not reasons.is_empty():
		reasons = [reasons[0], "A new game starts."]
	_tell([_slots.notice] + reasons)


## One sentence for each slot with a save that the game cannot use.
func _reasons(bad: Array[SaveSlots.Info]) -> Array:
	return bad.map(func(info: SaveSlots.Info) -> String:
		return "Slot %d: %s" % [info.number,
				info.reason if not info.reason.is_empty() else "The game cannot use this save."])


func _tell(texts: Array) -> void:
	var text: String = " ".join(texts.filter(func(each: String) -> bool: return not each.is_empty()))
	if not text.is_empty():
		_main.tell(text, true)


## The game in play must not lose its last hours. A game behind the door is saved already.
func _save_before_change() -> String:
	return "" if _is_at_door or _slot == 0 else _main.save_now()


func _enter(number: int, store: SaveStore, state: GameState) -> void:
	_take(number, store, state, "garage")
	_set_door(false)


func _take(number: int, store: SaveStore, state: GameState, place: String = Main.FIRST_SCENE) -> void:
	_slot = number
	_main.store = store
	_main.play(state, place)


func _set_door(is_on: bool) -> void:
	if is_on != _is_at_door:
		_is_at_door = is_on
		door_changed.emit(is_on)
