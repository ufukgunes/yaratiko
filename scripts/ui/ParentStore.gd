class_name ParentStore
extends Control
## Parent-facing purchase panel (behind the ParentGate, spec 5.3/5.4 step 3):
## what is inside, the words it teaches, single pack or the whole universe,
## restore. Prices are only ever shown here.
## ParentStore.new(BRUSHES) shows the Magic Brush Set (`brush_magic`) instead.

const BRUSHES := "_brushes"

signal bought(habitat_id: String)

var habitat_id := ""
## The creature its preview shows. Left empty: the one the child played with
## last, or the intro's scribble Zıpzıp when there is none yet.
var creature_data: Dictionary = {}
var _status: Label
var _preview_creature: Creature


func _init(p_habitat: String) -> void:
	habitat_id = p_habitat


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var vp := get_viewport_rect().size
	if habitat_id == BRUSHES:
		_build_brushes(vp)
		return
	var h := GameData.habitat(habitat_id)
	var product: String = h.get("product", "")
	var hname := tr(h.get("name_key", habitat_id))
	var words: Array = h.get("words", [])

	var panel := PanelContainer.new()
	panel.position = Vector2(vp.x * 0.1, vp.y * 0.05)
	panel.custom_minimum_size = Vector2(vp.x * 0.8, vp.y * 0.9)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "%s %s" % [h.get("icon", ""), tr("STORE_TITLE") % hname]
	title.add_theme_font_size_override("font_size", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var restore := UiKit.pill_button(tr("STORE_RESTORE"), Color("#9AA5B1"), 20)
	restore.custom_minimum_size = Vector2(120, 60)
	restore.pressed.connect(_restore)
	head.add_child(restore)
	var close := UiKit.round_button("✕", 72, Color("#FFE9B8"), 30)
	close.pressed.connect(queue_free)
	head.add_child(close)

	var contents := Label.new()
	var foods: Array = h.get("foods", [])
	contents.text = tr("STORE_CONTENTS") % [foods.size(), tr(h.get("feature_key", "")), words.size()]
	# the extras share a line: the word list below keeps its room
	var extras := PackedStringArray()
	for sid in GameData.skeleton_ids():
		if GameData.skeleton(sid).get("habitat", "") == habitat_id:
			extras.append(tr("STORE_SKELETON") % tr(GameData.skeleton(sid)["name_key"]))
	var stickers: Array = h.get("stickers", [])
	if not stickers.is_empty():
		extras.append(tr("STORE_STICKERS") % stickers.size())
	var brushes: Array = h.get("brushes", [])
	if not brushes.is_empty():
		extras.append(tr("STORE_BRUSH") % ", ".join(PackedStringArray(brushes.map(func(b): return tr("BRUSH_" + str(b))))))
	if not extras.is_empty():
		contents.text += "\n" + "   ".join(extras)
	contents.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contents.add_theme_font_size_override("font_size", 24)
	col.add_child(contents)
	# spec 5.3: what the pack teaches, next to its word list
	if h.has("learn_key"):
		var learns := Label.new()
		learns.name = "Learns"
		learns.text = tr("STORE_LEARNS") % tr(str(h["learn_key"]))
		learns.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		learns.add_theme_font_size_override("font_size", 22)
		learns.add_theme_color_override("font_color", Color("#3E8E4C"))
		col.add_child(learns)

	# the words on the left, the pack playing on the right
	var lower := HBoxContainer.new()
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lower.add_theme_constant_override("separation", 16)
	col.add_child(lower)
	var wcol := VBoxContainer.new()
	wcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wcol.add_theme_constant_override("separation", 14)
	lower.add_child(wcol)
	lower.add_child(_preview(panel.custom_minimum_size.x * 0.3))
	var wl := Label.new()
	wl.text = tr("STORE_WORDS")
	wl.add_theme_font_size_override("font_size", 22)
	wl.add_theme_color_override("font_color", Color("#7A6E80"))
	wcol.add_child(wl)
	# 40 words and more: they scroll, the buttons stay on screen
	var scroll := ScrollContainer.new()
	scroll.name = "Words"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wcol.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	scroll.add_child(flow)
	for w in words:
		var chip := Label.new()
		chip.text = "%s %s / %s" % [GameData.word_icon(w), GameData.word(w, "tr"), GameData.word(w, "en")]
		chip.add_theme_font_size_override("font_size", 20)
		chip.add_theme_stylebox_override("normal", UiKit.box(Color("#FFF6E3"), 16, 2, UiKit.INK, false))
		flow.add_child(chip)

	_buy_row(col, product, hname, 24)


## Spec 5.3 "önizleme videosu", played live instead of a video: a small window
## of the world with the child's own creature already visiting it, wearing the
## pack's trial sticker and moving with the world's gravity. It catches the
## pack's foods one by one, and each one's word shows in Turkish and English:
## what the child will learn there. Silent, the parent is reading.
func _preview(width: float) -> Control:
	# as tall as the word list beside it allows, never taller than 3:2
	var box := AspectRatioContainer.new()
	box.ratio = 1.5
	box.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	box.custom_minimum_size = Vector2(width, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := Panel.new()
	frame.name = "Preview"
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	var bg := HabitatBackground.new()
	bg.habitat = habitat_id
	bg.ground_y = 0.82
	frame.add_child(bg)
	var d := creature_data
	if d.is_empty():
		d = SaveManager.latest_creature()
	if d.is_empty():
		d = load("res://scripts/ui/Intro.gd").demo_creature()
	var c := CreatureBuilder.build(d, true)
	c.auto_wander = false
	c.gravity_scale = float(GameData.habitat(habitat_id).get("gravity", 1.0))
	c.slippery = habitat_id == "ice"
	c.voice.muted = true
	frame.add_child(c)
	ShowParentCard.wear_pack_sticker(c, habitat_id)
	_preview_creature = c
	var caption := Label.new()
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_constant_override("line_spacing", -4)
	caption.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 14, 2, UiKit.INK, false))
	caption.modulate.a = 0.0
	frame.add_child(caption)
	# its own thin rim on top: the world's square corners stay tidy under it
	var rim := Panel.new()
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0), 4, 3, UiKit.INK, false))
	frame.add_child(rim)
	frame.resized.connect(_fit_preview.bind(frame))
	_play_preview.call_deferred(frame, caption)
	return box


