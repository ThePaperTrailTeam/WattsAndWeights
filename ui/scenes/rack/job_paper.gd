class_name JobPaper
extends PaperSheet
## The paper beside one machine: its values, and the work that the player can give it. The rack
## does what the paper says.

signal train_wanted
signal run_wanted
signal models_wanted
## The player wants to change the parts of the machine in the workshop.
signal workshop_wanted
## The player wants to see this server plan in the program.
signal plan_wanted(plan_id: int)
## The player answered "yes". The rack goes back first, and then it sells the machine.
signal sale_wanted

var machine_id: int = 0
## Puts a spare part in the place of a dead one, or orders the part.
var repair_key: PaperButton
var train_key: PaperButton
var run_key: PaperButton
## Puts this PC on a run that other PCs in the same place work on.
var join_key: PaperButton
var serve_key: PaperButton
## Serves the model of a type that is not a chat, by the id of the type. It shows only while such a model is on sale.
var host_keys: Dictionary[String, PaperButton] = {}
var rent_key: PaperButton
var stop_key: PaperButton
var models_key: PaperButton
var workshop_key: PaperButton
## Saves the parts of a server as a plan, or shows the plan that has these parts.
var plan_key: PaperButton
## Removes the dust of the place of this PC. It shows only when the dust does harm.
var dust_key: PaperButton
var sell_key: PaperButton
var ask: AskBox
## The watts of the garage and the limit of the breaker. The player needs them before a new job.
var power_label: Label
var state_label: Label
## A note of the owner, for a machine that is off, hot, or idle for a long time.
var note_label: Label

var _state: GameState
## The model of the run that `join_key` joins.
var _join_id: int = 0
var _keys: VBoxContainer


func _init() -> void:
	super()
	close_button.tooltip_text = "Back to the full rack (Esc)"
	state_label = UiKit.label("", "NumberLabel")
	body.add_child(state_label)
	power_label = UiKit.label("", "SmallLabel")
	power_label.tooltip_text = "Above this limit, the breaker trips."
	power_label.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(power_label)
	ask = AskBox.new()
	body.add_child(ask)
	_keys = UiKit.column(6)
	_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.actions.add_child(_keys)
	repair_key = _key("Put in the spare part", _on_repair)
	train_key = _key("Train a model", func() -> void: train_wanted.emit())
	run_key = _key("Show the training", func() -> void: run_wanted.emit())
	join_key = _key("Help with a training", func() -> void: _state.join_training(machine_id, _join_id))
	serve_key = _key("Serve", func() -> void: _state.serve(machine_id))
	for type: ModelType in ModelType.all():
		if type.id != ModelType.CHAT:
			host_keys[type.id] = _key("Serve", func() -> void: _state.products().host(_state, machine_id, type.id))
	rent_key = _key("Rent out", func() -> void: _state.rent_out(machine_id))
	stop_key = _key("Stop", _on_stop)
	models_key = _key("Go to the models", func() -> void: models_wanted.emit())
	workshop_key = _key("To the workshop", func() -> void: workshop_wanted.emit())
	plan_key = _key("Save as a plan", _on_plan)
	dust_key = _key("Blow out the dust", _on_dust)
	sell_key = _key("Sell", _on_sell)
	repair_key.is_main = true
	train_key.is_main = true
	run_key.is_main = true
	note_label = UiKit.paragraph("")
	note_label.add_theme_font_override("font", ArtFonts.hand())
	note_label.add_theme_font_size_override("font_size", 19)
	note_label.add_theme_color_override("font_color", PaperTheme.FOCUS)
	body.add_child(note_label)


func bind(state: GameState) -> void:
	_state = state
	machine_id = 0


func show_machine(id: int) -> void:
	if id != machine_id:
		ask.close()
	machine_id = id
	refresh()


