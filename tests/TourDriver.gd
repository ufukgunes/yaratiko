extends Node

var fake := FakeDrawings.new(5)
## `-- --lang=en` (or bi): the tour in that language; its shots get the
## language in their name (tour_en_07_home.png) so both sets can be compared.
var lang := "tr"
## `-- --art=<folder>`: the tour with the drawn pictures in that folder, for
## instance the stand-ins tests/fake_art.gd makes (Art.gd); its shots are
## tour_art_*.png, beside the code-drawn ones.
var art := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			lang = a.get_slice("=", 1)
		elif a.begins_with("--art="):
			art = a.get_slice("=", 1).trim_suffix("/") + "/"
	if art != "":
		Art.root = art
		print("ART from ", art)
	Settings.language_mode = lang
	Settings.apply_locale()
	# fresh test data: back to the first child only
	SaveManager.switch_profile("p0")
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	SaveManager.clear_draft()
	GameData.draft = {}
	Settings.onboarding_done = true
	Settings.session_limit_min = 0  # (a monkey run that stopped at bedtime leaves its reminder)
	Journal.reset_session()
	Settings.habitat = "meadow"
	Store.reset_mock()
	Settings.voice = false
	Settings.sound = false
	_run()


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/tour_%s%s.png" % [_prefix(), name])


## What a shot's name starts with after tour_: the art and the language.
func _prefix() -> String:
	return ("" if art == "" else "art_") + ("" if lang == "tr" else lang + "_")
	print("shot ", name)


## Watches a creature for `sec` seconds: how long it was off the ground, how
## high it got, whether it did a somersault or flew (spec 3.4's moves).
## A shot is taken `shot_at` seconds in, when given.
func _watch_moves(c: Creature, sec: float, shot_at: float = -1.0, shot_name: String = "") -> Dictionary:
	var out := {"air": 0.0, "top": 0.0, "spin": false, "hover": false}
	var t := 0.0
	while t < sec and is_instance_valid(c):
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if c.jump_height_global() > 20.0:
			out.air += dt
		out.top = maxf(out.top, c.jump_height_global())
		out.spin = out.spin or c._spin >= 0.0
		out.hover = out.hover or c.is_flying()
		if shot_at >= 0.0 and t >= shot_at:
			shot_at = -1.0
			await shot(shot_name)
	return out


## Where something sits in a shot, as fractions of the screen, for the store
## screenshots (StoreShots.gd zooms in on it): tests/out/tour_rects.json.
func note_rect(name: String, r: Rect2) -> void:
	var path := "res://tests/out/tour_rects.json"
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not all is Dictionary:
		all = {}
	var vp := get_viewport().get_visible_rect().size
	all["tour_%s%s" % [_prefix(), name]] = [r.position.x / vp.x, r.position.y / vp.y, r.size.x / vp.x, r.size.y / vp.y]
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(all, "\t"))


## The creature's outline on screen: every part's texture, as drawn.
func _creature_rect(c: Creature) -> Rect2:
	var r := Rect2()
	var first := true
	for p in c.all_parts():
		var xf := p.get_global_transform_with_canvas()
		for corner in [-p.pivot, Vector2(p.tex_size.x, 0) - p.pivot, p.tex_size - p.pivot, Vector2(0, p.tex_size.y) - p.pivot]:
			var g: Vector2 = xf * corner
			if first:
				r = Rect2(g, Vector2.ZERO)
				first = false
			else:
				r = r.expand(g)
	return r


