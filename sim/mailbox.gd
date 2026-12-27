class_name Mailbox
extends RefCounted
## The mail of the player. A mail has a key and values, and the screen makes the text of them.
## A mail has `id`, `key`, `values`, `hour`, `is_read`, and `variant`. The screen selects one
## of the texts for the key with `variant`, so the text of a mail never changes.

## The mailbox removes the oldest mail when there are more.
const MAX_MAILS: int = 60
const MAX_VARIANT: int = 999
## The player pays for the office in the first mail and for the hall in the second one, and answers the question of
## Robin in the third one, so the mailbox never removes them.
const OFFICE_OFFER: String = "office_offer"
const HALL_OFFER: String = "hall_offer"
const KEPT: Array[String] = [OFFICE_OFFER, HALL_OFFER, Story.QUESTION]

## From the oldest to the newest.
var _mails: Array[Dictionary] = []
var _next_id: int = 1
## Not the generator of the game, so a mail does not change what happens in the game.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func create(seed_value: int) -> Mailbox:
	var box: Mailbox = Mailbox.new()
	box._rng.seed = hash("mail %d" % seed_value)
	return box


## A bad value sets `read.ok` to false. No mail is newer than the hour `now`.
static func from_dict(d: Dictionary, now: int, read: SaveReader) -> Mailbox:
	var box: Mailbox = Mailbox.new()
	box._rng.seed = read.big_integer(d, "seed")
	box._rng.state = read.big_integer(d, "rng_state")
	box._next_id = read.integer(d, "next_id", 1, GameState.MAX_COUNT)
	var last_id: int = 0
	for entry: Dictionary in read.dictionaries(d, "mails"):
		last_id = read.integer(entry, "id", last_id + 1, box._next_id - 1)
		var values: Dictionary = read.dictionary(entry, "values").duplicate()
		for value: Variant in values.values():
			if not (value is String or value is int):
				read.ok = false
		box._mails.append({
			"id": last_id, "key": read.text(entry, "key"), "values": values,
			"hour": read.integer(entry, "hour", 0, now), "is_read": read.flag(entry, "is_read"),
			"variant": read.integer(entry, "variant", 0, MAX_VARIANT),
		})
	return box


func to_dict() -> Dictionary:
	return {
		"seed": str(_rng.seed), "rng_state": str(_rng.state), "next_id": _next_id,
		"mails": mails(),
	}


## The values are texts and whole numbers. With a `variant` below zero, the mail gets a random
## one.
func add(key: String, values: Dictionary, hour: int, variant: int = -1) -> void:
	_mails.append({
		"id": _next_id, "key": key, "values": values.duplicate(), "hour": hour, "is_read": false,
		"variant": random(0, MAX_VARIANT) if variant < 0 else variant,
	})
	_next_id += 1
	if _mails.size() > MAX_MAILS:
		var oldest: int = 0
		while oldest < _mails.size() - 1 and KEPT.has(_mails[oldest]["key"]):
			oldest += 1
		_mails.remove_at(oldest)


## A random number for a variant. The limits are part of the range.
func random(low: int, high: int) -> int:
	return _rng.randi_range(low, high)


## All mails, from the oldest to the newest. The list is a copy.
func mails() -> Array[Dictionary]:
	return _mails.duplicate(true)


## Marks a mail as read. It does nothing if no mail has this id.
func read(id: int) -> void:
	for mail: Dictionary in _mails:
		if mail["id"] == id:
			mail["is_read"] = true


## The number of mails that the player did not read.
func unread() -> int:
	var count: int = 0
	for mail: Dictionary in _mails:
		if not mail["is_read"]:
			count += 1
	return count
