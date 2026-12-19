extends Control
## "Kim oynuyor?" — each child taps their own animal. Shown at launch when the
## device has more than one child profile, and from the avatar button in the nest.
## No reading needed: a big animal per child and a little row of their creatures.

const Main := preload("res://scripts/ui/Main.gd")

var _pit: PitPit
var buttons := {}  # profile id -> Button


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.CREAM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var vp := get_viewport_rect().size
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	add_child(row)
	for p in SaveManager.profiles:
		var id: String = p["id"]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		var on := id == SaveManager.current_profile
		var b := UiKit.round_button(str(p.get("icon", "🙂")), 190, UiKit.ACCENT if on else Color.WHITE, 110)
		b.pressed.connect(choose.bind(id))
		col.add_child(b)
		buttons[id] = b
		var n := Label.new()
		var count := SaveManager.count_creatures(id)
		n.text = "🐾 %d" % count
		n.add_theme_font_size_override("font_size", 34)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(n)
		row.add_child(col)
	row.reset_size()
	# six children are wider than the screen (1320 of 1280 px): the row shrinks to fit
	var fit := minf(1.0, (vp.x - 80.0) / row.size.x)
	row.scale = Vector2.ONE * fit
	row.position = Vector2((vp.x - row.size.x * fit) / 2.0, (vp.y - row.size.y * fit) / 2.0 + 40)
	_pit = PitPit.new()
	_pit.position = Vector2(40, 30)
	add_child(_pit)
	_pit.say("PIT_WHO", 8.0)


func choose(id: String) -> void:
	var b: Button = buttons.get(id)
	if b:
		var t := b.create_tween()
		t.tween_property(b, "scale", Vector2.ONE * 1.15, 0.12)
		t.tween_property(b, "scale", Vector2.ONE, 0.12)
	if id != SaveManager.current_profile:
		SaveManager.switch_profile(id)
	await UiKit.wait(self, 0.3)
	# back to this child's drawing the app closed on, a new child's egg, or the nest
	get_tree().change_scene_to_file(Main.start_scene())
