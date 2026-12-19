class_name IdCardReveal
extends Control
## Spec 3.4: when a creature is all grown up it gets its Yaratiko ID card. The
## child sees it flip in (portrait, name, favourite food, the words it knows as
## pictures); a small line tells grown-ups it can be saved and printed in the
## parent zone. A tap anywhere (after a moment), ✓ or back closes it.

signal closed

const MIN_SHOW := 1.2   # a tap that was meant for the game does not close it at once

var creature_data: Dictionary = {}
var _card: TextureRect
var _shown_at := 0.0
var _closing := false


func _init(p_creature: Dictionary) -> void:
	creature_data = p_creature


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var img: Image = await CardExporter.id_card_image(self, creature_data)
	if not is_inside_tree() or _closing:
		return
	if img == null:
		back_close()   # no picture: never leave the child a dimmed screen that ignores taps
		return
	var vp := get_viewport_rect().size
	var card_size := Vector2(CardExporter.CARD_SIZE)
	# room below for the grown-ups' line, above the nest's bottom bar
	var k := minf(vp.x * 0.74 / card_size.x, vp.y * 0.66 / card_size.y)
	_card = TextureRect.new()
	_card.name = "Card"
	_card.texture = ImageTexture.create_from_image(img)
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card.stretch_mode = TextureRect.STRETCH_SCALE
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.size = card_size * k
	_card.position = Vector2((vp.x - _card.size.x) / 2, vp.y * 0.05)
	_card.pivot_offset = _card.size / 2
	_card.scale = Vector2(0.02, 0.9)
	add_child(_card)
	var flip := create_tween()
	flip.tween_property(_card, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var card_end := _card.position + _card.size
	var sp := UiKit.sparkles(70)
	sp.position = _card.position + _card.size / 2
	add_child(sp)
	sp.emitting = true
	var hint := PanelContainer.new()
	hint.name = "PrintHint"
	var hint_box := UiKit.box(Color(0.1, 0.07, 0.15, 0.6), 22, 0, UiKit.INK, false)
	hint_box.content_margin_left = 22
	hint_box.content_margin_right = 22
	hint_box.content_margin_top = 6
	hint_box.content_margin_bottom = 6
	hint.add_theme_stylebox_override("panel", hint_box)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_text := Label.new()
	hint_text.text = tr("CARD_PRINT_HINT")
	hint_text.add_theme_font_size_override("font_size", 22)
	hint_text.add_theme_color_override("font_color", Color.WHITE)
	hint.add_child(hint_text)
	add_child(hint)
	hint.reset_size()
	hint.position = Vector2((vp.x - hint.size.x) / 2, card_end.y + 10)
	var ok := UiKit.round_button("✓", 100, UiKit.GO, 54)
	ok.name = "Ok"
	# beside the card's lower right corner, not over its footer
	ok.position = Vector2(minf(card_end.x + 18, vp.x - 110), card_end.y - 100)
	ok.pressed.connect(back_close)
	add_child(ok)
	_shown_at = Time.get_ticks_msec() / 1000.0


func _on_input(e: InputEvent) -> void:
	var tap: bool = (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)
	if tap and _card and Time.get_ticks_msec() / 1000.0 - _shown_at >= MIN_SHOW:
		back_close()


func back_close() -> void:
	if _closing:
		return
	_closing = true
	if _card == null:
		closed.emit()
		queue_free()
		return
	var t := create_tween()
	t.tween_property(_card, "scale", Vector2(0.02, 0.9), 0.25).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		closed.emit()
		queue_free())
