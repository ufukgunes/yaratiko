extends SceneTree
## Save files survive a write that was cut short (SafeFile): the old file
## stays whole, a stray .tmp is ignored and replaced, and a broken file reads
## as nothing, so that part of the game starts fresh instead of failing.
## Run: godot --headless --path . -s res://tests/test_files.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func stars_in(path: String) -> int:
	var d: Variant = SafeFile.read_json(path)
	return int(d.get("stars", -1)) if d is Dictionary else -1


## The file as it is now (null when there is none), to put back afterwards.
func backup(path: String) -> Variant:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null


func put_back(path: String, old: Variant) -> void:
	if old == null:
		DirAccess.remove_absolute(path)
	else:
		write_raw(path, old)


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # the autoloads are ready
	var dir := "user://test_data/safefile"
	var path := dir.path_join("nest.json")
	check(SafeFile.write_json(path, {"stars": 3}), "written (the folder is made on the way)")
	check(stars_in(path) == 3, "read back")
	check(SafeFile.write_json(path, {"stars": 4}) and stars_in(path) == 4, "replaced")
	check(not FileAccess.file_exists(path + ".tmp"), "no .tmp left behind")

	SafeFile.full_disk_after = 5  # the disk fills up during the write
	check(not SafeFile.write_json(path, {"stars": 8}), "a write that does not all reach the disk says so")
	check(stars_in(path) == 4 and not FileAccess.file_exists(path + ".tmp"), "and leaves the old file whole, no .tmp")
	var png := dir.path_join("part.png")
	var red := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	SafeFile.full_disk_after = -1
	SafeFile.write_png(png, red)
	var blue := red.duplicate() as Image
	blue.fill(Color.BLUE)
	SafeFile.full_disk_after = 40
	var cut := not SafeFile.write_png(png, blue)
	SafeFile.full_disk_after = -1
	var kept := Image.load_from_file(png)
	check(cut and kept != null and kept.get_pixel(0, 0) == Color.RED, "a picture cut short keeps the old one too")
	DirAccess.remove_absolute(png)
	# the grown-ups' exports (ID card, picture, a page to print with its PDF)
	var exporter: GDScript = load("res://scripts/ui/CardExporter.gd")
	var page := dir.path_join("page.png")
	SafeFile.full_disk_after = 40
	var none: String = exporter._save(blue, page, true)
	SafeFile.full_disk_after = blue.save_png_to_buffer().size()   # room for the picture, not its PDF
	var no_pdf: String = exporter._save(blue, page.replace("page", "page2"), true)
	SafeFile.full_disk_after = -1
	check(none == "" and not FileAccess.file_exists(page) and not FileAccess.file_exists(page + ".tmp"),
		"an export on a full device says it was not saved, and leaves no half picture")
	check(no_pdf == "" and not FileAccess.file_exists(page.replace("page", "page2").get_basename() + ".pdf"),
		"room for the picture but not its PDF: not saved either")
	var saved: String = exporter._save(blue, page, true)
	check(saved == page and Image.load_from_file(page) != null and FileAccess.file_exists(page.get_basename() + ".pdf"),
		"with room: the picture, and its PDF to print")
	for f in [page, page.get_basename() + ".pdf", page.replace("page", "page2")]:
		DirAccess.remove_absolute(f)

	write_raw(path + ".tmp", "{\"stars\": 9")  # the game was killed while writing
	check(stars_in(path) == 4, "a write cut short leaves the old file whole")
	check(SafeFile.write_json(path, {"stars": 5}) and stars_in(path) == 5, "the next save goes through")
	check(not FileAccess.file_exists(path + ".tmp"), "and takes the stray .tmp away")

	# Windows: cut after the old file was deleted, before the new one moved in
	DirAccess.remove_absolute(path)
	write_raw(path + ".tmp", "{\"stars\": 6}")
	check(stars_in(path) == 6, "only the finished .tmp is left: it is read")
	write_raw(path + ".tmp", "{\"stars\": 6")
	check(SafeFile.read_json(path) == null, "an unfinished one is not")
	DirAccess.remove_absolute(path + ".tmp")
	SafeFile.write_json(path, {"stars": 7})
	write_raw(path + ".tmp", "{\"stars\": 6}")  # cut between close and rename
	SafeFile.remove(path)
	check(SafeFile.read_json(path) == null and not FileAccess.file_exists(path + ".tmp"), "a deleted file stays deleted: its .tmp goes too")

	write_raw(path, "{\"sta")
	check(SafeFile.read_json(path) == null, "a broken file reads as nothing")
	check(SafeFile.read_json(dir.path_join("none.json")) == null, "a missing file too")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)

	# the game's own files: a broken one starts that part fresh, never a crash
	var save_root: String = root.get_node("SaveManager").ROOT
	var nest: Node = root.get_node("Nest")
	var nest_path := save_root.path_join("nest.json")
	var old: Variant = backup(nest_path)
	write_raw(nest_path, "{\"stars\": 12, \"unlo")
	nest.reload()
	check(nest.stars == 0 and nest.unlocked.is_empty() and nest.placed.is_empty(), "nest: broken file -> starts empty")
	write_raw(nest_path, "{\"stars\": 2, \"unlocked\": \"ball\", \"placed\": {\"meadow\": {\"ball\": [0.5, 0.5]}}}")
	nest.reload()
	check(nest.stars == 2 and nest.unlocked.is_empty() and nest.placed.has("meadow"), "nest: a wrong shape is skipped, the rest still loads")
	put_back(nest_path, old)
	nest.reload()

	var journal: Node = root.get_node("Journal")
	old = backup(journal._path)
	write_raw(journal._path, "{\"days\": [1, 2]}")
	journal.reload()
	check(journal._days.is_empty(), "journal: wrong shape -> starts empty")
	put_back(journal._path, old)
	journal.reload()

	var store: Node = root.get_node("Store")
	old = backup(store._path)
	write_raw(store._path, "{\"owned\": [\"hab_sp")
	store._owned.clear()
	store._load()
	check(store._owned.is_empty(), "store: broken file -> nothing owned (Restore purchases brings it back)")
	put_back(store._path, old)
	store._load()

	var settings: Node = root.get_node("Settings")
	old = backup(settings.PATH)
	var props := ["language_mode", "sound", "music", "session_limit_min"]
	var kept_settings := props.map(func(k): return settings.get(k))
	write_raw(settings.PATH, "{\"language_mode\": 3, \"sound\": \"yes\", \"music\": false, \"session_limit_min\": \"30\"}")
	for i in props.size():
		settings.set(props[i], ["tr", true, true, 0][i])
	settings.load_settings()
	check(settings.language_mode == "tr" and settings.sound and not settings.music and settings.session_limit_min == 0, "settings: a value of the wrong type keeps its default, the rest loads")
	put_back(settings.PATH, old)
	for i in props.size():
		settings.set(props[i], kept_settings[i])

	_test_lost_profile_list(root.get_node("SaveManager"))
	_test_part_cache(root.get_node("SaveManager"))
	_test_latest_creature(root.get_node("SaveManager"))
	_test_carried_needs(root.get_node("SaveManager"))
	_test_child_own(root.get_node("SaveManager"), settings)
	failures += script_errors.report()
	print("FILES RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


## The list of children is gone or broken: their folders bring them back.
func _test_lost_profile_list(sm: Node) -> void:
	var list_path: String = sm.BASE.path_join("profiles.json")
	var old: Variant = backup(list_path)
	var parent: String = sm.BASE.path_join("profiles")
	var made := not DirAccess.dir_exists_absolute(parent.path_join("p1"))
	DirAccess.make_dir_recursive_absolute(parent.path_join("p1/creatures"))
	var keep_profiles: Array = sm.profiles.duplicate(true)
	var keep_current: String = sm.current_profile
	write_raw(list_path, "{\"profiles\": [{\"id\": \"p0\", \"ic")
	sm.profiles = [{"id": "p0", "icon": sm.PROFILE_ICONS[0]}]
	sm._load_profiles()
	check(not sm.profile("p1").is_empty() and sm.profile("p0").get("icon", "") != sm.profile("p1").get("icon", ""), "profiles: a broken list -> the children come back from their folders")
	check(sm.add_profile() not in ["p0", "p1"], "profiles: and a new child gets a folder of its own")
	write_raw(list_path, "{\"profiles\": [\"p0\", 7], \"current\": \"p0\"}")
	sm.profiles = [{"id": "p0", "icon": sm.PROFILE_ICONS[0]}]
	sm._load_profiles()
	check(sm.profile("p0").get("id", "") == "p0", "profiles: a list of the wrong shape does not stop the game")
	put_back(list_path, old)
	if made:  # (add_profile makes no folder: only the one made here goes)
		DirAccess.remove_absolute(parent.path_join("p1/creatures"))
		DirAccess.remove_absolute(parent.path_join("p1"))
		DirAccess.remove_absolute(parent)
	sm.profiles = keep_profiles
	sm.current_profile = keep_current


## The part pictures: on disk (written safely) and, up to a limit, in memory.
func _test_part_cache(sm: Node) -> void:
	var img := Image.create_empty(40, 30, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.9))
	var disk: String = sm.CACHE_DIR.path_join("ztest_body.png")
	sm.store_part("ztest", "body", img)
	check(FileAccess.file_exists(disk) and not FileAccess.file_exists(disk + ".tmp"), "part cache: written safely")
	check(sm.cached_part("ztest", "body") == img, "part cache: read back from memory, not decoded again")
	sm.clear_cache("ztest")
	check(sm.cached_part("ztest", "body") == null and not FileAccess.file_exists(disk), "part cache: a redrawn creature's pictures go, from memory too")

	sm.store_part("ztest", "body", img)
	sm._mem.clear()  # a new session
	sm._mem_bytes = 0
	var again: Image = sm.cached_part("ztest", "body")
	check(again != null and again != img and again.get_pixel(5, 5).is_equal_approx(img.get_pixel(5, 5)), "part cache: a new session reads it from disk")
	check(sm.cached_part("ztest", "body") == again, "part cache: and then keeps it")

	var big := Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8)  # 16 MB each
	for i in 3:
		sm.store_part("zbig%d" % i, "body", big)
	check(sm._mem_bytes <= sm.MEM_CACHE_BYTES, "part cache: memory stays under %d MB" % (sm.MEM_CACHE_BYTES >> 20))
	var third: Image = sm.cached_part("zbig2", "body")
	check(third != null and third != big, "part cache: past the limit, pictures come from disk")
	for i in 3:
		sm.clear_cache("zbig%d" % i)

	SafeFile.write_text(sm.CACHE_DIR.path_join("version"), "1")  # pictures from an older version
	sm._apply_root()
	check(not FileAccess.file_exists(disk) and sm.cached_part("ztest", "body") == null, "part cache: an older version's pictures are dropped")
	check(FileAccess.get_file_as_string(sm.CACHE_DIR.path_join("version")) == sm.CACHE_VERSION, "part cache: marked with the current version")