## The window's size comes from the layout: the creature stands on its
## ground, sized to it, and walks only inside it.
func _fit_preview(frame: Control) -> void:
	var c := _preview_creature
	if not is_instance_valid(c):
		return
	var sz := frame.size
	c.scale = Vector2.ONE * sz.y / 560.0
	c.position = Vector2(clampf(c.position.x, sz.x * 0.22, sz.x * 0.78) if c.position.x > 0.0 else sz.x * 0.5, sz.y * 0.82)
	c.wander_bounds = Vector2(sz.x * 0.22, sz.x * 0.78)


func _play_preview(frame: Control, caption: Label) -> void:
	var foods: Array = GameData.habitat(habitat_id).get("foods", [])
	var c := _preview_creature
	var i := 0
	await UiKit.wait(self, 0.5)
	while not foods.is_empty() and is_inside_tree() and is_instance_valid(c):
		var id: String = foods[i % foods.size()]
		i += 1
		c.walk_to(randf_range(c.wander_bounds.x, c.wander_bounds.y))
		await UiKit.wait(self, 1.1)
		if not is_inside_tree():
			return
		c.set_state(Creature.State.IDLE)
		# the food drops in from above, right into its mouth wherever that is by then
		var food := Label.new()
		food.text = GameData.word_icon(id)
		food.add_theme_font_size_override("font_size", 38)
		Art.word_label(food, id)
		food.pivot_offset = Vector2(24, 26)
		frame.add_child(food)
		frame.move_child(food, caption.get_index())
		var from := Vector2(_face_in(frame).x - 24, -60)
		var drop := food.create_tween()
		drop.tween_method(func(k: float): food.position = from.lerp(_face_in(frame) - food.pivot_offset, k * k), 0.0, 1.0, 0.7)
		await drop.finished
		if not is_inside_tree() or not is_instance_valid(c):
			return
		c.eat()
		var gulp := food.create_tween()
		gulp.tween_property(food, "scale", Vector2.ZERO, 0.25)
		gulp.tween_callback(food.queue_free)
		# while it munches: the food's word, in both languages
		caption.text = "%s %s\n%s" % [GameData.word_icon(id), GameData.word(id, "tr"), GameData.word(id, "en")]
		caption.reset_size()
		caption.position = Vector2((frame.size.x - caption.size.x) / 2, 8)
		caption.create_tween().tween_property(caption, "modulate:a", 1.0, 0.2)
		await UiKit.wait(self, 2.2)
		caption.create_tween().tween_property(caption, "modulate:a", 0.0, 0.25)
		await UiKit.wait(self, 0.3)
		if not is_inside_tree() or not is_instance_valid(c):
			return
		c.jump(0.6)   # the world's own gravity: floaty in space, heavy in the dino valley
		await UiKit.wait(self, 1.6)


## Where the preview creature's face is, in the window's own coordinates.
func _face_in(frame: Control) -> Vector2:
	var c := _preview_creature
	var at: Vector2 = c.face.global_position if c.face else c.body_center_global()
	return frame.get_global_transform().affine_inverse() * at