func _run() -> void:
	# a few creatures already living in the nest
	for i in 3:
		var d := fake.creature(["blob", "quadruped", "flyer"][i], i + 1)
		SaveManager.save_creature(d)
	# first-launch intro (spec 7): the egg cracks by itself, a scribble hatches
	get_tree().change_scene_to_file("res://scenes/Intro.tscn")
	await wait(1.0)
	await shot("00_intro_egg")
	await wait(2.6)
	var intro = get_tree().current_scene
	print("INTRO hatched: ", intro.creature != null, " go button: ", intro.go_button.visible)
	await wait(0.8)
	await shot("00b_intro_hatched")
	intro.go_button.pressed.emit()
	await wait(0.6)
	print("INTRO -> ", get_tree().current_scene.scene_file_path)
	get_tree().change_scene_to_file("res://scenes/DrawStudio.tscn")
	await wait(1.2)
	await shot("01_picker")
	var studio = get_tree().current_scene
	var pbub: Rect2 = studio._pit.bubble.get_global_rect()
	var pover: Array = studio._content.get_children().filter(func(n): return n is Panel and n.get_global_rect().intersects(pbub))
	print("PICKER bubble clear of cards=%s" % pover.is_empty())
	if not pover.is_empty():
		push_error("picker: Pıtpıt's bubble over a card")
	Settings.onboarding_done = false
	studio.start_skeleton("biped")
	await wait(1.4)
	await shot("01b_draw_hand")
	var data := fake.creature("biped", 0)
	# real input path: draw a closed loop with mouse events, then bucket-fill it
	var cv: PartCanvas = studio._canvas
	var origin := cv.global_position
	var center := origin + cv.size * 0.5
	_mouse_button(center + Vector2(150, 0), true)
	for i in 41:
		var a := TAU * i / 40.0
		_mouse_move(center + Vector2(cos(a) * 150, sin(a) * 130))
		await get_tree().process_frame
	_mouse_button(center + Vector2(150, 0), false)
	await wait(0.1)
	studio.tool_name = "fill"
	studio.tool_color = Color("#FFD23F")
	studio._apply_tool()
	_mouse_button(center, true)
	_mouse_button(center, false)
	await wait(0.2)
	print("INPUT TEST: ops=%d (expect 2), first stroke pts=%d, empty=%s" % [cv.ops.size(), cv.ops[0]["points"].size() if cv.ops.size() > 0 else 0, cv.is_empty()])
	await shot("02_input_drawn")
	# stickers: open the picker, then stamp two horns + an antenna
	studio._open_sticker_picker()
	await wait(0.4)
	await shot("02b_sticker_picker")
	studio._open_sticker_picker()
	await wait(0.1)
	studio.sticker_id = "horn"
	studio.tool_name = "sticker"
	studio.tool_width = 1
	studio._apply_tool()
	for sp in [Vector2(-90, -150), Vector2(90, -150)]:
		_mouse_button(center + sp, true)
		_mouse_button(center + sp, false)
		await wait(0.05)
	await wait(0.3)
	await shot("02c_stickers")
	cv.undo()
	cv.undo()
	studio.tool_name = "round"
	studio._apply_tool()
	# special brushes: picker + a glitter wave
	studio._open_brush_picker()
	await wait(0.4)
	await shot("02d_brush_picker")
	studio._open_brush_picker()
	studio.tool_name = "glitter"
	studio.tool_color = Color("#7B61FF")
	studio.tool_width = 2
	studio._apply_tool()
	_mouse_button(center + Vector2(-160, 170), true)
	for i in 21:
		_mouse_move(center + Vector2(-160 + i * 16, 170 + sin(i * 0.6) * 25))
		await get_tree().process_frame
	_mouse_button(center + Vector2(160, 170), false)
	await wait(0.3)
	await shot("02e_glitter")
	print("GLITTER LIVE==REPLAY: ", cv._img.get_data() == DrawOps.render(cv.ops, PartCanvas.RES).get_data())
	cv.undo()
	studio.tool_name = "round"
	studio.tool_width = 1
	studio.tool_color = Color("#FFD23F")
	studio._apply_tool()
	studio.tool_name = "round"
	studio._apply_tool()
	for kind in studio.parts:
		var ops: Array = data["parts"][kind]["strokes"]
		studio._canvas.set_ops(ops)
		await wait(0.3)
		await shot("02_draw_" + kind)
		if kind == "body":
			# for the store's first screenshot (StoreShots.gd): the scribble alone
			studio._pit.visible = false
			await shot("02s_store_draw")
			note_rect("02s_store_draw", studio._canvas.get_global_rect())
			studio._pit.visible = true
		studio._on_next()
		await wait(0.3)
	await wait(0.5)
	# the very first creature (spec 7 onboarding): 3 big eyes, the mouth stays a
	# smile, and once the eyes are picked ✓ bounces
	var screen := get_viewport().get_visible_rect()
	var first_panel: Control = studio._face_buttons["eyes"].values()[0].get_parent()
	var first_fits := screen.encloses(first_panel.get_global_rect())
	print("FIRST FACE: eyes=%s mouth tab=%s fits=%s" % [studio._face_buttons["eyes"].keys(), studio._face_tabs.has("mouth"), first_fits])
	if studio._face_buttons["eyes"].size() != 3 or studio._face_tabs.has("mouth") or not first_fits:
		push_error("first face panel")
	await _tap(studio._face_buttons["eyes"]["heart"])
	print("FIRST FACE: picked=%s mouth=%s ✓ bounces=%s" % [studio._creature.face.eyes, studio._creature.face.mouth, studio._next_hint != null])
	if studio._creature.face.eyes != "heart" or studio._next_hint == null:
		push_error("first face pick")
	await wait(0.6)
	await shot("03_face_first")
	print("FIRST FACE: bubble clear of creature=%s" % _bubble_clear(studio))
	if not _bubble_clear(studio):
		push_error("first face: Pıtpıt's bubble over the creature")
	# every creature after it: the whole sticker book
	Settings.onboarding_done = true
	studio.goto_face()
	await wait(0.5)
	await shot("03_face")
	print("FACE: bubble clear of creature=%s" % _bubble_clear(studio))
	# the progress bar at its widest (every part done): pictures + names, on screen
	var chips: Array = studio._steps_box.get_children().map(func(l): return l.text)
	var bar_ok: bool = screen.encloses(studio._next_btn.get_global_rect()) and screen.encloses(studio._steps_box.get_global_rect())
	print("STEPS: %s fits=%s" % [chips, bar_ok])
	if not bar_ok:
		push_error("step bar off screen")
	# 20 eyes and 20 mouths in two tabs: the panel fits the screen, a real tap
	# picks, the mouth tab bounces after the first eyes until it is opened
	var face_panel: Control = studio._face_grids["eyes"].get_parent()
	print("FACE PANEL: %s fits=%s" % [face_panel.get_global_rect(), screen.encloses(face_panel.get_global_rect())])
	if not screen.encloses(face_panel.get_global_rect()):
		push_error("face panel off screen")
	await _tap(studio._face_buttons["eyes"]["star"])
	print("FACE EYES: picked=%s mouth tab bounces=%s" % [studio._creature.face.eyes, studio._mouth_hint != null])
	if studio._creature.face.eyes != "star" or studio._mouth_hint == null:
		push_error("eye sticker tap")
	await shot("03a_face_star")
	await _tap(studio._face_tabs["mouth"])
	await _tap(studio._face_buttons["mouth"]["mustache"])
	print("FACE MOUTH: tab=%s picked=%s bounce stopped=%s" % [studio._face_tab, studio._creature.face.mouth, studio._mouth_hint == null])
	if studio._creature.face.mouth != "mustache" or not studio._face_grids["mouth"].visible or studio._mouth_hint != null:
		push_error("mouth tab")
	await shot("03b_face_mouths")
	studio.draft["face"]["eyes"] = "googly"
	studio.draft["face"]["mouth"] = "teeth"
	studio._creature.face.eyes = "googly"
	studio._creature.face.mouth = "teeth"
	studio._on_next()
	await wait(0.4)
	await shot("04_birth_assemble")
	await wait(1.4)
	await shot("05_birth_alive")
	studio._pit.visible = false   # (the store's first screenshot, as above)
	await shot("05s_store_alive")
	note_rect("05s_store_alive", _creature_rect(studio._creature))
	studio._pit.visible = true
	# spec 3.1: its eyes open, then a big first yawn
	var yawned := false
	for i in 14:
		if studio._creature.face.drowsy and studio._creature.face.mood == "yawn":
			yawned = true
			break
		await wait(0.1)
	print("BIRTH: first yawn=%s" % yawned)
	if not yawned:
		push_error("no yawn at birth")
	while studio.step != "name":
		await wait(0.2)
	await wait(1.2)
	await shot("06_name")
	while studio._busy:
		await wait(0.1)
	var new_id: String = studio.draft["id"]
	studio._on_next()
	await wait(1.5)
	await shot("07_home")
	var home = get_tree().current_scene
	var c: Creature = home.creatures[home.creatures.size() - 1]
	for cr in home.creatures:
		if cr.data["id"] == new_id:
			c = cr
	var item: FoodItem = home._food_tray.get_child(0)
	home.feed(c, item)
	await wait(2.0)
	await shot("08_feed_word")
	_tray_clear(home)
	await wait(3.0)
	# wash: scrub over the creature
	home._show_tray(home._soap_panel)
	for i in 8:
		home._on_scrub(c.face.global_position + Vector2(i * 6, 0), 320.0)
		await wait(0.05)
	await wait(0.3)
	await shot("09_wash")
	await wait(2.5)
	# grow: it shows off the move it has just learned (spec 3.4), a somersault...
	home.give_xp(c, 15)
	var said_flip: String = home._pit._last_key
	var flip: Dictionary = await _watch_moves(c, 1.6)
	await shot("10_grown")
	# ...and at the last stage it flies; then its ID card flips in (spec 3.4), once
	home.give_xp(c, 20)
	var said_fly: String = home._pit._last_key
	var flight: Dictionary = await _watch_moves(c, 4.4, 1.6, "10c_flying")
	var moves_ok: bool = flip.spin and said_flip == "PIT_GREW_FLIP" and flight.hover and flight.air >= 1.6 \
		and said_fly == "PIT_GREW_FLY" and flight.top < 400.0
	print("NEW MOVES: flip=%s (%s) flew=%s (%s): %.1f s in the air, %d px up" % [flip.spin, said_flip,
		flight.hover, said_fly, flight.air, flight.top])
	if not moves_ok:
		push_error("new moves on growing")
	var reveal: IdCardReveal = _find(home, IdCardReveal)
	var card_ok: bool = reveal != null and reveal._card != null and get_viewport().get_visible_rect().encloses(reveal._card.get_global_rect())
	if card_ok:
		# the grown-ups' line under the card and above the bottom bar; ✓ on screen, off the card
		var hint_r: Rect2 = reveal.get_node("PrintHint").get_global_rect()
		var ok_r: Rect2 = reveal.get_node("Ok").get_global_rect()
		var bar_top: float = home._new_btn.get_global_rect().position.y
		card_ok = not hint_r.intersects(reveal._card.get_global_rect()) and hint_r.end.y <= bar_top \
			and get_viewport().get_visible_rect().encloses(ok_r) and get_viewport().get_visible_rect().encloses(hint_r)
	print("ID CARD: stage=%d shown=%s fits=%s seen saved=%s Pıtpıt's bubble hidden=%s" % [CreatureBrain.stage(c.data), reveal != null, card_ok,
		SaveManager.load_creature(c.data["id"]).get("card_seen", false), not home._pit.bubble.visible])
	if not card_ok:
		push_error("ID card reveal")
	await shot("10b_id_card")
	if reveal:
		reveal.back_close()
	await wait(0.6)
	print("ID CARD: closed=%s" % (_find(home, IdCardReveal) == null))
	# healthy food and sweets (spec 3.2), never a scolding: fruit -> 💪 and the
	# word "healthy"; two sweets in a row -> Pıtpıt suggests some fruit too.
	# (pear and cupcake are never a creature's dislike)
	home._show_tray(home._food_panel)
	home.feed(c, _tray_food(home, "pear"))
	await wait(4.2)
	var healthy_line: String = home._pit._last_key
	for i in 2:
		home.feed(c, _tray_food(home, "cupcake"))
		await wait(4.2 if i == 0 else 4.0)
	await shot("10c_sweets")
	var words: Array = c.data["words"]
	print("FOOD KINDS: healthy=%s (%s) sweet=%s, after two sweets: %s" % [words.has("healthy"), healthy_line, words.has("sweet"), home._pit._last_key])
	if not words.has("healthy") or not words.has("sweet") or home._pit._last_key != "PIT_SWEET_AGAIN":
		push_error("healthy / sweet food")
	home._show_tray(null)
	# hungry (spec 3.2): no number, no scolding; the tummy rumbles, the
	# creature looks at the 🍎 button and the button wiggles
	home._hungry(c)
	await wait(0.15)
	var wiggling: bool = home._food_wiggle != null and home._food_wiggle.is_running()
	var rumbled: bool = c.voice._cache.has("rumble") or not Settings.sound
	print("HUNGRY: rumble=%s food button wiggles=%s" % [rumbled, wiggling])
	if not wiggling or not rumbled:
		push_error("hungry creature")
	await wait(0.6)
	# a hint bubble rises with a jump: it stays above the eyes, never on the face
	c.show_hint("😋", 2.0)
	c.jump(1.3)
	var hint_ok := true
	for i in 10:
		await wait(0.07)
		hint_ok = hint_ok and _hint_clear(c)
	print("HINT off the face while jumping: %s" % hint_ok)
	if not hint_ok:
		push_error("hint bubble on the creature's face")
	# content (spec 3.2, 6.4): no number anywhere; little hearts rise around a
	# happy creature, and it glows a touch brighter while it is happy
	await wait(1.6)
	c.set_state(Creature.State.IDLE)
	c.float_hearts()
	await wait(0.6)
	var hearts := c.get_children().filter(func(n): return n is Label and n.text == "❤️").size()
	var glow: float = c.body._mat.get_shader_parameter("brightness")
	await shot("10d_content_hearts")
	print("CONTENT: %d hearts, happy glow %.2f" % [hearts, glow])
	if hearts < 3 or glow < 1.05:
		push_error("content hearts / happy glow")
	# night
	home.toggle_night()
	await wait(2.0)
	await shot("11_night")
	home.toggle_night()
	await wait(1.0)
	# word book
	var wb := WordBook.new(home.creatures)
	home.add_child(wb)
	wb._select(home.creatures.find(c))
	await wait(0.5)
	await shot("12_wordbook")
	print("BACK closes word book: ", BackKey.go_back() == "panel" and wb.is_queued_for_deletion())
	# parent gate + zone
	home.open_parent_gate()
	await wait(0.4)
	await shot("13_parent_gate")
	var gates := home.get_children().filter(func(n): return n is ParentGate)
	print("BACK closes parent gate: ", BackKey.go_back() == "panel" and gates[0].is_queued_for_deletion())
	await wait(0.1)
	home.open_parent_zone()
	await wait(0.4)
	await shot("14_parent_zone")
	var cdata: Dictionary = c.data
	var card_path: String = await CardExporter.id_card(home, cdata)
	var page_path: String = await CardExporter.coloring_page(home, cdata)
	print("EXPORT: ", card_path, " ", page_path)
	var pdf_path := page_path.get_basename() + ".pdf"
	var pdf := FileAccess.get_file_as_bytes(pdf_path)
	print("PDF: %d bytes, header=%s, eof=%s" % [pdf.size(), pdf.slice(0, 8).get_string_from_ascii(), pdf.slice(pdf.size() - 6).get_string_from_ascii().strip_edges()])
	DirAccess.copy_absolute(pdf_path, "res://tests/out/export_coloring.pdf")
	Image.load_from_file(card_path).save_png("res://tests/out/export_card.png")
	var pg := Image.load_from_file(page_path)
	pg.resize(620, 877)
	pg.save_png("res://tests/out/export_coloring.png")
	# the creature itself, transparent around it (spec 8.2), from its row's 🖼
	var pic_path: String = await CardExporter.creature_picture(home, cdata)
	var pic := Image.load_from_file(pic_path)
	var pic_clear: bool = pic.get_pixel(4, 4).a < 0.02 and pic.get_pixel(pic.get_width() - 5, pic.get_height() - 5).a < 0.02
	var pic_fill: float = float(pic.get_used_rect().size.y) / pic.get_height()
	print("PICTURE: %s corners clear=%s creature fills %d%% of the height" % [pic.get_size(), pic_clear, int(pic_fill * 100)])
	if not pic_clear or pic_fill < 0.5:
		push_error("creature picture")
	pic.save_png("res://tests/out/export_picture.png")
	# classroom activity sheet (spec 13), from the parent zone's button
	var zone: ParentZone = home.get_children().filter(func(n): return n is ParentZone)[0]
	# the gallery: every creature's row starts with its picture
	var thumbs := zone._list.find_children("Thumb", "", true, false)
	print("GALLERY: %d pictures for %d creatures" % [thumbs.size(), zone.creatures.size()])
	if thumbs.size() != zone.creatures.size():
		push_error("parent zone gallery")
	zone.activity_button.pressed.emit()
	await wait(0.6)
	var sheet_path := CardExporter.export_dir().path_join("yaratik_ciz_etkinlik_tr.png")
	var sheet := Image.load_from_file(sheet_path)
	print("ACTIVITY: %s pdf=%s" % [sheet.get_size(), FileAccess.file_exists(sheet_path.get_basename() + ".pdf")])
	sheet.resize(620, 877)
	sheet.save_png("res://tests/out/export_activity.png")
	# the bottom of the list: the studio's other apps (no store link yet)
	var zscroll: ScrollContainer = zone._list.get_parent().get_parent()
	zscroll.scroll_vertical = 100000
	await wait(0.3)
	await shot("14b_parent_apps")
	var metrics := zone._list.find_child("TestMetrics", false, false) as Label
	print("TEST METRICS (debug build): ", metrics.text.replace("\n", " | ") if metrics else "missing")
	var top_learner := zone.find_child("TopLearner", true, false) as Label
	print("TOP LEARNER: ", top_learner.text if top_learner else "none")
	# spec 14: the no-timers, no-punishment promise is there in plain words
	var promise := zone.find_child("Promise", true, false) as Label
	print("PROMISE: ", promise.text if promise else "missing")
	if promise == null or promise.text != tr("PARENT_PROMISE"):
		push_error("parent zone promise")
	# the time reminder: once one is on, a line under it says what it does
	_button(zone, tr("PARENT_TIMER_MIN") % 30).pressed.emit()
	await wait(0.4)
	var zone2: ParentZone = home.get_children().filter(func(n): return n is ParentZone and not n.is_queued_for_deletion())[0]
	await shot("14c_parent_timer")
	print("TIMER: %d min, note=%s" % [Settings.session_limit_min, not zone2.find_children("*", "Label", true, false).filter(
		func(l): return l.text == tr("PARENT_TIMER_NOTE")).is_empty()])
	_button(zone2, tr("PARENT_TIMER_OFF")).pressed.emit()
	await wait(0.3)
	# balloons
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/Balloons.tscn")
	await wait(3.5)
	await shot("15_balloons")
	var game = get_tree().current_scene
	game.caught = 4
	game._win()
	await wait(3.5)
	await shot("16_balloons_win")
	get_tree().change_scene_to_file("res://scenes/minigames/HideSeek.tscn")
	await wait(2.5)
	await shot("17_hide_seek")
	var hs = get_tree().current_scene
	hs._found()
	await wait(1.2)
	await shot("18_hide_found")
	print("BACK from a mini-game: ", BackKey.go_back() == "scene")
	await wait(1.0)
	print("BACK landed home: ", get_tree().current_scene.scene_file_path, "  again (nest stays): '", BackKey.go_back(), "'")
	# shadow match + dance party
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/ShadowMatch.tscn")
	await wait(1.5)
	await shot("18b_shadow")
	var sm = get_tree().current_scene
	for b in sm._buttons:
		if b.get_meta("word") == sm.answer:
			b.pressed.emit()
	await wait(0.9)
	await shot("18c_shadow_match")
	get_tree().change_scene_to_file("res://scenes/minigames/DanceParty.tscn")
	await wait(2.0)
	await shot("18d_dance")
	var dp = get_tree().current_scene
	dp._good_move()
	await wait(0.2)
	dp.good = dp.GOAL - 1
	dp._good_move()
	await wait(1.5)
	await shot("18e_dance_win")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.2)
	get_tree().current_scene._games_panel.visible = true
	await wait(0.3)
	await shot("18f_game_picker")
	# worlds: locked space -> show a grown-up -> parent store -> buy (mock) -> visit
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/WorldMap.tscn")
	await wait(1.5)
	await shot("19_worlds")
	var map = get_tree().current_scene
	var card := ShowParentCard.new("space", SaveManager.load_creature(new_id))
	card.unlocked.connect(func(_id): map._refresh())
	map.add_child(card)
	await wait(1.6)
	await shot("20_show_parent")
	var store := ParentStore.new("space")
	store.bought.connect(func(id):
		card.unlocked.emit(id)
		card.queue_free())
	map.add_child(store)
	await wait(0.5)
	await shot("21_parent_store")
	var vp_rect := get_viewport().get_visible_rect()
	var off_screen := store.find_children("*", "Button", true, false).filter(
		func(b: Button): return not vp_rect.encloses(b.get_global_rect().grow(-1)))
	var words_box: ScrollContainer = store.find_child("Words", true, false)
	print("STORE: %d words, buttons on screen=%s, words scroll=%s" % [GameData.habitat("space")["words"].size(),
		off_screen.is_empty(), words_box.get_v_scroll_bar().max_value > words_box.size.y])
	# what the pack teaches (spec 5.3), and the word list still has room
	var learns: Label = store.find_child("Learns", true, false)
	var learns_ok: bool = learns != null and vp_rect.encloses(learns.get_global_rect()) and words_box.size.y >= 80.0
	print("STORE LEARNS: fits=%s (words box %d px): %s" % [learns_ok, words_box.size.y, learns.text if learns else "missing"])
	if not learns_ok:
		push_error("store learning goals")
	# the pack playing beside its words (spec 5.3 "önizleme"): the child's own
	# creature in space with the helmet on, catching a space food, its word shown
	var preview: Control = store.find_child("Preview", true, false)
	var pc: Creature = store._preview_creature
	var helmet: bool = pc != null and pc.face != null and pc.face.get_node_or_null("PackSticker") != null
	var cap: Label = preview.get_node_or_null("Caption") if preview else null
	var waited := 0.0
	while cap and cap.modulate.a < 0.95 and waited < 6.0:
		await wait(0.1)
		waited += 0.1
	var seen: bool = preview != null and vp_rect.encloses(preview.get_global_rect()) and preview.size.y >= 120.0
	var caught: bool = cap != null and cap.modulate.a >= 0.95 and cap.text.contains(GameData.word(GameData.habitat("space")["foods"][0], "en"))
	print("STORE PREVIEW: %s in view=%s helmet=%s first food caught=%s (\"%s\")" % [preview.size if preview else Vector2.ZERO,
		seen, helmet, caught, cap.text.replace("\n", " / ") if cap else "missing"])
	if not seen or not helmet or not caught or pc.data.get("id", "intro_demo") == "intro_demo":
		push_error("store preview")
	await shot("21b_store_preview")
	store._buy("hab_space")
	await wait(1.5)
	await shot("22_worlds_unlocked")
	Settings.habitat = "space"
	get_tree().set_meta("arrived_habitat", "space")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.8)
	await shot("23_home_space")
	get_tree().current_scene._games_panel.visible = true
	await wait(0.3)
	await shot("23_space_games")
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/StarJump.tscn")
	await wait(1.2)
	var sj = get_tree().current_scene
	var star0: Label = sj._stars[0]
	var aim := star0.position + star0.size / 2
	_mouse_button(aim, true)
	_mouse_button(aim, false)
	var t0 := 0.0
	while sj.caught == 0 and t0 < 4.0:
		await get_tree().process_frame
		t0 += get_process_delta_time()

	print("STARJUMP caught by real tap: ", sj.caught)
	await wait(0.2)
	await shot("23_starjump")
	sj.caught = sj.GOAL - 1
	sj._catch(sj._stars[0])
	await wait(1.0)
	await shot("23_starjump_win")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	# ocean: parent store text, mock purchase, visit
	var ostore := ParentStore.new("ocean")
	get_tree().current_scene.add_child(ostore)
	await wait(0.5)
	await shot("23b_store_ocean")
	Store.purchase("hab_ocean")
	await wait(1.0)
	# the Ocean pack unlocks the Swimmer skeleton
	get_tree().change_scene_to_file("res://scenes/DrawStudio.tscn")
	await wait(1.4)
	get_tree().current_scene.goto_picker()
	await wait(1.2)
	await shot("23b_picker_swimmer")
	var fish := fake.creature("swimmer", 7)
	SaveManager.save_creature(fish)
	Settings.habitat = "ocean"
	get_tree().set_meta("arrived_habitat", "ocean")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.8)
	await shot("23c_home_ocean")
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/OceanHide.tscn")
	await wait(2.5)
	await shot("23c_sea_hide")
	var oh = get_tree().current_scene
	oh._found()
	await wait(1.0)
	await shot("23c_sea_found")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.5)
	home = get_tree().current_scene
	home._food_panel.visible = true
	home._pit.say("PIT_TAP_CREATURE", 3.0)
	await wait(0.6)
	await shot("23d_ocean_foods")
	_tray_clear(home)
	home._food_panel.visible = false
	for cr in home.creatures:
		CreatureBrain.learn(cr.data, "fish")
	home._chatter()
	await wait(0.6)
	await shot("23e_chatter")
	Store.purchase("hab_dino")
	await wait(1.0)
	Settings.habitat = "dino"
	get_tree().set_meta("arrived_habitat", "dino")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.8)
	await shot("23f_home_dino")
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/DinoTracks.tscn")
	await wait(1.2)
	var dt = get_tree().current_scene
	var small_p: Control = dt._pairs[0][0] if not dt._pairs[0][0].big else dt._pairs[0][1]
	var spp := small_p.global_position + small_p.size / 2
	_mouse_button(spp, true)
	_mouse_button(spp, false)
	await wait(0.3)
	for col in 3:
		for p2 in dt._pairs[col]:
			if p2.big:
				dt.tap_print(col, p2)
		await wait(0.6)
	await shot("23f_tracks")
	for col in range(3, 5):
		for p2 in dt._pairs[col]:
			if p2.big:
				dt.tap_print(col, p2)
		await wait(0.6)
	await wait(2.5)
	await shot("23f_tracks_win")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.2)
	# stars + nest decorations
	home = get_tree().current_scene
	Nest.add_stars(6)
	home._show_tray(home._decor_panel)
	await wait(0.3)
	for b in home._decor_panel.get_child(0).get_children():
		if b.get_meta("decor") in ["sunflower", "teddy", "castle"]:
			b.pressed.emit()
	await wait(1.0)
	await shot("23g_decor")
	home._show_tray(home._decor_panel)
	home._social()
	await wait(3.6)
	await shot("23h_social")
	Store.purchase("hab_ice")
	await wait(1.0)
	Settings.habitat = "ice"
	get_tree().set_meta("arrived_habitat", "ice")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.8)
	await shot("23i_home_ice")
	get_tree().set_meta("play_creature", new_id)
	get_tree().change_scene_to_file("res://scenes/minigames/SnowSlide.tscn")
	await wait(1.0)
	var ss = get_tree().current_scene
	var tries := 0
	while ss.built < 3 and tries < 8:
		if ss._ball != null and not ss._crossed and ss._ball.position.x - ss.creature.position.x < 135.0:
			_mouse_button(Vector2(640, 300), true)
			_mouse_button(Vector2(640, 300), false)
			tries += 1
			await wait(0.9)
		await get_tree().process_frame
	print("SNOWSLIDE built ", ss.built, " in ", tries, " taps")
	await wait(1.5)
	await shot("23i_snow_win")
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	for hid in ["candy", "lava"]:
		Store.purchase("hab_" + hid)
		await wait(1.0)
		Settings.habitat = hid
		get_tree().set_meta("arrived_habitat", hid)
		get_tree().change_scene_to_file("res://scenes/Home.tscn")
		await wait(1.8)
		await shot("23j_home_" + hid)
		if hid == "candy":
			get_tree().set_meta("play_creature", new_id)
			get_tree().change_scene_to_file("res://scenes/minigames/CakeMaker.tscn")
			await wait(1.2)
			var cm = get_tree().current_scene
			for k in 2:
				for b in cm._buttons:
					if b.get_meta("color") == cm.target:
						b.pressed.emit()
						break
				await wait(1.3)
			await shot("23j_cake")
			for b in cm._buttons:
				if b.get_meta("color") == cm.target:
					b.pressed.emit()
					break
			await wait(6.0)
			await shot("23j_cake_eaten")
		if hid == "lava":
			get_tree().set_meta("play_creature", new_id)
			get_tree().change_scene_to_file("res://scenes/minigames/LavaJump.tscn")
			await wait(1.2)
			var lj = get_tree().current_scene
			# a hot tap (real click), then the cold one
			var hot: Control = lj._stones[0][0] if not lj._stones[0][0].cold else lj._stones[0][1]
			var hp := hot.global_position + hot.size / 2
			_mouse_button(hp, true)
			_mouse_button(hp, false)
			await wait(0.3)
			for col in 2:
				for s2 in lj._stones[col]:
					if s2.cold:
						lj.tap_stone(col, s2)
				await wait(0.8)
			await shot("23j_lava_game")
			for col in range(2, 4):
				for s2 in lj._stones[col]:
					if s2.cold:
						lj.tap_stone(col, s2)
				await wait(0.8)
			await wait(1.0)
			await shot("23j_lava_win")
	get_tree().change_scene_to_file("res://scenes/WorldMap.tscn")
	await wait(1.5)
	await shot("23k_worlds_all")
	# time reminder: limit reached -> everyone sleeps, overlay blocks play
	Settings.session_limit_min = 15
	Journal.session_seconds = 15 * 60.0
	await wait(1.5)
	await shot("24_bedtime")
	Settings.session_limit_min = 0
	Journal.reset_session()
	# story: 4 pages starring the creature, then the end
	get_tree().set_meta("play_creature", SaveManager.list_creatures()[0]["id"])
	get_tree().change_scene_to_file("res://scenes/Story.tscn")
	await wait(1.0)
	var story = get_tree().current_scene
	for spg in 4:
		var st := 0.0
		while story._busy and st < 10.0:
			await wait(0.25)
			st += 0.25
		await shot("28_story_%d" % (spg + 1))
		print("STORY page %d: %s" % [spg + 1, story._text.text])
		if not _hint_clear(story.creature):
			push_error("story page %d: the hint bubble is on the creature's face" % (spg + 1))
		story._next.pressed.emit()
		await wait(0.3)
	await wait(0.5)
	await shot("28_story_end")
	print("STORY end shown=%s food learned=%s" % [story._end_row != null, story.food in story.creature.data["words"]])
	# family: 🥚 -> tap two creatures -> they hug, an egg appears -> 3 taps -> baby
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.2)
	var fhome = get_tree().current_scene
	var before: int = SaveManager.list_creatures().size()
	fhome.start_family()
	await wait(0.3)
	var pa: Creature = fhome.creatures[0]
	var pb: Creature = fhome.creatures[1]
	_mouse_button(pa.body_center_global(), true)
	_mouse_button(pa.body_center_global(), false)
	await wait(0.3)
	await shot("27_family_pick")
	# wandering creatures can overlap (narrow screens): if the tap lands on
	# a creature hidden behind another, try the next one
	for cand in fhome.creatures.slice(1):
		pb = cand
		_mouse_button(pb.body_center_global(), true)
		_mouse_button(pb.body_center_global(), false)
		var ft := 0.0
		while not is_instance_valid(fhome.egg) and ft < 4.0:
			await wait(0.25)
			ft += 0.25
		if is_instance_valid(fhome.egg):
			break
	await wait(0.8)
	await shot("27_family_egg")
	if not is_instance_valid(fhome.egg):
		push_error("FAMILY: no egg after tapping every creature")
	for k in (3 if is_instance_valid(fhome.egg) else 0):
		_mouse_button(fhome.egg.global_position + Vector2(0, -60), true)
		_mouse_button(fhome.egg.global_position + Vector2(0, -60), false)
		await wait(0.4)
	await wait(1.4)
	await shot("27_family_baby")
	var babies := SaveManager.list_creatures().filter(func(d): return d.has("parents"))
	print("FAMILY: creatures %d -> %d, baby=%s parents=%s" % [before, SaveManager.list_creatures().size(),
		babies[0]["name"] if babies.size() > 0 else "-", babies[0]["parents"] if babies.size() > 0 else []])
	await wait(3.5)
	if babies.size() > 0:  # a baby's ID card names its family; ocean card template
		var bcard: String = await CardExporter.id_card(fhome, babies[0], "ocean")
		Image.load_from_file(bcard).save_png("res://tests/out/export_card_baby.png")
	# profiles: parent adds a second child -> "who's playing?" -> an empty nest -> back
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	var phome = get_tree().current_scene
	var p0_count := SaveManager.list_creatures().size()
	var p0_stars := Nest.stars
	phome.open_parent_zone()
	await wait(0.4)
	var pz: ParentZone = null
	for n in phome.get_children():
		if n is ParentZone:
			pz = n
	pz.add_profile_button.pressed.emit()
	await wait(0.5)
	await shot("29_profiles_parent")
	print("PROFILES: %d" % SaveManager.profiles.size())
	for n in phome.get_children():
		if n is ParentZone and not n.is_queued_for_deletion():
			pz = n   # (a new child rebuilds the corner)
	pz.reset_button.pressed.emit()   # (armed only: with two children it says whose go)
	await wait(0.3)
	await shot("29_profiles_reset_armed")
	get_tree().change_scene_to_file("res://scenes/Profiles.tscn")
	await wait(1.0)
	await shot("29_profiles_who")
	var picker = get_tree().current_scene
	var new_pid: String = SaveManager.profiles[1]["id"]
	var pbtn: Button = picker.buttons[new_pid]
	_mouse_button(pbtn.get_global_rect().get_center(), true)
	_mouse_button(pbtn.get_global_rect().get_center(), false)
	await wait(1.5)
	await shot("29_profiles_new_egg")   # (a new child: their own egg hatches)
	print("PROFILE %s: creatures=%d stars=%d scene=%s" % [SaveManager.current_profile, SaveManager.list_creatures().size(), Nest.stars, get_tree().current_scene.scene_file_path])
	SaveManager.switch_profile("p0")
	print("PROFILE p0 again: creatures=%d (was %d) stars=%d (was %d)" % [SaveManager.list_creatures().size(), p0_count, Nest.stars, p0_stars])
	print("PROFILE removed=%s" % SaveManager.remove_profile(new_pid))
	# spec 3.1/3.2/3.4 details: typed name (parent), disliked food, song, dreams
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	var dh = get_tree().current_scene
	dh.open_parent_zone()
	await wait(0.4)
	var rz2: ParentZone = null
	for n in dh.get_children():
		if n is ParentZone:
			rz2 = n
	var first_row: HBoxContainer = rz2._list.get_child(0)
	var target_id: String = rz2.creatures[0].data["id"]
	for b in first_row.get_children():
		if b is Button and b.get_meta("emoji", b.text) == "✏️":   # (its drawn icon has no text)
			b.pressed.emit()
	await wait(0.2)
	rz2.rename_edit.text = "Bobo"
	await shot("30_rename")
	rz2.rename_edit.text_submitted.emit("Bobo")
	await wait(0.3)
	print("RENAME: %s" % SaveManager.load_creature(target_id).get("name", ""))
	rz2.queue_free()
	var dc: Creature = dh.creatures[0]
	dc.position.x = 640
	dc.auto_wander = false
	var bad := FoodItem.new(CreatureBrain.dislike(dc.data))
	dh._food_tray.add_child(bad)
	dh._food_panel.visible = true
	dh.feed(dc, bad)
	await wait(2.0)
	await shot("30_yuck")
	print("YUCK: %s mood=%s" % [CreatureBrain.dislike(dc.data), dc.face.mood if dc.face else "-"])
	await wait(2.5)
	dc.data["growth"] = {"stage": 2, "xp": 30}
	dc.data.erase("card_seen")   # grown up away from the nest: the card waits there
	dc.grow_to(2)
	dc.sing()
	await wait(0.9)
	await shot("30_sing")
	dh.toggle_night()
	await wait(6.0)
	await shot("30_dreams")
	dh.toggle_night()
	await wait(0.5)
	# locked magic brush: ⭐ in the picker -> 5 s self-drawing preview -> 👪 -> brush set store
	Store.reset_mock()
	GameData.draft = {}
	get_tree().change_scene_to_file("res://scenes/DrawStudio.tscn")
	await wait(1.0)
	var bs = get_tree().current_scene
	bs.start_skeleton("blob")
	await wait(1.0)
	bs._open_brush_picker()
	await wait(0.3)
	var bpicker: Node = bs._content.get_node("BrushPicker")
	var locked_btn: Button = null
	for b in bpicker.get_child(0).get_children():
		if b is Button and b.text == "⭐" and locked_btn == null:
			locked_btn = b
	print("BRUSH locked count=%d owned=%s on screen=%s" % [GameData.all_special_brushes().size() - GameData.special_brushes().size(),
		GameData.special_brushes(), get_viewport().get_visible_rect().encloses(bpicker.get_global_rect())])
	locked_btn.pressed.emit()
	await wait(2.5)
	await shot("31_brush_preview_mid")
	await wait(3.8)  # the preview's 25 short waits run a little over 5 s
	await shot("31_brush_locked")
	print("BRUSH picker with 👪 on screen=%s" % get_viewport().get_visible_rect().encloses(bpicker.get_global_rect()))
	var ask: Button = bpicker.get_child(0).get_node("AskGrownUp")
	ask.pressed.emit()
	await wait(0.3)
	for n in bs.get_children():
		if n is ParentGate:
			n.passed.emit()
			n.queue_free()
	await wait(0.5)
	await shot("31_brush_store")
	var bstore: ParentStore = null
	for n in bs.get_children():
		if n is ParentStore:
			bstore = n
	var bvp := get_viewport().get_visible_rect()
	var b_off := bstore.find_children("*", "Button", true, false).filter(
		func(b: Button): return not bvp.encloses(b.get_global_rect().grow(-1)))
	print("BRUSH store: %d brushes, buttons on screen=%s" % [GameData.all_special_brushes().size(), b_off.is_empty()])
	bstore._buy("brush_magic")
	await wait(2.0)
	print("BRUSH after buy: owned=%s store_open=%s" % [GameData.special_brushes(), is_instance_valid(bstore)])
	# pack stickers: trial ones are free, the rest show ⭐ -> Pıtpıt names the world -> 👪
	bs._open_sticker_picker()
	await wait(0.4)
	var spick: Control = bs._content.get_node("StickerPicker")
	var sgrid: GridContainer = spick.find_child("StickerGrid", true, false)
	var stabs: HBoxContainer = spick.find_child("StickerTabs", true, false)
	stabs.get_node("StTab_space").pressed.emit()
	await wait(0.3)
	var trial_ok := GameData.sticker_unlocked("helmet")
	var inside := get_viewport().get_visible_rect().encloses(spick.get_global_rect())
	print("STICKERS: helmet trial=%s planet locked=%s tabs=%d space=%d on screen=%s" % [trial_ok,
		not GameData.sticker_unlocked("planet"), stabs.get_child_count(), sgrid.get_child_count(), inside])
	sgrid.get_node("St_planet").pressed.emit()
	await wait(0.6)
	await shot("33_stickers_locked")
	# draw the trial helmet on the canvas
	sgrid.get_node("St_helmet").pressed.emit()
	await wait(0.2)
	var scv: PartCanvas = bs._canvas
	var sc := scv.global_position + scv.size * Vector2(0.5, 0.35)
	_mouse_button(sc, true)
	_mouse_button(sc, false)
	await wait(0.4)
	await shot("33_sticker_helmet")
	# a locked world's door in the nest: a creature peeks in, tap -> show-a-grown-up card
	Settings.habitat = "meadow"
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.2)
	var doorhome = get_tree().current_scene
	await wait(1.6)
	var owed: IdCardReveal = _find(doorhome, IdCardReveal)
	print("ID CARD owed: shown=%s" % (owed != null))
	if owed == null:
		push_error("owed ID card")
	else:
		await shot("32a_card_owed")
		owed.back_close()
		await wait(0.6)
	# closed with back before its picture is drawn: nothing left behind, no error
	var quick := IdCardReveal.new(doorhome.creatures[0].data)
	doorhome.add_child(quick)
	quick.back_close()
	await wait(0.5)
	print("ID CARD closed while drawing: gone=%s" % (_find(doorhome, IdCardReveal) == null))
	print("DOOR: %s" % (doorhome.door.habitat_id if doorhome.door else "none"))
	if doorhome.door:
		doorhome.peek_door()
		await wait(4.0)
		await shot("32_door_peek")
		var door_pt: Vector2 = doorhome.door.get_global_rect().get_center()
		_mouse_button(door_pt, true)
		_mouse_button(door_pt, false)
		await wait(1.0)
		await shot("32_door_card")
		var cards := doorhome.get_children().filter(func(n): return n is ShowParentCard)
		print("DOOR card open=%s" % (cards.size() == 1))
		for n in cards:
			n.queue_free()
	# music: background render -> play -> habitat switch -> jingle -> off with sound
	# (both switches: other tests save settings with music off, and then this
	# step used to wait 20 s for nothing)
	Settings.sound = true
	Settings.music = true
	Music.play_habitat("ice")
	var mt := 0.0
	while not Music.is_playing() and mt < 20.0:
		await wait(0.25)
		mt += 0.25
	print("MUSIC: ice playing=%s after %.1f s" % [Music.is_playing(), mt])
	Music.play_jingle()
	await wait(0.5)
	print("MUSIC: jingle playing=%s" % Music._jingle.playing)
	Settings.sound = false
	Settings.changed.emit()
	await wait(0.6)
	print("MUSIC: off with sound=%s" % (not Music.is_playing()))
	# a full nest (Home.MAX_OUT): the rest wait in the tent; one comes out
	for i in 9:
		SaveManager.save_creature(fake.creature(["blob", "biped", "quadruped", "flyer"][i % 4], 20 + i))
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.5)
	var thome = get_tree().current_scene
	await shot("34_tent_nest")
	var resting_before: int = thome._resting.size()
	thome.open_tent()
	await wait(1.2)
	await shot("34_tent_open")
	var tent: TentPanel = _find(thome, TentPanel)
	var opened := tent != null   # (a tap there frees it)
	var drawn: int = tent._grid.get_children().filter(func(c): return c.find_child("Still", false, false) != null).size() if opened else 0
	if opened:
		tent._pick(tent.resting[0])
	await wait(1.4)
	await shot("34_tent_out")
	print("TENT: out=%d resting %d -> %d, pictures in the tent %d" % [thome.creatures.size(), resting_before, thome._resting.size(), drawn])
	if not opened or drawn != resting_before or thome.creatures.size() != thome.MAX_OUT or thome._resting.size() != resting_before:
		push_error("tent")
	# parent zone: reset progress needs two taps, then the app starts fresh
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	var rhome = get_tree().current_scene
	rhome.open_parent_zone()
	await wait(0.4)
	var rz: ParentZone = null
	for n in rhome.get_children():
		if n is ParentZone:
			rz = n
	rz.reset_button.pressed.emit()
	await wait(0.3)
	await shot("25_reset_armed")
	print("RESET ARMED: creatures still=%d" % SaveManager.list_creatures().size())
	rz.reset_button.pressed.emit()
	await wait(1.5)
	print("RESET: creatures=%d stars=%d scene=%s" % [SaveManager.list_creatures().size(), Nest.stars, get_tree().current_scene.scene_file_path])
	await shot("25_reset_fresh")
	# onboarding step 5: the first meal of the only creature invites a second drawing
	SaveManager.save_creature(fake.creature("blob", 7))
	Settings.onboarding_done = true
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await wait(1.0)
	var ohome = get_tree().current_scene
	ohome._food_panel.visible = true
	ohome.feed(ohome.creatures[0], ohome._food_tray.get_child(0))
	await wait(4.4)
	print("FIRST MEAL: invite=%s" % Settings.first_meal_done)
	await shot("26_first_meal_invite")
	# (the next test or tour starts in Turkish, as the game does)
	Settings.language_mode = "tr"
	Settings.apply_locale()
	Settings.save()
	print("TOUR DONE")
	get_tree().quit()


