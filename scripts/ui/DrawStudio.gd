extends Control
## Çizim Atölyesi (spec 3.1): skeleton -> draw each part -> face -> come alive -> name.

const HOME_SCENE := "res://scenes/Home.tscn"
## Face step: sticker buttons and the eyes / mouth tabs.
const FACE_BTN := 92
const FACE_TAB := Vector2(132, 84)
## Spec 7 onboarding: the very first creature gets 3 big eyes to pick from
## (the mouth stays a smile); the whole sticker book comes with the next one.
const FIRST_EYES := ["round", "heart", "cyclops"]  # unlike each other at a glance
const FIRST_EYE_BTN := 130

var draft: Dictionary
var step := ""
var part_index := 0
var parts: Array = []

var _content: Control
var _top: HBoxContainer
var _back_btn: Button
var _next_btn: Button
var _steps_box: HBoxContainer
var _pit: PitPit
var _canvas: PartCanvas
var _tool_buttons := {}
var _swatches: Array[Button] = []
var _stage: Node2D
var _creature: Creature
var _stage_parts := 0  # hash of the strokes the creature on stage was built from
var _dragging_face := false
var _face_tab := "eyes"
var _face_tabs := {}     # "eyes" / "mouth" -> tab button
var _face_grids := {}    # "eyes" / "mouth" -> GridContainer
var _face_buttons := {}  # "eyes" / "mouth" -> {sticker id: Button}
var _mouth_hint: Tween   # the mouth tab bounces after the first eyes
var _mouth_shown := false
var _next_hint: Tween    # ✓ bounces once the first creature has its eyes
var _name_label: Label
var _warned_small := {}
var _busy := false
var _flash: ColorRect
var _autosave: Timer
var _finished := false   # born: nothing left to keep
var _quitting := false   # the app is closing on this drawing

var tool_color := Color("#2E2335")
var tool_name := "round"
var tool_width := 1
var sticker_id := "horn"


func _ready() -> void:
	theme = UiKit.theme()
	Music.play_habitat(GameData.current_habitat())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.CREAM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_content = Control.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)

	_top = HBoxContainer.new()
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.offset_left = 24
	_top.offset_right = -24
	_top.offset_top = 16
	_top.add_theme_constant_override("separation", 16)
	add_child(_top)
	_back_btn = UiKit.round_button("◀", 84, Color.WHITE, 36)
	_back_btn.pressed.connect(_on_back)
	_top.add_child(_back_btn)
	_steps_box = HBoxContainer.new()
	_steps_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_steps_box.add_theme_constant_override("separation", 10)
	_top.add_child(_steps_box)
	_next_btn = UiKit.round_button("✓", 96, UiKit.GO, 54)
	_next_btn.add_theme_color_override("font_color", Color.WHITE)
	_next_btn.pressed.connect(_on_next)
	_top.add_child(_next_btn)

	_pit = PitPit.new()
	add_child(_pit)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	_autosave = Timer.new()
	_autosave.one_shot = true
	_autosave.wait_time = 1.0
	_autosave.timeout.connect(_on_autosave)
	add_child(_autosave)

	# a drawing left half-made (or interrupted by the app closing) comes back
	if GameData.has_ink(GameData.draft) and GameData.available_skeletons().has(GameData.draft.get("skeleton", "")):
		draft = GameData.draft
		_resume_draft()
	elif not Settings.onboarding_done:
		start_skeleton("blob")  # onboarding: straight to the one-drawing creature
	else:
		goto_picker()


# --- helpers -------------------------------------------------------------------

func _clear_content() -> void:
	for c in _content.get_children():
		c.queue_free()
	_stage = null
	_creature = null
	_canvas = null
	_tool_buttons.clear()
	_swatches.clear()


func _place_pit(pos: Vector2, side: String = "right") -> void:
	_pit.position = pos
	_pit.bubble_side = side


func _vp() -> Vector2:
	return get_viewport_rect().size


## A part in the progress bar: its picture first, for children who do not
## read yet (spec 3.1 "ikonlu ilerleme çubuğu"), then its name.
func _step_label(kind: String) -> String:
	return "%s %s" % [GameData.word_icon(kind), tr("PART_" + kind)]


func _set_steps(labels: Array, current: int) -> void:
	for c in _steps_box.get_children():
		c.queue_free()
	for i in labels.size():
		var l := Label.new()
		l.text = ("✓ " if i < current else "") + str(labels[i])
		l.add_theme_font_size_override("font_size", 24)
		var col := UiKit.ACCENT if i == current else (Color("#C9E7C3") if i < current else Color(1, 1, 1, 0.8))
		var sb := UiKit.box(col, 22, 3 if i == current else 0, UiKit.INK, false)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		l.add_theme_stylebox_override("normal", sb)
		if i == current:
			l.add_theme_color_override("font_color", Color.WHITE)
		_steps_box.add_child(l)