func _build_brushes(vp: Vector2) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(vp.x * 0.12, vp.y * 0.1)
	panel.custom_minimum_size = Vector2(vp.x * 0.76, vp.y * 0.8)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "✨ " + tr("STORE_BRUSHES_TITLE")
	title.add_theme_font_size_override("font_size", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var restore := UiKit.pill_button(tr("STORE_RESTORE"), Color("#9AA5B1"), 20)
	restore.custom_minimum_size = Vector2(120, 60)
	restore.pressed.connect(_restore)
	head.add_child(restore)
	var close := UiKit.round_button("✕", 72, Color("#FFE9B8"), 30)
	close.pressed.connect(queue_free)
	head.add_child(close)
	var info := Label.new()
	info.text = tr("STORE_BRUSHES_INFO")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 24)
	col.add_child(info)
	# 13 brushes and counting: the cards scroll, the buy buttons stay on screen
	var scroll := ScrollContainer.new()
	scroll.name = "Brushes"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	scroll.add_child(row)
	for id in GameData.all_special_brushes():
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(170, 0)
		card.add_theme_constant_override("separation", 0)
		var pic := TextureRect.new()
		pic.texture = DrawOps.brush_swatch(id, Color("#7B61FF"))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(150, 75)
		card.add_child(pic)
		var name := Label.new()
		name.text = tr("BRUSH_" + str(id))
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.add_theme_font_size_override("font_size", 18)
		card.add_child(name)
		row.add_child(card)
	_buy_row(col, "brush_magic", tr("STORE_BRUSHES_SHORT"), 22)


## The status line and the two buttons: this pack, and everything at once.
## Prices are the store's own; until the store has told them the buttons go
## without (and fill in when they come).
func _buy_row(col: Control, product: String, pname: String, font: int) -> void:
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 24)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	col.add_child(buttons)
	if Store.owns(product):
		_status.text = tr("STORE_OWNED")
	else:
		if not Store.is_available():
			_status.text = tr("STORE_UNAVAILABLE")
		for pid in [product, "yaratiko_all"]:
			var b := UiKit.pill_button("", UiKit.GO if pid == product else UiKit.ACCENT, font)
			b.custom_minimum_size = Vector2(180, 76)
			b.pressed.connect(_buy.bind(pid))
			buttons.add_child(b)
			var label := func():
				var t: String = tr("STORE_BUY") % [pname, "%s"] if pid == product else tr("STORE_BUY_ALL")
				b.text = with_price(t, Store.price(pid))
			label.call()
			Store.prices_changed.connect(label)
	Store.purchased.connect(_on_purchased)
	Store.purchase_failed.connect(_on_failed)
	Store.purchase_pending.connect(_on_pending)
	Store.restored.connect(_on_restored)


## A button's text ("… · %s") with the store's price, or without the price
## while the store has not told it.
static func with_price(text: String, price: String) -> String:
	return text % price if price != "" else (text % "").trim_suffix(" · ").strip_edges()


## What to say when a purchase did not go through. Most often the grown-up
## changed their mind in the store's own sheet.
static func fail_key(reason: String) -> String:
	if reason in ["not_connected", "unavailable"]:
		return "STORE_OFFLINE" if Store.is_available() else "STORE_UNAVAILABLE"
	if reason == "app_store_error":
		return "STORE_FAILED_IOS"   # (StoreKit says no why: most often the network or Screen Time)
	return "STORE_FAILED"


func _on_failed(_product: String, reason: String) -> void:
	if is_inside_tree():
		_status.text = tr(fail_key(reason))


## Paid, but waiting (a cash payment, a family's OK): it opens by itself later.
func _on_pending(_product: String) -> void:
	if is_inside_tree():
		_status.text = tr("STORE_PENDING")


func _buy(product: String) -> void:
	if Store.is_busy():
		return
	_status.text = "…"
	Store.purchase(product)


func _restore() -> void:
	_status.text = "…"
	Store.restore()


func _on_purchased(_product: String) -> void:
	if is_inside_tree() and _owned_now():
		bought.emit(habitat_id)
		queue_free()


## What the store gave back opens as a purchase does; nothing to give back
## is said, so the button never seems to do nothing.
func _on_restored() -> void:
	if not is_inside_tree():
		return
	if _owned_now():
		bought.emit(habitat_id)
		queue_free()
	else:
		_status.text = tr("STORE_RESTORE_NONE")


## What this panel sells is the child's now (by itself or with everything).
func _owned_now() -> bool:
	return Store.owns("brush_magic") if habitat_id == BRUSHES else Store.owns_habitat(habitat_id)
