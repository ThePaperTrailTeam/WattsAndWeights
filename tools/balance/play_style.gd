class_name PlayStyle
extends RefCounted
## How one player plays. The seed changes the values inside each style, so 40 careful players are
## 40 different persons.

const NAMES: Array[String] = ["careful", "greedy", "rental", "repairs", "new"]
## The third mail of the story tells about the rental. A new player reads it and tries the rental in
## this many days.
const MAIL_DAYS: int = 7

var name: String
## The random numbers of this player. The game has its own.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The player buys a thing that pays for itself in this many days.
var patience: float
## The cash that the player does not spend.
var reserve: float
## The days that a better model has to give its money back.
var horizon: float
## The player looks at the game each time after this many days.
var pause: int = 1
var does_rent: bool = true
var does_train: bool = true
var does_repair: bool = true
## True for a player who saves for the best thing. The others buy the best thing that they can pay.
var waits: bool = false
var is_price_exact: bool = false
var price_share: float = 1.0
## The error of the player about the worth of a thing: 0.5 is a guess from about half to double.
var error: float = 0.0
## A new player follows the notes, and finds the rental on this day. Day 0 is the first day.
var follows_notes: bool = false
var rent_day: int = 0


static func make(style: String, seed_value: int) -> PlayStyle:
	var made: PlayStyle = PlayStyle.new()
	made.name = style
	made.rng.seed = hash("style %s %d" % [style, seed_value])
	var rng: RandomNumberGenerator = made.rng
	match style:
		"careful":
			made.patience = rng.randf_range(50.0, 90.0)
			made.reserve = rng.randf_range(100.0, 400.0)
			made.horizon = rng.randf_range(120.0, 240.0)
			made.waits = true
			made.is_price_exact = true
		"greedy":
			made.patience = rng.randf_range(90.0, 200.0)
			made.reserve = rng.randf_range(0.0, 20.0)
			made.horizon = rng.randf_range(40.0, 120.0)
		"rental":
			made.patience = rng.randf_range(60.0, 150.0)
			made.reserve = rng.randf_range(0.0, 200.0)
			made.waits = rng.randf() < 0.5
			made.does_train = false
			made.does_repair = false
		"repairs":
			made.patience = rng.randf_range(60.0, 150.0)
			made.reserve = rng.randf_range(100.0, 300.0)
			made.does_train = false
			made.does_rent = false
		"new":
			made.patience = rng.randf_range(100.0, 300.0)
			made.reserve = rng.randf_range(0.0, 100.0)
			made.horizon = rng.randf_range(60.0, 180.0)
			made.pause = rng.randi_range(1, 3)
			made.price_share = rng.randf_range(0.8, 1.3)
			made.error = 0.5
			made.follows_notes = true
			made.rent_day = mini(rng.randi_range(20, 120), GameState.STORY_DAYS[2] - 1 + MAIL_DAYS)
	return made