# --- step 1: skeleton picker -----------------------------------------------------

func goto_picker() -> void:
	step = "picker"
	_clear_content()
	_set_steps([], 0)
	_next_btn.visible = false
	var vp := _vp()
	var ids: Array = GameData.available_skeletons()
	var gap := 28.0
	var card_w := minf(250.0, (vp.x - 80.0 - gap * (ids.size() - 1)) / ids.size())
	var total := ids.size() * card_w + (ids.size() - 1) * gap
	var x0 := (vp.x - total) / 2.0
	for i in ids.size():
		var id: String = ids[i]
		var card := Panel.new()
		card.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 32, 4))
		# ends above Pıtpıt's speech bubble (bottom left)
		card.position = Vector2(x0 + i * (card_w + gap), 118)
		card.size = Vector2(card_w, 372)
		card.pivot_offset = card.size / 2
		card.clip_contents = true
		_content.add_child(card)
		var preview := GameData.new_creature(id)
		preview["id"] = "preview_" + id
		var c := CreatureBuilder.build(preview, false)
		c.auto_wander = false
		c.position = Vector2(card_w / 2, 284)
		c.scale = Vector2.ONE * (0.62 if not id in ["quadruped", "swimmer"] else 0.55) * card_w / 250.0
		card.add_child(c)
		var l := Label.new()
		l.text = tr(GameData.skeleton(id)["name_key"])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 30)
		l.position = Vector2(0, 306)
		l.size = Vector2(card_w, 50)
		card.add_child(l)
		card.gui_input.connect(_on_card_input.bind(card, id, c))
	_place_pit(Vector2(40, vp.y - 175))
	_pit.say("PIT_PICK_SKELETON")


func _on_card_input(e: InputEvent, card: Control, id: String, c: Creature) -> void:
	if not (e is InputEventMouseButton and e.pressed) or _busy:
		return
	_busy = true
	Speech.say_key(GameData.skeleton(id)["name_key"])
	c.jump()
	c.be_happy()
	var t := card.create_tween()
	t.tween_property(card, "scale", Vector2.ONE * 1.08, 0.12)
	t.tween_property(card, "scale", Vector2.ONE, 0.15)
	await UiKit.wait(self, 0.7)
	_busy = false
	start_skeleton(id)


func start_skeleton(id: String) -> void:
	if draft.is_empty() or draft.get("skeleton", "") != id:
		draft = GameData.new_creature(id)
	GameData.draft = draft
	parts = GameData.skeleton(id)["parts"]
	draft["face"]["pos"] = GameData.skeleton(id).get("face_pos", [0.5, 0.42])
	goto_part(0)


## Back to a drawing the child walked away from, or that the app closed on:
## same part, same strokes, same face.
func _resume_draft() -> void:
	GameData.draft = draft
	parts = GameData.skeleton(draft["skeleton"])["parts"]
	if str(draft.get("_step", "draw")) in ["face", "birth", "name"]:
		goto_face("PIT_DRAW_RESUME")
	else:
		goto_part(clampi(int(draft.get("_part", 0)), 0, parts.size() - 1), "PIT_DRAW_RESUME")


# --- keeping the drawing (see SaveManager.save_draft) ------------------------------

func _on_autosave() -> void:
	if _canvas != null and _canvas.is_drawing():
		_autosave.start()  # not in the middle of a stroke
		return
	_save_draft()


## `open`: the studio is still showing it. Only a closing app (or one paused
## and maybe killed) leaves it open, so the next launch comes straight back;
## walking away keeps it for the next ✏️ instead.
func _save_draft(open: bool = true) -> void:
	if _autosave:
		_autosave.stop()
	if _finished or draft.is_empty():
		return
	if step == "draw":
		_store_canvas()
	if not GameData.has_ink(draft):
		SaveManager.clear_draft()
		return
	draft["_open"] = open
	draft["_step"] = step
	draft["_part"] = part_index
	SaveManager.save_draft(draft)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save_draft()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_quitting = true
			_save_draft()


func _exit_tree() -> void:
	_save_draft(_quitting)


# --- step 2: drawing parts ---------------------------------------------------------

