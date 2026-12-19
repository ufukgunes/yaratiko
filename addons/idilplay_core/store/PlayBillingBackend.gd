class_name PlayBillingBackend
extends StoreBackend
## Google Play Billing (godot-sdk-integrations/godot-google-play-billing 3.x,
## addons/GodotGooglePlayBilling, enabled in project.godot; Android export with
## gradle_build/use_gradle_build = true: the "Android (Play)" preset).
## Ported from Fokurdi, where it is checked against a fake client.
##
## The name BillingClient is never used directly, so the project also builds
## without the plugin: the class is found at run time, and its enum values are
## kept here as constants (in the plugin's order).
## Not yet tried on a real device with a Play Console test account.

# BillingClient.BillingResponseCode
const RC_OK := 0
const RC_USER_CANCELED := 1
const RC_ITEM_ALREADY_OWNED := 7
# BillingClient.ProductType
const PT_INAPP := 0
# BillingClient.PurchaseState
const PS_PURCHASED := 1
const PS_PENDING := 2

## Tests may hand in a fake; empty, start() makes the plugin's.
var client: Object = null
var _ready_flag := false
var _restoring := false
var _retries := 0
var _reconnect_pending := false


## The script class (addons/) is always in the project; the native library
## (.aar) comes only with a gradle export. Without its singleton Play is not
## picked (a debug build gets the mock store, a release build none).
static func is_available() -> bool:
	var where := _find_class()
	return where != "" and (where == "native" or Engine.has_singleton("GodotGooglePlayBilling"))


## BillingClient may be a native (ClassDB) class or a script (class_name) one.
static func _find_class() -> String:
	if ClassDB.class_exists("BillingClient"):
		return "native"
	for c in ProjectSettings.get_global_class_list():
		if c.get("class", "") == "BillingClient":
			return String(c.get("path", ""))
	return ""


func backend_name() -> String:
	return "google_play"


func start(ids: PackedStringArray) -> void:
	super.start(ids)
	if client == null:
		var where := _find_class()
		if where == "native":
			client = ClassDB.instantiate("BillingClient")
		elif where != "":
			client = load(where).new()
	if client == null:
		push_error("BillingClient not found")
		ready_changed.emit(false)
		return
	if client is Node and client.get_parent() == null:
		add_child(client)
	client.connect("connected", _on_connected)
	client.connect("disconnected", _on_disconnected)
	client.connect("connect_error", _on_connect_error)
	client.connect("query_product_details_response", _on_product_details)
	client.connect("query_purchases_response", _on_query_purchases)
	client.connect("on_purchase_updated", _on_purchase_updated)
	client.connect("acknowledge_purchase_response", _on_acknowledge)
	client.call("start_connection")


func _on_connected() -> void:
	_ready_flag = true
	_retries = 0
	ready_changed.emit(true)
	client.call("query_product_details", product_ids, PT_INAPP)
	# what is owned, from the store (the saved copy is only for offline play)
	client.call("query_purchases", PT_INAPP)


## The connection drops (often while the app is in the background) or cannot
## be made: try again, waiting longer each time; otherwise buying would stay
## "not connected" until the app restarted.
func _on_disconnected() -> void:
	_ready_flag = false
	ready_changed.emit(false)
	_schedule_reconnect()


func _on_connect_error(code: int, msg: String) -> void:
	_ready_flag = false
	push_warning("Play Billing connection error %d: %s" % [code, msg])
	ready_changed.emit(false)
	_schedule_reconnect()


## 2, 4, 8 ... at most 60 seconds.
static func reconnect_delay(retries: int) -> float:
	return minf(pow(2.0, retries + 1), 60.0)


## The timer is this node's child: it goes with the backend (no call left waiting).
func _schedule_reconnect() -> void:
	if _reconnect_pending or client == null or not is_inside_tree():
		return
	_reconnect_pending = true
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = reconnect_delay(_retries)
	_retries += 1
	t.timeout.connect(func():
		t.queue_free()
		_reconnect_pending = false
		_reconnect_now())
	add_child(t)
	t.start()


func _reconnect_now() -> void:
	if client != null and not _ready_flag:
		client.call("start_connection")


## Back in the app: purchases finished meanwhile (a pending cash payment) come in.
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED or client == null:
		return
	if _ready_flag:
		client.call("query_purchases", PT_INAPP)
	elif not _reconnect_pending:
		_reconnect_now()


func _on_product_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		return
	var prices := {}
	for d in r.get("product_details", []):
		var pid := String(d.get("product_id", ""))
		if pid != "":
			prices[pid] = price_of(d)
	prices_updated.emit(prices)


## Plugin 3.x (Utils.kt): the price is in the first offer of
## "one_time_purchase_offer_details_list" ("formatted_price"); the list may be
## null. Older versions' single field is tried too.
static func price_of(d: Dictionary) -> String:
	var offers: Variant = d.get("one_time_purchase_offer_details_list")
	if offers is Array and not offers.is_empty() and offers[0] is Dictionary:
		return String(offers[0].get("formatted_price", ""))
	var offer: Variant = d.get("one_time_purchase_offer_details")
	if offer is Dictionary:
		return String(offer.get("formatted_price", ""))
	return String(d.get("formatted_price", ""))


func purchase(product_id: String) -> void:
	if not _ready_flag:
		purchase_failed.emit(product_id, "not_connected")
		if not _reconnect_pending:
			_reconnect_now()
		return
	var res: Variant = client.call("purchase", product_id)
	if res is Dictionary and int(res.get("response_code", RC_OK)) != RC_OK:
		var code := int(res.response_code)
		if code == RC_ITEM_ALREADY_OWNED:
			purchased.emit(product_id)
		else:
			purchase_failed.emit(product_id, "cancelled" if code == RC_USER_CANCELED else str(code))


func restore() -> void:
	if not _ready_flag:
		restore_done.emit()
		return
	_restoring = true
	client.call("query_purchases", PT_INAPP)


func _on_query_purchases(r: Dictionary) -> void:
	var ok := int(r.get("response_code", -1)) == RC_OK
	var owned: Array = []
	if ok:
		for p in r.get("purchases", []):
			owned.append_array(_handle_purchase(p))
	owned_list.emit(owned, ok)
	if _restoring:
		_restoring = false
		restore_done.emit()


func _on_purchase_updated(r: Dictionary) -> void:
	var code := int(r.get("response_code", -1))
	if code == RC_OK:
		for p in r.get("purchases", []):
			for pid in _handle_purchase(p):
				purchased.emit(pid)
	else:
		purchase_failed.emit("", "cancelled" if code == RC_USER_CANCELED else str(code))


## Handles one purchase record; returns the product ids whose content may open.
func _handle_purchase(p: Dictionary) -> Array:
	var ids: Array = Array(p.get("product_ids", []))
	var state := int(p.get("purchase_state", 0))
	if state == PS_PENDING:
		for pid in ids:
			purchase_pending.emit(pid)
		return []
	if state != PS_PURCHASED:
		return []
	# Google refunds a one-time product not acknowledged within 3 days.
	if not bool(p.get("is_acknowledged", false)):
		client.call("acknowledge_purchase", String(p.get("purchase_token", "")))
	return ids


func _on_acknowledge(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		push_warning("Purchase not acknowledged: %s" % r.get("debug_message", ""))