## The parent store's preview shows the creature the child played with last:
## the one saved last, whatever day each was drawn.
func _test_latest_creature(sm: Node) -> void:
	var a := {"id": "ztest_a", "name": "A", "created": "2026-01-01"}
	var b := {"id": "ztest_b", "name": "B", "created": "2026-01-01"}
	sm.save_creature(a)
	OS.delay_msec(1100)   # file times move in one-second steps
	sm.save_creature(b)
	check(sm.latest_creature().get("id", "") == "ztest_b", "latest creature: the one saved last")
	OS.delay_msec(1100)
	sm.save_creature(a)   # played with again
	check(sm.latest_creature().get("id", "") == "ztest_a", "latest creature: playing with an older one brings it to the front")
	sm.delete_creature("ztest_a")
	sm.delete_creature("ztest_b")


## Needs the nest hands over as it closes, in place of writing every file
## (SaveManager.carry_needs): read back with the creature, written with its
## next save, when the app goes to the background, and into the leaving
## child's file when another child takes over. A deleted creature's are
## dropped, never written back.
func _test_carried_needs(sm: Node) -> void:
	var on_disk := func(id: String, dir: String = "") -> Dictionary:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [sm.CREATURE_DIR if dir == "" else dir, id]))
		return d if d is Dictionary else {}
	var needs := func(h: float) -> Dictionary:
		return {"hunger": h, "energy": 0.9, "joy": 0.8}
	sm.save_creature({"id": "ztest_n", "name": "N", "created": "2026-01-01", "needs": needs.call(0.9)})
	sm.carry_needs("ztest_n", needs.call(0.5))
	check(on_disk.call("ztest_n")["needs"]["hunger"] == 0.9 and sm.load_creature("ztest_n")["needs"]["hunger"] == 0.5,
		"carried needs: not written, but read back with the creature")
	var listed: Array = sm.list_creatures().filter(func(c): return c["id"] == "ztest_n")
	check(listed.size() == 1 and listed[0]["needs"]["hunger"] == 0.5, "carried needs: in the nest's list too")
	var d: Dictionary = sm.load_creature("ztest_n")
	d["words"] = ["apple"]
	sm.save_creature(d)   # a game saves it
	check(on_disk.call("ztest_n")["needs"]["hunger"] == 0.5 and not sm._needs.has("ztest_n"), "carried needs: written with the creature's next save")
	sm.carry_needs("ztest_n", needs.call(0.3))
	sm.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var after: Dictionary = on_disk.call("ztest_n")
	check(after["needs"]["hunger"] == 0.3 and after.get("words") == ["apple"] and sm._needs.is_empty(),
		"carried needs: written when the app goes to the background, the rest of the creature as it was")
	# another child takes over: into this child's file, not the other's
	var was: String = sm.current_profile
	var old_dir: String = sm.CREATURE_DIR
	var other: String = sm.add_profile()
	if other != "":
		sm.carry_needs("ztest_n", needs.call(0.2))
		sm.switch_profile(other)
		check(on_disk.call("ztest_n", old_dir)["needs"]["hunger"] == 0.2 and not FileAccess.file_exists("%s/ztest_n.json" % sm.CREATURE_DIR) and sm._needs.is_empty(),
			"carried needs: written into the leaving child's file when another child takes over")
		sm.switch_profile(was)
		sm.remove_profile(other)
	sm.carry_needs("ztest_n", needs.call(0.1))
	sm.delete_creature("ztest_n")
	sm.flush_needs()
	check(not FileAccess.file_exists("%s/ztest_n.json" % sm.CREATURE_DIR) and sm._needs.is_empty(), "carried needs: a deleted creature's are dropped, not written back")


