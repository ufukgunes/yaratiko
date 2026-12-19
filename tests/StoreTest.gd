extends Node
## The grown-ups' store panel (ParentStore, behind the parent gate), for a
## world and for the Magic Brush Set: buying opens what was bought and the
## panel closes; "restore" opens it too when the store gives it back, and
## otherwise says there was nothing to give back; a purchase that does not go
## through (most often the grown-up changed their mind) says so in words.
## What is owned, or everything bought at once, shows as owned with nothing
## to buy. The grown-ups' corner's restore says so once the store answers.
## A payment waiting for approval, a store out of reach and the App Store's
## wordless errors are each said in words; prices come from the store, and a
## button goes without one until it comes. What the store says is owned adds
## to what is saved, and a whole list replaces it (a refund closes a world).
## The Google Play and App Store backends, against fakes of their plugins
## (the answers' shapes are the plugins' own; ported from Fokurdi).
## The parent gate in front of them asks its sum in words, in Turkish and in
## English, never in digits; a wrong answer leaves it shut, the right one opens it.
## Run: godot --headless --path . --audio-driver Dummy res://tests/StoreTest.tscn -- --test
## Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])


func _ready() -> void:
	OS.add_logger(script_errors)
	Settings.voice = false
	Settings.sound = false
	_run.call_deferred()


