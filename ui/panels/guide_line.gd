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


## Finds the next step. `memory` keeps `price` after the player set a price, and `done`
## after the last step.
func refresh(state: GameState, speed_index: int, memory: Dictionary) -> void:
	step = ""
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
					"Open the shop")
		else:
			_show("second", "Save money for a second PC. %s cost %s." % [
				first.name, UiKit.money(price)], "")
	else:
		memory["done"] = true


func _show(new_step: String, text: String, action: String) -> void:
	step = new_step
	if _label.text != text:
		_label.text = text
	button.visible = not action.is_empty()
	if button.text != action:
		button.text = action
