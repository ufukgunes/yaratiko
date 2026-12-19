extends SceneTree
## Drawn art (spec 10, scripts/ui/Art.gd): a picture put under art/ shows up
## in place of what the game draws itself, and nothing changes while there
## is none. Also checks the pictures already delivered (known names, sizes,
## clear corners) and that the artist's list docs/sanat_listesi.csv is up to
## date (tools/art_list.gd writes it).
## Run: godot --headless --path . -s res://tests/test_art.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const FAKE := "user://test_data/art/"
## Screens the game meets (canvas_items/expand on 1280×720): a wider screen
## gets wider, a taller one taller. From 4:3 tablets to 21:9 phones.
const ASPECTS := [4.0 / 3.0, 3.0 / 2.0, 16.0 / 10.0, 16.0 / 9.0, 19.5 / 9.0, 20.0 / 9.0, 21.0 / 9.0]

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # the autoloads are ready
	# loaded, not named: a script run with -s is compiled before the
	# autoloads exist, and these read them
	var list: Array = load("res://scripts/ui/ArtList.gd").all()
	print("-- the artist's list")
	_check_list_file(list)
	print("-- pictures delivered so far")
	_check_delivered(list)
	print("-- where a world's backdrop goes")
	_check_backdrop_rects()
	print("-- with pictures, the game shows them")
	await _check_hooks()
	_clean_fake()
	Art.root = "res://art/"
	Art.forget()
	failures += script_errors.report()
	print("ART RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


## The CSV lists the same files in the same order as the game's own list.
func _check_list_file(list: Array) -> void:
	var f := FileAccess.open("res://docs/sanat_listesi.csv", FileAccess.READ)
	check(f != null, "docs/sanat_listesi.csv is there")
	if f == null:
		return
	var header := f.get_csv_line()
	var col := header.find("Dosya")
	var files: Array = []
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > col and row[0] != "":
			files.append(row[col])
	var want: Array = list.map(func(r): return "art/" + r.file)
	check(files == want, "it is up to date (%d pictures; else: godot --headless --path . -s res://tools/art_list.gd)" % want.size())
	var names := {}
	for r in list:
		names[r.file] = true
	check(names.size() == list.size(), "no picture is listed twice")
	var icon_names := {}
	for e in Art.ICONS:
		icon_names[Art.ICONS[e]] = true
	check(icon_names.size() == Art.ICONS.size(), "every button icon has a name of its own")


## Every picture under art/ (the app icon's folder aside) has a name from
## the list, exactly (a phone tells Apple.png from apple.png, Windows does
## not), is a PNG of the right shape and size, and is clear where it should be.
func _check_delivered(list: Array) -> void:
	var known := {}
	for r in list:
		known[r.file] = r
	var found: Array = []
	_walk("res://art/", "", found)
	var good := 0
	for rel in found:
		if not rel.ends_with(".png"):
			check(false, "art/%s: only PNG pictures are read" % rel)
			continue
		if not known.has(rel):
			check(false, "art/%s: not a name the game knows (see docs/sanat_listesi.csv)" % rel)
			continue
		var img := Image.load_from_file("res://art/" + rel)
		if img == null or img.is_empty():
			check(false, "art/%s: cannot be read" % rel)
			continue
		var problem := _shape_problem(rel, img)
		if problem != "":
			check(false, "art/%s: %s" % [rel, problem])
		else:
			good += 1
	var required := list.filter(func(r): return not r.optional).size()
	check(true, "%d of %d pictures here (%d more optional ones), %d of them good" % [
		found.size(), required, list.size() - required, good])


func _walk(dir: String, rel: String, out: Array) -> void:
	var d := DirAccess.open(dir + rel)
	if d == null:
		return
	for sub in d.get_directories():
		if rel == "" and sub == "icon":
			continue   # the app icon's layers (README), not game art
		_walk(dir, rel + sub + "/", out)
	for file in d.get_files():
		if not file.ends_with(".import") and not file.begins_with("."):
			out.append(rel + file)


## "" when the picture fits its kind.
func _shape_problem(rel: String, img: Image) -> String:
	var w := img.get_width()
	var h := img.get_height()
	if rel.begins_with("backgrounds/"):
		if absf(float(w) / h - 4.0 / 3.0) > 0.01:
			return "%d×%d is not 4:3 (1920×1440)" % [w, h]
		if w < 1280:
			return "%d×%d is too small (1920×1440)" % [w, h]
		if rel.ends_with("_drift.png"):
			if img.get_pixel(0, 0).a > 0.1:
				return "the drift picture should be clear where nothing drifts"
			if _seam(img) > 0.01:
				return "its left and right edges do not meet (it slides round and starts over)"
		return ""
	if w != h:
		return "%d×%d is not square" % [w, h]
	if w < (256 if rel.begins_with("pitpit/") else 128):
		return "%d×%d is too small" % [w, h]
	for p in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		if img.get_pixelv(p).a > 0.1:
			return "its corners should be clear (a transparent background)"
	return ""


## The share of rows where the left and right edge columns clearly differ:
## 0 when they meet, and a cloud cut by one edge shows as a run of rows.
func _seam(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var bad := 0
	var n := 0
	for y in range(0, h, 2):
		var a := img.get_pixel(0, y)
		var b := img.get_pixel(w - 1, y)
		var diff := absf(a.a - b.a) + (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) * minf(a.a, b.a) / 3.0
		bad += int(diff > 0.3)
		n += 1
	return float(bad) / n


## A drawn backdrop covers every screen in every scene, with its ground line
## where that scene stands its creatures; prints the part of the picture that
## is always seen, for the art guide.
func _check_backdrop_rects() -> void:
	var gys := [0.62, 0.72, 0.8, 0.82, 0.84, 0.86, 0.88, 0.9]   # Dino Tracks … Lava Jump
	var pic := HabitatBackground.ART_SIZE
	var covers := true
	var grounded := true
	var seen := Rect2(Vector2.ZERO, pic)
	var worst_cut := 0.0
	for a in ASPECTS:
		var screen := Vector2(maxf(1280.0, 720.0 * a), maxf(720.0, 1280.0 / a))
		for gy in gys:
			var r := HabitatBackground.art_rect(pic, screen, gy)
			covers = covers and r.position.x <= 0.01 and r.position.y <= 0.01 and r.end.x >= screen.x - 0.01 and r.end.y >= screen.y - 0.01
			grounded = grounded and absf(r.position.y + HabitatBackground.ART_GROUND * r.size.y / pic.y - gy * screen.y) < 0.5
			# the screen in picture pixels
			var k := r.size.x / pic.x
			var vis := Rect2(-r.position / k, screen / k)
			seen = seen.intersection(vis)
			worst_cut = maxf(worst_cut, 1.0 - vis.size.x * vis.size.y / (pic.x * pic.y))
	check(covers, "it covers the screen, 4:3 to 21:9, in every scene")
	check(grounded, "its ground line (y = %d) lands where the scene's creatures stand" % HabitatBackground.ART_GROUND)
	check(seen.size.x > 900 and seen.size.y > 400, "always seen: x %d–%d, y %d–%d of 1920×1440 (at most %d %% cut away)" % [
		seen.position.x, seen.end.x, seen.position.y, seen.end.y, roundi(worst_cut * 100)])
	var tile := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	tile.fill(Color(0, 0, 0, 0))
	tile.fill_rect(Rect2i(20, 10, 20, 10), Color.WHITE)
	var cut := tile.duplicate()
	cut.fill_rect(Rect2i(54, 10, 10, 10), Color.WHITE)   # a cloud cut by the right edge
	check(_seam(tile) == 0.0 and _seam(cut) > 0.01, "a drift picture's seam is measured (%.2f / %.2f)" % [_seam(tile), _seam(cut)])
	# twice as big works the same way
	var big := HabitatBackground.art_rect(pic * 2.0, Vector2(1280, 720), 0.8)
	var one := HabitatBackground.art_rect(pic, Vector2(1280, 720), 0.8)
	check(big.is_equal_approx(one), "a picture twice as big lands the same")


func _check_hooks() -> void:
	_clean_fake()
	Art.root = FAKE
	Art.forget()
	# without pictures: the old look
	var pit_script: GDScript = load("res://scripts/ui/PitPit.gd")
	var pit: Control = pit_script.new()
	root.add_child(pit)
	await process_frame
	check(pit._art() == null and pit._body.visible, "no picture: Pıtpıt is drawn by code")
	var b0 := UiKit.round_button("🏠", 96)
	check(b0.text == "🏠" and b0.icon == null, "no picture: a button keeps its emoji")
	var food_script: GDScript = load("res://scripts/ui/FoodItem.gd")
	var apple0: Label = food_script.new("apple")
	check(apple0.get_node_or_null("ArtPicture") == null and apple0.self_modulate.a == 1.0, "no picture: the food is its emoji")
	pit.queue_free()
	apple0.free()
	b0.free()
	var bg_script: GDScript = load("res://scripts/ui/HabitatBackground.gd")
	var bg0: Control = bg_script.new()
	root.add_child(bg0)
	await process_frame
	var layers0 := bg0.get_child_count()
	bg0.queue_free()

	# the pictures arrive
	_fake("pitpit/idle.png", 512, 512, Color("#FF9A4D"))
	_fake("pitpit/idle_talk.png", 512, 512, Color("#E07428"))
	_fake("icons/home.png", 256, 256, Color("#5CC26B"))
	_fake("icons/world_space.png", 256, 256, Color("#5B4B9A"))
	_fake("icons/lock.png", 256, 256, Color("#FFD23F"))
	_fake("words/apple.png", 256, 256, Color("#E63946"))
	_fake("backgrounds/meadow.png", 1920, 1440, Color("#9BD47A"), false)
	_fake("backgrounds/meadow_drift.png", 1920, 1440, Color.WHITE)
	Art.forget()

	pit = pit_script.new()
	root.add_child(pit)
	await process_frame
	pit._talk = 0.0
	check(pit._art() == Art.texture("pitpit/idle") and not pit._body.visible and not pit._tail.visible,
		"Pıtpıt: his picture, and the code's pieces hidden")
	var shown_id: int = pit._art().get_instance_id()
	await process_frame
	check(is_instance_id_valid(shown_id), "he keeps the picture he shows (his drawing holds only its id)")
	pit.pose = "wave"
	check(pit._art() == Art.texture("pitpit/idle"), "a pose without its own picture shows the idle one, not the code's")
	pit.pose = "idle"
	pit._talk = 1.0
	pit._t = 0.05   # the first beat of a word: mouth open
	check(pit._art() == Art.texture("pitpit/idle_talk"), "talking: the open-mouth picture on the beat")
	pit._t = PI / 14.0 + 0.05
	check(pit._art() == Art.texture("pitpit/idle"), "and the closed one between beats")
	pit.queue_free()

	# a picture in use is shared; one nobody shows any more is let go, so the
	# worlds' big backdrops do not pile up in a phone's memory
	var held := Art.texture("backgrounds/meadow")
	check(held != null and Art.texture("backgrounds/meadow") == held, "a picture in use is shared")
	var held_id := held.get_instance_id()
	held = null
	check(not is_instance_id_valid(held_id), "one nobody shows any more is let go")
	check(Art.texture("backgrounds/meadow") != null, "and comes back when asked for again")

	var b := UiKit.round_button("🏠", 96, Color.WHITE, 44)
	check(b.icon == Art.texture("icons/home") and b.text == "" and b.expand_icon, "a button: its icon instead of the emoji")
	UiKit.set_icon(b, "🎲")
	check(b.icon == null and b.text == "🎲", "an emoji without a picture stays an emoji")
	b.free()

	# drawn, not on a label: the world map's islands and the nest's doors
	var map_script: GDScript = load("res://scripts/ui/WorldMap.gd")
	var island_class: GDScript = map_script.get_script_constant_map()["_Island"]
	var island: Control = island_class.new()
	island.icon = "🚀"
	root.add_child(island)
	var island2: Control = island_class.new()
	island2.icon = "🌼"
	root.add_child(island2)
	check(island._pic == Art.icon("🚀") and island._pic != null and island._lock_pic == Art.icon("🔒") and island2._pic == null,
		"the map: a world's picture on its island and the lock's, the emoji for a world without one")
	var door: Control = load("res://scripts/ui/HabitatDoor.gd").new("space")
	check(door._pic != null and door._pic == Art.icon("🚀"), "a locked world's door: the world's picture above it")
	var font := island.get_theme_default_font()
	var sq := Art.emoji_rect(font, "🚀", Vector2(100, 200), 72)
	var w := font.get_string_size("🚀", HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	check(is_equal_approx(sq.size.x, 72.0) and is_equal_approx(sq.get_center().x, 100.0 + w / 2.0) and sq.end.y > 200.0 - 72.0 * 0.5 and sq.position.y < 200.0 - 72.0 * 0.5,
		"the picture fills the emoji's square, around its middle (%s)" % sq)
	island.free()
	island2.free()
	door.free()
	# a hint bubble keeps its bubble: only the emoji is made clear
	var hint := Label.new()
	hint.text = "🍎"
	hint.add_theme_font_size_override("font_size", 44)
	hint.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 30, 3))
	Art.dress(hint, Art.word("apple"), true)
	check(hint.self_modulate.a == 1.0 and hint.get_theme_color("font_color").a == 0.0 and hint.get_node_or_null("ArtPicture") != null,
		"a creature's word bubble: the picture in it, the bubble kept")
	Art.dress(hint, null, true)
	check(not hint.has_theme_color_override("font_color") and hint.get_node_or_null("ArtPicture") == null, "and the emoji back for a word without one")
	hint.free()

	var apple: Label = food_script.new("apple")
	var pic: TextureRect = apple.get_node_or_null("ArtPicture")
	check(pic != null and pic.texture == Art.texture("words/apple") and apple.self_modulate.a == 0.0,
		"the apple on the tray: its picture, the emoji hidden under it")
	check(pic != null and is_equal_approx(pic.offset_right - pic.offset_left, 64.0), "as big as the emoji was (64 px)")
	Art.word_label(apple, "banana")
	check(apple.get_node_or_null("ArtPicture") == null and apple.self_modulate.a == 1.0, "another word without a picture: the emoji is back")
	apple.free()
	var choice := Button.new()
	choice.add_theme_font_size_override("font_size", 90)
	Art.word_button(choice, "apple", "🍎")
	check(choice.icon != null and choice.text == "", "Gölge Eşle's choice: the picture")
	Art.word_button(choice, "banana", "🍌")
	check(choice.icon == null and choice.text == "🍌", "and the emoji for a word without one")
	choice.free()

	var bg: Control = bg_script.new()
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	await process_frame
	var kinds := bg.get_children().map(func(n): return n.get_class())
	check(bg.get_child_count() == 2 and layers0 > 2, "the meadow: its picture and the drift, not the %d drawn layers (%s)" % [layers0, kinds])
	var kept := func(rel: String) -> bool:
		return Art._cache.has(rel) and Art._cache[rel].get_ref() != null
	check(kept.call("backgrounds/meadow") and kept.call("backgrounds/meadow_drift"), "its pictures are kept while it shows them")
	bg.habitat = "space"
	await process_frame
	check(bg.get_child_count() > 2, "a world without a picture is still drawn")
	await process_frame   # (the meadow's layers are freed at the end of a frame)
	check(not kept.call("backgrounds/meadow"), "and the meadow's picture is let go")
	bg.queue_free()
	await process_frame


## A square or 4:3 picture of one colour on a clear background (or filled).
func _fake(rel: String, w: int, h: int, color: Color, clear_edges: bool = true) -> void:
	DirAccess.make_dir_recursive_absolute((FAKE + rel).get_base_dir())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0) if clear_edges else color)
	if clear_edges:
		img.fill_rect(Rect2i(w / 8, h / 8, w * 3 / 4, h * 3 / 4), color)
	img.save_png(FAKE + rel)


func _clean_fake() -> void:
	for sub in ["pitpit", "icons", "words", "backgrounds"]:
		var d := DirAccess.open(FAKE + sub)
		if d == null:
			continue
		for f in d.get_files():
			d.remove(f)
