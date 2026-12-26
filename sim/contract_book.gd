class_name ContractBook
extends RefCounted
## The offers of the companies. Each one is a pure function of the seed of the game and of its
## number, as the faults in `FaultBook`.

## The keys of `contracts.json`.
const CUSTOMERS: Array[String] = [
	"carpet", "dentist", "parking", "aquarium", "elevator", "notary", "bakery", "museum",
	"weather", "piano", "umbrella", "crossword",
]
## The first offer comes this many days after the move, and it stays until the player takes it.
const FIRST_DAYS: int = 3
const FIRST_USERS: int = 200
const FIRST_QUALITY: int = 45
## The days between two offers, and by how many days one can come earlier or later.
const EVERY_DAYS: int = 45
const SPREAD_DAYS: int = 8
## An offer stays for this many days.
const OPEN_DAYS: int = 20
const MOST_USERS: int = 500
## The service starts this many days after the signature.
const SETUP_DAYS: int = 3
const MOST_QUALITY: int = 80


## The offer with this number, from 0. `best` is the best quality that the company has. The next
## contract can want a little more.
static func offer(seed_value: int, number: int, best: float) -> Contract:
	var rng: RandomNumberGenerator = _rng("contract %d %d" % [seed_value, number])
	var made: Contract = Contract.new()
	made.customer = _customer(seed_value, number)
	made.users = FIRST_USERS
	made.quality = FIRST_QUALITY
	if number > 0:
		made.users = rng.randi_range(FIRST_USERS / 50, MOST_USERS / 50) * 50
		var top: int = clampi(floori(best / 5.0) * 5 + 5, FIRST_QUALITY, MOST_QUALITY)
		made.quality = rng.randi_range(maxi(FIRST_QUALITY, top - 15) / 5, top / 5) * 5
	return made


## The days from the offer with this number to the next one. `every` is less with a salesperson.
static func days_to_next(seed_value: int, number: int, every: int = EVERY_DAYS) -> int:
	var spread: int = SPREAD_DAYS * every / EVERY_DAYS
	return every + _rng("wait %d %d" % [seed_value, number]).randi_range(-spread, spread)


## No customer comes again before all of the others came.
static func _customer(seed_value: int, number: int) -> String:
	var rng: RandomNumberGenerator = _rng("customers %d %d" % [seed_value, number / CUSTOMERS.size()])
	var left: Array[String] = CUSTOMERS.duplicate()
	for step: int in number % CUSTOMERS.size():
		left.remove_at(rng.randi_range(0, left.size() - 1))
	return left[rng.randi_range(0, left.size() - 1)]


static func _rng(words: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(words)
	return rng
