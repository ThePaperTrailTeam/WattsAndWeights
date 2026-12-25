class_name StoreItem
extends RefCounted
## One thing for the desk, the work computer, or the garage. `ItemCatalog` checks the values.

var id: String
## One of `ItemCatalog.KINDS`.
var kind: String
var name: String
var price: float
## One of `Buffs.VALUES`, or an empty text for an item with no buff.
var value: String
## The share that the item adds to its value, such as 0.02 for 2 percent more.
var amount: float
## Only for the kind `garage`. `Equipment` says what these values do.
var room_cut: float
var machine_cut: float
var watts: float
var limit_w: float
var ports: int


## A field that is absent becomes an empty text or zero.
static func from_dict(d: Dictionary) -> StoreItem:
	var item: StoreItem = StoreItem.new()
	item.id = d.get("id", "")
	item.kind = d.get("kind", "")
	item.name = d.get("name", "")
	item.price = d.get("price", 0.0)
	item.value = d.get("value", "")
	item.amount = d.get("amount", 0.0)
	item.room_cut = d.get("room_cut", 0.0)
	item.machine_cut = d.get("machine_cut", 0.0)
	item.watts = d.get("watts", 0.0)
	item.limit_w = d.get("limit_w", 0.0)
	item.ports = int(d.get("ports", 0))
	return item
