class_name StoreBackend
extends Node
## idilplay_core · the interface of a store backend (shared with Fokurdi).
## Store.gd uses only these signals and methods. Every product is a one-time
## (non-consumable) purchase. This base class is also the "no store" backend
## of a release build without a store plugin: nothing is ever sold.

signal ready_changed(ready: bool)
signal prices_updated(prices: Dictionary)       # product id -> local price text
signal purchased(product_id: String)            # paid: open the content
signal purchase_pending(product_id: String)     # waiting (cash payment, a family's OK): not yet
signal purchase_failed(product_id: String, reason: String)
signal owned_list(product_ids: Array, authoritative: bool)  # what the store says is owned
signal restore_done

var product_ids: PackedStringArray = PackedStringArray()


func backend_name() -> String:
	return "none"


func start(ids: PackedStringArray) -> void:
	product_ids = ids


func purchase(product_id: String) -> void:
	purchase_failed.emit(product_id, "unavailable")


func restore() -> void:
	restore_done.emit()