## Shows the job again. The rack closes this paper if the machine is gone.
func refresh() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	if machine == null:
		return
	var label: RackLabel = RackLabel.of(_state, machine)
	title_label.text = label.name
	var is_dead: bool = not machine.dead_part.is_empty()
	detail_label.text = "Dead: %s" % PowerWords.dead_name(_state, machine) if is_dead else label.job
	var values: String = "0 W" if not label.is_on else "%s   %s W" % [label.heat, label.watts]
	state_label.text = values + ("   hot, %s" % label.slower if label.is_hot else "")
	state_label.add_theme_color_override("font_color",
			PaperTheme.BAD if label.is_hot else PaperTheme.INK)
	if machine.site_id != Site.GARAGE:
		power_label.text = _rack_power(machine)
	elif not _state.breaker_on:
		power_label.text = PowerWords.long(_state, machine)
	else:
		power_label.text = "The garage uses %s of %s W." % [
			UiKit.count(roundi(_state.power_watts())), UiKit.count(roundi(_state.power_limit()))]
	var is_idle: bool = machine.job == Machine.Job.IDLE
	var run: TrainingRun = _state.find_run(machine_id)
	if ask.is_asking() and stop_key.visible == is_idle:
		# The run ended while the question was open, so the question makes no sense.
		ask.close()
	_show_repair(machine)
	_show_dust(machine)
	# A PC with a dead part needs the part first, so the paper offers no job.
	train_key.visible = is_idle and not is_dead
	serve_key.visible = train_key.visible
	rent_key.visible = train_key.visible
	stop_key.visible = not is_idle
	run_key.visible = run != null
	models_key.visible = machine.job in [Machine.Job.SERVE, Machine.Job.HOST]
	_show_join(machine)
	train_key.reason = short_reason(_state, machine, false)
	train_key.tooltip_text = _state.training_problem(
			machine_id, "Model", TrainForm.SIZE_MIN, TrainForm.TOKENS_MIN)
	_show_serve(machine)
	for type: String in host_keys:
		_show_host(host_keys[type], type, machine)
	_show_rent(machine)
	stop_key.caption = "Leave the training" if run != null and run.machine_ids.size() > 1 else "Stop the training" if run != null else (
			"Stop the rental" if machine.job == Machine.Job.RENT else "Stop serving")
	stop_key.tooltip_text = _shift_help(machine)
	models_key.detail = ""
	var product: Products.Product = _state.products().find(machine.product) if machine.job == Machine.Job.HOST else null
	if product != null:
		var users: String = UiKit.count(floori(_state.products().paying_users(_state, product)))
		models_key.detail = "%s users" % users
		models_key.tooltip_text = "%s users pay for %s now, on all of its PCs. This PC can serve %s users." % [
			users, _state.find_model(product.model_id).name,
			UiKit.count(floori(Products.room_on(_state.find_model(product.model_id), machine)))]
	elif models_key.visible and _state.live_model() != null:
		var served: int = floori(_state.served_users())
		var paying: int = floori(_state.paying_users())
		models_key.detail = "%s users" % UiKit.count(served)
		models_key.tooltip_text = "%s on all of your PCs. This PC can serve %s users." % [
			"%s users pay now," % UiKit.count(paying) if served == paying else
			"%s users now, %s of them from contracts and the API," % [UiKit.count(served), UiKit.count(served - paying)],
			UiKit.count(floori(Market.capacity(
				machine.bandwidth_gbs, _state.live_model().work_b()) * _state.effect("serve_users")))]
	run_key.detail = "" if run == null else "%d %%" % floori(run.progress() * 100.0)
	var busy: String = "" if is_idle else "stop the job first"
	var reason: String = "Stop the job of %s first." % machine.name
	workshop_key.reason = busy
	workshop_key.tooltip_text = reason if not is_idle else \
			"Change the parts of this PC on the workbench, or take it apart."
	_show_plan(machine)
	var value: float = _state.machine_value(machine)
	sell_key.caption = "Sell %s" % UiKit.money(value)
	sell_key.reason = busy
	sell_key.tooltip_text = reason if not is_idle else "%s percent of %s = %s" % [
		UiKit.number(_state.sell_share() * 100.0, 1), UiKit.money(value / _state.sell_share()),
		UiKit.money(value)]
	_join_keys()


## Up and down go around on the paper, and never out of it.
func _join_keys() -> void:
	if not is_inside_tree():
		return
	var working: Array[PaperButton] = []
	for child: Node in _keys.get_children():
		var key: PaperButton = child as PaperButton
		if key.visible and not key.disabled:
			working.append(key)
	for index: int in working.size():
		var key: PaperButton = working[index]
		key.focus_neighbor_top = key.get_path_to(working[index - 1])
		key.focus_neighbor_bottom = key.get_path_to(working[(index + 1) % working.size()])


