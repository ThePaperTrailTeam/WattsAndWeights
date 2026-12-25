class_name GarageSum
extends RefCounted
## The money that a garage makes in one day when all its users are there. A strategy asks it many
## times "what if", so it is a list of numbers and not a copy of the game. It uses the formulas of
## `Market` and `RoomPower`.

## A garage that needs more watts than the breaker holds.
const TRIPS: float = -INF

## The numbers of each PC, one after the other.
var speeds: PackedFloat64Array = PackedFloat64Array()
var bands: PackedFloat64Array = PackedFloat64Array()
var watts: PackedFloat64Array = PackedFloat64Array()
## The PC that trains and makes no money, or -1.
var training: int = -1
var can_rent: bool = true
var can_serve: bool = true
## The live model. With no quality, there is no model.
var quality: float = 0.0
var params_b: float = 0.0
## True for a player who asks for more money when the PCs or the line carry fewer users.
var is_price_exact: bool = true
## The price of the other players, as a share of the fair price.
var price_share: float = 1.0
var line: LinePlan
## The second line, or null.
var second: LinePlan = null
var equipment: Equipment = Equipment.new()
## The changes from the items on the desk.
var room_buff: float = 0.0
var idle_buff: float = 0.0

## The answers of the last `net`: the job of each PC, the price, the users, and what stops more
## of them, as in `GameState.user_limit`.
var jobs: Array[Machine.Job] = []
var price: float = 0.0
var users: float = 0.0
var limit: String = ""


static func of(state: GameState) -> GarageSum:
	var sum: GarageSum = GarageSum.new()
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.TRAIN:
			sum.training = sum.speeds.size()
		sum.add_pc(machine)
	var model: AiModel = state.live_model()
	if model != null:
		sum.quality = model.quality
		sum.params_b = model.params_b
	sum.line = state.internet.plan()
	sum.second = state.internet.plans.second() if state.internet.has_second else null
	sum.equipment = equipment_of(state.items, state.item_catalog)
	sum.room_buff = state.buff("room_heat")
	sum.idle_buff = state.buff("idle_watts")
	return sum


static func equipment_of(ids: Array[String], shop: ItemCatalog) -> Equipment:
	var owned: Array[StoreItem] = []
	for id: String in ids:
		owned.append(shop.find(id))
	return Equipment.of(owned)


## The copy shares the line and the equipment, which do not change.
func copy() -> GarageSum:
	var other: GarageSum = GarageSum.new()
	for field: String in [
			"training", "can_rent", "can_serve", "quality", "params_b", "is_price_exact",
			"price_share", "line", "second", "equipment", "room_buff", "idle_buff"]:
		other.set(field, get(field))
	# Two variables can share one packed array.
	other.speeds = speeds.duplicate()
	other.bands = bands.duplicate()
	other.watts = watts.duplicate()
	return other


func add_pc(machine: Machine) -> void:
	speeds.append(machine.work_tflops())
	bands.append(machine.bandwidth_gbs)
	watts.append(machine.load_watts)


func change_pc(index: int, machine: Machine) -> void:
	speeds[index] = machine.work_tflops()
	bands[index] = machine.bandwidth_gbs
	watts[index] = machine.load_watts


## The dollars of one day with the best jobs. The mean loss of the outages is in it.
func net() -> float:
	var order: Array[int] = _serving_order()
	var most: int = 0
	if can_serve and quality > 0.0:
		most = mini(order.size(), Internet.ROUTER_PORTS + equipment.ports)
	var best: float = TRIPS
	var best_count: int = 0
	for count: int in most + 1:
		var money: float = _net_with(order, count)
		# One more PC that serves must bring real money.
		if money > best + 0.001:
			best = money
			best_count = count
	_net_with(order, best_count)
	return best


## The PCs that do not train. The first ones lose the least rent for their users.
func _serving_order() -> Array[int]:
	var order: Array[int] = []
	for i: int in speeds.size():
		if i != training and speeds[i] > 0.0:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var left: float = bands[a] * speeds[b]
		var right: float = bands[b] * speeds[a]
		return a < b if is_equal_approx(left, right) else left > right)
	return order


## The money when the first `count` PCs of `order` serve, and the others rent out.
func _net_with(order: Array[int], count: int) -> float:
	jobs.clear()
	for i: int in speeds.size():
		jobs.append(Machine.Job.TRAIN if i == training else Machine.Job.IDLE)
	for place: int in order.size():
		if place < count:
			jobs[order[place]] = Machine.Job.SERVE
		elif can_rent:
			jobs[order[place]] = Machine.Job.RENT
	var draw: float = 0.0
	for i: int in watts.size():
		draw += watts[i] if jobs[i] != Machine.Job.IDLE \
				else watts[i] * Machine.IDLE_SHARE * (1.0 + idle_buff)
	if draw + equipment.watts > RoomPower.LIMIT_W + equipment.limit_w:
		return TRIPS
	var room_c: float = RoomPower.temperature(draw, (1.0 + room_buff) * (1.0 - equipment.room_cut) - 1.0)
	var rent: float = 0.0
	var bandwidth: float = 0.0
	for i: int in jobs.size():
		if jobs[i] == Machine.Job.RENT:
			rent += Market.rent(speeds[i]) * _factor(i, room_c)
		elif jobs[i] == Machine.Job.SERVE:
			bandwidth += bands[i] * _factor(i, room_c)
	return 24.0 * (rent + _income(bandwidth) - Market.electricity(draw + equipment.watts) - _fee())


func _factor(index: int, room_c: float) -> float:
	return RoomPower.speed_factor(minf(room_c + Machine.BUSY_C
			+ Machine.BUSY_C_PER_WATT * (1.0 - equipment.machine_cut) * watts[index], Machine.HOTTEST_C))


func _fee() -> float:
	return line.fee_per_hour() + (0.0 if second == null else second.fee_per_hour())


## The dollars of the users in one hour.
func _income(bandwidth: float) -> float:
	users = 0.0
	price = 0.0
	limit = "demand"
	if not (quality > 0.0 and bandwidth > 0.0):
		return 0.0
	var pcs: float = Market.capacity(bandwidth, params_b)
	var room: float = minf(pcs, line.users())
	price = _price_for(room)
	var demand: float = Market.target_users(quality, price)
	users = minf(demand, room)
	if room < Market.target_users(quality, Market.fair_price(quality)):
		limit = "pcs" if pcs < line.users() else "line"
	var share: float = outage_share(line)
	var in_outage: float = 0.0 if second == null else minf(users, second.users())
	return Market.income(users * (1.0 - share) + in_outage * share, price)


## The price that gives the most money when only `room` users can come.
func _price_for(room: float) -> float:
	var fair: float = Market.fair_price(quality)
	if not is_price_exact:
		return clampf(fair * price_share, GameState.PRICE_MIN, GameState.PRICE_MAX)
	# At a price of zero, the demand is the highest. The demand falls with the logarithm of the price.
	var at_fair: float = Market.target_users(quality, fair)
	if room >= at_fair:
		return fair
	return clampf(fair * (1.0 + log(at_fair / room)), GameState.PRICE_MIN, GameState.PRICE_MAX)


## The part of the time in which a line is out.
static func outage_share(plan: LinePlan) -> float:
	if plan.outage_days == 0:
		return 0.0
	return (plan.outage_low + plan.outage_high) / 2.0 / (plan.outage_days * 24.0)