## `line`: what Pıtpıt says instead of asking for the part.
func goto_part(i: int, line: String = "") -> void:
	step = "draw"
	part_index = i
	_clear_content()
	_next_btn.visible = true
	var labels: Array = []
	for k in parts:
		labels.append(_step_label(k))
	labels.append("👀")
	_set_steps(labels if parts.size() > 1 else [], i)
	var kind: String = parts[i]
	var vp := _vp()
	var cs := minf(vp.y - 150.0, 560.0)
	_canvas = PartCanvas.new()
	_canvas.kind = kind
	_canvas.size = Vector2(cs, cs)
	_canvas.position = Vector2((vp.x - cs) / 2.0 - 40.0, 120)
	if kind != "body":
		_canvas.context_color = PartRenderer.main_color(_part_ops("body"), Color("#FF7A3D"))
	_content.add_child(_canvas)
	_canvas.set_ops(_part_ops(kind))
	_canvas.fill_failed.connect(func(): _pit.say("PIT_FILL_LEAK", 4.0))
	_canvas.changed.connect(_autosave.start)
	_autosave.start()
	_build_tools(_canvas.position.x - 200.0)
	_build_palette(_canvas.position.x + cs + 40.0)
	_apply_tool()
	_place_pit(Vector2(vp.x - 175, vp.y - 165), "up")
	var key := "PIT_DRAW_" + kind
	if kind == "body" and parts.size() == 1:
		key = "PIT_DRAW_body_blob"
	_pit.say(key if line == "" else line)
	if not Settings.onboarding_done and _canvas.is_empty():
		_show_draw_hand()


## First-time hint: a finger traces a loop on the empty canvas until the
## child touches it (pre-literate onboarding, no text needed).
func _show_draw_hand() -> void:
	var hand := Label.new()
	hand.text = "👆"
	hand.add_theme_font_size_override("font_size", 72)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trail := Line2D.new()
	trail.width = 10.0
	trail.default_color = Color(1.0, 0.48, 0.24, 0.55)
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_content.add_child(trail)
	trail.add_child(hand)
	var canvas := _canvas
	var centre := canvas.position + canvas.size / 2.0
	var r := canvas.size.x * 0.26
	var tw := trail.create_tween().set_loops()
	tw.tween_callback(trail.clear_points)
	tw.tween_method(func(t: float):
		var a := -PI / 2 + t * TAU
		var p := centre + Vector2(cos(a) * r, sin(a) * r * 0.85)
		trail.add_point(p)
		hand.position = p - Vector2(22, 6), 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.6)
	canvas.changed.connect(func():
		if is_instance_valid(trail):
			trail.queue_free(), CONNECT_ONE_SHOT)


func _part_ops(kind: String) -> Array:
	return draft["parts"].get(kind, {}).get("strokes", [])


func _store_canvas() -> void:
	if _canvas == null:
		return
	var ops: Array = _canvas.ops
	# drop everything before the last "clear" — it can't be seen anyway
	for j in range(ops.size() - 1, -1, -1):
		if ops[j].get("brush", "") == "clear":
			ops = ops.slice(j + 1)
			break
	draft["parts"][_canvas.kind] = {"strokes": ops}


func _build_tools(x: float) -> void:
	var col := GridContainer.new()
	col.columns = 2
	col.position = Vector2(maxf(16.0, x), 130)
	col.add_theme_constant_override("h_separation", 12)
	col.add_theme_constant_override("v_separation", 12)
	_content.add_child(col)
	var sizes := ["•", "●", "⬤"]
	for i in 3:
		var b := UiKit.round_button(sizes[i], 84, Color.WHITE, [26, 36, 50][i])
		b.pressed.connect(func():
			if not DrawOps.SPECIAL.has(tool_name):
				tool_name = "round"
			tool_width = i
			_apply_tool())
		col.add_child(b)
		_tool_buttons["w%d" % i] = b
	var fill := UiKit.round_button("🪣", 84, Color.WHITE, 40)
	fill.pressed.connect(func():
		tool_name = "fill"
		_apply_tool())
	col.add_child(fill)
	_tool_buttons["fill"] = fill
	var eraser := UiKit.round_button("🧽", 84, Color.WHITE, 40)
	eraser.pressed.connect(func():
		tool_name = "eraser"
		_apply_tool())
	col.add_child(eraser)
	_tool_buttons["eraser"] = eraser
	var magic := UiKit.round_button("✨", 84, Color.WHITE, 40)
	magic.pressed.connect(_open_brush_picker)
	col.add_child(magic)
	_tool_buttons["magic"] = magic
	var sticker := UiKit.round_button("", 84, Color.WHITE, 40)
	sticker.icon = Stickers.preview(sticker_id, tool_color, 56)
	sticker.expand_icon = false
	sticker.pressed.connect(_open_sticker_picker)
	col.add_child(sticker)
	_tool_buttons["sticker"] = sticker
	var undo := UiKit.round_button("↶", 84, Color("#FFE9B8"), 40)
	undo.pressed.connect(func(): _canvas.undo())
	col.add_child(undo)
	var trash := UiKit.round_button("🗑", 84, Color("#FFE9B8"), 34)
	trash.pressed.connect(func(): _canvas.clear_all())
	col.add_child(trash)


