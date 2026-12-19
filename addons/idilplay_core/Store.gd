extends Node
## idilplay_core · Store — one-time, non-consumable purchases (spec 5).
## Shared with Fokurdi. The backends are in store/:
##   - Google Play (PlayBillingBackend: addons/GodotGooglePlayBilling, the
##     "Android (Play)" export preset)
##   - App Store (AppStoreBackend: ios/plugins/ios-in-app-purchase, StoreKit 2)
##   - mock (MockBackend): debug builds, the editor and tests only; purchases
##     go through after a moment and nothing is paid
##   - none (StoreBackend): a release build without a store plugin; nothing is
##     sold. A release build never gets the mock store.
## What is owned is kept in user://store.json too (offline play), and the
## store's own list replaces it when the store gives a whole one (refunds).
## Every purchase entry point must sit behind the ParentGate (spec 5.1).

signal purchased(product_id: String)
signal purchase_failed(product_id: String, reason: String)
## Paid, but not yet: a cash payment, or Ask to Buy waiting for a grown-up.
signal purchase_pending(product_id: String)
signal restored
signal prices_changed

const PRODUCTS := {
	"hab_space": {"kind": "habitat", "habitat": "space", "price_tier": "low"},
	"hab_ocean": {"kind": "habitat", "habitat": "ocean", "price_tier": "low"},
	"hab_dino": {"kind": "habitat", "habitat": "dino", "price_tier": "low"},
	"hab_ice": {"kind": "habitat", "habitat": "ice", "price_tier": "low"},
	"hab_candy": {"kind": "habitat", "habitat": "candy", "price_tier": "low"},
	"hab_lava": {"kind": "habitat", "habitat": "lava", "price_tier": "low"},
	"brush_magic": {"kind": "brushes", "price_tier": "lowest"},
	"yaratiko_all": {"kind": "bundle", "price_tier": "bundle"},
}

## "mock", "google_play", "app_store" or "none" (impl.backend_name()).
var backend := "none"
var impl: StoreBackend
## product id -> the store's price text, in the device's currency
var prices := {}
var store_ready := false
var _owned := {}
var _path := "user://store.json"
var _buying := ""     # the purchase under way ("": none)


func _ready() -> void:
	if "--test" in OS.get_cmdline_user_args():
		_path = "user://test_data/store.json"
	_load()
	_select_backend()


func _select_backend() -> void:
	if impl:
		impl.queue_free()
	if OS.get_name() == "Android" and PlayBillingBackend.is_available():
		impl = PlayBillingBackend.new()
	elif OS.get_name() == "iOS" and AppStoreBackend.is_available():
		impl = AppStoreBackend.new()
	elif OS.is_debug_build():
		var mock := MockBackend.new()
		for id in PRODUCTS:
			mock.tiers[id] = PRODUCTS[id].price_tier
		impl = mock
	else:
		impl = StoreBackend.new()   # (never the mock store in a release build)
	backend = impl.backend_name()
	add_child(impl)
	impl.ready_changed.connect(func(r: bool): store_ready = r)
	impl.prices_updated.connect(_on_prices)
	impl.purchased.connect(_grant)
	impl.purchase_pending.connect(_on_pending)
	impl.purchase_failed.connect(_on_failed)
	impl.owned_list.connect(_on_owned_list)
	impl.restore_done.connect(restored.emit)
	impl.start(PackedStringArray(PRODUCTS.keys()))


func is_mock() -> bool:
	return backend == "mock"


## Whether anything can be bought on this build (a release build without a store plugin: no).
func is_available() -> bool:
	return backend != "none"


func owns(product_id: String) -> bool:
	return _owned.has(product_id) or _owned.has("yaratiko_all")


func owns_habitat(habitat_id: String) -> bool:
	if habitat_id == "meadow":
		return true
	for id in PRODUCTS:
		if PRODUCTS[id].get("habitat", "") == habitat_id:
			return owns(id)
	return false


## The store's price ("" until the store has told it).
func price(product_id: String) -> String:
	return prices.get(product_id, "")


func is_busy() -> bool:
	return _buying != ""


func purchase(product_id: String) -> void:
	if is_busy() or not PRODUCTS.has(product_id):
		return
	if owns(product_id):
		purchased.emit(product_id)
		return
	_buying = product_id
	impl.purchase(product_id)


func restore() -> void:
	impl.restore()


## For tests and the promo: forget every purchase (on this device only).
func reset_mock() -> void:
	_owned.clear()
	_buying = ""
	_save()


func _on_prices(p: Dictionary) -> void:
	prices.merge(p, true)
	prices_changed.emit()


func _grant(product_id: String) -> void:
	if not PRODUCTS.has(product_id):
		return
	if _buying == product_id:
		_buying = ""
	_owned[product_id] = true
	_save()
	purchased.emit(product_id)


func _on_pending(product_id: String) -> void:
	if _buying == product_id:
		_buying = ""
	purchase_pending.emit(product_id)


func _on_failed(product_id: String, reason: String) -> void:
	# (Play's failure answer carries no product: the one under way)
	var pid := product_id if product_id != "" else _buying
	_buying = ""
	purchase_failed.emit(pid, reason)


## What the store says is owned. A whole list (`authoritative`) replaces the
## saved one (a refunded product closes again); otherwise it is only added
## to. Only what is new is announced: the list comes at every start.
func _on_owned_list(ids: Array, authoritative: bool) -> void:
	var before := _owned.duplicate()
	if authoritative:
		_owned = {}
	for id in ids:
		if PRODUCTS.has(id):
			_owned[id] = true
	if _owned != before:
		_save()
	if _owned.has(_buying):
		_buying = ""
	for id in _owned:
		if not before.has(id):
			purchased.emit(id)


func _load() -> void:
	var d: Variant = SafeFile.read_json(_path)
	if d is Dictionary and d.get("owned") is Array:
		for k in d["owned"]:
			_owned[str(k)] = true


func _save() -> void:
	SafeFile.write_json(_path, {"owned": _owned.keys()})
