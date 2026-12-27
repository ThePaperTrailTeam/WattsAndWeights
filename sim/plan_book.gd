class_name PlanBook
extends RefCounted
## The server plans of the company, and the copies that are on their way to the hall. `GameState` has the
## commands, and this class has their rules. It changes no money and no machine.

const MAX_PLANS: int = 8
## What the builder gets for each copy: a day of work, a test, and the way to the rack. It is much less than
## the parts of a server, so the player pays for the clicks that a copy saves, and not for a different server.
const BUILD_FEE: float = 250.0
## The copies come on the morning of this day after the order. A part comes one day after it.
const DELIVERY_DAYS: int = 2

var plans: Array[ServerPlan] = []
## The orders in the order of their delivery.
var orders: Array[CopyOrder] = []
## What did not survive a load, for the player. Empty if all is good.
var lost_text: String = ""
## The money of the orders that did not survive a load.
var lost_money: float = 0.0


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


## This name if no plan has it, or the same name with the next free number.
func free_name(name: String) -> String:
	var first: String = ServerPlan.clean(name)
	var made: String = first if not first.is_empty() else "Plan"
	var number: int = 1
	while not name_problem(made).is_empty():
		number += 1
		made = "%s %d" % [ServerPlan.clean(first.left(ServerPlan.NAME_LENGTH - 3)), number]
	return made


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


## True if a copy that is on its way has this place of the hall.
func holds(rack: int, slot: int) -> bool:
	return order_at(rack, slot) != null


## The order whose copy comes to this place of the hall, or null.
func order_at(rack: int, slot: int) -> CopyOrder:
	for order: CopyOrder in orders:
		if order.places.has(Vector2i(rack, slot)):
			return order
	return null


## The number of copies that are on their way.
func waiting() -> int:
	var count: int = 0
	for order: CopyOrder in orders:
		count += order.places.size()
	return count


## The number of copies with these parts that are on their way.
func waiting_of(plan: ServerPlan) -> int:
	var count: int = 0
	for order: CopyOrder in orders:
		if ServerPlan.key_of(order.part_ids) == plan.key():
			count += order.places.size()
	return count


## The morning of the delivery for an order at this hour.
static func delivery_hour(hour: int) -> int:
	return (hour / 24 + DELIVERY_DAYS) * 24 + GameState.DELIVERY_HOUR


## The price of the parts of one copy on this day, and the fee.
static func copy_price(build: PcBuild) -> float:
	return build.price() + BUILD_FEE


func plans_to_list() -> Array:
	return plans.map(func(plan: ServerPlan) -> Dictionary: return plan.to_dict())


func orders_to_list() -> Array:
	return orders.map(func(order: CopyOrder) -> Dictionary: return order.to_dict())


## Reads the two lists of a save. An older save has none of them. An entry that is damaged, or that the
## company of `state` cannot have, goes away, and `lost_text` says so. Never makes a save unreadable.
static func from_lists(plan_list: Variant, order_list: Variant, state: GameState) -> PlanBook:
	var book: PlanBook = PlanBook.new()
	var lost_plans: int = 0
	for entry: Variant in (plan_list as Array if plan_list is Array else []):
		var plan: ServerPlan = ServerPlan.from_dict(entry) if entry is Dictionary else null
		if plan == null or not book._can_keep_plan(plan, state):
			lost_plans += 1
		else:
			book.plans.append(plan)
	var lost_orders: int = 0
	for entry: Variant in (order_list as Array if order_list is Array else []):
		var order: CopyOrder = CopyOrder.from_dict(entry) if entry is Dictionary else null
		if order != null and book._can_keep_order(order, state):
			book.orders.append(order)
			continue
		lost_orders += 1
		if order != null:
			book.lost_money += order.paid
	book.orders.sort_custom(func(a: CopyOrder, b: CopyOrder) -> bool: return a.hour < b.hour)
	var words: PackedStringArray = PackedStringArray()
	if lost_plans > 0:
		words.append("%d of your server plans cannot be built any more." % lost_plans)
	if lost_orders > 0:
		words.append("%d of your orders of servers cannot come.%s" % [lost_orders,
				" You get %s back." % Money.text(book.lost_money) if book.lost_money > 0.0 else ""])
	book.lost_text = " ".join(words)
	return book


func _can_keep_plan(plan: ServerPlan, state: GameState) -> bool:
	return state.has_hall() and plan.id < state._next_id and find(plan.id) == null \
			and _is_server(plan.part_ids, state) and save_problem(MachineRules._build_from(plan.part_ids, state.catalog), plan.name).is_empty()


func _can_keep_order(order: CopyOrder, state: GameState) -> bool:
	if not state.has_hall() or not _is_server(order.part_ids, state):
		return false
	if order.hour <= state.hour or order.hour > delivery_hour(state.hour) or order.hour % 24 != GameState.DELIVERY_HOUR:
		return false
	var hall: Site = state.find_site(Site.HALL)
	for index: int in order.places.size():
		var place: Vector2i = order.places[index]
		if hall.rack(place.x) == null or place.y > hall.kind.rack_places or order.places.find(place) != index \
				or holds(place.x, place.y) or state.machine_at(place.x, place.y, Site.HALL) != null:
			return false
	return true


## True if the game has all of these parts, and they make a PC for the hall.
static func _is_server(ids: Array[String], state: GameState) -> bool:
	var build: PcBuild = MachineRules._build_from(ids, state.catalog)
	return build != null and build.can_start() and GameState.needs_rack(build)