## Special brushes (glitter free; fur / neon / scales with their packs).
func _open_brush_picker() -> void:
	var old := _content.get_node_or_null("BrushPicker")
	if old:
		old.queue_free()
		return
	var panel := PanelContainer.new()
	panel.name = "BrushPicker"
	var row := GridContainer.new()
	row.columns = 3  # 14 brushes plus 👪 in five rows: fits a 720 px tall screen
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	panel.add_child(row)
	var owned := GameData.special_brushes()
	for id in ["round"] + GameData.all_special_brushes():
		var locked: bool = id != "round" and not owned.has(id)
		var b := UiKit.pill_button("⭐" if locked else "", Color("#EDE7F0") if locked else Color.WHITE, 26)
		b.custom_minimum_size = Vector2(220, 76)
		b.icon = brush_preview(id, tool_color)
		b.expand_icon = true  # (the swatch is taller than the pill)
		if locked:
			b.modulate = Color(1, 1, 1, 0.75)
			b.pressed.connect(_preview_locked_brush.bind(id, b))
		else:
			b.pressed.connect(func():
				tool_name = id
				_apply_tool()
				panel.queue_free())
		row.add_child(b)
	_content.add_child(panel)
	panel.reset_size()
	panel.position = _canvas.position + Vector2(20, 20)


## Spec 5.3: a locked brush draws itself for 5 seconds, then Pıtpıt suggests
## asking a grown-up; 👪 opens the parent gate and the Magic Brush Set.
func _preview_locked_brush(id: String, b: Button) -> void:
	if b.has_meta("previewing"):
		return
	b.set_meta("previewing", true)
	var steps := 25
	for i in steps + 1:
		if not is_instance_valid(b):
			return
		b.icon = DrawOps.brush_swatch(id, tool_color, float(i) / steps)
		await UiKit.wait(self, 5.0 / steps)
	if not is_instance_valid(b):
		return
	b.remove_meta("previewing")
	_pit.say("PIT_BRUSH_LOCKED", 5.0)
	var panel := b.get_parent()
	if panel.get_node_or_null("AskGrownUp") == null:
		var ask := UiKit.pill_button("👪", UiKit.ACCENT, 34)
		ask.name = "AskGrownUp"
		ask.custom_minimum_size = Vector2(220, 70)
		ask.pressed.connect(open_brush_store)
		panel.add_child(ask)


## A pack's part sticker: Pıtpıt names its world; 👪 opens that world's pack.
func _locked_sticker(id: String, grid: GridContainer) -> void:
	var hid := GameData.sticker_pack(id)
	var b: Button = grid.get_node_or_null("St_" + id)
	if b:
		UiKit.pop(b, 1.15)
		get_tree().create_timer(0.15).timeout.connect(UiKit.pop.bind(b, 1.0))
	_pit.say("PIT_STICKER_LOCKED", 5.0, [tr(GameData.habitat(hid).get("name_key", hid))])
	var old := grid.get_node_or_null("AskGrownUp")
	if old:
		old.queue_free()
	var ask := UiKit.round_button("👪", 90, UiKit.ACCENT, 40)
	ask.name = "AskGrownUp"
	ask.pressed.connect(func():
		var gate := ParentGate.new()
		gate.passed.connect(func():
			var store := ParentStore.new(hid)
			store.bought.connect(func(_h):
				var picker := _content.get_node_or_null("StickerPicker")
				if picker:
					picker.queue_free()
				_pit.say("PIT_WOW", 3.0))
			add_child(store))
		add_child(gate))
	grid.add_child(ask)


func open_brush_store() -> void:
	var gate := ParentGate.new()
	gate.passed.connect(func():
		var store := ParentStore.new(ParentStore.BRUSHES)
		store.bought.connect(func(_h):
			var picker := _content.get_node_or_null("BrushPicker")
			if picker:
				picker.queue_free()
			_pit.say("PIT_WOW", 3.0))
		add_child(store))
	add_child(gate)


static func brush_preview(id: String, color: Color) -> ImageTexture:
	return DrawOps.brush_swatch(id, color)


## Ready-made part stickers (horn, antenna, fin…) in the current colour, a
## tab per world: the meadow's free set, then each world's pack.
func _open_sticker_picker(tab: String = "") -> void:
	var old := _content.get_node_or_null("StickerPicker")
	if old:
		old.queue_free()
		return
	var sets := sticker_sets()
	if not sets.has(tab):
		tab = GameData.current_habitat() if sets.has(GameData.current_habitat()) else "meadow"
	var panel := PanelContainer.new()
	panel.name = "StickerPicker"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var tabs := HBoxContainer.new()
	tabs.name = "StickerTabs"
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	var grid := GridContainer.new()
	grid.name = "StickerGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for hid: String in sets:
		var t := UiKit.round_button(str(GameData.habitat(hid).get("icon", "")), 64, Color.WHITE, 30)
		t.name = "StTab_" + hid
		t.pressed.connect(_fill_sticker_grid.bind(grid, tabs, hid))
		tabs.add_child(t)
	_fill_sticker_grid(grid, tabs, tab)
	_content.add_child(panel)
	panel.reset_size()
	panel.position = _canvas.position + Vector2(20, 20)
	_pit.say("PIT_STICKER", 3.5)


