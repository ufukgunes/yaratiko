class_name AppStoreBackend
extends StoreBackend
## iOS StoreKit 2: hrk4649/godot_ios_plugin_iap 0.4.0 (MIT), built for Godot
## 4.7, installed under ios/plugins/ios-in-app-purchase/ (as in Fokurdi).
## The singleton "IOSInAppPurchase": request(kind, dictionary) returns 0 (sent)
## or 1 (invalid); every answer comes with the response(kind, data) signal (the
## formats are the plugin's SwiftClass.swift). The plugin emits the signal
## from StoreKit's own thread, so the connection is deferred: the handler runs
## on the main thread, between frames.
## Not yet tried on a real device with an App Store sandbox account.

const SINGLETON := "IOSInAppPurchase"

## Tests may hand in a fake; empty, start() takes the plugin's singleton.
var store: Object = null
## The plugin's error answer may carry no product id: the purchase under way then.
var _buying := ""
var _restoring := false
## The next entitlement list is fresh (after AppStore.sync() or a refund): it is
## the store's whole list even when empty.
var _fresh := false
var _have_prices := false


static func is_available() -> bool:
	return Engine.has_singleton(SINGLETON)


func backend_name() -> String:
	return "app_store"


func start(ids: PackedStringArray) -> void:
	super.start(ids)
	if store == null and Engine.has_singleton(SINGLETON):
		store = Engine.get_singleton(SINGLETON)
	if store == null:
		ready_changed.emit(false)
		return
	if not store.is_connected("response", _on_response):
		store.connect("response", _on_response, CONNECT_DEFERRED)
	# Transaction.updates: what finishes outside the app (a purchase a parent
	# approved later, a refund, a purchase on another device). Starts once; a
	# second request returns 1, harmlessly.
	_request("startUpdateTask", {})
	_request_products()
	# Transaction.currentEntitlements reads the signed records on the device: no internet needed.
	_request("purchasedProducts", {})
	ready_changed.emit(true)


func purchase(product_id: String) -> void:
	_buying = product_id
	if not _request("purchase", {"productID": product_id}):
		_buying = ""
		purchase_failed.emit(product_id, "app_store_error")


## Apple requires a "Restore purchases" button for one-time products.
## AppStore.sync() may ask for the Apple ID, so only that button calls it;
## the entitlement list is read after it.
func restore() -> void:
	if store == null:
		restore_done.emit()
		return
	_restoring = true
	if not _have_prices:
		_request_products()
	if not _request("appStoreSync", {}):
		_request("purchasedProducts", {})


## Prices that could not be fetched at start (no internet) are asked for again on return.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and store != null and not _have_prices:
		_request_products()


func _request_products() -> void:
	# an Array: the plugin's Variant -> NSObject conversion knows no PackedStringArray
	_request("products", {"productIDs": Array(product_ids)})


func _request(kind: String, data: Dictionary) -> bool:
	return store != null and int(store.call("request", kind, data)) == 0


func _on_response(kind: String, data: Dictionary) -> void:
	var result := String(data.get("result", ""))
	match kind:
		"products":
			if result != "success":
				push_warning("App Store products not fetched: %s" % data.get("error", ""))
				return
			var prices := {}
			for p in data.get("products", []):
				if p is Dictionary and String(p.get("displayPrice", "")) != "":
					prices[String(p.get("id", ""))] = String(p.displayPrice)
			_have_prices = not prices.is_empty()
			prices_updated.emit(prices)
		"purchase":
			_on_purchase(result, data)
		"purchasedProducts":
			var ids: Array = []
			for id in data.get("productIDs", []):
				ids.append(String(id))
			# An empty list may mean "nothing bought" as much as "no Apple ID /
			# not synced yet": the saved copy is only added to. A list with
			# something in it, or one after a sync, is whole: refunds close.
			owned_list.emit(ids, not ids.is_empty() or _fresh)
			_fresh = false
			if _restoring:
				_restoring = false
				restore_done.emit()
		"appStoreSync":
			if result != "success":
				push_warning("App Store sync failed: %s" % data.get("error", ""))
			_fresh = result == "success"
			if not _request("purchasedProducts", {}) and _restoring:
				_restoring = false
				restore_done.emit()


func _on_purchase(result: String, data: Dictionary) -> void:
	var pid := String(data.get("productID", ""))
	if pid == "":
		pid = _buying
	if pid == _buying:
		_buying = ""
	match result:
		"success":
			purchased.emit(pid)
		"pending":
			# Ask to Buy: once approved, "success" comes through Transaction.updates
			purchase_pending.emit(pid)
		"userCancelled":
			purchase_failed.emit(pid, "cancelled")
		"revoked":
			# a refund, or leaving Family Sharing: StoreKit knows; the next list is whole
			_fresh = true
			_request("purchasedProducts", {})
		_:
			# "error" (network, Screen Time), "unverified", "unknown": the
			# plugin gives no kind of error, only a text in the device's
			# language; the parent is told the two likely causes
			push_warning("App Store purchase %s: %s" % [result, data.get("error", "")])
			purchase_failed.emit(pid, "app_store_error")