func _run() -> void:
	var owned_before: Dictionary = Store._owned.duplicate()
	for what in ["space", ParentStore.BRUSHES]:
		var product: String = "brush_magic" if what == ParentStore.BRUSHES else "hab_" + what
		print("-- ", product)
		Store.reset_mock()
		var p := await _open(what)
		var buy := _buttons(p, Store.price(product))
		check(buy.size() == 1 and _buttons(p, Store.price("yaratiko_all")).size() == 1 and p._status.text == "",
			"not owned: the pack and everything, each with its price")
		_press(p, tr("STORE_RESTORE"))
		check(not p.is_queued_for_deletion() and p._status.text == tr("STORE_RESTORE_NONE"),
			"restore with nothing to give back: it says so, and stays (%s)" % p._status.text)
		Store.purchase_failed.emit(product, "cancelled")
		check(p._status.text == tr("STORE_FAILED"), "a purchase that did not go through says so in words (%s)" % p._status.text)
		var got := []
		p.bought.connect(func(h): got.append(h))
		buy[0].pressed.emit()
		check(p._status.text == "…", "buying: it waits for the store")
		await _wait(1.0)   # (the mock store answers after 0.6 s)
		check(Store.owns(product) and got == [what] and not is_instance_valid(p),
			"bought: it opens, and the panel closes (%s)" % [got])
		# a new device, the same store account: restore finds it
		Store.reset_mock()
		p = await _open(what)
		got = []
		p.bought.connect(func(h): got.append(h))
		Store._owned[product] = true   # (what the real store's query finds)
		_press(p, tr("STORE_RESTORE"))
		await _wait(0.2)
		check(got == [what] and not is_instance_valid(p), "restored: it opens as a purchase does (%s)" % [got])
		p = await _open(what)
		check(_buttons(p, Store.price(product)).is_empty() and p._status.text == tr("STORE_OWNED"),
			"owned: it says so, with nothing to buy")
		p.queue_free()
		await _wait(0.2)
	print("-- yaratiko_all")
	Store.reset_mock()
	Store._owned["yaratiko_all"] = true
	for what in ["ocean", ParentStore.BRUSHES]:
		var p := await _open(what)
		check(_buttons(p, "₺").is_empty() and p._status.text == tr("STORE_OWNED"),
			"everything bought: %s shows owned" % what)
		p.queue_free()
		await _wait(0.2)
	await _store_logic()
	_play_billing()
	_app_store()
	_presets()
	print("-- the parent gate")
	var digit := RegEx.create_from_string("[0-9]")
	for loc in ["tr", "en"]:
		TranslationServer.set_locale(loc)
		var g := ParentGate.new()
		add_child(g)
		await _wait(0.1)
		var q: String = g.find_child("Question", true, false).text
		check(digit.search(q) == null and not "NUM_" in q,
			"%s: the sum is asked in words, so a child who cannot read cannot answer it (%s)" % [loc, q])
		g.queue_free()
	Settings.apply_locale()
	var gate := ParentGate.new()
	add_child(gate)
	await _wait(0.1)
	var pad: Control = gate.find_children("*", "GridContainer", true, false)[0]
	var panel: Control = pad.get_parent().get_parent()
	var keys := Rect2()   # (the keys themselves: the pad's own box may span the panel)
	for k in pad.get_children():
		keys = k.get_global_rect() if keys.size == Vector2.ZERO else keys.merge(k.get_global_rect())
	check(absf(keys.get_center().x - panel.get_global_rect().get_center().x) < 2.0,
		"its number keys sit in the middle, under the question (keys %s, panel %s)" % [keys, panel.get_global_rect()])
	var opened := [0]
	gate.passed.connect(func(): opened[0] += 1)
	var wrong: int = gate._answer + 1 if gate._answer < ParentGate.HIGH * 2 else gate._answer - 1
	for ch in str(wrong):
		gate._digit(int(ch))
	check(opened[0] == 0 and not gate.is_queued_for_deletion() and gate._typed == "",
		"a wrong answer (%d for %d): it stays shut, ready for another try" % [wrong, gate._answer])
	for ch in str(gate._answer):
		gate._digit(int(ch))
	check(opened[0] == 1 and gate.is_queued_for_deletion(), "the right one opens it")
	await _wait(0.1)
	print("-- the grown-ups' corner")
	var zone := ParentZone.new([])
	add_child(zone)
	await _wait(0.3)
	_press(zone, tr("STORE_RESTORE"))
	check(zone._status.text == tr("PARENT_RESTORED"), "its restore says so once the store has answered (%s)" % zone._status.text)
	zone.queue_free()
	await _wait(0.2)
	Store._owned = owned_before
	Store._save()
	failures += script_errors.report()
	print("STORE RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _open(what: String) -> ParentStore:
	var p := ParentStore.new(what)
	add_child(p)
	await _wait(0.3)
	return p


func _buttons(p: Node, part: String) -> Array:
	return p.find_children("*", "Button", true, false).filter(func(b): return part in b.text)


func _press(p: Node, text: String) -> void:
	var b := _buttons(p, text)
	check(b.size() == 1, "one \"%s\" button (%d)" % [text, b.size()])
	if b.size() == 1:
		b[0].pressed.emit()


func _store_logic() -> void:
	print("-- the store")
	check(Store.backend == "mock" and Store.is_available(), "a debug build buys from the mock store (%s)" % Store.backend)
	check(Store.price("hab_space") != "" and Store.price("yaratiko_all") != "", "prices come from the store")
	check(ParentStore.with_price("Get Space · %s", "₺69,99") == "Get Space · ₺69,99"
			and ParentStore.with_price("Get Space · %s", "") == "Get Space",
		"a button goes without a price until the store tells it")
	check(ParentStore.fail_key("cancelled") == "STORE_FAILED" and ParentStore.fail_key("not_connected") == "STORE_OFFLINE"
			and ParentStore.fail_key("app_store_error") == "STORE_FAILED_IOS",
		"each failure has its words")
	var mock: MockBackend = Store.impl
	var delay := mock.delay
	mock.delay = 0.0
	Store.reset_mock()
	var p := await _open("space")
	mock.pend_next = true
	_buttons(p, Store.price("hab_space"))[0].pressed.emit()
	await _wait(0.1)
	check(p._status.text == tr("STORE_PENDING") and not Store.owns("hab_space") and not Store.is_busy(),
		"a payment waiting for approval: it says so, nothing opens yet, another try is possible")
	var got := []
	p.bought.connect(func(h): got.append(h))
	mock.purchased.emit("hab_space")   # (approved later: the store tells)
	await _wait(0.1)
	check(Store.owns("hab_space") and got == ["space"], "approved: it opens")
	p = await _open("ocean")
	mock.fail_next = "not_connected"
	_buttons(p, Store.price("hab_ocean"))[0].pressed.emit()
	await _wait(0.1)
	check(p._status.text == tr("STORE_OFFLINE") and not Store.is_busy(), "the store out of reach: it says so")
	Store._buying = "hab_ocean"   # (a purchase under way in the store's own sheet)
	mock.purchase_failed.emit("", "6")   # (Play's failure answer names no product)
	await _wait(0.1)
	check(p._status.text == tr("STORE_FAILED") and not Store.is_busy(), "a failure naming no product is the one under way's")
	p.queue_free()
	mock.restorable = ["hab_dino"]
	var news := []
	var on_new := func(id): news.append(id)
	Store.purchased.connect(on_new)
	Store.restore()
	check(Store.owns("hab_dino") and Store.owns("hab_space") and news == ["hab_dino"],
		"a list that is not whole only adds, and only what is new is announced (%s)" % [news])
	mock.owned_list.emit(["hab_dino", "hab_nope"], true)
	check(Store.owns("hab_dino") and not Store.owns("hab_space") and not Store._owned.has("hab_nope") and news == ["hab_dino"],
		"a whole list replaces what is saved: a refunded world closes, unknown products are left out")
	var saved: Variant = SafeFile.read_json(Store._path)
	check(saved is Dictionary and saved.get("owned") == ["hab_dino"], "and it is saved (%s)" % [saved])
	Store.purchased.disconnect(on_new)
	mock.delay = delay
	Store.reset_mock()


func _play_billing() -> void:
	print("-- Google Play")
	var be := PlayBillingBackend.new()
	add_child(be)
	var fake: Node = load("res://tests/FakeBillingClient.gd").new()
	be.add_child(fake)
	be.client = fake
	be._ready_flag = true
	var granted: Array = []
	var pending: Array = []
	var failed: Array = []
	be.purchased.connect(func(id): granted.append(id))
	be.purchase_pending.connect(func(id): pending.append(id))
	be.purchase_failed.connect(func(_id, r): failed.append(r))
	be._on_purchase_updated({"response_code": 0, "purchases": [
		{"product_ids": ["hab_space"], "purchase_state": 1, "is_acknowledged": false, "purchase_token": "tok1"}]})
	check(granted == ["hab_space"] and fake.acknowledged == ["tok1"], "paid: it opens, and is acknowledged (or Google refunds it)")
	be._on_purchase_updated({"response_code": 0, "purchases": [
		{"product_ids": ["yaratiko_all"], "purchase_state": 1, "is_acknowledged": true, "purchase_token": "tok2"}]})
	check(fake.acknowledged.size() == 1, "acknowledged already: not again")
	be._on_purchase_updated({"response_code": 0, "purchases": [
		{"product_ids": ["hab_dino"], "purchase_state": 2, "is_acknowledged": false, "purchase_token": "tok3"}]})
	check(pending == ["hab_dino"] and not granted.has("hab_dino"), "a pending payment opens nothing yet")
	be._on_purchase_updated({"response_code": 1, "purchases": []})
	check(failed.has("cancelled"), "the grown-up changed their mind")
	var prices := {}
	be.prices_updated.connect(func(pr): prices.merge(pr, true))
	be._on_product_details({"response_code": 0, "debug_message": "", "unfetched_products": [], "product_details": [
		{"product_id": "hab_space", "one_time_purchase_offer_details_list": [{"formatted_price": "₺69,99", "price_amount_micros": 69990000}]},
		{"product_id": "yaratiko_all", "one_time_purchase_offer_details_list": null}]})
	check(prices.get("hab_space", "") == "₺69,99" and prices.get("yaratiko_all", "x") == "",
		"prices from the offer list (plugin 3.x), none without one (%s)" % [prices])
	fake.purchase_result = {"response_code": 7, "debug_message": ""}
	be.purchase("hab_ocean")
	check(granted.has("hab_ocean"), "owned already: it opens")
	var lists: Array = []
	be.owned_list.connect(func(ids, whole): lists.append([ids, whole]))
	be._on_query_purchases({"response_code": 0, "purchases": [
		{"product_ids": ["hab_space"], "purchase_state": 1, "is_acknowledged": true}]})
	be._on_query_purchases({"response_code": 6, "purchases": []})
	check(lists.size() == 2 and lists[0] == [["hab_space"], true] and lists[1][1] == false,
		"the store's list is whole; a failed query's is not (the saved one stays)")
	var q0: int = fake.purchase_queries
	be._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(fake.purchase_queries == q0 + 1, "back in the app: purchases are asked for again")
	be._on_disconnected()
	check(be._reconnect_pending, "the connection dropped: a reconnect is set")
	be._reconnect_pending = false
	var c0: int = fake.connects
	be.purchase("hab_space")
	check(failed.has("not_connected") and fake.connects == c0 + 1, "buying while not connected: it says so and reconnects")
	be._on_connected()
	check(be._ready_flag and be._retries == 0, "connected: the retries start over")
	check(PlayBillingBackend.reconnect_delay(0) == 2.0 and PlayBillingBackend.reconnect_delay(3) == 16.0
			and PlayBillingBackend.reconnect_delay(20) == 60.0, "reconnects wait longer each time, at most a minute")
	be.queue_free()


func _app_store() -> void:
	print("-- App Store")
	var fake = load("res://tests/FakeIOSInAppPurchase.gd").new()
	var be := AppStoreBackend.new()
	be.store = fake
	add_child(be)
	var granted: Array = []
	var prices := {}
	var owned: Array = []
	var pending: Array = []
	var failed: Array = []
	var done := [0]
	be.purchased.connect(func(id): granted.append(id))
	be.prices_updated.connect(func(pr): prices.merge(pr))
	be.owned_list.connect(func(ids, whole): owned.append([ids, whole]))
	be.purchase_pending.connect(func(id): pending.append(id))
	be.purchase_failed.connect(func(id, r): failed.append([id, r]))
	be.restore_done.connect(func(): done[0] += 1)
	be.start(PackedStringArray(["yaratiko_all", "hab_space"]))
	check(fake.kinds() == ["startUpdateTask", "products", "purchasedProducts"],
		"at start: the update task, prices and what is owned (%s)" % [fake.kinds()])
	var sent: Variant = fake.requests[1][1].get("productIDs")
	check(sent is Array and sent == ["yaratiko_all", "hab_space"], "product ids go as an Array (the plugin cannot read a PackedStringArray)")
	var conns: Array = fake.get_signal_connection_list("response")
	check(conns.size() == 1 and (int(conns[0].flags) & CONNECT_DEFERRED) != 0, "answers come deferred, on the main thread")
	be._on_response("products", {"request": "products", "result": "error", "error": "offline"})
	var n: int = fake.requests.size()
	be._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(prices.is_empty() and fake.requests.size() == n + 1 and fake.requests.back()[0] == "products",
		"no prices: asked for again back in the app")
	be._on_response("products", {"request": "products", "result": "success", "products": [
		{"id": "yaratiko_all", "displayPrice": "₺199,99"}, {"id": "hab_space", "displayPrice": "₺69,99"}]})
	check(prices == {"yaratiko_all": "₺199,99", "hab_space": "₺69,99"}, "prices (%s)" % [prices])
	be.purchase("hab_space")
	be._on_response("purchase", {"request": "purchase", "result": "success", "productID": "hab_space"})
	check(granted == ["hab_space"] and be._buying == "", "bought: it opens")
	be.purchase("hab_dino")
	be._on_response("purchase", {"request": "purchase", "result": "userCancelled", "productID": "hab_dino"})
	check(failed == [["hab_dino", "cancelled"]], "cancelled (%s)" % [failed])
	be.purchase("hab_ocean")
	be._on_response("purchase", {"request": "purchase", "result": "pending", "productID": "hab_ocean"})
	check(pending == ["hab_ocean"] and not granted.has("hab_ocean"), "Ask to Buy: nothing opens while a grown-up decides")
	be._on_response("purchase", {"request": "purchase", "result": "success", "productID": "hab_ocean"})
	check(granted.has("hab_ocean"), "approved (Transaction.updates): it opens")
	be.purchase("hab_ice")
	be._on_response("purchase", {"request": "purchase", "result": "error", "error": "The network connection was lost."})
	check(failed.back() == ["hab_ice", "app_store_error"], "an error naming no product is the one under way's")
	fake.reply = 1
	be.purchase("hab_lava")
	check(failed.back() == ["hab_lava", "app_store_error"] and be._buying == "", "the plugin refusing the request is said too")
	fake.reply = 0
	be._on_response("purchasedProducts", {"request": "purchasedProducts", "result": "success", "productIDs": ["yaratiko_all"]})
	check(owned.back() == [["yaratiko_all"], true], "a list with something in it is whole")
	be._on_response("purchasedProducts", {"request": "purchasedProducts", "result": "success", "productIDs": []})
	check(owned.back() == [[], false], "an empty one only adds (no Apple ID, not synced)")
	be._on_response("purchase", {"request": "purchase", "result": "revoked", "productID": "hab_space"})
	be._on_response("purchasedProducts", {"request": "purchasedProducts", "result": "success", "productIDs": []})
	check(owned.back() == [[], true], "after a refund the list is whole, even empty")
	be.restore()
	check(fake.requests.back()[0] == "appStoreSync" and done[0] == 0, "restore starts with an App Store sync")
	be._on_response("appStoreSync", {"request": "appStoreSync", "result": "success"})
	be._on_response("purchasedProducts", {"request": "purchasedProducts", "result": "success", "productIDs": []})
	check(owned.back() == [[], true] and done[0] == 1, "then the whole list, and the restore is over")
	be.restore()
	be._on_response("appStoreSync", {"request": "appStoreSync", "result": "error", "error": "userCancelled"})
	be._on_response("purchasedProducts", {"request": "purchasedProducts", "result": "success", "productIDs": []})
	check(owned.back() == [[], false] and done[0] == 2, "the Apple ID question cancelled: it still ends, the saved list stays")
	var gdip := ConfigFile.new()
	check(gdip.load("res://ios/plugins/ios-in-app-purchase/ios-in-app-purchase.gdip") == OK
			and gdip.get_value("config", "name", "") == AppStoreBackend.SINGLETON, "the iOS plugin is there, named as the backend expects")
	be.queue_free()


## The store builds: Play's AAB comes from gradle with the billing library;
## iOS has the StoreKit plugin on; neither backs the child's drawings up to a
## cloud (the parents' promise: no data leaves the device).
func _presets() -> void:
	print("-- export presets")
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg reads")
	var by_name := {}
	for sec in cfg.get_sections():
		if not sec.ends_with(".options") and cfg.has_section_key(sec, "name"):
			by_name[cfg.get_value(sec, "name")] = sec + ".options"
	var play: String = by_name.get("Android (Play)", "")
	check(play != "" and cfg.get_value(play, "gradle_build/use_gradle_build", false) == true
			and cfg.get_value(play, "gradle_build/export_format", 0) == 1,
		"Android (Play): an AAB built with gradle (the billing library comes only that way)")
	for preset in ["Android", "Android (Play)", "iOS"]:
		var opts: String = by_name.get(preset, "")
		var id_key := "application/bundle_identifier" if preset == "iOS" else "package/unique_name"
		check(opts != "" and cfg.get_value(opts, id_key, "") == "com.guneslabs.yaratiko", "%s: com.guneslabs.yaratiko" % preset)
	check(play != "" and cfg.get_value(play, "user_data_backup/allow", true) == false,
		"Android (Play): no cloud backup of the drawings")
	check(play != "" and cfg.get_value(play, "permissions/internet", true) == false, "Android (Play): the game asks for no internet itself")
	var plugins: Variant = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	check("res://addons/GodotGooglePlayBilling/plugin.cfg" in plugins, "the Play Billing plugin is enabled")
	check("res://addons/YaratikoShare/plugin.cfg" in plugins and FileAccess.file_exists("res://addons/YaratikoShare/bin/YaratikoShare.aar"),
		"the share plugin is enabled and built")
	check(Share.mime("a/b_boyama.pdf") == "application/pdf" and Share.mime("x.PNG") == "image/png", "share: the file's kind")
	check(not Share.available() and not Share.send("/nowhere.png", "Share"), "share: no plugin on a computer, nothing sent")
	var ios: String = by_name.get("iOS", "")
	check(ios != "" and cfg.get_value(ios, "plugins/" + AppStoreBackend.SINGLETON, false) == true, "iOS: the StoreKit plugin is on")
	var plist := str(cfg.get_value(ios, "application/additional_plist_content", "")) if ios != "" else ""
	check(plist.contains("<string>tr</string>") and plist.contains("<string>en</string>"), "iOS: the store lists Turkish and English")
	var icon := Image.new()   # (the file itself, as the export reads it: no import)
	icon.load(ProjectSettings.globalize_path("res://art/icon/icon_square_ios.png"))
	check( icon.get_size() == Vector2i(1024, 1024) and not icon.detect_alpha(),
		"iOS: a 1024 px icon without transparency (App Store ITMS-90717)")


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