## World id -> its stickers: the meadow's free set first, then every pack.
static func sticker_sets() -> Dictionary:
	var out := {"meadow": Stickers.IDS}
	for hid in GameData.habitat_ids():
		var pack: Array = GameData.habitat(hid).get("stickers", [])
		if not pack.is_empty():
			out[hid] = pack
	return out


func _fill_sticker_grid(grid: GridContainer, tabs: HBoxContainer, hid: String) -> void:
	for t: Button in tabs.get_children():
		t.modulate = Color.WHITE if t.name == "StTab_" + hid else Color(1, 1, 1, 0.55)
		t.scale = Vector2.ONE * (1.1 if t.name == "StTab_" + hid else 1.0)
		t.pivot_offset = t.size / 2
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for id: String in sticker_sets()[hid]:
		var locked := not GameData.sticker_unlocked(id)
		var b := UiKit.round_button("", 90, Color("#EDE7F0") if locked else Color.WHITE, 20)
		b.icon = Stickers.preview(id, tool_color, 66)
		b.name = "St_" + id
		if locked:
			b.modulate = Color(1, 1, 1, 0.6)
			var star := Label.new()
			star.text = "⭐"
			star.add_theme_font_size_override("font_size", 24)
			Art.word_label(star, "star")
			star.position = Vector2(58, 56)
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(star)
			b.pressed.connect(_locked_sticker.bind(id, grid))
		else:
			b.pressed.connect(func():
				sticker_id = id
				tool_name = "sticker"
				_apply_tool()
				var picker := _content.get_node_or_null("StickerPicker")
				if picker:
					picker.queue_free())
		grid.add_child(b)
	var panel := grid.get_parent().get_parent() as Control
	if panel:
		panel.reset_size()

func _build_palette(x: float) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(x, 130)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	for hex in GameData.PALETTE:
		var c := Color(hex)
		var b := UiKit.round_button("", 72, c)
		b.pressed.connect(func():
			tool_color = c
			if tool_name == "eraser":
				tool_name = "round"
			_apply_tool())
		b.set_meta("color", c)
		grid.add_child(b)
		_swatches.append(b)


func _apply_tool() -> void:
	if _canvas == null:
		return
	_canvas.tool = tool_name
	_canvas.color = tool_color
	_canvas.width_index = tool_width
	_canvas.sticker_id = sticker_id
	if _tool_buttons.has("magic"):
		var special := DrawOps.SPECIAL.has(tool_name)
		_tool_buttons["magic"].icon = brush_preview(tool_name, tool_color) if special else null
		_tool_buttons["magic"].expand_icon = special
		_tool_buttons["magic"].text = "" if special else "✨"
	if _tool_buttons.has("sticker"):
		_tool_buttons["sticker"].icon = Stickers.preview(sticker_id, tool_color, 56)
	for k in _tool_buttons:
		var b: Button = _tool_buttons[k]
		var special := DrawOps.SPECIAL.has(tool_name)
		var active: bool = (k == tool_name) or ((tool_name == "round" or special) and k == "w%d" % tool_width) or (special and k == "magic")
		var base := UiKit.ACCENT.lightened(0.45) if active else Color.WHITE
		b.add_theme_stylebox_override("normal", UiKit.box(base, 42, 6 if active else 4))
		b.add_theme_color_override("font_color", tool_color if k.begins_with("w") else UiKit.INK)
		b.add_theme_color_override("font_hover_color", tool_color if k.begins_with("w") else UiKit.INK)
	for s in _swatches:
		var c: Color = s.get_meta("color")
		var sel := c == tool_color
		s.add_theme_stylebox_override("normal", UiKit.box(c, 36, 8 if sel else 3, UiKit.ACCENT if sel else UiKit.INK))
		s.add_theme_stylebox_override("hover", UiKit.box(c, 36, 8 if sel else 3, UiKit.ACCENT if sel else UiKit.INK))


# --- step 3: face ----------------------------------------------------------------