## A creature's hint bubble (🍎, 😋, a story's food), if shown, ends above its eyes.
func _hint_clear(c: Creature) -> bool:
	var h: Label = c._hint_label
	if h == null or not h.visible or c.face == null:
		return true
	var fx: Transform2D = c.face.get_global_transform_with_canvas()
	var r: Rect2 = c.face.eye_rect()
	var eyes := Rect2(fx * r.position, Vector2.ZERO).expand(fx * Vector2(r.end.x, r.position.y)) \
		.expand(fx * Vector2(r.position.x, r.end.y)).expand(fx * r.end)
	var hx: Transform2D = h.get_global_transform_with_canvas()
	var hint := Rect2(hx * Vector2.ZERO, Vector2.ZERO).expand(hx * h.size)
	# above the eyes, or (at the top of the screen) beside them
	return hint.end.y <= eyes.position.y or hint.end.x <= eyes.position.x or hint.position.x >= eyes.end.x


## The tray's own `id` (feed() puts a new one in its place), or a new one if
## this world's tray has none.
func _tray_food(home: Node, id: String) -> FoodItem:
	for f in home._food_tray.get_children():
		if f is FoodItem and f.food_id == id:
			return f
	var item := FoodItem.new(id)
	home._food_tray.add_child(item)
	return item


