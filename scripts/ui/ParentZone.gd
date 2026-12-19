class_name ParentZone
extends Control
## Ebeveyn Alanı (spec 8.2) — first slice: summary, language mode, sound,
## creature management. Reading is fine here: this screen is for adults.

signal creature_deleted(id: String)

var creatures: Array = []
var _thumbs: Array = []   # [box, creature data]: gallery pictures still to draw
var _drawing_thumbs := false
var _list: VBoxContainer
var _status: Label
var reset_button: Button
var add_profile_button: Button
var activity_button: Button
var no_voice_label: Label   # only when the device has no speech voice
var rename_edit: LineEdit
var profile_buttons := {}
var _reset_armed := false


func _init(p_creatures: Array) -> void:
	creatures = p_creatures


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var vp := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.position = Vector2(vp.x * 0.12, vp.y * 0.06)
	panel.custom_minimum_size = Vector2(vp.x * 0.76, vp.y * 0.88)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "🔓 " + tr("PARENT_TITLE")
	title.add_theme_font_size_override("font_size", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var restore := UiKit.pill_button("↻ " + tr("STORE_RESTORE"), Color("#9AA5B1"), 16)
	restore.custom_minimum_size = Vector2(0, 56)
	restore.pressed.connect(func():
		_status.text = "…"
		Store.restore())
	Store.restored.connect(_on_restored)
	head.add_child(restore)
	reset_button = UiKit.pill_button("⚠ " + tr("PARENT_RESET"), Color("#E07A5F"), 16)
	reset_button.custom_minimum_size = Vector2(0, 56)
	reset_button.pressed.connect(_on_reset_pressed)
	head.add_child(reset_button)
	var close := UiKit.round_button("✕", 76, Color("#FFE9B8"), 32)
	close.pressed.connect(queue_free)
	head.add_theme_constant_override("separation", 10)
	head.add_child(close)

	# everything under the header scrolls as one page, so a small screen or
	# many children's profiles never squeeze the creature list to nothing
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	var words := 0
	for c in creatures:
		words += c.data.get("words", []).size()
	var stats := Label.new()
	stats.name = "Stats"
	stats.text = tr("PARENT_STATS") % [UiKit.count("COUNT_CREATURES", creatures.size()), UiKit.count("COUNT_WORDS", words)]
	# with brothers or sisters, the report starts with whose it is
	if SaveManager.profiles.size() > 1:
		stats.text = SaveManager.profile_icon() + " " + stats.text
	stats.add_theme_font_size_override("font_size", 26)
	var wk := Journal.week_summary()
	var report := Label.new()
	var fav: String = wk["fav_game"]
	report.text = tr("PARENT_REPORT") % [UiKit.count("COUNT_NEW_CREATURES", wk["creatures"]), UiKit.count("COUNT_NEW_WORDS", wk["words"]),
		wk["minutes"], tr("GAME_" + (fav if fav != "" else "none"))]
	report.add_theme_font_size_override("font_size", 22)
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.add_theme_color_override("font_color", Color("#5A4E60"))
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 2)
	summary.add_child(stats)
	summary.add_child(report)
	# spec 3.5: "Bobo learned 18 words this week": the child learned them too
	var top := Journal.top_learner(wk, creatures.map(func(c): return c.data.get("id", "")))
	if not top.is_empty():
		var named: Array = creatures.filter(func(c): return str(c.data.get("id", "")) == top["id"])
		var star := Label.new()
		star.name = "TopLearner"
		star.text = tr("PARENT_REPORT_TOP") % [named[0].data.get("name", "?"), UiKit.count("COUNT_WORDS", top["words"])]
		star.add_theme_font_size_override("font_size", 22)
		star.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		star.add_theme_color_override("font_color", Color("#3E8E4C"))
		summary.add_child(star)
	body.add_child(summary)

	# section names sit at the start of their rows so the creature list below
	# gets the height (at 720p it showed a single row); rows are flow
	# containers, so a narrow screen or six children's profiles wrap onto a
	# second line instead of pushing the panel (and ✕) off the screen
	var langs := _flow()
	body.add_child(langs)
	langs.add_child(_section("PARENT_LANGUAGE", 120))
	for m in [["tr", "Türkçe"], ["en", "English"], ["bi", "English + Türkçe"]]:
		var b := UiKit.pill_button(m[1], UiKit.ACCENT if Settings.language_mode == m[0] else Color("#9AA5B1"), 24)
		b.custom_minimum_size = Vector2(150, 64)
		b.pressed.connect(func():
			Settings.language_mode = m[0]
			Settings.save()
			_rebuild())
		langs.add_child(b)

	var kids_box := HBoxContainer.new()
	kids_box.add_theme_constant_override("separation", 12)
	langs.add_child(kids_box)
	kids_box.add_child(VSeparator.new())
	var kids := Label.new()
	kids.text = tr("PARENT_PROFILES")
	kids.add_theme_font_size_override("font_size", 20)
	kids.tooltip_text = tr("PARENT_PROFILE_INFO")
	kids_box.add_child(kids)
	for p in SaveManager.profiles:
		kids_box.add_child(_profile_button(p))
	if SaveManager.profiles.size() < SaveManager.MAX_PROFILES:
		add_profile_button = UiKit.round_button("+", 64, Color("#C9E7C3"), 32)
		add_profile_button.pressed.connect(func():
			SaveManager.add_profile()
			_rebuild())
		kids_box.add_child(add_profile_button)

	var toggles := _flow()
	body.add_child(toggles)
	toggles.add_child(_section("PARENT_SOUND", 120))
	toggles.add_child(_toggle("🔊", "sound"))
	toggles.add_child(_toggle("🗣", "voice"))
	toggles.add_child(_toggle("🎵", "music"))
	var timer_box := HBoxContainer.new()
	timer_box.add_theme_constant_override("separation", 12)
	toggles.add_child(timer_box)
	timer_box.add_child(VSeparator.new())
	var tl := Label.new()
	tl.text = tr("PARENT_TIMER")
	tl.add_theme_font_size_override("font_size", 18)
	tl.custom_minimum_size = Vector2(170, 0)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	timer_box.add_child(tl)
	for m: int in [0, 15, 30, 45]:
		var on := Settings.session_limit_min == m
		var b := UiKit.pill_button(tr("PARENT_TIMER_OFF") if m == 0 else tr("PARENT_TIMER_MIN") % m, UiKit.ACCENT if on else Color("#9AA5B1"), 20)
		b.custom_minimum_size = Vector2(80, 64)
		b.pressed.connect(func():
			Settings.session_limit_min = m
			Settings.save()
			Journal.reset_session()
			_rebuild())
		timer_box.add_child(b)
	if Settings.session_limit_min > 0:
		var note := Label.new()  # what the reminder does (Journal.BREAK_SECONDS)
		note.text = tr("PARENT_TIMER_NOTE")
		note.add_theme_font_size_override("font_size", 16)
		note.add_theme_color_override("font_color", Color("#7A6E80"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(note)
	# spec 14: why this is no Tamagotchi, said plainly where parents decide
	var promise := Label.new()
	promise.name = "Promise"
	promise.text = tr("PARENT_PROMISE")
	promise.add_theme_font_size_override("font_size", 17)
	promise.add_theme_color_override("font_color", Color("#3E8E4C"))
	promise.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(promise)

	# no speech voice on this device for what the child hears: Pıtpıt (and
	# every word) would stay silent for a child who cannot read yet
	var missing := Speech.missing_voices()
	if not missing.is_empty():
		var names := {"tr": "Türkçe", "en": "English"}
		no_voice_label = Label.new()
		no_voice_label.text = "⚠ " + tr("PARENT_NO_VOICE") % " + ".join(missing.map(func(l): return names.get(l, l)))
		var how := "PARENT_NO_VOICE_" + OS.get_name().to_upper()  # where to add one, per platform
		if GameData.words.has(how):
			no_voice_label.text += " " + tr(how)
		no_voice_label.add_theme_font_size_override("font_size", 18)
		no_voice_label.add_theme_color_override("font_color", Color("#C0392B"))
		no_voice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(no_voice_label)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 16)
	body.add_child(crow)
	crow.add_child(_section("PARENT_CREATURES"))
	# spec 13: printable "draw your own creature" sheet for classrooms
	activity_button = UiKit.pill_button("🖨 " + tr("EXPORT_ACTIVITY"), Color("#2A9D8F"), 18)
	activity_button.custom_minimum_size = Vector2(0, 52)
	activity_button.tooltip_text = tr("EXPORT_ACTIVITY_INFO")
	activity_button.pressed.connect(_export_activity)
	crow.add_child(activity_button)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color("#2A9D8F"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(_status)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	body.add_child(_list)
	_fill_list()


## Said once the store has answered (the mock store answers at once).
func _on_restored() -> void:
	if is_inside_tree():
		_status.text = tr("PARENT_RESTORED")


## Two taps: the first only arms it (and explains), the second wipes creatures
## (and a half-made drawing), journal, nest and firsts, and the nest goes back
## to the meadow, as for a new child: the current child's only, which the
## explanation says when there are others. Purchases and settings are kept.
func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_button.text = "⚠ " + tr("PARENT_RESET_CONFIRM")
		_status.text = tr("PARENT_RESET_INFO") if SaveManager.profiles.size() < 2 \
				else tr("PARENT_RESET_INFO_CHILD") % SaveManager.profile_icon()
		return
	# let the nest drop its live creatures first, or it saves them again on exit
	for cr in creatures.duplicate():
		creature_deleted.emit(cr.data["id"])
	creatures.clear()
	SaveManager.wipe_creatures()
	SaveManager.clear_draft()
	GameData.draft = {}
	Journal.reset_all()
	Nest.reset_all()
	Settings.onboarding_done = false
	Settings.first_meal_done = false
	Settings.tent_told = false
	Settings.habitat = "meadow"
	Settings.save()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


## Current child highlighted; tapping another child's animal twice deletes that
## profile (and everything in it), the first tap saying so. The first profile
## and the current one stay.
func _profile_button(p: Dictionary) -> Button:
	var id: String = p["id"]
	var on := id == SaveManager.current_profile
	var icon := str(p.get("icon", "🙂"))
	var b := UiKit.round_button(icon, 64, UiKit.ACCENT if on else Color.WHITE, 32)
	profile_buttons[id] = b
	var armed := [false]
	b.pressed.connect(func():
		_status.text = tr("PARENT_PROFILE_INFO")
		if on or id == "p0":
			return
		if not armed[0]:
			armed[0] = true
			b.text = "🗑"
			_status.text = tr("PARENT_PROFILE_DELETE_INFO") % icon
			return
		if SaveManager.remove_profile(id):
			_rebuild())
	return b


func _rebuild() -> void:
	var p := get_parent()
	var z := ParentZone.new(creatures)
	z.creature_deleted.connect(func(id): creature_deleted.emit(id))
	p.add_child(z)
	queue_free()


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 12)
	f.add_theme_constant_override("v_separation", 8)
	return f


func _section(key: String, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = tr(key)
	l.custom_minimum_size.x = width
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if width > 0.0 else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color("#7A6E80"))
	return l


func _toggle(icon: String, prop: String) -> Button:
	var on: bool = Settings.get(prop)
	var b := UiKit.round_button(icon if on else icon + "✕", 72, Color("#C9E7C3") if on else Color("#E8E2EA"), 30)
	b.pressed.connect(func():
		Settings.set(prop, not Settings.get(prop))
		Settings.save()
		_rebuild())
	return b


func _fill_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	for cr in creatures:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var d: Dictionary = cr.data
		row.add_child(_thumb(d))
		var info := Label.new()
		info.text = "%s  ·  %s  ·  %s ⭐%d  ·  %s" % [
			d.get("name", "?"), tr(GameData.skeleton(d.get("skeleton", "blob"))["name_key"]),
			d.get("created", ""), int(d.get("growth", {}).get("stage", 0)) + 1,
			UiKit.count("COUNT_WORDS", d.get("words", []).size())]
		info.add_theme_font_size_override("font_size", 24)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var ren := UiKit.round_button("✏️", 64, Color("#FFF6E3"), 26)
		ren.tooltip_text = tr("PARENT_RENAME")
		ren.pressed.connect(_start_rename.bind(row, info, d))
		row.add_child(ren)
		var card := UiKit.round_button("🪪", 64, Color("#C9E7C3"), 26)
		card.tooltip_text = tr("EXPORT_CARD")
		card.pressed.connect(func(): _export(d, false))
		row.add_child(card)
		var pic := UiKit.round_button("🖼", 64, Color("#C9E7C3"), 26)
		pic.tooltip_text = tr("EXPORT_PICTURE")
		pic.pressed.connect(func(): _export_picture(d))
		row.add_child(pic)
		var page := UiKit.round_button("🖍", 64, Color("#C9E7C3"), 26)
		page.tooltip_text = tr("EXPORT_COLORING")
		page.pressed.connect(func(): _export(d, true))
		row.add_child(page)
		# two taps, the first saying what goes: a drawing deleted is gone for good
		var del := UiKit.round_button("🗑", 64, Color("#FFE9B8"), 26)
		del.name = "Delete"
		var armed := [false]
		del.pressed.connect(func():
			var cname := str(d.get("name", "?"))
			if not armed[0]:
				armed[0] = true
				del.text = "❓"
				_status.text = tr("PARENT_CREATURE_DELETE_INFO") % cname
				return
			creature_deleted.emit(d["id"])
			creatures.erase(cr)
			_status.text = tr("PARENT_CREATURE_DELETED") % cname
			_fill_list())
		row.add_child(del)
		row.set_meta("creature_id", str(d.get("id", "")))
		_list.add_child(row)
	_add_other_apps()
	_add_test_metrics()


## Spec 13 cross-promotion: the studio's other apps, only here behind the
## gate. A store link opens only once the app has a store address.
func _add_other_apps() -> void:
	if GameData.other_apps.is_empty():
		return
	_list.add_child(HSeparator.new())
	var head := _section("OTHER_APPS")
	_list.add_child(head)
	var ids := GameData.other_apps.keys()
	ids.sort_custom(func(a, b): return GameData.other_apps[a].get("order", 0) < GameData.other_apps[b].get("order", 0))
	for id in ids:
		var app: Dictionary = GameData.other_apps[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var icon := Label.new()
		icon.text = app.get("icon", "★")
		icon.add_theme_font_size_override("font_size", 40)
		row.add_child(icon)
		var info := Label.new()
		info.text = "%s · %s" % [app.get("name", id), tr(app.get("desc_key", ""))]
		info.add_theme_font_size_override("font_size", 20)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var url: String = app.get("url_ios" if OS.get_name() == "iOS" else "url_android", "")
		var b := UiKit.pill_button(tr("APP_OPEN") if url != "" else tr("APP_SOON"), Color("#2A9D8F") if url != "" else Color("#9AA5B1"), 18)
		b.custom_minimum_size = Vector2(0, 56)
		b.disabled = url == ""
		b.pressed.connect(func(): OS.shell_open(url))
		row.add_child(b)
		_list.add_child(row)


## Closed test (spec 12), debug builds only: the goals as this device has
## seen them, for a tester without a computer (tools/pull_drawings.ps1 gives
## the same numbers with more detail). Store builds never show it.
func _add_test_metrics() -> void:
	if not Perf.enabled:
		return
	_list.add_child(HSeparator.new())
	_list.add_child(_section("PARENT_TEST_METRICS"))
	var st: Dictionary = Perf.closed_test_stats(Perf._firsts)
	var lines: Array = []
	if int(st["children"]) == 0:
		lines.append(tr("PARENT_TEST_NONE"))
	else:
		var n := int(st["children"])
		lines.append(tr("PARENT_TEST_FIRST") % [str(st["alive_s_p50"]), int(st["under_60s"]), n])
		lines.append(tr("PARENT_TEST_SESSION") % [int(st["creatures_p50"]), int(st["two_or_more"]), n])
	var l := Label.new()
	l.name = "TestMetrics"
	l.text = "\n".join(PackedStringArray(lines))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("#7A6E80"))
	_list.add_child(l)


## Spec 3.1 step 5: typing a name is optional and only here, behind the gate.
func _start_rename(row: HBoxContainer, info: Label, d: Dictionary) -> void:
	if row.has_meta("editing"):
		return
	row.set_meta("editing", true)
	info.visible = false
	var edit := LineEdit.new()
	edit.text = str(d.get("name", ""))
	edit.max_length = 14
	edit.add_theme_font_size_override("font_size", 26)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.select_all_on_focus = true
	row.add_child(edit)
	row.move_child(edit, 0)
	rename_edit = edit
	var finished := [false]
	var done := func(_t: String = ""):
		if finished[0]:
			return
		finished[0] = true
		var n := edit.text.strip_edges()
		if n != "":
			d["name"] = n
			SaveManager.save_creature(d)
			_status.text = tr("PARENT_RENAMED") % n
		_fill_list()
	edit.text_submitted.connect(done)
	edit.focus_exited.connect(done)
	edit.grab_focus()


## One short line (the list above needs the room): folder/file, with the
## full path in the tooltip.
func _saved(abs_path: String, pdf: bool) -> void:
	var short := abs_path.get_base_dir().get_file().path_join(abs_path.get_file())
	_status.text = (tr("EXPORT_SAVED") % short) + ("  (+ PDF)" if pdf else "")
	_status.tooltip_text = abs_path


func _export_activity() -> void:
	_status.text = "…"
	_exported(await CardExporter.activity_sheet(self), true)


## What an export came to: where it went (on a computer its folder opens), or
## that it could not be saved, most likely a device with no room left.
func _exported(path: String, pdf: bool) -> void:
	if not is_inside_tree():
		return   # (the corner was closed meanwhile)
	if path == "":
		_status.text = tr("EXPORT_FAILED")
		_status.tooltip_text = ""
		return
	var abs_path := ProjectSettings.globalize_path(path)
	_saved(abs_path, pdf)
	# a phone: into the gallery and the share menu (a page to print goes as
	# its PDF, which printing apps take)
	var out := abs_path.get_basename() + ".pdf" if pdf else abs_path
	if Share.send(out, tr("EXPORT_SHARE")):
		_status.text = tr("EXPORT_GALLERY")
	elif OS.has_feature("pc") and not "--test" in OS.get_cmdline_user_args():
		OS.shell_open(abs_path.get_base_dir())


## The gallery (spec 8.2): each creature's row starts with its picture, so a
## parent knows it by its look, not only by its name.
func _thumb(d: Dictionary) -> Control:
	var box := Control.new()
	box.name = "Thumb"
	box.custom_minimum_size = Vector2(64, 64)
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thumbs.append([box, d])
	if not _drawing_thumbs:
		_drawing_thumbs = true   # (now, not when it starts: one drawer for the whole list)
		_draw_thumbs.call_deferred()
	return box


## The gallery's pictures, one a frame: a long list (a child with a hundred
## creatures) opens at once and fills in, instead of a wait of seconds.
func _draw_thumbs() -> void:
	while not _thumbs.is_empty() and is_inside_tree():
		var t: Array = _thumbs.pop_front()
		if is_instance_valid(t[0]) and not t[0].is_queued_for_deletion():
			t[0].add_child(CardExporter.still_creature(t[1], t[0].custom_minimum_size, 0.92))
			await UiKit.wait(self, 0.0)   # (dropped with the zone, if it closes meanwhile)
	_drawing_thumbs = false


func _export_picture(d: Dictionary) -> void:
	_status.text = "…"
	_exported(await CardExporter.creature_picture(self, d), false)


func _export(d: Dictionary, coloring: bool) -> void:
	_status.text = "…"
	if coloring:
		_exported(await CardExporter.coloring_page(self, d), true)
	else:
		_exported(await CardExporter.id_card(self, d), false)
