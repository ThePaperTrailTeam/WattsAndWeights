class_name KeyMap
extends RefCounted
## The key of each action. The standard keys are in the project settings. The player can give an
## action a different key, and then the keypad still works. All functions are static.
##
## Escape always leads back and to the menu, so no action can take it. The keys that move the
## focus are also not free.

## The actions with their words for a page, in the order of the page.
const ACTIONS: Dictionary[String, String] = {
	"scene_computer": "Go to the PC",
	"scene_rack": "Go to the rack",
	"scene_workshop": "Go to the workshop",
	"scene_garage": "Go back",
	"scene_office": "Go between the garage and the office",
	"scene_hall": "Go between the garage and the hall",
	"speed_pause": "Pause and continue",
	"speed_up": "Faster",
	"speed_down": "Slower",
	"speed_1": "Speed 0.5x",
	"speed_2": "Speed 1x",
	"speed_3": "Speed 3x",
	"speed_4": "Speed 10x",
	"speed_5": "Speed 30x",
	"speed_6": "Speed 100x",
}
const RESERVED: Array[int] = [
	KEY_NONE, KEY_ESCAPE, KEY_TAB, KEY_BACKTAB, KEY_ENTER, KEY_KP_ENTER, KEY_LEFT, KEY_RIGHT, KEY_UP,
	KEY_DOWN, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK,
	KEY_UNKNOWN,
]
## The hall came late, so a player can have its key for a different action. The hall then takes the next one
## of these keys that is free.
const HALL: String = "scene_hall"
const HALL_KEYS: Array[int] = [KEY_H, KEY_J, KEY_K, KEY_L, KEY_N]


## The keys of the game with no change of the player.
static func standard(action: String) -> Array[InputEventKey]:
	var events: Array[InputEventKey] = []
	events.assign((ProjectSettings.get_setting("input/" + action) as Dictionary)["events"])
	return events


## The keys of an action now. The first one is the main one. `changes` is `GameSettings.keys`.
static func codes(action: String, changes: Dictionary[String, int]) -> Array[int]:
	var found: Array[int] = []
	if changes.has(action):
		found.append(changes[action])
	for event: InputEventKey in standard(action):
		var code: int = _code(event)
		if action == HALL:
			code = _hall_key(changes)
		if not changes.has(action) or _is_keypad(code):
			found.append(code)
	return found


## Why an action cannot have this key, or an empty text.
static func problem(action: String, code: int, changes: Dictionary[String, int]) -> String:
	if not ACTIONS.has(action):
		return "There is no such action."
	if RESERVED.has(code) or code & KEY_MODIFIER_MASK != 0:
		return "The menus use this key, so it cannot change."
	for other: String in ACTIONS:
		if other != action and (other != HALL or changes.has(HALL)) and codes(other, changes).has(code):
			return "%s already has the work: %s." % [name_of(code), ACTIONS[other]]
	return ""


## Gives the engine the keys of the player.
static func use(changes: Dictionary[String, int]) -> void:
	for action: String in ACTIONS:
		InputMap.action_erase_events(action)
		if changes.has(action) or action == HALL:
			var event: InputEventKey = InputEventKey.new()
			event.keycode = codes(action, changes)[0] as Key
			InputMap.action_add_event(action, event)
			if action == HALL:
				continue
		for event: InputEventKey in standard(action):
			if not changes.has(action) or _is_keypad(_code(event)):
				InputMap.action_add_event(action, event)


## The name of the main key of an action, such as `Space`, with the settings of now.
static func label(action: String) -> String:
	var changes: Dictionary[String, int] = {}
	if GameSettings.active != null:
		changes = GameSettings.active.keys
	return name_of(codes(action, changes)[0])


static func name_of(code: int) -> String:
	return OS.get_keycode_string(code as Key)


## The key of an event of the keyboard, for a page that waits for a new key.
static func code_of(event: InputEventKey) -> int:
	return event.keycode


static func _hall_key(changes: Dictionary[String, int]) -> int:
	for code: int in HALL_KEYS:
		if not changes.values().has(code):
			return code
	return HALL_KEYS[0]


static func _code(event: InputEventKey) -> int:
	return event.keycode if event.keycode != KEY_NONE else event.physical_keycode


static func _is_keypad(code: int) -> bool:
	return code >= KEY_KP_MULTIPLY and code <= KEY_KP_9
