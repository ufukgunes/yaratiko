class_name TentPanel
extends Control
## The tent (⛺): the creatures resting while the nest is full (Home.MAX_OUT,
## spec 3.6 "sınırsız": none is ever deleted for want of room). Tap one and
## it comes out to play. No reading needed: each is shown as it looks, its
## name under it for a grown-up. A page at a time, each picture made in a
## frame of its own (a phone builds a creature in a good part of a frame).

signal picked(data: Dictionary)

const PAGE := 8
const CELL := Vector2(184, 176)

var resting: Array = []
var _page := 0
var _grid: GridContainer
var _prev: Button
var _next: Button
var _token := 0


func _init(p_resting: Array) -> void:
	resting = p_resting


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var tent := Label.new()
	tent.text = "⛺"
	tent.add_theme_font_size_override("font_size", 52)
	Art.dress(tent, Art.icon("⛺"))
	head.add_child(tent)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	var close := UiKit.round_button("✕", 80, Color("#FFE9B8"), 36)
	close.pressed.connect(queue_free)
	head.add_child(close)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	col.add_child(_grid)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 40)
	col.add_child(foot)
	_prev = UiKit.round_button("◀", 80, Color.WHITE, 36)
	_prev.pressed.connect(func(): show_page(_page - 1))
	foot.add_child(_prev)
	_next = UiKit.round_button("▶", 80, Color.WHITE, 36)
	_next.pressed.connect(func(): show_page(_page + 1))
	foot.add_child(_next)
	foot.visible = resting.size() > PAGE
	# room for a full page, so the panel keeps its size from page to page
	var cols := clampi(resting.size(), 1, 4)
	var rows := clampi(ceili(resting.size() / 4.0), 1, 2)
	_grid.custom_minimum_size = Vector2(CELL.x * cols + 14 * (cols - 1), CELL.y * rows + 14 * (rows - 1))
	show_page(0)
	panel.reset_size()
	var vp := get_viewport_rect().size
	panel.position = ((vp - panel.size) / 2.0).round()


func pages() -> int:
	return maxi(1, ceili(resting.size() / float(PAGE)))


func show_page(p: int) -> void:
	_page = clampi(p, 0, pages() - 1)
	_token += 1
	var token := _token
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_prev.disabled = _page == 0
	_next.disabled = _page == pages() - 1
	_prev.modulate.a = 0.35 if _prev.disabled else 1.0
	_next.modulate.a = 0.35 if _next.disabled else 1.0
	var cells := []
	for d in resting.slice(_page * PAGE, (_page + 1) * PAGE):
		var cell := Button.new()
		cell.name = "Resting"
		cell.custom_minimum_size = CELL
		cell.clip_contents = true
		for s in ["normal", "hover", "pressed", "focus"]:
			cell.add_theme_stylebox_override(s, UiKit.box(Color("#FFF6E3") if s != "pressed" else Color("#FFE9B8"), 26, 3, UiKit.INK, false))
		cell.pressed.connect(_pick.bind(d))
		var label := Label.new()
		label.text = str(d.get("name", ""))
		label.add_theme_font_size_override("font_size", 22)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(0, CELL.y - 34)
		label.size = Vector2(CELL.x, 30)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(label)
		_grid.add_child(cell)
		cells.append([cell, d])
	for pair in cells:
		await UiKit.wait(self, 0.0)   # (dropped with the panel, if it closes meanwhile)
		if token != _token or not is_instance_valid(pair[0]):
			return
		var still := CardExporter.still_creature(pair[1], Vector2(CELL.x, CELL.y - 36), 0.86)
		still.name = "Still"
		pair[0].add_child(still)


func _pick(d: Dictionary) -> void:
	picked.emit(d)
	queue_free()
