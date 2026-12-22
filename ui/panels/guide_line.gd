class_name GuideLine
extends PanelContainer
## One short line that tells a new player the next step. It goes away when the step is
## complete.

signal pressed(step: String)

## The index of 10x in `SimClock.SPEEDS`. At this speed a player knows how to wait.
const FAST: int = 4

## The name of the step that shows, or an empty text.
var step: String = ""
var button: Button

var _label: Label


func _init() -> void:
	theme_type_variation = "Toast"
	var line: HBoxContainer = UiKit.row(Palette.S12)
	add_child(line)
	line.add_child(UiKit.icon("star", 18, Palette.AMBER))
	_label = UiKit.label("")
	line.add_child(_label)
	button = UiKit.button("")
	button.pressed.connect(func() -> void: pressed.emit(step))
	line.add_child(button)


## The text of the line.
func text() -> String:
	return _label.text


## When the parts on the way arrive. There must be an order.
static func delivery_text(state: GameState, speed_index: int) -> String:
	var count: int = state.orders.size()
	var start: String = "%s at %02d:00" % [
		"1 part arrives" if count == 1 else "%d parts arrive" % count, GameState.DELIVERY_HOUR]
	if speed_index == 0:
		return start + ", but the time is paused. Press Space."
	var hours: float = float(state.next_delivery_hour() - state.hour)
	var seconds: int = ceili(
			hours / SimClock.HOURS_PER_SECOND / SimClock.SPEEDS[speed_index])
	return "%s, in %d %s." % [start, seconds, "second" if seconds == 1 else "seconds"]


## Finds the next step. `memory` keeps `price` after the player set a price, and `done`
## after the last step. `is_back` is true after a reset of the breaker, until time runs.
func refresh(state: GameState, speed_index: int, memory: Dictionary,
		is_back: bool) -> void:
	step = ""
	if _show_power(state, speed_index, is_back):
		return
	if not state.orders.is_empty():
		_show("delivery", delivery_text(state, speed_index),
				"Continue" if speed_index == 0 else "")
		return
	if memory.get("done") == true:
		return
	if state.machines.is_empty():
		_show("build", "Welcome to your garage. First, build a PC.", "Go to the workbench")
		return
	var first: Machine = state.machines[0]
	if state.models.is_empty():
		if not state.runs.is_empty():
			if speed_index < FAST:
				_show("wait", "%s is in training. You can make the time go faster." % \
						state.runs[0].model.name, "Use 10x")
		elif first.has_card():
			_show("train", "Now train your first model on %s." % first.name, "Show %s" % first.name)
		else:
			_show("train", "%s needs a graphics card to train a model." % first.name,
					"Show %s" % first.name)
	elif state.live_model() == null:
		_show("release", "%s is ready. Release it, so that users can pay for it." % \
				state.models[-1].name, "Open the models")
	elif not state.machines.any(
			func(machine: Machine) -> bool: return machine.job == Machine.Job.SERVE):
		_show("serve", "%s is on sale, but no PC serves it to the users." % \
				state.live_model().name, "Open the models")
	elif memory.get("price") != true:
		_show("price", "Set the price of %s. A good price brings more money." % \
				state.live_model().name, "Open the models")
	elif state.machines.size() < 2:
		var price: float = first.build.price()
		if state.cash >= price:
			_show("second", "You can pay for a second PC now. One can train while the other serves.",
					"Go to the workbench")
		else:
			_show("second", "Save money for a second PC. %s cost %s." % [
				first.name, UiKit.money(price)], "")
	else:
		memory["done"] = true


## The lines about the breaker come at any time, also after the guide is complete.
func _show_power(state: GameState, speed_index: int, is_back: bool) -> bool:
	if not state.breaker_on:
		return false
	var watts: float = state.power_watts()
	if watts > RoomPower.LIMIT_W:
		_show("power", "Your PCs need %s W, but the breaker trips above %s W. Stop one of them." % [
			UiKit.count(ceili(watts)), UiKit.count(floori(RoomPower.LIMIT_W))], "")
		return true
	if is_back and speed_index == 0:
		_show("paused", "The power is back, but the time is still paused.", "Continue")
		return true
	return false


func _show(new_step: String, text: String, action: String) -> void:
	step = new_step
	if _label.text != text:
		_label.text = text
	button.visible = not action.is_empty()
	if button.text != action:
		button.text = action