## Puts the keyboard on the first key that works. With the mouse, no frame shows.
func take_focus(is_hidden: bool) -> void:
	if not is_inside_tree():
		return
	for child: Node in _keys.get_children():
		var key: PaperButton = child as PaperButton
		if key.visible and not key.disabled:
			key.grab_focus(is_hidden)
			return


## Puts the keyboard on a key if it is not on one. True if it moved.
func catch_focus() -> bool:
	if not is_inside_tree():
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		return false
	take_focus(false)
	return true


## Why a machine cannot train or serve, in a few words for the paper. An empty text if it can.
## `served` is the model to serve, and the live one is the usual one.
static func short_reason(state: GameState, machine: Machine, is_serve: bool, served: AiModel = null) -> String:
	if machine.job != Machine.Job.IDLE:
		return "stop the job first"
	if not machine.has_card():
		return "no graphics card"
	if not state.has_power(machine):
		return PowerWords.short(state, machine)
	var need: float = state.train_memory_gb(TrainForm.SIZE_MIN)
	if is_serve:
		var model: AiModel = state.live_model() if served == null else served
		if model == null:
			return "release a model first"
		if machine.site_id == Site.GARAGE and state.ports_used() >= state.ports():
			return "no free port"
		need = state.serve_memory_gb(model)
	elif machine.most_tokens_b() < TrainForm.TOKENS_MIN:
		return "needs a larger drive"
	if need > machine.memory_gb:
		return "needs card memory"
	return "needs PC memory" if need > machine.usable_memory_gb() else ""


func _show_serve(machine: Machine) -> void:
	var model: AiModel = _state.live_model()
	serve_key.caption = "Serve a model" if model == null else "Serve %s" % model.name
	serve_key.reason = short_reason(_state, machine, true)
	var problem: String = _state.serve_problem(machine_id)
	serve_key.detail = ""
	serve_key.tooltip_text = problem
	if model == null or not problem.is_empty():
		return
	var room: float = Market.capacity(machine.bandwidth_gbs, model.work_b()) * _state.effect("serve_users")
	var factor: float = _state.effect("serve_users") / model.work()
	var help: String = "%s GB/s of card memory / (2 x %s billion parameters) x %s%s = %s users" % [
		UiKit.number(machine.bandwidth_gbs), UiKit.number(model.params_b), Market.SERVE_SHARE,
		"" if factor == 1.0 else " x %s" % UiKit.number(factor), UiKit.count(floori(room))]
	serve_key.detail = "%s users" % UiKit.count(floori(room))
	# An outage ends after some hours, so the limit here is the line with no outage.
	var carried: float = _state.internet.plan().users()
	# The users of the contracts need the PCs in racks, also when the line is full.
	var is_short: bool = machine.site_id != Site.GARAGE and _state.office_capacity() < float(_state.promised_users())
	if is_short:
		help = "Your contracts need more PCs in racks that serve.\n" + help
	elif _state.capacity() >= minf(_state.target_users(), carried):
		serve_key.detail = "not needed"
	if not is_short and _state.capacity() >= carried and carried < _state.target_users():
		help = "Your PCs already serve all users that your internet line carries. A better line brings more users.\n" + help
	elif not is_short and _state.capacity() >= _state.target_users():
		help = "Your PCs already serve all users who want %s. A better model brings more users.\n" % \
				model.name + help
	if machine.load_watts > machine.supply_watts:
		serve_key.detail = "weak supply"
		help = "The power supply gives %d W, but this PC needs %d W at work. It turns off.\n" % [
			roundi(machine.supply_watts), roundi(machine.load_watts)] + help
	serve_key.tooltip_text = help


func _show_host(key: PaperButton, type: String, machine: Machine) -> void:
	var model: AiModel = _state.products().model_of(_state, type)
	key.visible = train_key.visible and model != null
	if not key.visible:
		return
	key.caption = "Serve %s" % model.name
	key.reason = short_reason(_state, machine, true, model)
	key.tooltip_text = _state.products().host_problem(_state, machine_id, type)
	key.detail = "%s users" % UiKit.count(floori(Products.room_on(model, machine)))
	if key.tooltip_text.is_empty():
		key.tooltip_text = "This PC can serve %s users of the type %s." % [
			UiKit.count(floori(Products.room_on(model, machine))), ModelType.of(type).name]


