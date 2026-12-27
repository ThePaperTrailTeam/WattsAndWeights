class_name PlanBook
extends RefCounted
## The server plans of the company. `GameState` has the
## commands, and this class has their rules. It changes no money and no machine.

const MAX_PLANS: int = 8

var plans: Array[ServerPlan] = []
## What did not survive a load, for the player. Empty if all is good.
var lost_text: String = ""


## Null if there is no plan with this id.
func find(plan_id: int) -> ServerPlan:
	for plan: ServerPlan in plans:
		if plan.id == plan_id:
			return plan
	return null


## The plan with exactly these parts, or null.
func find_parts(ids: Array[String]) -> ServerPlan:
	var key: String = ServerPlan.key_of(ids)
	for plan: ServerPlan in plans:
		if plan.key() == key:
			return plan
	return null


## Why this name is not good for a plan, or an empty text. `own` is the plan that has the name already.
func name_problem(name: String, own: ServerPlan = null) -> String:
	var clean: String = ServerPlan.clean(name)
	if clean.is_empty():
		return "Give the plan a name."
	for plan: ServerPlan in plans:
		if plan != own and plan.name.to_lower() == clean.to_lower():
			return "You have a plan with the name %s already." % plan.name
	return ""


## Why these parts do not make one more plan, or an empty text.
func save_problem(build: PcBuild, name: String) -> String:
	for issue: BuildIssue in build.issues():
		if issue.blocks:
			return issue.message
	if not GameState.needs_rack(build):
		return "The hall takes only PCs with a server case or a rack case."
	var same: ServerPlan = find_parts(ServerPlan.ids_of(build))
	if same != null:
		return "The plan %s has the same parts." % same.name
	if plans.size() >= MAX_PLANS:
		return "The book holds %d plans. Delete one first." % MAX_PLANS
	return name_problem(name)


func plans_to_list() -> Array:
	return plans.map(func(plan: ServerPlan) -> Dictionary: return plan.to_dict())


## Reads the list of a save. An older save has none. An entry that is damaged, or that the
## company of `state` cannot have, goes away, and `lost_text` says so. Never makes a save unreadable.
static func from_lists(plan_list: Variant, state: GameState) -> PlanBook:
	var book: PlanBook = PlanBook.new()
	var lost_plans: int = 0
	for entry: Variant in (plan_list as Array if plan_list is Array else []):
		var plan: ServerPlan = ServerPlan.from_dict(entry) if entry is Dictionary else null
		if plan == null or not book._can_keep_plan(plan, state):
			lost_plans += 1
		else:
			book.plans.append(plan)
	if lost_plans > 0:
		book.lost_text = "%d of your server plans cannot be built any more." % lost_plans
	return book


func _can_keep_plan(plan: ServerPlan, state: GameState) -> bool:
	return state.has_hall() and plan.id < state._next_id and find(plan.id) == null \
			and _is_server(plan.part_ids, state) and save_problem(GameState._build_from(plan.part_ids, state.catalog), plan.name).is_empty()


## True if the game has all of these parts, and they make a PC for the hall.
static func _is_server(ids: Array[String], state: GameState) -> bool:
	var build: PcBuild = GameState._build_from(ids, state.catalog)
	return build != null and build.can_start() and GameState.needs_rack(build)
