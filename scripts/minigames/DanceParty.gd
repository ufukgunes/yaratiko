extends Control
## Dans Partisi (spec 3.3): a simple beat plays; when the child taps on the
## beat the creature does a dance move. Generous timing window, no misses
## counted, off-beat taps still get a little wiggle. Fill the notes → ⭐.

const HOME_SCENE := "res://scenes/Home.tscn"
const BPM := 96.0
const GOAL := 12
## Taps this close to a beat (seconds) count. Generous for 4–6 year olds.
const WINDOW := 0.2
const RATE := 22050

var creature: Creature
var good := 0
var _beat_len := 60.0 / BPM
var _song_t := 0.0
var _beat_i := -1
var _playing := false
var _move_i := 0
var _home_pos := Vector2.ZERO
var _drum: Button
var _notes: Array[Label] = []
var _lights: Array = []
var _light_t := 0.0
var _kick: AudioStreamPlayer
var _hat: AudioStreamPlayer
var _pit: PitPit
var _dance_tw: Tween


func _ready() -> void:
	theme = UiKit.theme()
	Music.stop()  # the dance has its own beat
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := get_viewport_rect().size
	var floor_y := vp.y * 0.68

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.75 / creature.growth_scale()
	_home_pos = Vector2(vp.x * 0.5, floor_y)
	creature.position = _home_pos
	add_child(creature)

	_drum = UiKit.round_button("🥁", 170, UiKit.ACCENT, 90)
	_drum.position = Vector2(vp.x * 0.5 - 85, vp.y - 200)
	_drum.pivot_offset = Vector2(85, 85)
	_drum.button_down.connect(_on_tap)
	add_child(_drum)

	var note_panel := PanelContainer.new()
	note_panel.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 30, 4))
	add_child(note_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	note_panel.add_child(row)
	for i in GOAL:
		var n := Label.new()
		n.text = "🎵"
		n.add_theme_font_size_override("font_size", 40)
		n.modulate = Color(1, 1, 1, 0.18)
		row.add_child(n)
		_notes.append(n)
	note_panel.reset_size()
	note_panel.position = Vector2((vp.x - note_panel.size.x) / 2, 20)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 150)
	_pit.bubble_side = "left"
	add_child(_pit)

	_kick = AudioStreamPlayer.new()
	_kick.stream = _wav(_kick_buf())
	add_child(_kick)
	_hat = AudioStreamPlayer.new()
	_hat.stream = _wav(_hat_buf())
	_hat.volume_db = -8.0
	add_child(_hat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 7:
		_lights.append([rng.randf() * TAU, rng.randf_range(0.4, 0.9), [Color("#F28DB2"), Color("#FFD23F"), Color("#7BD389"), Color("#4D9DE0"), Color("#B388FF")][i % 5]])

	_pit.say("PIT_DANCE", 3.5)
	await UiKit.wait(self, 1.2)
	_playing = true


func _process(delta: float) -> void:
	_light_t += delta
	queue_redraw()
	if not _playing:
		return
	_song_t += delta
	var bi := int(_song_t / _beat_len)
	if bi != _beat_i:
		_beat_i = bi
		_on_beat(bi)
	# drum breathes with the beat so the child can see the rhythm
	var phase := fmod(_song_t, _beat_len) / _beat_len
	_drum.scale = Vector2.ONE * (1.0 + 0.16 * pow(1.0 - phase, 3.0))


func _on_beat(i: int) -> void:
	if not Settings.sound:
		return
	if i % 2 == 0:
		_kick.play()
	_hat.play()


func _draw() -> void:
	var vp := size
	draw_rect(Rect2(Vector2.ZERO, vp), Color("#2B1F4A"))
	# spinning party lights
	var pulse := 0.0
	if _playing:
		pulse = pow(1.0 - fmod(_song_t, _beat_len) / _beat_len, 2.0)
	for l in _lights:
		var a := float(l[0]) + _light_t * float(l[1])
		var col: Color = l[2]
		col.a = 0.12 + 0.12 * pulse
		var top := Vector2(vp.x * 0.5, -20)
		var tip := top + Vector2(sin(a) * vp.x * 0.6, vp.y * 0.95)
		draw_colored_polygon(PackedVector2Array([top, tip + Vector2(-90, 0), tip + Vector2(90, 0)]), col)
	# disco ball
	SoftShapes.disc(self, Vector2(vp.x * 0.5, 140), 40, Color("#C9C3D9"))
	for k in 6:
		var aa := _light_t * 1.5 + k
		SoftShapes.disc(self, Vector2(vp.x * 0.5 + cos(aa) * 22, 140 + sin(aa * 1.3) * 19), 6, Color(1, 1, 1, 0.8))
	# dance floor tiles light up on the beat
	var fy := vp.y * 0.68 - 20
	var tiles := 10
	var tw := vp.x / tiles
	for k in tiles:
		var on := _playing and (k + _beat_i) % 3 == 0
		var c: Color = Color("#4A3A75") if not on else [Color("#F28DB2"), Color("#FFD23F"), Color("#7BD389")][k % 3]
		draw_rect(Rect2(k * tw + 3, fy, tw - 6, vp.y - fy), c)


func _on_tap() -> void:
	if not _playing:
		return
	var off := fmod(_song_t, _beat_len)
	var dist := minf(off, _beat_len - off)
	if dist <= WINDOW:
		_good_move()
	else:
		# still fun off-beat: a small wiggle, no penalty
		var t := create_tween()
		t.tween_property(creature, "rotation", 0.08, 0.08)
		t.tween_property(creature, "rotation", 0.0, 0.08)


func _good_move() -> void:
	if good < GOAL:
		_notes[good].modulate = Color.WHITE
		UiKit.pop(_notes[good], 1.0)
	good += 1
	if _dance_tw and _dance_tw.is_running():
		_dance_tw.kill()
	creature.rotation = 0.0
	creature.position = _home_pos
	var s0 := creature.scale
	if _move_i % 4 == 0:
		creature.jump(0.8)
	else:
		_dance_tw = create_tween()
	match _move_i % 4:
		0:
			pass
		1:  # sway left-right
			_dance_tw.tween_property(creature, "position:x", _home_pos.x - 90, 0.15)
			_dance_tw.tween_property(creature, "position:x", _home_pos.x, 0.15)
		2:  # spin
			_dance_tw.tween_property(creature, "rotation", TAU, 0.35).set_trans(Tween.TRANS_SINE)
			_dance_tw.tween_callback(func(): creature.rotation = 0.0)
		3:  # sway right + squash
			_dance_tw.tween_property(creature, "position:x", _home_pos.x + 90, 0.15)
			_dance_tw.parallel().tween_property(creature, "scale", Vector2(s0.x * 1.15, s0.y * 0.85), 0.15)
			_dance_tw.tween_property(creature, "position:x", _home_pos.x, 0.15)
			_dance_tw.parallel().tween_property(creature, "scale", s0, 0.15)
	_move_i += 1
	if _move_i % 4 == 0:
		creature.say("happy")
	var sp := UiKit.sparkles(14)
	sp.position = _home_pos + Vector2(0, -120)
	add_child(sp)
	sp.emitting = true
	if good == GOAL:
		_win()


func _win() -> void:
	CreatureBrain.learn(creature.data, "dance")
	CreatureBrain.learn(creature.data, "music")
	CreatureBrain.add(creature.data, "joy", 0.5)
	Journal.log_game("dance")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
	await UiKit.wait(self, 0.5)
	_playing = false
	_drum.scale = Vector2.ONE
	_drum.visible = false
	_pit.say("PIT_WOW", 3.0, [], false)   # (after the word)
	Speech.say_key("dance")
	creature.be_happy()
	if grew > 0:
		creature.grow_to(grew)
	var vp := get_viewport_rect().size
	var star := Label.new()
	star.text = "⭐"
	star.add_theme_font_size_override("font_size", 150)
	Art.word_label(star, "star")
	star.position = Vector2(vp.x * 0.18, 140)
	add_child(star)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		row.queue_free()
		star.queue_free()
		good = 0
		for n in _notes:
			n.modulate = Color(1, 1, 1, 0.18)
		_drum.visible = true
		_song_t = 0.0
		_beat_i = -1
		_playing = true)
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2(vp.x * 0.68, vp.y - row.size.y - 60)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


# --- tiny drum synth -----------------------------------------------------------------------------

func _kick_buf() -> PackedFloat32Array:
	var n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += TAU * lerpf(150.0, 45.0, sqrt(t)) / RATE
		out[i] = sin(ph) * pow(1.0 - t, 2.0) * 0.9
	return out


func _hat_buf() -> PackedFloat32Array:
	var n := int(0.05 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / n
		var r := randf_range(-1.0, 1.0)
		out[i] = (r - prev) * 0.35 * pow(1.0 - t, 3.0)  # crude high-pass
		prev = r
	return out


func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
