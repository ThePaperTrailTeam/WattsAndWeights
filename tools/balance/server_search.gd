class_name ServerSearch
extends RefCounted
## The servers that make sense in the hall on one day: for each card and each number of cards, the cheapest
## parts that fit. One of them has a processor that feeds the cards, and one has the cheapest processor.

## The groups of cards that a style of play can buy.
const CONSUMER: String = "consumer"
const WORKSTATION: String = "workstation"
const SERVER: String = "server"
const MOST_CARDS: int = 4
## More memory than this in the PC gives nothing for the models that a hall trains.
const MOST_PC_GB: float = 256.0

## Each one has `ids`, `price` of a copy, `watts`, `work` in TFLOPS, `bandwidth`, `memory`, and `card`.
var servers: Array[Dictionary] = []

static var _known: Dictionary[String, ServerSearch] = {}


## The search for the shop of this day. `drive_gb` is the text that each server holds for a training.
static func on(date: String, parts: Catalog, group: String, drive_gb: float) -> ServerSearch:
	var shop: Dictionary[String, Array] = {}
	var newest: String = ""
	for type: String in PcBuild.SLOTS:
		shop[type] = parts.for_hall(type).filter(func(part: Part) -> bool: return part.is_on_sale(date))
		shop[type].sort_custom(func(a: Part, b: Part) -> bool:
			return a.price < b.price or (a.price == b.price and a.id < b.id))
		for part: Part in shop[type]:
			newest = maxs(newest, part.launch)
	var key: String = "%d %s %s %d" % [parts.get_instance_id(), newest, group, roundi(drive_gb)]
	if not _known.has(key):
		var made: ServerSearch = ServerSearch.new()
		made._read(shop, group, drive_gb)
		_known[key] = made
	return _known[key]


static func maxs(a: String, b: String) -> String:
	return a if a > b else b


## The group of a card. A card with no fan of its own is for a server, and a card with the memory of a
## workstation has a price that no player of games pays.
static func group_of(card: Part) -> String:
	if card.is_server():
		return SERVER
	return WORKSTATION if card.name.begins_with("RTX") or card.name.contains("PRO") else CONSUMER


func _read(shop: Dictionary[String, Array], group: String, drive_gb: float) -> void:
	for card: Part in shop["gpu"]:
		if group_of(card) != group or card.num("vram_gb") < 16.0:
			continue
		for count: int in range(1, MOST_CARDS + 1):
			var speed: float = ModelMath.asked_tflops(card.num("tflops") * card.num("efficiency"), card.is_server()) * float(count)
			for cores: int in [0, ModelMath.cores_for(speed)]:
				var build: PcBuild = _cheapest(shop, card, count, cores, drive_gb)
				if build == null:
					continue
				var machine: Machine = Machine.new()
				machine.build = build
				servers.append({
					"ids": ServerPlan.ids_of(build), "price": PlanBook.copy_price(build), "watts": machine.load_watts,
					"work": machine.work_tflops(), "bandwidth": machine.bandwidth_gbs, "memory": machine.usable_memory_gb(),
					"card": card.id, "count": count,
				})


## The cheapest server with these cards. Null if no server takes them. The parts of `shop` are in the order
## of their price, so the first part that fits is the cheapest one.
func _cheapest(shop: Dictionary[String, Array], card: Part, count: int, cores: int, drive_gb: float) -> PcBuild:
	var best: PcBuild = null
	var best_price: float = INF
	var memory: float = minf(card.num("vram_gb") * float(count) * ModelMath.PC_GB_FOR_CARD_GB, MOST_PC_GB)
	for board: Part in shop["motherboard"]:
		if board.num("pcie_slots") < float(count):
			continue
		var cpu: Part = _first(shop["cpu"], func(part: Part) -> bool:
			return part.text("socket") == board.text("socket") and part.num("cores") >= float(cores))
		var cooler: Part = null if cpu == null else _first(shop["cooler"], func(part: Part) -> bool:
			return (part.specs["sockets"] as Array).has(cpu.text("socket")) and part.num("height_mm") <= 155.0)
		if cooler == null or board.price + cpu.price + cooler.price >= best_price:
			continue
		var kits: Array[Part] = _fill(shop["memory"].filter(func(part: Part) -> bool:
			return part.num("ddr") == board.num("ddr")), memory, "sticks", board.num("memory_slots"))
		var drives: Array[Part] = _fill(shop["storage"], drive_gb, "", float(PcBuild.LOOSE_DRIVES))
		if kits.is_empty() or drives.is_empty():
			continue
		for box: Part in shop["case"]:
			if not box.is_server():
				continue
			var build: PcBuild = PcBuild.new()
			var parts: Array[Part] = [box, board, cpu, cooler]
			parts.append_array(kits)
			parts.append_array(drives)
			for i: int in count:
				parts.append(card)
			if not parts.all(func(part: Part) -> bool: return build.place(part) == null):
				continue
			var supplies: Array[Part] = _fill(shop["psu"], build.load_watts(), "", maxf(box.num("supply_places"), 1.0), "capacity_w")
			if supplies.is_empty() or not supplies.all(func(part: Part) -> bool: return build.place(part) == null):
				continue
			if build.price() < best_price:
				best = build
				best_price = build.price()
	return best


static func _first(parts: Array, is_good: Callable) -> Part:
	for part: Part in parts:
		if is_good.call(part):
			return part
	return null


## The cheapest set of equal parts that together have this size. `places` limits the sum of `use`, or
## the number of the parts.
static func _fill(parts: Array, size: float, use: String, places: float, value: String = "size_gb") -> Array[Part]:
	var best: Array[Part] = []
	var best_price: float = INF
	for part: Part in parts:
		var count: int = maxi(ceili(size / part.num(value)), 1)
		var used: float = float(count) * (1.0 if use.is_empty() else part.num(use))
		if used <= places and part.price * float(count) < best_price:
			best_price = part.price * float(count)
			best = []
			for i: int in count:
				best.append(part)
	return best
