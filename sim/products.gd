class_name Products
extends GameArea
## The models that are not a chat: code, images, a voice, and video. One model of each type can be on sale at the same
## time as the live chat model. Each one has its own users, its own price, and its own PCs, which have the job `HOST`.

class Product:
	var type: String
	var model_id: int
	## Dollars for each user and month.
	var price: float
	var users: float = 0.0


## In the order of their release.
var list: Array[Product] = []


func key() -> String:
	return "products"


## Null if no model of this type is on sale.
func find(type_id: String) -> Product:
	for product: Product in list:
		if product.type == type_id:
			return product
	return null


## The model of the player that is on sale in this type, or null.
func model_of(state: GameState, type_id: String) -> AiModel:
	var product: Product = find(type_id)
	return null if product == null else state.find_model(product.model_id)


# ---------------------------------------------------------------- the numbers

static func fair_price(model: AiModel) -> float:
	return Market.fair_price(model.quality) * ModelType.of(model.recipe.type).price


## The users that want this product at its price.
func target_users(state: GameState, product: Product) -> float:
	var model: AiModel = state.find_model(product.model_id)
	var type: ModelType = ModelType.of(product.type)
	var here: Standing = state.standing()
	var usual: float = state.rivals().usual if state.rivals() != null else model.quality
	var by_quality: float = Crowd.quality_factor(model.quality, usual, state.hour / 24)
	var crowd: float = Crowd.wanted(product.price / fair_price(model), by_quality, here.trust, here.fame) if here != null else 1.0
	return Market.target_users(model.quality, product.price / type.price) * type.customers * crowd


## The users that its PCs can serve now. The rooms must have the temperature of this hour.
func _capacity_now(state: GameState, product: Product) -> float:
	var bandwidth: float = 0.0
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.HOST and machine.product == product.type and machine.is_on:
			bandwidth += machine.bandwidth_gbs * RoomPower.speed_factor(machine.temperature(state.find_site(machine.site_id).room_c))
	return _room(state.find_model(product.model_id), bandwidth) * state.effect("serve_users")


static func _room(model: AiModel, bandwidth_gbs: float) -> float:
	return Market.capacity(bandwidth_gbs, model.work_b())


## The users of a model that one PC can serve.
static func room_on(model: AiModel, machine: Machine) -> float:
	return _room(model, machine.bandwidth_gbs)


func capacity(state: GameState, product: Product) -> float:
	state._read_rooms()
	return _capacity_now(state, product)


## The room of the internet line that the users of the chat and of the other products leave.
func line_room(state: GameState, product: Product) -> float:
	var used: float = state.users
	for other: Product in list:
		if other != product:
			used += other.users
	return maxf(state.line_users() - used, 0.0)


func paying_users(state: GameState, product: Product) -> float:
	return minf(product.users, _limit(state, product))


func _limit(state: GameState, product: Product) -> float:
	return minf(minf(target_users(state, product), _capacity_now(state, product)), line_room(state, product))


func step(state: GameState) -> void:
	for product: Product in list:
		var limit: float = _limit(state, product)
		product.users = Market.next_users(product.users, limit, state.user_growth())
		var money: float = Market.income(minf(product.users, limit), product.price)
		if money > 0.0:
			state._pay("products", money)


func profit_per_hour(state: GameState) -> float:
	var sum: float = 0.0
	for product: Product in list:
		sum += Market.income(paying_users(state, product), product.price)
	return sum


# ---------------------------------------------------------------- the commands of the player

## Why this model cannot take the place of the model of its type, or an empty text.
func release_problem(state: GameState, model: AiModel) -> String:
	var product: Product = find(model.recipe.type)
	if product == null:
		return ""
	if product.model_id == model.id:
		return "%s is already released." % model.name
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.HOST and machine.product == product.type:
			var problem: String = JobRules.fit_problem(state, model, machine)
			if not problem.is_empty():
				return problem + " You must stop this machine first."
	return ""


func release(state: GameState, model: AiModel) -> String:
	var problem: String = release_problem(state, model)
	if not problem.is_empty():
		return problem
	var product: Product = find(model.recipe.type)
	if product == null:
		product = Product.new()
		product.type = model.recipe.type
		product.price = roundf(fair_price(model))
		list.append(product)
	product.model_id = model.id
	return state._done()


func set_price(state: GameState, type_id: String, value: float) -> String:
	if find(type_id) == null:
		return "No model of this type is on sale."
	if not (is_finite(value) and value >= GameState.PRICE_MIN and value <= GameState.PRICE_MAX):
		return "The price must be a number from %s to %s." % [Money.text(GameState.PRICE_MIN), Money.text(GameState.PRICE_MAX)]
	if value != find(type_id).price:
		state.crew().did(Crew.PRICE, state.hour)
	find(type_id).price = value
	return state._done()


## Why this PC cannot serve the model of this type, or an empty text.
func host_problem(state: GameState, machine_id: int, type_id: String) -> String:
	var problem: String = JobRules._job_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	if find(type_id) == null:
		return "No model of the type %s is on sale." % ModelType.of(type_id).name
	return JobRules._port_problem(state, state.find_machine(machine_id)) if not JobRules._port_problem(state, state.find_machine(machine_id)).is_empty() \
			else JobRules.fit_problem(state, model_of(state, type_id), state.find_machine(machine_id))


## If the power supply is too small, the command succeeds, but the machine turns off at once
## with the event `supply_overload`.
func host(state: GameState, machine_id: int, type_id: String) -> String:
	var problem: String = host_problem(state, machine_id, type_id)
	if not problem.is_empty():
		return problem
	state.find_machine(machine_id).product = type_id
	JobRules._start_job(state, state.find_machine(machine_id), Machine.Job.HOST)
	return state._done()


# ---------------------------------------------------------------- the save

func to_dict() -> Dictionary:
	return {"list": list.map(func(one: Product) -> Dictionary:
		return {"type": one.type, "model_id": one.model_id, "price": one.price, "users": one.users})}


func read(data: Dictionary, state: GameState) -> void:
	list.clear()
	var reader: SaveReader = SaveReader.new()
	for entry: Dictionary in reader.dictionaries(data, "list"):
		var one: SaveReader = SaveReader.new()
		var made: Product = Product.new()
		made.type = one.text(entry, "type")
		made.model_id = one.integer(entry, "model_id", 1, GameState.MAX_COUNT)
		made.price = one.number(entry, "price", GameState.PRICE_MIN, GameState.PRICE_MAX)
		made.users = one.number(entry, "users", 0.0, 1e12)
		var model: AiModel = state.find_model(made.model_id)
		if one.ok and made.type != ModelType.CHAT and model != null and model.recipe.type == made.type and find(made.type) == null:
			list.append(made)
	# A PC whose product is gone has no work.
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.HOST and find(machine.product) == null:
			machine.job = Machine.Job.IDLE
			machine.product = ""