## The open food tray spans the top: Pıtpıt and his bubble must not sit on it.
func _tray_clear(home: Node) -> void:
	var tray: Rect2 = home._food_panel.get_global_rect()
	var pit: Rect2 = home._pit.get_global_rect()
	var bubble: Control = home._pit.bubble
	var b_ok := not bubble.visible or not bubble.get_global_rect().intersects(tray)
	print("TRAY CLEAR: pit=%s bubble=%s (bubble shown=%s)" % [not pit.intersects(tray), b_ok, bubble.visible])


func _button(under: Node, text: String) -> Button:
	for b in under.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	push_error("no button '%s'" % text)
	return null


## A real tap in the middle of a control.
func _tap(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	_mouse_button(at, true)
	await get_tree().process_frame
	_mouse_button(at, false)
	await wait(0.3)


## Input events are in window pixels; the tour thinks in viewport pixels.
## They differ when the window is not 1280 wide (stretch mode scales it).
func _to_window(pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * pos


func _find(parent: Node, type) -> Node:
	for n in parent.get_children():
		if is_instance_of(n, type):
			return n
	return null


## Pıtpıt's speech bubble does not cover the creature being made (sampled).
func _bubble_clear(studio) -> bool:
	var r: Rect2 = studio._pit.bubble.get_global_rect()
	for i in 13:
		for j in 7:
			if studio._creature.hit_test(r.position + r.size * Vector2(i / 12.0, j / 6.0)):
				return false
	return true


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(pos)
	e.global_position = e.position
	Input.parse_input_event(e)


func _mouse_move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _to_window(pos)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