## The dollars that a rental brings in one day, after the electricity of the PC at work.
static func rent_a_day(state: GameState, machine: Machine) -> float:
	var celsius: float = 0.0
	if machine.site_id != Site.GARAGE:
		celsius = state.team_outlook([machine.id] as Array[int])["hottest_c"]
	else:
		var watts: float = state.power_watts() - machine.watts() + machine.load_watts
		celsius = machine.busy_temperature(state.temperature_at(watts))
	return 24.0 * (Market.rent(machine.work_tflops()) * RoomPower.speed_factor(celsius)
			- state.electricity(machine.load_watts))


## How a rental pays, and the processor when it holds the cards back.
static func rent_help(state: GameState, machine: Machine) -> String:
	var help: String = "A company uses the card and pays for each hour. It needs no model.\n" \
			+ "%s TFLOPS x $%.4f x 24 hours, minus $%.2f of electricity." % [
				UiKit.number(machine.work_tflops()), Market.rent(1.0),
				state.electricity(machine.load_watts) * 24.0]
	if machine.fed_tflops < machine.speed_tflops:
		help += "\nThe processor feeds %s of the %s TFLOPS of the cards. %d cores feed them all." % [
			UiKit.number(machine.fed_tflops), UiKit.number(machine.speed_tflops),
			ModelMath.cores_for(machine.asked_tflops)]
	return help


## Says when the shift of the rack gives this server work again, or an empty text.
func _shift_help(machine: Machine) -> String:
	if machine.site_id != Site.HALL or _state.shift_plan.find(machine.rack) == null \
			or not _state.shift_plan.is_on_shift(_state, machine):
		return ""
	return "Rack %d has a day and a night shift. The next shift starts at %02d:00, and it gives this server work again." % [
		machine.rack, ShiftPlan.next_change(_state.hour)]


## The key for a dead part: the spare part from the inventory, or a new one from the shop.
func _show_repair(machine: Machine) -> void:
	repair_key.visible = not machine.dead_part.is_empty()
	if not repair_key.visible:
		return
	var part: Part = _state.catalog.find(machine.dead_part)
	var problem: String = _state.swap_problem(machine.id)
	repair_key.caption = "Put in the spare part"
	repair_key.detail = ""
	repair_key.reason = ""
	repair_key.tooltip_text = "You have this part: %s. The dead one goes to the waste." % part.name
	if problem.is_empty():
		return
	repair_key.tooltip_text = problem
	if _state.ordered_count(part.id) > 0:
		repair_key.reason = "it is on its way"
		return
	repair_key.caption = "Order the part"
	repair_key.detail = UiKit.money(part.price)
	var refusal: String = _state.buy_problem(part.id)
	if not refusal.is_empty():
		repair_key.reason = "%s, no cash" % UiKit.money(part.price) if part.price > _state.cash else "not in the shop"
		repair_key.tooltip_text = refusal


func _show_dust(machine: Machine) -> void:
	var dust: Dust = _state.dust()
	dust_key.visible = dust.harm(machine.site_id) > 0.0
	if not dust_key.visible:
		return
	var problem: String = dust.clean_problem(_state, machine.site_id)
	dust_key.detail = UiKit.money(Dust.COST[machine.site_id])
	dust_key.reason = "" if problem.is_empty() else "no cash"
	dust_key.tooltip_text = problem if not problem.is_empty() else \
			"The dust is %d percent of the worst. It makes the %s %s warmer%s. The air cleans all PCs here." % [
				roundi(dust.of(machine.site_id) * 100.0), SiteKind.of(machine.site_id).title, Units.heat_step(dust.warming(machine.site_id)),
				"" if machine.site_id == Site.GARAGE else ", and parts die %d percent more often" % roundi(dust.harm(machine.site_id) * Dust.FAULTS * 100.0)]


func _on_dust() -> void:
	var dust: Dust = _state.dust()
	if dust.clean(_state, _state.find_machine(machine_id).site_id).is_empty():
		_state.crew().did(Crew.DUST, _state.hour)
	refresh()


