class_name ParentGate
extends Control
## Ebeveyn kilidi (spec 8.1): a sum asked in words ("seven plus eight"), not
## in digits, so a child who cannot read yet cannot answer it, answered on a
## number pad. Reached by holding the lock button for 2 seconds.
## The game's translations give the question (PARENT_GATE_Q) and the numbers'
## names (NUM_<LOW>..NUM_<HIGH>).

signal passed

## Each of the sum's two numbers is one of these.
const LOW := 3
const HIGH := 9

var _answer := 0
var _typed := ""
var _display: Label


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var a := rng.randi_range(LOW, HIGH)
	var b := rng.randi_range(LOW + 1, HIGH)
	_answer = a + b
	var vp := get_viewport_rect().size
	var panel := PanelContainer.new()
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(col)
	var title := Label.new()
	title.name = "Question"
	title.text = tr("PARENT_GATE_Q") % [tr("NUM_%d" % a), tr("NUM_%d" % b)]
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_display = Label.new()
	_display.text = "_"
	_display.add_theme_font_size_override("font_size", 46)
	_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_display)
	var pad := GridContainer.new()
	pad.columns = 5
	pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # (the question in words is wider than the pad)
	pad.add_theme_constant_override("h_separation", 10)
	pad.add_theme_constant_override("v_separation", 10)
	col.add_child(pad)
	for n in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]:
		var k := UiKit.round_button(str(n), 76, Color.WHITE, 32)
		k.pressed.connect(_digit.bind(n))
		pad.add_child(k)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var cancel := UiKit.round_button("✕", 76, Color("#FFE9B8"), 32)
	cancel.pressed.connect(queue_free)
	row.add_child(cancel)
	var back := UiKit.round_button("⌫", 76, Color("#FFE9B8"), 32)
	back.pressed.connect(func():
		_typed = _typed.substr(0, maxi(0, _typed.length() - 1))
		_display.text = _typed if _typed != "" else "_")
	row.add_child(back)
	panel.reset_size()
	panel.position = (vp - panel.size) / 2


func _digit(n: int) -> void:
	if _typed.length() >= 2:
		_typed = ""
	_typed += str(n)
	_display.text = _typed
	if int(_typed) == _answer:
		passed.emit()
		queue_free()
	elif _typed.length() >= 2 or int(_typed) * 10 > HIGH * 2:
		var t := create_tween()
		t.tween_property(_display, "modulate", Color(1, 0.3, 0.3), 0.1)
		t.tween_property(_display, "modulate", Color.WHITE, 0.3)
		_typed = ""
