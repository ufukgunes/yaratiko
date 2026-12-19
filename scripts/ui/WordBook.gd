class_name WordBook
extends Control
## Kelime Defteri (spec 3.5): the words each creature has learned.
## Tap a card to hear it. No reading needed: every word has a picture.

var creatures: Array = []
var _grid: GridContainer
var _tabs: HFlowContainer   # (wraps: a full nest has a dozen names)
var _selected := 0


func _init(p_creatures: Array) -> void:
	creatures = p_creatures


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var vp := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.position = Vector2(vp.x * 0.08, vp.y * 0.07)
	panel.custom_minimum_size = Vector2(vp.x * 0.84, vp.y * 0.86)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var book := Label.new()
	book.text = "📖"
	book.add_theme_font_size_override("font_size", 52)
	Art.dress(book, Art.icon("📖"))
	head.add_child(book)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 10)
	_tabs.add_theme_constant_override("v_separation", 10)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tabs)
	var close := UiKit.round_button("✕", 80, Color("#FFE9B8"), 36)
	close.pressed.connect(queue_free)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)
	for i in creatures.size():
		var b := UiKit.pill_button(str(creatures[i].data.get("name", "?")), UiKit.ACCENT, 26)
		b.custom_minimum_size = Vector2(120, 70)
		b.pressed.connect(_select.bind(i))
		_tabs.add_child(b)
	_select(0)


func _select(i: int) -> void:
	_selected = i
	for c in _grid.get_children():
		c.queue_free()
	for j in _tabs.get_child_count():
		var b: Button = _tabs.get_child(j)
		b.modulate = Color.WHITE if j == i else Color(1, 1, 1, 0.55)
	if creatures.is_empty():
		return
	var words: Array = creatures[i].data.get("words", [])
	if words.is_empty():
		var hint := Label.new()
		hint.text = "🍎 🧼 🎈 → ❓"
		hint.add_theme_font_size_override("font_size", 56)
		_grid.add_child(hint)
		return
	for w in words:
		_grid.add_child(_card(str(w)))


func _card(key: String) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 150)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("#FFF6E3"), 26, 3))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("#FFF0D0"), 26, 3))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("#FFE2B0"), 26, 3))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var icon := Label.new()
	icon.text = GameData.word_icon(key)
	icon.add_theme_font_size_override("font_size", 56)
	Art.word_label(icon, key)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(icon)
	var l := Label.new()
	l.text = GameData.word(key, "en" if Settings.language_mode == "en" else "tr")
	l.add_theme_font_size_override("font_size", 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	b.pressed.connect(func():
		Speech.say_key(key)
		b.pivot_offset = b.size / 2
		UiKit.pop(b, 1.1)
		await UiKit.wait(self, 0.12)
		UiKit.pop(b, 1.0)
		if not creatures.is_empty():
			creatures[_selected].say("babble"))
	return b