## What is each child's own (Settings.load_child): a new child starts at the
## egg, in the meadow; one child's reset leaves the other's alone; a value of
## the wrong type keeps its default; a child whose creatures were drawn
## before is past the first ones; and the device's from before (in
## settings.json) are the first child's.
func _test_child_own(sm: Node, settings: Node) -> void:
	var was: String = sm.current_profile
	sm.switch_profile("p0")
	var first_file: String = sm.profile_root("p0").path_join(settings.CHILD_FILE)
	var old_first: Variant = backup(first_file)
	var old_settings: Variant = backup(settings.PATH)
	var own := func() -> Array: return [settings.onboarding_done, settings.first_meal_done, settings.tent_told, settings.habitat]
	var keep: Array = own.call()
	var set_own := func(v: Array) -> void:
		settings.onboarding_done = v[0]
		settings.first_meal_done = v[1]
		settings.tent_told = v[2]
		settings.habitat = v[3]
		settings.save()
	var other: String = sm.add_profile()
	check(other != "", "child's own: there is room for another child")
	if other != "":
		# a removed child's folder left behind (a file that could not be
		# deleted): the next new child, given the same id, starts clean
		sm.profiles.erase(sm.profile(other))
		var left: String = sm.profile_root(other)
		SafeFile.write_json(left.path_join(settings.CHILD_FILE), {"onboarding_done": true, "habitat": "space"})
		SafeFile.write_json(left.path_join("creatures/zleft.json"), {"id": "zleft", "name": "L", "created": "2026-01-01"})
		var again: String = sm.add_profile()
		check(again == other and not FileAccess.file_exists(left.path_join(settings.CHILD_FILE)) and sm.count_creatures(other) == 0,
			"child's own: a new child never moves into what a removed child left behind")
		set_own.call([true, true, true, "space"])
		sm.switch_profile(other)
		check(own.call() == [false, false, false, "meadow"], "child's own: a new child starts at the egg, in the meadow")
		set_own.call([true, false, false, "ocean"])   # their first creature is born, their nest goes to sea
		sm.switch_profile("p0")
		check(own.call() == [true, true, true, "space"], "child's own: the first child's are as they were")
		set_own.call([false, false, false, "space"])   # the first child's progress is reset
		sm.switch_profile(other)
		check(own.call() == [true, false, false, "ocean"], "child's own: one child's reset leaves the other's alone")
		var own_file: String = sm.ROOT.path_join(settings.CHILD_FILE)
		write_raw(own_file, "{\"onboarding_done\": \"yes\", \"tent_told\": true, \"habitat\": [1]}")
		settings.load_child()
		check(own.call() == [false, false, true, "meadow"], "child's own: a value of the wrong type keeps its default, the rest loads")
		DirAccess.remove_absolute(own_file)
		sm.save_creature({"id": "ztest_f", "name": "F", "created": "2026-01-01"})
		settings.load_child()
		check(own.call() == [true, true, false, "meadow"], "child's own: a child with creatures from before is past the first ones")
		sm.delete_creature("ztest_f")
		sm.switch_profile("p0")
		sm.remove_profile(other)
	DirAccess.remove_absolute(first_file)
	write_raw(settings.PATH, "{\"language_mode\": \"tr\", \"onboarding_done\": true, \"first_meal_done\": false, \"tent_told\": true, \"habitat\": \"candy\"}")
	settings.load_settings()
	settings.load_child()
	check(own.call() == [true, false, true, "candy"] and FileAccess.file_exists(first_file), "child's own: the device's from before go to the first child")
	settings.save()
	var d: Variant = SafeFile.read_json(settings.PATH)
	check(d is Dictionary and d.get("language_mode") == "tr" and not d.has("onboarding_done") and not d.has("habitat"),
		"child's own: and leave settings.json with its next save")
	put_back(settings.PATH, old_settings)
	put_back(first_file, old_first)
	settings.load_settings()
	if old_first == null:
		set_own.call(keep)   # (as they were, in their own file from now on)
	settings.load_child()
	sm.switch_profile(was)