func goto_face(line: String = "") -> void:
	step = "face"
	_clear_content()
	_next_btn.visible = true
	var labels: Array = []
	for k in parts:
		labels.append(_step_label(k))
	labels.append("👀")
	_set_steps(labels, parts.size())
	var vp := _vp()
	_stage = Node2D.new()
	_stage.position = Vector2(vp.x * 0.3, vp.y - 90)
	_content.add_child(_stage)
	_rebuild_creature(true)
	_face_tabs = {}
	_face_grids = {}
	_face_buttons = {}
	_mouth_hint = null
	_stop_next_hint()
	# top left, under ◀, the bubble to its right: above the creature's head
	# and left of the sticker panel (the first face moves it, see below)
	_place_pit(Vector2(16, 124), "right")
	_autosave.start()
	if not Settings.onboarding_done:
		_first_face_panel(vp)
		_pit.say("PIT_PICK_EYES" if line == "" else line)
		return
	# 20 eyes and 20 mouths: a tab for each, the tab shows the current pick
	var panel := VBoxContainer.new()
	panel.name = "FacePanel"
	panel.position = Vector2(vp.x * 0.58, 112)
	panel.add_theme_constant_override("separation", 14)
	_content.add_child(panel)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 16)
	panel.add_child(tabs)
	for which in ["eyes", "mouth"]:
		var t := UiKit.round_button("", FACE_TAB.y, Color.WHITE)
		t.name = "FaceTab_" + which
		t.custom_minimum_size = FACE_TAB
		t.pivot_offset = FACE_TAB / 2
		t.pressed.connect(show_face_tab.bind(which))
		tabs.add_child(t)
		_face_tabs[which] = t
		var grid := _face_grid(GameData.EYES if which == "eyes" else GameData.MOUTHS, which)
		panel.add_child(grid)
		_face_grids[which] = grid
	show_face_tab("eyes")
	_pit.say("PIT_PICK_FACE" if line == "" else line)


## The first creature's face: 3 big eyes in a row, right of the stage.
func _first_face_panel(vp: Vector2) -> void:
	var row := HBoxContainer.new()
	row.name = "FacePanel"
	row.add_theme_constant_override("separation", 20)
	var w := FIRST_EYES.size() * FIRST_EYE_BTN + (FIRST_EYES.size() - 1) * 20
	row.position = Vector2(vp.x * 0.76 - w / 2.0, vp.y * 0.32)
	_content.add_child(row)
	# Pıtpıt under the row, its bubble opening up-left: in the empty corner,
	# not over the child's creature
	_place_pit(Vector2(row.position.x + w - 150, vp.y - 165), "up")
	_face_tab = "eyes"
	_face_buttons["eyes"] = {}
	var box := Vector2(FIRST_EYE_BTN, FIRST_EYE_BTN)
	for id in FIRST_EYES:
		var b := UiKit.round_button("", FIRST_EYE_BTN, Color.WHITE)
		b.name = "Face_" + id
		b.add_child(face_sticker(id, true, box * 0.85, 2.0))
		b.get_child(-1).position += box * 0.075
		b.pressed.connect(pick_face.bind("eyes", id))
		row.add_child(b)
		_face_buttons["eyes"][id] = b
	_mark_face_choice()


func _stop_next_hint() -> void:
	if _next_hint:
		_next_hint.kill()
		_next_hint = null
		_next_btn.scale = Vector2.ONE


