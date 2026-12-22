class_name StoreItem
extends RefCounted
## One thing for the desk or the work computer. `ItemCatalog` checks the values.

var id: String
## One of `ItemCatalog.KINDS`.
var kind: String
var name: String
var price: float
## One of `Buffs.VALUES`, or an empty text for an item with no buff.
var value: String
## The share that the item adds to its value, such as 0.02 for 2 percent more.
var amount: float


## A field that is absent becomes an empty text or zero.
static func from_dict(d: Dictionary) -> StoreItem:
	var item: StoreItem = StoreItem.new()
	item.id = d.get("id", "")
	item.kind = d.get("kind", "")
	item.name = d.get("name", "")
	item.price = d.get("price", 0.0)
	item.value = d.get("value", "")
	item.amount = d.get("amount", 0.0)
	return item
