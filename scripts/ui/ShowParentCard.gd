class_name ShowParentCard
extends Control
## "Ebeveyne göster" (spec 5.4) — child-facing, no prices, no pressure:
## a big card showing the child's OWN creature already living in the locked
## world. Two choices: call a grown-up (parent gate -> ParentStore) or wave
## goodbye (nothing is lost).

signal unlocked(habitat_id: String)

var habitat_id := ""
var creature_data: Dictionary = {}
var _creature: Creature
var _pit: PitPit


func _init(p_habitat: String, p_creature: Dictionary) -> void:
	habitat_id = p_habitat
	creature_data = p_creature


func _ready() -> void:
	add_to_group("back_closes")  # Android back closes it (BackKey)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.15, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var vp := get_viewport_rect().size
	# preview window: the creature visiting the locked world
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 34, 6))
	frame.size = Vector2(vp.x * 0.62, vp.y * 0.72)
	frame.position = Vector2((vp.x - frame.size.x) / 2 - 60, vp.y * 0.08)
	frame.clip_contents = true
	add_child(frame)
	var bg := HabitatBackground.new()
	bg.habitat = habitat_id
	bg.ground_y = 0.82
	frame.add_child(bg)
	if not creature_data.is_empty():
		_creature = CreatureBuilder.build(creature_data, true)
		_creature.auto_wander = false
		_creature.scale = Vector2.ONE * 0.75
		_creature.position = Vector2(frame.size.x * 0.5, frame.size.y * 0.82)
		_creature.gravity_scale = float(GameData.habitat(habitat_id).get("gravity", 1.0))
		frame.add_child(_creature)
		wear_pack_sticker(_creature, habitat_id)
		_bounce()
	# choices
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	col.position = Vector2(frame.position.x + frame.size.x + 30, vp.y * 0.22)
	add_child(col)
	var call := UiKit.round_button("🧑‍🧒", 140, UiKit.GO, 70)
	call.pressed.connect(_call_grown_up)
	col.add_child(call)
	var bye := UiKit.round_button("👋", 120, Color.WHITE, 58)
	bye.pressed.connect(_wave_bye)
	col.add_child(bye)
	_pit = PitPit.new()
	_pit.position = Vector2(24, vp.y - 170)
	add_child(_pit)
	var name := str(creature_data.get("name", "")) if not creature_data.is_empty() else "Pıtpıt"
	_pit.say("PIT_CURIOUS", 6.0, [name])


## Spec 5.4: "Bobo kaskla uzayda zıplıyor" — the creature already wears the
## world's free-trial part sticker (a space helmet, a flame, a lollipop…).
## The parent store's preview dresses its creature the same way.
static func wear_pack_sticker(creature: Creature, hid: String) -> void:
	var pack: Array = GameData.habitat(hid).get("stickers", [])
	if pack.is_empty() or creature.face == null:
		return
	var id: String = pack[0]
	var col: Color = CardExporter.CARD_STRIPES.get(hid, Color("#FFD23F")).lightened(0.2)
	var spr := Sprite2D.new()
	spr.texture = Stickers.preview(id, Color("#BFE7FF") if id == "helmet" else col, 160)
	spr.name = "PackSticker"
	if id == "helmet":
		# a see-through bubble over the whole head
		spr.modulate = Color(1, 1, 1, 0.55)
		spr.position = Vector2(0, -10)
		spr.scale = Vector2.ONE * 1.5
	else:
		spr.position = Vector2(0, -95)
		spr.scale = Vector2.ONE * 0.8
	creature.face.add_child(spr)


func _bounce() -> void:
	while is_instance_valid(_creature) and is_inside_tree():
		_creature.jump(0.9)
		_creature.be_happy()
		await UiKit.wait(self, 2.6)


func _call_grown_up() -> void:
	var gate := ParentGate.new()
	gate.passed.connect(func():
		var store := ParentStore.new(habitat_id)
		store.creature_data = creature_data   # its preview shows the same creature
		store.bought.connect(func(id):
			unlocked.emit(id)
			queue_free())
		get_parent().add_child(store))
	add_child(gate)


func _wave_bye() -> void:
	if _creature:
		_creature.say("hello")
		_creature.be_happy()
	await UiKit.wait(self, 0.6)
	queue_free()


## Back button: same goodbye as the close button.
func back_close() -> void:
	_wave_bye()
