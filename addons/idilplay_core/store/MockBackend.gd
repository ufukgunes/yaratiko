class_name MockBackend
extends StoreBackend
## A pretend store for the editor, debug builds and tests: no payment at all.
## Store.gd never picks it in a release build.

## Display prices by price tier (Store.PRODUCTS); the real ones come from the store.
const PRICES := {"low": "₺69,99", "lowest": "₺39,99", "bundle": "₺199,99"}

var delay := 0.6
## Tests: the next purchase fails for this reason ("" : it goes through).
var fail_next := ""
## Tests: the next purchase waits for a grown-up's OK (purchase_pending).
var pend_next := false
## Tests: what a restore finds besides what is already owned.
var restorable: Array = []
## product id -> price tier, from Store.
var tiers := {}


func backend_name() -> String:
	return "mock"


func start(ids: PackedStringArray) -> void:
	super.start(ids)
	var prices := {}
	for id in ids:
		prices[id] = PRICES.get(tiers.get(id, "low"), "")
	prices_updated.emit.call_deferred(prices)
	ready_changed.emit.call_deferred(true)


func purchase(product_id: String) -> void:
	await _wait()
	if fail_next != "":
		var r := fail_next
		fail_next = ""
		purchase_failed.emit(product_id, r)
	elif pend_next:
		pend_next = false
		purchase_pending.emit(product_id)
	else:
		purchased.emit(product_id)


## (at once: the store's answer is already there when the button's press is over)
func restore() -> void:
	if not restorable.is_empty():
		owned_list.emit(restorable.duplicate(), false)
		restorable.clear()
	restore_done.emit()


func _wait() -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	else:
		await get_tree().process_frame