## Only a server of the hall can be a plan. The name of the plan is the name of the server.
func _show_plan(machine: Machine) -> void:
	plan_key.visible = machine.site_id == Site.HALL
	if not plan_key.visible:
		return
	var plan: ServerPlan = _state.plan_book.find_parts(ServerPlan.ids_of(machine.build))
	plan_key.caption = "Save as a plan" if plan == null else "Show the plan"
	plan_key.detail = "" if plan == null else plan.name
	var problem: String = "" if plan != null else _state.save_plan_problem(machine.build, _state.plan_book.free_name(machine.name))
	plan_key.reason = "" if problem.is_empty() else "not possible"
	plan_key.tooltip_text = problem if not problem.is_empty() else (
			"Order copies of a server with these parts in the program Server plans." if plan == null
			else "The program Server plans has this server.")


func _on_plan() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	var plan: ServerPlan = _state.plan_book.find_parts(ServerPlan.ids_of(machine.build))
	if plan == null:
		_state.save_plan(machine.build, _state.plan_book.free_name(machine.name))
	else:
		plan_wanted.emit(plan.id)


func _on_repair() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	if _state.swap_problem(machine_id).is_empty():
		_state.swap_part(machine_id)
	else:
		_state.buy(machine.dead_part)


## The watts of the rack of this machine, or the reason why it has no power.
func _rack_power(machine: Machine) -> String:
	var site: Site = _state.find_site(machine.site_id)
	var off: String = PowerWords.long(_state, machine)
	if not off.is_empty():
		return off
	if site.is_cut():
		return "%s The UPS has %s Wh." % [
			PowerWords.cut(site), UiKit.count(roundi(site.rack(machine.rack).ups_wh))]
	return "Rack %d uses %s of %s W." % [machine.rack,
		UiKit.count(roundi(_state.rack_watts(machine.rack, site.id))), UiKit.count(roundi(site.kind.rack_limit_w))]


## The key is there if a run in the same place can use this PC. The last run that started is the first choice.
func _show_join(machine: Machine) -> void:
	_join_id = 0
	join_key.visible = false
	if machine.site_id == Site.GARAGE or machine.job != Machine.Job.IDLE:
		return
	for run: TrainingRun in _state.runs:
		if _state.join_problem(machine_id, run.model.id).is_empty():
			_join_id = run.model.id
			join_key.caption = "Help to train %s" % run.model.name
			join_key.visible = true
			var ids: Array[int] = run.machine_ids.duplicate()
			var before: float = _state.team_tflops(ids)
			ids.append(machine_id)
			var faster: float = _state.team_tflops(ids) / before - 1.0
			join_key.detail = "%d %% %s" % [absi(roundi(faster * 100.0)), "faster" if faster >= 0.0 else "slower"]
			join_key.tooltip_text = "%d PCs then work on this model. They wait for the switch of %d Gbit/s." % [
				ids.size(), _state.find_site(machine.site_id).switch_gb]


func _show_rent(machine: Machine) -> void:
	var problem: String = _state.rent_problem(machine_id)
	rent_key.reason = ""
	if not problem.is_empty():
		rent_key.reason = "no graphics card" if not machine.has_card() else (
				PowerWords.short(_state, machine) if not _state.has_power(machine) else "stop the job first")
	rent_key.tooltip_text = problem
	rent_key.detail = "%s a day" % UiKit.money(rent_a_day(_state, machine))
	if problem.is_empty():
		rent_key.tooltip_text = rent_help(_state, machine)
		if machine.load_watts > machine.supply_watts:
			rent_key.detail = "weak supply"
			rent_key.tooltip_text = "The power supply gives %d W, but this PC needs %d W at work. It turns off." % [
				roundi(machine.supply_watts), roundi(machine.load_watts)]


func _on_stop() -> void:
	var run: TrainingRun = _state.find_run(machine_id)
	if run == null:
		_state.stop(machine_id)
		return
	if run.machine_ids.size() > 1 or _state.shift_plan.of_model(run.model.id) != null:
		# The run goes on with the others or in the next night, so there is nothing to lose.
		_state.stop(machine_id)
		return
	ask.ask("Stop the training of %s? You lose this model and its progress." % run.model.name,
			"Stop it", func() -> void: _state.stop(machine_id))


func _on_sell() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	ask.ask("Sell %s with all of its parts for %s?" % [
		machine.name, UiKit.money(_state.machine_value(machine))], "Sell it",
			func() -> void: sale_wanted.emit())


func _key(caption: String, action: Callable) -> PaperButton:
	var made: PaperButton = PaperButton.new()
	made.caption = caption
	made.pressed.connect(action)
	_keys.add_child(made)
	return made
