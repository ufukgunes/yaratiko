extends Control
## Dünyalar (spec 7): habitat islands. Locked worlds are visible but never
## pushy; tapping one starts the honest "show a grown-up" flow (spec 5.3/5.4).

const HOME_SCENE := "res://scenes/Home.tscn"

var _pit: PitPit
var _islands := {}   # habitat id -> Control
var _t := 0.0
var _focus_data: Dictionary = {}


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sea := ColorRect.new()
	sea.color = Color("#7CC8E8")
	sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sea)
	var waves := _Waves.new()
	waves.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(waves)

	var id: String = get_tree().get_meta("play_creature", "")
	_focus_data = SaveManager.load_creature(id)
	if _focus_data.is_empty():
		var all := SaveManager.list_creatures()
		if not all.is_empty():
			_focus_data = all[all.size() - 1]

	var vp := get_viewport_rect().size
	var ids := GameData.habitat_ids()
	# islands along a gentle zig-zag path
	for i in ids.size():
		var hid: String = ids[i]
		var col := i % 4
		var row := i / 4
		var pos := Vector2(vp.x * (0.16 + col * 0.23), vp.y * (0.36 + row * 0.38) + (40.0 if col % 2 == 1 else -10.0))
		_add_island(hid, pos)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(func(): get_tree().change_scene_to_file(HOME_SCENE))
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 190, vp.y - 175)
	_pit.bubble_side = "up"
	add_child(_pit)
	_pit.say("PIT_WORLDS", 3.5)


func _add_island(hid: String, pos: Vector2) -> void:
	var h := GameData.habitat(hid)
	var owned := Store.owns_habitat(hid)
	var status: String = h.get("status", "coming")
	var island := _Island.new()
	island.habitat_id = hid
	island.icon = h.get("icon", "?")
	island.title = tr(h.get("name_key", hid))
	island.owned = owned
	island.coming = status == "coming"
	island.current = GameData.current_habitat() == hid
	island.size = Vector2(230, 230)
	island.position = pos - island.size / 2
	island.pivot_offset = island.size / 2
	add_child(island)
	_islands[hid] = island
	island.gui_input.connect(_on_island_input.bind(hid))
	if island.current and not _focus_data.is_empty():
		var c := CreatureBuilder.build(_focus_data, true)
		c.auto_wander = false
		c.scale = Vector2.ONE * 0.32
		c.position = Vector2(island.size.x * 0.72, island.size.y * 0.62)
		island.add_child(c)


func _on_island_input(e: InputEvent, hid: String) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var island: Control = _islands[hid]
	UiKit.pop(island, 1.08)
	get_tree().create_timer(0.15).timeout.connect(UiKit.pop.bind(island, 1.0))
	var h := GameData.habitat(hid)
	if Store.owns_habitat(hid):
		Settings.habitat = hid
		Settings.save()
		get_tree().set_meta("arrived_habitat", hid)
		get_tree().change_scene_to_file(HOME_SCENE)
	elif h.get("status", "") == "coming":
		_pit.say("PIT_COMING_SOON", 3.0)
	else:
		var card := ShowParentCard.new(hid, _focus_data)
		card.unlocked.connect(func(_id): _refresh())
		add_child(card)


func _refresh() -> void:
	for hid in _islands:
		var isl: _Island = _islands[hid]
		isl.owned = Store.owns_habitat(hid)
		isl.queue_redraw()
	var sp := UiKit.sparkles(80)
	sp.position = get_viewport_rect().size / 2
	add_child(sp)
	sp.emitting = true
	_pit.say("PIT_WOW", 2.5)


class _Island extends Control:
	var habitat_id := ""
	var icon := ""
	var title := ""
	var owned := false
	var coming := false
	var current := false
	var _t := 0.0
	## the world's drawn icon and the lock's, once they come (Art.gd), kept
	## here: a drawing holds only their ids
	var _pic: Texture2D
	var _lock_pic: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_pic = Art.icon(icon)
		_lock_pic = Art.icon("🔒")
		if _pic or _lock_pic:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2 + Vector2(0, sin(_t * 1.4 + position.x) * 4.0)
		var ink := UiKit.INK
		var land := Color("#F5DFA8")
		var top := Color("#8FD07A")
		match habitat_id:
			"space":
				top = Color("#5B4B9A")
			"ocean":
				top = Color("#4D9DE0")
			"dino":
				top = Color("#A0C25A")
			"ice":
				top = Color("#E8F4FF")
			"candy":
				top = Color("#F7A8CC")
			"lava":
				top = Color("#D8573A")
		var faded := not owned
		if faded:
			land = land.lerp(Color("#C8C2B8"), 0.5 if coming else 0.25)
			top = top.lerp(Color("#B8B2C0"), 0.55 if coming else 0.3)
		draw_set_transform(c + Vector2(0, 30), 0, Vector2(1.0, 0.45))
		SoftShapes.disc(self, Vector2.ZERO, 108, Color(0, 0, 0, 0.12))
		SoftShapes.disc(self, Vector2.ZERO, 100, ink)
		SoftShapes.disc(self, Vector2.ZERO, 95, land)
		draw_set_transform(Vector2.ZERO)
		draw_set_transform(c + Vector2(0, 10), 0, Vector2(1.0, 0.45))
		SoftShapes.disc(self, Vector2.ZERO, 82, top)
		draw_set_transform(Vector2.ZERO)
		if current:
			draw_arc(c + Vector2(0, 14), 112, PI * 1.05, PI * 1.95, 32, UiKit.ACCENT, 8.0, true)
		var font := get_theme_default_font()
		var icon_size := 72
		var icon_w := font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, icon_size).x
		Art.draw_emoji(self, _pic, icon, c + Vector2(-icon_w / 2.0, -14), icon_size, Color(1, 1, 1, 0.55) if faded else Color.WHITE)
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var label_rect := Rect2(c + Vector2(-tw / 2.0 - 14, 64), Vector2(tw + 28, 40))
		draw_style_box(UiKit.box(Color.WHITE, 20, 3, ink, false), label_rect)
		draw_string(font, label_rect.position + Vector2(14, 29), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
		if faded:
			var badge := "⏳" if coming else "🔒"
			SoftShapes.disc(self, c + Vector2(70, -50), 26, Color.WHITE)
			draw_arc(c + Vector2(70, -50), 26, 0, TAU, 24, ink, 3.0, true)
			Art.draw_emoji(self, null if coming else _lock_pic, badge, c + Vector2(55, -38), 30)


class _Waves extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for row in 7:
			var y := 60.0 + row * 100.0
			var off := fmod(_t * 18.0 + row * 37.0, 120.0)
			var x := -120.0 + off
			while x < size.x + 120:
				draw_arc(Vector2(x, y), 16, PI * 1.15, PI * 1.85, 10, Color(1, 1, 1, 0.45), 3.0, true)
				x += 120.0


## Back button / Esc (see BackKey).
func go_back() -> void:
	get_tree().change_scene_to_file(HOME_SCENE)