func _face_grid(ids: Array, which: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "FaceGrid_" + which
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_face_buttons[which] = {}
	for id in ids:
		var b := UiKit.round_button("", FACE_BTN, Color.WHITE)
		b.name = "Face_" + id
		b.add_child(face_sticker(id, which == "eyes", Vector2(FACE_BTN, FACE_BTN)))
		b.pressed.connect(pick_face.bind(which, id))
		grid.add_child(b)
		_face_buttons[which][id] = b
	return grid


## A still eye or mouth sticker, centred in a box of this size.
## grow: how much larger than on a creature it may be drawn to fill the box.
static func face_sticker(id: String, eyes: bool, box: Vector2, grow: float = 1.0) -> CreatureFace:
	var f := CreatureFace.new()
	f.animate = false
	f.eyes = id if eyes else "none"
	f.mouth = "none" if eyes else id
	f.face_width = 84.0 if eyes else 120.0
	var rect := f.eye_rect() if eyes else f.mouth_rect()
	f.face_width *= minf(grow, minf(box.x * 0.8 / rect.size.x, box.y * 0.8 / rect.size.y))
	rect = f.eye_rect() if eyes else f.mouth_rect()
	f.position = box / 2 - rect.get_center()
	return f


func show_face_tab(which: String) -> void:
	_face_tab = which
	for k in _face_grids:
		_face_grids[k].visible = k == which
	if which == "mouth" and _mouth_hint:
		_mouth_hint.kill()
		_mouth_hint = null
		_face_tabs["mouth"].scale = Vector2.ONE
	_mark_face_choice()


func pick_face(which: String, id: String) -> void:
	draft["face"][which] = id
	if which == "eyes":
		_creature.face.eyes = id
	else:
		_creature.face.mouth = id
	_creature.face.queue_redraw()
	_creature.say("babble")
	_creature.face_host().poke_at(_creature.face.global_position)
	_mark_face_choice()
	_autosave.start()
	# the first eyes picked: the mouth tab bounces until it is opened; on the
	# very first creature (no mouth tab) ✓ bounces instead
	if which == "eyes" and not _face_tabs.has("mouth"):
		if _next_hint == null:
			_next_btn.pivot_offset = _next_btn.size / 2
			_next_hint = UiKit.pulse(_next_btn)
			_pit.say("PIT_FIRST_FACE_DONE", 3.0)
	elif which == "eyes" and not _mouth_shown and _mouth_hint == null:
		_mouth_hint = UiKit.pulse(_face_tabs["mouth"])
		_pit.say("PIT_PICK_MOUTH", 3.0)


## Highlights the chosen eyes and mouth and the open tab; each tab shows the
## current pick.
func _mark_face_choice() -> void:
	if _face_tab == "mouth":
		_mouth_shown = true
	for which in _face_buttons:
		var chosen: String = str(draft["face"].get(which, ""))
		for id in _face_buttons[which]:
			var fb: Button = _face_buttons[which][id]
			_mark(fb, id == chosen, int(fb.custom_minimum_size.x / 2))
	for which in _face_tabs:
		var t: Button = _face_tabs[which]
		_mark(t, which == _face_tab, int(FACE_TAB.y / 2))
		for old in t.get_children():
			if old is CreatureFace:
				old.queue_free()
		var current := str(draft["face"].get(which, "round" if which == "eyes" else "smile"))
		t.add_child(face_sticker(current, which == "eyes", FACE_TAB))


static func _mark(b: Button, on: bool, radius: int) -> void:
	var col := UiKit.ACCENT.lightened(0.45) if on else Color.WHITE
	b.add_theme_stylebox_override("normal", UiKit.box(col, radius, 6 if on else 4))
	b.add_theme_stylebox_override("hover", UiKit.box(col.lightened(0.08), radius, 6 if on else 4))


func _rebuild_creature(frozen: bool) -> void:
	if _creature:
		_creature.queue_free()
	_creature = CreatureBuilder.build(draft, false)
	_stage_parts = draft["parts"].hash()
	_creature.auto_wander = false
	_creature.scale = Vector2.ONE * 1.25
	_stage.add_child(_creature)
	_creature.freeze(frozen)


func _input(e: InputEvent) -> void:
	if step != "face" or _creature == null:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var f := _creature.face
			var r := f.face_width * absf(f.global_scale.y) * 0.6
			if f.global_position.distance_to(e.position) < r:
				_dragging_face = true
				get_viewport().set_input_as_handled()
		elif _dragging_face:
			_dragging_face = false
			_autosave.start()
	elif e is InputEventMouseMotion and _dragging_face:
		var n := _creature.face_pos_from_global(e.position)
		_creature.set_face_pos(n)
		draft["face"]["pos"] = [snappedf(n.x, 0.001), snappedf(n.y, 0.001)]
		get_viewport().set_input_as_handled()


# --- step 4: come alive! --------------------------------------------------------------

func goto_birth() -> void:
	step = "birth"
	_busy = true
	_top.visible = false
	for c in _content.get_children():
		if c != _stage:
			c.queue_free()
	var vp := _vp()
	var c := _creature
	# parts fly in from scattered positions
	var t := create_tween().set_parallel(true)
	for p in c.all_parts():
		var off := Vector2(randf_range(-260, 260), randf_range(-260, 60))
		p.position = p.base_position + off
		p.rotation = randf_range(-1.2, 1.2)
		t.tween_property(p, "position", p.base_position, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "rotation", p.base_rotation, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.face.blink = 1.0
	c.face.queue_redraw()
	_place_pit(Vector2(vp.x - 330, 60), "left")
	_pit.say("PIT_BIRTH", 3.0)
	await t.finished
	# tremble
	var shake := create_tween()
	for i in 10:
		shake.tween_property(_stage, "position:x", _stage.position.x + (8.0 if i % 2 == 0 else -8.0), 0.05)
	shake.tween_property(_stage, "position:x", _stage.position.x, 0.05)
	await shake.finished
	# flash + sparkles + zoom
	Music.play_jingle()
	var sp := UiKit.sparkles(70)
	sp.position = _stage.position + Vector2(0, -c.height * 0.7)
	_content.add_child(sp)
	sp.emitting = true
	var f := create_tween()
	f.tween_property(_flash, "color:a", 0.85, 0.1)
	f.tween_property(_flash, "color:a", 0.0, 0.5)
	c.freeze(false)
	# (saved only at the end, in _finish: the creatures on disk are the earlier ones)
	Perf.creature_alive(SaveManager.current_profile, str(draft.get("id", "")),
			SaveManager.count_creatures(SaveManager.current_profile) > 0, Perf.turn_seconds())
	# spec 3.1: it opens its eyes, yawns a big first yawn, then says hello
	c.face.blink = 1.0
	var z := create_tween()
	z.tween_property(_stage, "scale", Vector2.ONE * 1.15, 0.5).set_trans(Tween.TRANS_SINE)
	await UiKit.wait(self, 0.9)   # (the store's picture of it is taken with eyes open)
	c.yawn()
	await UiKit.wait(self, 1.0)
	c.jump(1.1)
	c.be_happy()
	_pit.say("PIT_WOW", 2.5)
	await UiKit.wait(self, 1.6)
	z = create_tween()
	z.tween_property(_stage, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_SINE)
	await z.finished
	_busy = false
	goto_name()


# --- step 5: name dice ----------------------------------------------------------------

func goto_name() -> void:
	step = "name"
	_top.visible = false
	var vp := _vp()
	var box := VBoxContainer.new()
	box.position = Vector2(vp.x * 0.58, vp.y * 0.28)
	box.add_theme_constant_override("separation", 24)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(box)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 72)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.custom_minimum_size = Vector2(380, 110)
	_name_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 40, 4))
	box.add_child(_name_label)
	var dice := UiKit.round_button("🎲", 140, Color("#FFE9B8"), 72)
	dice.pressed.connect(_roll_name)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	row.add_child(dice)
	var ok := UiKit.round_button("✓", 140, UiKit.GO, 80)
	ok.add_theme_color_override("font_color", Color.WHITE)
	ok.add_theme_color_override("font_hover_color", Color.WHITE)
	ok.pressed.connect(_on_next)
	row.add_child(ok)
	box.add_child(row)
	_place_pit(Vector2(28, vp.y - 170))
	_pit.say("PIT_NAME")
	_roll_name()


func _roll_name() -> void:
	if _busy:
		return
	_busy = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 12:
		_name_label.text = GameData.random_name(rng)
		await UiKit.wait(self, 0.05 + i * 0.012)
	draft["name"] = _name_label.text
	UiKit.pop(_name_label, 1.0)
	Speech.say(_name_label.text, "tr")
	if _creature:
		_creature.say("hello")
		_creature.jump(0.6)
	_busy = false


func _finish() -> void:
	_finished = true
	for k in ["_open", "_step", "_part"]:
		draft.erase(k)
	SaveManager.clear_draft()
	if str(draft.get("name", "")) == "":
		draft["name"] = GameData.random_name()
	draft["played"] = int(Time.get_unix_time_from_system())   # (out in the nest first: Home.MAX_OUT)
	SaveManager.clear_cache(draft["id"])
	SaveManager.save_creature(draft)
	_keep_stage_pictures()
	CreatureBuilder.part_images(draft, true)  # warm the texture cache (draws only what is missing)
	Settings.onboarding_done = true
	Settings.save()
	Journal.log_creature()
	GameData.draft = {}
	get_tree().set_meta("new_creature", draft["id"])
	get_tree().change_scene_to_file(HOME_SCENE)


## The creature on stage was built from these very strokes: its pictures go
## into the cache as they are, instead of every part being drawn a second
## time while the child waits for the nest.
func _keep_stage_pictures() -> void:
	if _creature == null or draft["parts"].hash() != _stage_parts:
		return
	var kept := {}
	for p in _creature.all_parts():
		if not kept.has(p.kind):
			kept[p.kind] = true
			SaveManager.store_part(draft["id"], p.kind, p.image)


# --- navigation -------------------------------------------------------------------------

func _on_next() -> void:
	if _busy:
		return
	match step:
		"draw":
			var kind := _canvas.kind
			if not _canvas.is_empty() and _canvas.ink_extent() < 0.18 and not _warned_small.has(kind):
				_warned_small[kind] = true
				_pit.say("PIT_TOO_SMALL", 3.0)
				return
			if _canvas.is_empty() and kind == "body" and parts.size() == 1:
				_pit.say("PIT_DRAW_body_blob", 3.0)
				return
			var skipped := _canvas.is_empty()
			_store_canvas()
			if skipped:
				_pit.say("PIT_SKIPPED", 2.5)
			if part_index + 1 < parts.size():
				goto_part(part_index + 1)
			else:
				goto_face()
		"face":
			_stop_next_hint()
			goto_birth()
		"name":
			_finish()


func _on_back() -> void:
	if _busy:
		return
	match step:
		"picker":
			get_tree().change_scene_to_file(HOME_SCENE)
		"draw":
			_store_canvas()
			if part_index > 0:
				goto_part(part_index - 1)
			elif Settings.onboarding_done:
				goto_picker()
			else:
				get_tree().change_scene_to_file(HOME_SCENE)
		"face":
			_stop_next_hint()
			goto_part(parts.size() - 1)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_on_back()
