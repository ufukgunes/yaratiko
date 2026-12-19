extends Control
## Yuva — the home screen (spec 3.6, 7). All creatures live here together.
## Care happens right here (feed, wash, sleep, pet) — no separate room yet.

const STUDIO_SCENE := "res://scenes/DrawStudio.tscn"
const BALLOON_SCENE := "res://scenes/minigames/Balloons.tscn"
const HIDE_SCENE := "res://scenes/minigames/HideSeek.tscn"
const SHADOW_SCENE := "res://scenes/minigames/ShadowMatch.tscn"
const DANCE_SCENE := "res://scenes/minigames/DanceParty.tscn"
## Mini-game picker: icon -> scene (spec 3.3, the four free meadow games).
const GAMES := [["🎈", BALLOON_SCENE], ["🙈", HIDE_SCENE], ["🧩", SHADOW_SCENE], ["💃", DANCE_SCENE]]
const MAP_SCENE := "res://scenes/WorldMap.tscn"
const STORY_SCENE := "res://scenes/Story.tscn"
const MAX_ANIMATED := 8
## Back after a long time: how long everyone naps before waking by themselves (_welcome_back).
const NAP_SECONDS := 3.0
const PET_XP_COOLDOWN := 4.0
const SCRUB_TO_CLEAN := 2200.0
## Foods that fit in one row of the food tray.
const FOOD_ROW := 11
## Pıtpıt's corner; while the food tray is open, Pıtpıt steps down under it.
const PIT_AT := Vector2(24, 24)
## Room between the word on screen and Pıtpıt's bubble (_keep_word_clear).
const WORD_GAP := 12.0
## Saving (spec 9.3) a little at a time: every SAVE_STEP seconds the next
## creature is looked at, and its file written if anything but its needs
## changed (a word learned in the bath, joy from a pat...) or a need moved a
## NEED_STEP. Leaving for another screen writes only those; the others'
## needs go to SaveManager.carry_needs. Writing every file at once stalled
## the game: ~1 s for 30 creatures on a desktop, as each file holds its
## drawing. Going to the background or closing writes them all.
const SAVE_STEP := 0.1
const NEED_STEP := 0.05
## At most this many creatures are out in the nest at once: the ones cared
## for last (a creature's "played", stamped when the child feeds, washes,
## pats, plays a game with or picks it, when it is born and when it comes
## out). The rest rest in the tent (⛺), where a tap brings one out and the
## one cared for longest ago goes in. A crowd made the nest slow and a pile
## nobody could tap (100 creatures: 3 s to open, 200 MB of pictures on a
## desktop); spec 3.6 "sınırsız" holds, none is ever deleted for want of room.
const MAX_OUT := 12

var creatures: Array[Creature] = []
var world: Node2D
var _bg: HabitatBackground
var _pit: PitPit
var _new_btn: Button
var _sleep_btn: Button
var _food_btn: Button
var _food_wiggle: Tween   # the 🍎 button wiggling for a hungry creature
var _food_panel: PanelContainer
var _food_tray: GridContainer
var _soap_panel: PanelContainer
var _soap: SoapItem
var _games_panel: PanelContainer
var _decor_panel: PanelContainer
var _decor_layer: Control
var _decor_items := {}   # decor id -> DecorItem
var _star_label: Label
var _games_btn: Button
## Seconds until a creature next repeats a word it learned (spec 3.5).
var _chatter_t := 12.0
## Seconds until two creatures next meet and play together (spec 3.6).
var _social_t := 20.0
var _socializing := false
var _word_label: Label
var _night: ColorRect
var _ground := 0.0
var _night_on := false
var _night_started := 0.0
var _bed_blocker: Control  # the sleep screen while time is up (Journal)
var _napping := false     # back after a long time: asleep till tapped or woken (_welcome_back)
var _tick := 0.0
var _save_tick := 0.0
var _save_next := 0
var _marks := {}          # creature id -> _mark() of what its file holds
var _resting: Array[Dictionary] = []   # in the tent, cared for last first (MAX_OUT)
var _tent_btn: Button
var _tent_badge: Label
var _social_pair: Array = []   # the two meeting just now (_social)
var _telling_tent := false     # Pıtpıt waits to say where one went (_tell_tent)
var _hint_cooldown := {}
var _pet_cooldown := {}
var _scrub := {}          # creature id -> scrubbed px this wash
var _scrub_words := {}    # creature id -> part kinds named this wash
var _focus: Creature      # last creature the child interacted with
var _sweet_streak := {}   # creature id -> sweets in a row (this visit)
var habitat := "meadow"
var family_mode := false     # 🥚: the child is picking two parents
var family_pick: Array[Creature] = []
var egg: FamilyEgg
var _egg_parents: Array[Creature] = []
var _family_token := 0
var door: HabitatDoor        # a locked world's door (spec 5.3), if any is locked
var _door_t := 25.0


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	habitat = GameData.current_habitat()
	Music.play_habitat(habitat)
	_bg = HabitatBackground.new()
	_bg.habitat = habitat
	_bg.ground_y = 0.8
	add_child(_bg)
	_decor_layer = Control.new()
	_decor_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_decor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_decor_layer)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_night = ColorRect.new()
	_night.color = Color(0.08, 0.1, 0.3, 0.0)
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)
	var vp := get_viewport_rect().size
	_ground = vp.y * 0.78

	_build_bottom_bar(vp)
	_build_tent(vp)   # (before the trays, which open over it)
	_build_food_tray(vp)
	_build_soap(vp)
	_build_decor(vp)
	_build_parent_button(vp)
	_word_label = Label.new()
	_word_label.add_theme_font_size_override("font_size", 64)
	_word_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 36, 4))
	_word_label.visible = false
	add_child(_word_label)

	_pit = PitPit.new()
	_pit.position = PIT_AT
	add_child(_pit)

	var new_id: String = get_tree().get_meta("new_creature", "")
	get_tree().set_meta("new_creature", "")
	var t0 := Time.get_ticks_usec()
	# a newcomer is welcomed with one more out: the one it sends to the tent
	# walks in afterwards, in sight (_welcome_new)
	_load_creatures(vp, 1 if new_id != "" and not Journal.is_bedtime() else 0)
	Perf.mark("nest_creatures", Time.get_ticks_usec() - t0)
	_update_tent()
	_build_door(vp)
	if creatures.is_empty():
		_pit.say("PIT_EMPTY_HOME", 6.0)
		UiKit.pulse(_new_btn)
	Journal.bedtime.connect(_bedtime)
	Journal.woke_up.connect(_wake_up)
	Journal.came_back_long.connect(_on_came_back_long)
	var glad := Journal.take_welcome()   # (taken whichever way the nest opens: once)
	if Journal.is_bedtime():
		_bedtime.call_deferred()
	elif new_id != "":
		_welcome_new(new_id)
	elif _card_owed() != null:
		# grown up in a game or a story: its ID card waits for it here
		_pit.say("PIT_GREW", 3.0)
		_show_id_card.call_deferred(_card_owed(), 1.2)
	elif get_tree().get_meta("arrived_habitat", "") in ["space", "ocean", "dino", "ice", "candy", "lava"]:
		_pit.say("PIT_WELCOME_" + str(get_tree().get_meta("arrived_habitat")).to_upper(), 4.0)
		get_tree().set_meta("arrived_habitat", "")
		for c in creatures:
			c.jump(1.0)
	elif glad and not creatures.is_empty():
		_welcome_back()
	elif not creatures.is_empty():
		_pit.say("PIT_TAP_CREATURE", 3.5)
		if not Settings.tent_told and not _resting.is_empty():
			# one went in unseen (it came at bedtime, or the child left the
			# nest before Pıtpıt could say it): told now, the one cared for last
			_tell_tent(str(_resting[0].get("name", "")))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_all()


func _exit_tree() -> void:
	# off to another screen (see SAVE_STEP)
	for c in creatures:
		if not is_instance_valid(c):
			continue
		var was: Array = _marks.get(c.data["id"], [])
		if was.is_empty() or _mark(c.data)[0] != was[0]:
			SaveManager.save_creature(c.data)
		elif c.data.get("needs") is Dictionary:
			SaveManager.carry_needs(c.data["id"], c.data["needs"])


func _save_all() -> void:
	for c in creatures:
		if is_instance_valid(c):
			_save(c)


func _save(c: Creature) -> void:
	SaveManager.save_creature(c.data)
	_marks[c.data["id"]] = _mark(c.data)


## The next creature in turn, written if it changed (see SAVE_STEP).
func _save_one() -> void:
	if creatures.is_empty():
		return
	_save_next = (_save_next + 1) % creatures.size()
	var c := creatures[_save_next]
	if is_instance_valid(c) and _mark(c.data) != _marks.get(c.data["id"], []):
		_save(c)


## What a creature is like, as far as its file goes: a hash of all but its
## needs, and its needs in steps of NEED_STEP.
static func _mark(d: Dictionary) -> Array:
	var rest := d.duplicate()   # (shallow: the drawing itself is not copied)
	rest.erase("needs")
	var steps := {}
	var needs: Variant = d.get("needs")
	if needs is Dictionary:
		for k in needs:
			steps[k] = floori(float(needs[k]) / NEED_STEP)
	return [rest.hash(), steps]


# --- building -------------------------------------------------------------------------

func _build_bottom_bar(vp: Vector2) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bar)
	_new_btn = UiKit.round_button("✏️", 116, UiKit.ACCENT, 54)
	_new_btn.pressed.connect(func():
		GameData.draft = {}
		get_tree().change_scene_to_file(STUDIO_SCENE))
	bar.add_child(_new_btn)
	var food := UiKit.round_button("🍎", 96, Color.WHITE, 46)
	food.pressed.connect(func(): _show_tray(_food_panel))
	bar.add_child(food)
	_food_btn = food
	var soap := UiKit.round_button("🧼", 96, Color.WHITE, 46)
	soap.pressed.connect(func():
		_show_tray(_soap_panel)
		if _soap_panel.visible:
			_pit.say("PIT_WASH", 3.0))
	bar.add_child(soap)
	_sleep_btn = UiKit.round_button("🌙", 96, Color.WHITE, 46)
	_sleep_btn.pressed.connect(_toggle_night)
	bar.add_child(_sleep_btn)
	var decor := UiKit.round_button("🧸", 96, Color.WHITE, 46)
	decor.pressed.connect(func():
		_show_tray(_decor_panel)
		if _decor_panel.visible:
			_pit.say("PIT_DECOR", 3.0))
	bar.add_child(decor)
	var fam := UiKit.round_button("🥚", 96, Color.WHITE, 46)
	fam.pressed.connect(start_family)
	bar.add_child(fam)
	var game := UiKit.round_button("🎲", 96, Color.WHITE, 46)
	_games_btn = game
	game.pressed.connect(func(): _games_panel.visible = not _games_panel.visible)
	bar.add_child(game)
	var book := UiKit.round_button("📖", 96, Color.WHITE, 46)
	book.pressed.connect(func(): add_child(WordBook.new(creatures)))
	bar.add_child(book)
	var worlds := UiKit.round_button("🌍", 96, Color.WHITE, 46)
	worlds.pressed.connect(func():
		if is_instance_valid(_focus):
			get_tree().set_meta("play_creature", _focus.data["id"])
		get_tree().change_scene_to_file(MAP_SCENE))
	bar.add_child(worlds)
	bar.reset_size()
	bar.position = Vector2((vp.x - bar.size.x) / 2.0, vp.y - bar.size.y - 14)
	_games_panel = PanelContainer.new()
	var games := HBoxContainer.new()
	games.add_theme_constant_override("separation", 16)
	_games_panel.add_child(games)
	var games_list: Array = GAMES.duplicate()
	var hab := GameData.habitat(habitat)
	if hab.get("game", "") != "":
		games_list.append([hab.get("game_icon", "⭐"), hab["game"]])
	games_list.append(["📚", STORY_SCENE])
	for g in games_list:
		var b := UiKit.round_button(g[0], 110, Color("#FFF6E3"), 56)
		b.pressed.connect(_start_game.bind(g[1]))
		games.add_child(b)
	add_child(_games_panel)
	_games_panel.reset_size()
	_games_panel.position = Vector2((vp.x - _games_panel.size.x) / 2.0, bar.position.y - _games_panel.size.y - 16)
	_games_panel.visible = false


func _show_tray(panel: PanelContainer) -> void:
	var show := panel != null and not panel.visible
	_food_panel.visible = false
	_soap_panel.visible = false
	_decor_panel.visible = false
	if panel:
		panel.visible = show


# --- nest decorations + stars (spec 3.6) -----------------------------------------------------

func _build_decor(vp: Vector2) -> void:
	_star_label = Label.new()
	_star_label.add_theme_font_size_override("font_size", 40)
	_star_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 30, 4))
	_star_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_star_label)
	_update_stars(Nest.stars)
	Nest.stars_changed.connect(_update_stars)
	_decor_panel = PanelContainer.new()
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_decor_panel.add_child(grid)
	for d in Nest.DECOR:
		var id: String = d[0]
		var b := UiKit.round_button(d[1], 100, Color("#FFF6E3"), 52)
		b.set_meta("decor", id)
		var lock := Label.new()
		lock.add_theme_font_size_override("font_size", 20)
		lock.add_theme_stylebox_override("normal", UiKit.box(UiKit.ACCENT, 12, 2))
		lock.position = Vector2(52, 66)
		lock.name = "Lock"
		b.add_child(lock)
		b.pressed.connect(_on_decor_pressed.bind(id, b))
		grid.add_child(b)
	add_child(_decor_panel)
	_refresh_decor_buttons()
	_decor_panel.reset_size()
	_decor_panel.position = Vector2(vp.x - _decor_panel.size.x - 20, 90)
	_decor_panel.visible = false
	var placed := Nest.placed_in(habitat)
	for id in placed:
		var p: Array = placed[id]
		_spawn_decor(id, Vector2(float(p[0]) * vp.x, float(p[1]) * vp.y), false)


func _update_stars(n: int) -> void:
	_star_label.text = " ⭐ %d " % n
	_star_label.reset_size()
	_star_label.position = Vector2((get_viewport_rect().size.x - _star_label.size.x) / 2.0, 16)
	UiKit.pop(_star_label, 1.0)


func _refresh_decor_buttons() -> void:
	for b in _decor_panel.get_child(0).get_children():
		var id: String = b.get_meta("decor")
		var lock: Label = b.get_node("Lock")
		lock.visible = not Nest.is_unlocked(id)
		lock.text = "⭐%d" % Nest.cost(id)
		b.modulate = Color.WHITE if Nest.is_unlocked(id) or Nest.stars >= Nest.cost(id) else Color(1, 1, 1, 0.55)


func _on_decor_pressed(id: String, b: Button) -> void:
	if _decor_items.has(id):
		_decor_items[id].wiggle()
		return
	if not Nest.is_unlocked(id):
		if not Nest.unlock(id):
			_pit.say("PIT_NEED_STARS_ONE" if Nest.cost(id) == 1 else "PIT_NEED_STARS", 3.5, [Nest.cost(id)])
			UiKit.pulse(_games_btn).set_loops(3)
			return
		var sp := UiKit.sparkles(24)
		sp.position = b.global_position + b.size / 2
		add_child(sp)
		sp.emitting = true
		_refresh_decor_buttons()
	var vp := get_viewport_rect().size
	var spot := Vector2(randf_range(0.15, 0.85) * vp.x, _ground - randf_range(0.0, 40.0))
	_spawn_decor(id, spot, true)
	for c in creatures:
		if c.state != Creature.State.SLEEP and randf() < 0.5:
			c.jump(0.6)


func _spawn_decor(id: String, foot: Vector2, pop_in: bool) -> void:
	var item := DecorItem.new(id)
	_decor_layer.add_child(item)
	item.set_foot(foot)
	item.released.connect(_on_decor_released)
	_decor_items[id] = item
	if pop_in:
		item.scale = Vector2.ONE * 0.2
		var t := item.create_tween()
		t.tween_property(item, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
		_save_decor(item)


func _on_decor_released(item: DecorItem, gp: Vector2) -> void:
	var vp := get_viewport_rect().size
	var over_panel := _decor_panel.visible and _decor_panel.get_global_rect().has_point(gp)
	if over_panel or gp.y > vp.y - 120:
		# put it away (it stays unlocked)
		Nest.remove(habitat, item.decor_id)
		_decor_items.erase(item.decor_id)
		var t := item.create_tween()
		t.tween_property(item, "scale", Vector2.ZERO, 0.2)
		t.tween_callback(item.queue_free)
		return
	var f := item.foot()
	item.set_foot(Vector2(clampf(f.x, 60, vp.x - 60), clampf(f.y, vp.y * 0.45, _ground + 40)))
	_save_decor(item)


func _save_decor(item: DecorItem) -> void:
	var vp := get_viewport_rect().size
	var f := item.foot()
	Nest.place(habitat, item.decor_id, Vector2(f.x / vp.x, f.y / vp.y))


func _build_food_tray(vp: Vector2) -> void:
	# one row; two once there are more foods than fit across the screen
	var foods := GameData.foods_for(habitat)
	_food_tray = GridContainer.new()
	_food_tray.columns = foods.size() if foods.size() <= FOOD_ROW else ceili(foods.size() / 2.0)
	_food_tray.add_theme_constant_override("h_separation", 6)
	_food_tray.add_theme_constant_override("v_separation", 2)
	_food_panel = PanelContainer.new()
	_food_panel.add_child(_food_tray)
	add_child(_food_panel)
	for id in foods:
		var f := FoodItem.new(id)
		f.dropped.connect(_on_food_dropped)
		_food_tray.add_child(f)
	_food_panel.reset_size()
	_food_panel.position = Vector2(vp.x - _food_panel.size.x - 20, 20)
	_food_panel.visible = false
	_food_panel.visibility_changed.connect(_on_food_tray_toggled)


## The tray spans the top of the screen: the star count and Pıtpıt, bubble
## and all, get out of its way while it is open.
func _on_food_tray_toggled() -> void:
	if is_instance_valid(_star_label):
		_star_label.visible = not _food_panel.visible
	if is_instance_valid(_pit) and _pit.is_inside_tree():
		var y := _food_panel.get_rect().end.y + 36.0 if _food_panel.visible else PIT_AT.y
		_pit.create_tween().tween_property(_pit, "position:y", y, 0.3).set_trans(Tween.TRANS_BACK)


func _build_soap(vp: Vector2) -> void:
	_soap_panel = PanelContainer.new()
	add_child(_soap_panel)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(110, 110)
	_soap_panel.add_child(holder)
	_soap = SoapItem.new()
	holder.add_child(_soap)
	_soap.scrubbing.connect(_on_scrub)
	_soap.released.connect(func(): _scrub.clear())
	_soap_panel.reset_size()
	_soap_panel.position = Vector2(vp.x - _soap_panel.size.x - 20, 20)
	_soap_panel.visible = false


## Hold for 2 s to open the parent gate (spec 8.1).
func _build_parent_button(vp: Vector2) -> void:
	if SaveManager.profiles.size() > 1:
		# whose nest this is; tap to hand the tablet to a sibling
		var who := UiKit.round_button(SaveManager.profile_icon(), 84, Color.WHITE, 48)
		who.position = Vector2(vp.x - 104, 16)
		who.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Profiles.tscn"))
		add_child(who)
	var lock := UiKit.round_button("🔒", 64, Color(1, 1, 1, 0.7), 28)
	lock.position = Vector2(vp.x - 84, vp.y - 84)
	add_child(lock)
	var holding := [false]
	lock.button_down.connect(func():
		holding[0] = true
		var t := lock.create_tween()
		t.tween_property(lock, "rotation", 0.25, 1.0)
		t.tween_property(lock, "rotation", -0.25, 1.0)
		await UiKit.wait(self, 2.0)
		lock.rotation = 0.0
		if holding[0]:
			holding[0] = false
			open_parent_gate())
	lock.button_up.connect(func():
		holding[0] = false
		lock.rotation = 0.0)


func open_parent_gate() -> void:
	var gate := ParentGate.new()
	gate.passed.connect(open_parent_zone)
	add_child(gate)


func open_parent_zone() -> void:
	# every creature, the ones in the tent too (it reads only their .data)
	var all: Array = []   # (not a copy of `creatures`: that one takes only Creatures)
	all.append_array(creatures)
	for d in _resting:
		all.append(Resting.new(d))
	var zone := ParentZone.new(all)
	zone.creature_deleted.connect(_delete_creature)
	add_child(zone)


## A creature in the tent, as the parent zone lists it.
class Resting:
	extends RefCounted
	var data: Dictionary

	func _init(d: Dictionary) -> void:
		data = d


func _delete_creature(id: String) -> void:
	var c := _find(id)
	if c:
		creatures.erase(c)
		c.queue_free()
	for d in _resting.filter(func(r): return r.get("id") == id):
		_resting.erase(d)
	_update_tent()
	SaveManager.delete_creature(id)
	_fill_nest.call_deferred()


## Room again (a grown-up deleted one in the corner): the ones cared for
## last come out of the tent, quietly. Deferred: a whole reset does not
## bring them out one by one only to delete them.
func _fill_nest() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	while creatures.size() < MAX_OUT and not _resting.is_empty():
		var d: Dictionary = _resting.pop_front()
		var c := _add_creature(d, Vector2(randf_range(160, vp.x - 160), _ground + randf_range(-18, 18)))
		c.auto_wander = not _night_on and creatures.size() <= MAX_ANIMATED
		if _night_on:
			c.sleep()
	_update_tent()


func _load_creatures(vp: Vector2, extra: int = 0) -> void:
	var all := SaveManager.list_creatures()
	# out: the ones cared for last (while none was yet, the newest)
	var order := range(all.size())
	order.sort_custom(func(i: int, j: int) -> bool:
		var a := int(all[i].get("played", 0))
		var b := int(all[j].get("played", 0))
		return a > b if a != b else i > j)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_resting.clear()
	for i in order:
		if creatures.size() >= MAX_OUT + extra:
			_resting.append(all[i])
			continue
		var c := _add_creature(all[i], Vector2(rng.randf_range(160, vp.x - 160), _ground + rng.randf_range(-18, 18)))
		if creatures.size() > MAX_ANIMATED:
			c.auto_wander = false  # simple LOD for low-end devices (spec 6.6)


func _add_creature(d: Dictionary, pos: Vector2) -> Creature:
	var vp := get_viewport_rect().size
	_marks[d["id"]] = _mark(d)   # (as read)
	var c := CreatureBuilder.build(d, true)
	c.scale = Vector2.ONE * 0.72
	c.wander_bounds = Vector2(90, vp.x - 90)
	c.position = pos
	c.gravity_scale = float(GameData.habitat(habitat).get("gravity", 1.0))
	c.slippery = habitat == "ice"
	world.add_child(c)
	creatures.append(c)
	return c


func _find(id: String) -> Creature:
	for c in creatures:
		if c.data.get("id", "") == id:
			return c
	return null


## The child cares for `c` (feeds, washes, pats or picks it): it is the one
## a game is played with, and it stays out (MAX_OUT).
func _attend(c: Creature) -> void:
	_focus = c
	c.data["played"] = int(Time.get_unix_time_from_system())


# --- the tent (MAX_OUT) ----------------------------------------------------------------------

func _build_tent(vp: Vector2) -> void:
	_tent_btn = UiKit.round_button("⛺", 84, Color.WHITE, 44)
	# left of the child's animal, if there is one (_build_parent_button)
	_tent_btn.position = Vector2(vp.x - (204 if SaveManager.profiles.size() > 1 else 104), 16)
	_tent_btn.pressed.connect(open_tent)
	add_child(_tent_btn)
	_tent_badge = Label.new()
	_tent_badge.add_theme_font_size_override("font_size", 22)
	_tent_badge.add_theme_color_override("font_color", Color.WHITE)
	var pill := UiKit.box(UiKit.ACCENT, 16, 3, Color.WHITE, false)
	pill.content_margin_left = 9.0
	pill.content_margin_right = 9.0
	pill.content_margin_top = 0.0
	pill.content_margin_bottom = 0.0
	_tent_badge.add_theme_stylebox_override("normal", pill)
	_tent_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tent_badge.custom_minimum_size.x = 36   # (round for one digit)
	# on the button's top-right corner, a wider number growing inward (the
	# button sits by the screen's edge)
	_tent_badge.anchor_left = 1.0
	_tent_badge.anchor_right = 1.0
	_tent_badge.offset_left = 12.0
	_tent_badge.offset_right = 12.0
	_tent_badge.offset_top = -10.0
	_tent_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tent_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tent_btn.add_child(_tent_badge)
	_tent_btn.visible = false


## The tent shows only while someone rests in it; its badge counts them.
func _update_tent() -> void:
	_tent_btn.visible = not _resting.is_empty()
	_tent_badge.text = str(_resting.size())


func open_tent() -> void:
	if _resting.is_empty() or get_children().any(func(n): return n is TentPanel):
		return
	_show_tray(null)
	_games_panel.visible = false
	_cancel_family()
	if not Settings.tent_told:   # (found on its own: nothing to tell)
		Settings.tent_told = true
		Settings.save()
	var tent := TentPanel.new(_resting.duplicate())
	tent.picked.connect(bring_out)
	add_child(tent)


## A creature comes out of the tent, and the one cared for longest ago goes in.
func bring_out(d: Dictionary) -> void:
	if not d in _resting:
		return
	_resting.erase(d)
	var vp := get_viewport_rect().size
	var from := _tent_btn.position + _tent_btn.size / 2.0
	var c := _add_creature(d, from)
	_attend(c)   # (after _add_creature: the stamp is a change its file must get)
	creatures.erase(c)
	creatures.push_front(c)   # (the first ones wander: MAX_ANIMATED)
	c.auto_wander = false
	c.scale = Vector2.ONE * 0.12
	var to := Vector2(clampf(from.x - 140.0, 160.0, vp.x - 160.0), _ground)
	var t := c.create_tween().set_parallel()
	t.tween_property(c, "position", to, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(c, "scale", Vector2.ONE * 0.72, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _night_on:
		c.sleep()
	else:
		t.chain().tween_callback(func():
			if _night_on:   # (night fell while it flew out: it sleeps with the others)
				return
			c.say("hello")
			c.jump(0.8)
			c.be_happy()
			c.auto_wander = true)
	_make_room([c])
	_update_tent()


## Sends the creatures cared for longest ago to the tent while more than
## MAX_OUT are out: never one in `keep`, the child's last, or one busy with
## something (picked as a parent, hatching an egg, meeting another).
func _make_room(keep: Array = []) -> void:
	while creatures.size() > MAX_OUT:
		var pick: Creature = null
		for c in creatures:
			if c in keep or c == _focus or c in family_pick or c in _egg_parents or c in _social_pair:
				continue
			if pick == null or int(c.data.get("played", 0)) < int(pick.data.get("played", 0)):
				pick = c
		if pick == null:
			return
		_send_to_tent(pick)


func _send_to_tent(c: Creature) -> void:
	creatures.erase(c)
	_save(c)   # (in the tent it is read from its file)
	_resting.push_front(c.data)
	_update_tent()
	c.auto_wander = false
	var to := _tent_btn.position + _tent_btn.size / 2.0
	var t := c.create_tween().set_parallel()
	t.tween_property(c, "position", to, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(c, "scale", Vector2.ONE * 0.1, 0.6)
	t.chain().tween_callback(c.queue_free)
	UiKit.pulse(_tent_btn).set_loops(1)   # (once, as it arrives)
	if not Settings.tent_told:
		_tell_tent(str(c.data.get("name", "")))


## The first time one goes to rest in the tent, Pıtpıt says where it went
## and how to call it back: once Pıtpıt is free (a newcomer's "hungry"
## comes first), not at night (quiet: the next nest tells it), and not if
## the child found the tent first.
func _tell_tent(who: String) -> void:
	if _telling_tent:
		return
	_telling_tent = true
	for i in 40:
		if not _pit.bubble.visible:
			break
		await UiKit.wait(self, 0.25)
	_telling_tent = false
	if Settings.tent_told or _resting.is_empty() or _night_on or is_instance_valid(_bed_blocker):
		return
	Settings.tent_told = true
	Settings.save()
	_pit.say("PIT_TENT", 5.0, [who])
	UiKit.pulse(_tent_btn).set_loops(2)


func _welcome_new(id: String) -> void:
	var c := _find(id)
	if c == null:
		return
	_focus = c
	c.position.x = get_viewport_rect().size.x * 0.5
	c.auto_wander = false
	await UiKit.wait(self, 0.4)
	c.jump()
	c.be_happy()
	_pit.say("PIT_HUNGRY", 4.0)
	_food_panel.visible = true
	# a full nest: once it has been greeted, the one cared for longest ago
	# goes to rest in the tent, in sight (MAX_OUT)
	await UiKit.wait(self, 2.0)
	_make_room([c] if is_instance_valid(c) else [])
	await UiKit.wait(self, 6.0)
	if is_instance_valid(c):
		c.auto_wander = true


# --- living ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_keep_word_clear()
	_tick += delta
	_save_tick += delta
	if _save_tick >= SAVE_STEP:
		_save_tick = 0.0
		_save_one()
	if _tick < 1.0:
		return
	var dt := _tick
	_tick = 0.0
	var now := Time.get_ticks_msec() / 1000.0
	for c in creatures:
		var sleeping := c.state == Creature.State.SLEEP
		CreatureBrain.decay(c.data, dt, sleeping)
		var id: String = c.data["id"]
		if sleeping:
			# dreams (spec 3.2): a bubble with something it knows
			if now >= float(_hint_cooldown.get(id, 4.0)):
				_hint_cooldown[id] = now + randf_range(7.0, 13.0)
				c.show_hint(dream_icon(c.data), 2.6)
			continue
		if now < float(_hint_cooldown.get(id, 6.0)):
			continue
		_hint_cooldown[id] = now + randf_range(14.0, 24.0)
		match CreatureBrain.hint(c.data):
			"hunger":
				_hungry(c)
			"energy":
				c.show_hint("💤")
				c.yawn()
			"joy":
				c.show_hint("🎲")
			"":
				# content (spec 3.2): little hearts now and then, never a number
				if float(CreatureBrain.needs(c.data).get("joy", 0.0)) >= 0.6 and c.state == Creature.State.IDLE and randf() < 0.5:
					c.float_hearts()
	_chatter_t -= dt
	if _chatter_t <= 0.0:
		_chatter_t = randf_range(25.0, 40.0)
		_chatter()
	_door_t -= dt
	if _door_t <= 0.0:
		_door_t = randf_range(35.0, 55.0)
		peek_door()
	_social_t -= dt
	if _social_t <= 0.0:
		_social_t = randf_range(18.0, 30.0)
		_social()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(egg) and egg.hit_test(e.position):
			tap_egg()
			return
		var order := creatures.duplicate()
		order.sort_custom(func(a, b): return a.position.y > b.position.y)
		for c in order:
			var napped: bool = _napping and c.state == Creature.State.SLEEP
			if c.handle_tap(e.position):
				if napped:
					_wake_glad(c, false)   # (the tap woke it with a hello)
				if family_mode:
					pick_parent(c)
				else:
					_on_pet(c)
				return
		for c in creatures:
			c.look_at_global(e.position)
	elif e is InputEventMouseMotion:
		for c in creatures:
			c.look_at_global(e.position)


func _on_pet(c: Creature) -> void:
	_attend(c)
	var id: String = c.data["id"]
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_pet_cooldown.get(id, 0.0)):
		return
	_pet_cooldown[id] = now + PET_XP_COOLDOWN
	CreatureBrain.add(c.data, "joy", 0.08)
	give_xp(c, 1)


func give_xp(c: Creature, amount: int, save: bool = true) -> void:
	var grew := CreatureBrain.add_xp(c.data, amount)
	if grew > 0:
		c.grow_to(grew)
		# it shows off the move it has just learned (spec 3.4) and Pıtpıt names it
		_pit.say("PIT_GREW_FLY" if grew >= 2 else "PIT_GREW_FLIP", 3.0)
		var sp := UiKit.sparkles(60)
		sp.position = c.global_position + Vector2(0, -c.height * 0.5)
		add_child(sp)
		sp.emitting = true
		if grew == CreatureBrain.STAGE_XP.size() - 1:
			_show_id_card(c, 3.0)   # after its first flight
	if save:
		_save(c)


## A creature all grown up whose ID card the child has not seen yet (spec 3.4).
func _card_owed() -> Creature:
	for c in creatures:
		if CreatureBrain.stage(c.data) == CreatureBrain.STAGE_XP.size() - 1 and not c.data.get("card_seen", false):
			return c
	return null


func _show_id_card(c: Creature, delay: float) -> void:
	await UiKit.wait(self, delay)
	# (at night it waits for the morning: _toggle_night shows it then)
	if not is_instance_valid(c) or Journal.is_bedtime() or _night_on or c.data.get("card_seen", false) \
			or get_children().any(func(n): return n is IdCardReveal):
		return
	c.data["card_seen"] = true
	_save(c)
	add_child(IdCardReveal.new(c.data))
	# the card would cover half of Pıtpıt's bubble: he cheers, his line is heard
	_pit.bubble.visible = false
	_pit.set_pose("cheer", 3.0)
	Speech.say_key("PIT_ID_CARD")


# --- feeding -------------------------------------------------------------------------------

func _creature_at(pos: Vector2, reach: float = 160.0) -> Creature:
	for c in creatures:
		if c.hit_test(pos):
			return c
	var best := reach
	var found: Creature = null
	for c in creatures:
		var d := c.face.global_position.distance_to(pos)
		if d < best:
			best = d
			found = c
	return found


func _on_food_dropped(item: FoodItem, pos: Vector2) -> void:
	var target := _creature_at(pos)
	if target == null or target.state == Creature.State.SLEEP:
		item.fly_home()
		return
	feed(target, item)


func feed(c: Creature, item: FoodItem) -> void:
	_attend(c)
	var id := item.food_id
	var idx := item.get_index()
	var replacement := FoodItem.new(id)
	replacement.dropped.connect(_on_food_dropped)
	_food_tray.add_child(replacement)
	_food_tray.move_child(replacement, idx)
	item.reparent(self)
	item.eaten_at(c.face.global_position)
	c.auto_wander = false
	c.eat()
	var fav: bool = c.data.get("personality", {}).get("fav_food", "") == id
	var yuck := not fav and CreatureBrain.dislike(c.data) == id
	var first_meal := creatures.size() == 1 and not Settings.first_meal_done
	CreatureBrain.learn(c.data, id)
	CreatureBrain.add(c.data, "hunger", 0.3)
	give_xp(c, 2 if fav else 1)
	await UiKit.wait(self, 1.7)
	if not is_instance_valid(c):
		return
	_show_word(id, c)
	if yuck:
		c.yuck()
		_pit.say("PIT_YUCK", 3.0, [], false)   # (after the food's name)
	elif fav:
		c.jump(1.1)
		var sp := UiKit.sparkles(30, [Color("#F28DB2"), Color("#E63946")])
		sp.position = c.face.global_position
		add_child(sp)
		sp.emitting = true
	await UiKit.wait(self, 2.0)
	if is_instance_valid(c):
		c.auto_wander = true
		if not yuck and not first_meal:
			_food_kind_reaction(c, id)
	# onboarding step 5: after the very first meal, invite a second drawing
	if creatures.size() == 1 and not Settings.first_meal_done:
		Settings.first_meal_done = true
		Settings.save()
		_food_panel.visible = false
		_pit.say("PIT_DRAW_ANOTHER", 5.0)
		UiKit.pulse(_new_btn).set_loops(4)


## Spec 3.2, healthy food and sweets told apart, never with a scolding: fruit
## and vegetables make it strong (💪, the word "healthy"), a sweet makes it fizz
## (😋, "sweet"); after two sweets in a row Pıtpıt suggests some fruit too and
## a fruit on the shelf bounces. The lines wait for the food's name to be said.
func _food_kind_reaction(c: Creature, id: String) -> void:
	var cid := str(c.data.get("id", ""))
	match GameData.food_kind(id):
		"healthy":
			_sweet_streak.erase(cid)
			c.show_hint("💪", 2.0)
			c.jump(0.8)
			if CreatureBrain.learn(c.data, "healthy") or randf() < 0.3:
				_pit.say("PIT_HEALTHY", 3.0, [], false)
		"sweet":
			_sweet_streak[cid] = int(_sweet_streak.get(cid, 0)) + 1
			c.show_hint("😋", 2.0)
			c.jump(1.3)   # a sugar rush
			var first := CreatureBrain.learn(c.data, "sweet")
			if int(_sweet_streak[cid]) >= 2:
				_sweet_streak[cid] = 0
				_pit.say("PIT_SWEET_AGAIN", 4.0, [], false)
				_nudge_fruit()
			elif first or randf() < 0.3:
				_pit.say("PIT_SWEET", 3.0, [], false)
	_save(c)


## Spec 3.2 "Asla ceza yok: aç kalırsa sadece karnı gurulduyor ve yemeği
## işaret ediyor": no number, no scolding. Its tummy rumbles, it looks at the
## 🍎 button and the button wiggles (unless the shelf is open already).
func _hungry(c: Creature) -> void:
	c.show_hint("🍎")
	if _food_panel.visible or not is_instance_valid(_food_btn):
		c.rumble()
		return
	c.rumble(_food_btn.global_position + _food_btn.size / 2)
	if _food_wiggle and _food_wiggle.is_running():
		return   # another hungry one already pointed at it
	_food_btn.pivot_offset = _food_btn.size / 2
	_food_wiggle = _food_btn.create_tween()
	for a in [-0.18, 0.18, -0.12, 0.12, 0.0]:
		_food_wiggle.tween_property(_food_btn, "rotation", a, 0.09).set_trans(Tween.TRANS_SINE)


func _nudge_fruit() -> void:
	if not _food_panel.visible:
		return
	for f in _food_tray.get_children():
		if f is FoodItem and GameData.food_kind(f.food_id) == "healthy":
			f.pivot_offset = f.size / 2
			UiKit.pulse(f).set_loops(3)
			return


func _show_word(id: String, c: Creature) -> void:
	_word_label.text = " %s %s " % [GameData.word_icon(id), GameData.word(id)]
	_word_label.reset_size()
	var p := c.face.global_position + Vector2(-_word_label.size.x / 2, -230)
	var vp := get_viewport_rect().size
	_word_label.position = p.clamp(Vector2(10, 10), vp - _word_label.size - Vector2(10, 10))
	_word_label.visible = true
	_word_label.pivot_offset = _word_label.size / 2
	_word_label.scale = Vector2.ONE * 0.5
	var t := create_tween()
	t.tween_property(_word_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	t.tween_interval(2.0)
	t.tween_callback(func(): _word_label.visible = false)
	Speech.say_key(id, true, Speech.word_pitch(c.voice.pitch))
	c.say("babble")


## The word on screen keeps clear of Pıtpıt's bubble. Pıtpıt speaks once the
## word is said, and under an open food tray the bubble comes up just where
## the word stands (a long word: "🍎 Apple! Elma!"); the word moves beside the
## bubble if there is room, else below it. (Both are children of the nest.)
func _keep_word_clear() -> void:
	if not _word_label.visible or not _pit.bubble.visible:
		return
	var b := Rect2(_pit.position + _pit.bubble.position, _pit.bubble.size)
	var r := Rect2(_word_label.position, _word_label.size)
	if not r.intersects(b.grow(WORD_GAP)):
		return
	var vp := get_viewport_rect().size
	if b.end.x + WORD_GAP + r.size.x <= vp.x - 10.0:
		r.position.x = b.end.x + WORD_GAP
	else:
		r.position.y = b.end.y + WORD_GAP
	_word_label.position = r.position.clamp(Vector2(10, 10), vp - r.size - Vector2(10, 10))


## A random awake creature proudly repeats a word it knows, in its own voice:
## picture bubble + babble + the word (spec 3.5 "Elma! Apple! Mmm!").
func _chatter() -> void:
	var talkers := creatures.filter(func(c): return c.state != Creature.State.SLEEP and not c.data.get("words", []).is_empty())
	if talkers.is_empty() or _night_on:
		return
	var c: Creature = talkers[randi() % talkers.size()]
	var words: Array = c.data["words"]
	var w := str(words[randi() % words.size()])
	c.show_hint(GameData.word_icon(w), 2.0, w)
	c.say("babble")
	c.jump(0.5)
	Speech.say_key(w, false, Speech.word_pitch(c.voice.pitch))


# --- a locked world's door (spec 5.3: visible, curious, never pushy) -------------------

func _build_door(vp: Vector2) -> void:
	var locked := GameData.habitat_ids().filter(func(h): return not Store.owns_habitat(h) and GameData.habitat(h).get("status", "") != "coming")
	if locked.is_empty():
		return
	door = HabitatDoor.new(locked[randi() % locked.size()])
	door.position = Vector2(vp.x - door.size.x - 16, _ground - door.size.y + 22)
	door.tapped.connect(_on_door)
	add_child(door)
	move_child(door, world.get_index())  # creatures walk in front of it


## A curious creature walks to the door and peeks in.
func peek_door() -> void:
	if not is_instance_valid(door) or _night_on or _socializing or family_mode:
		return
	var free := creatures.filter(func(c): return c.visible and c.auto_wander and c.state in [Creature.State.IDLE, Creature.State.WALK])
	if free.is_empty():
		return
	var c: Creature = free[randi() % free.size()]
	c.auto_wander = false
	c.walk_to(door.peek_spot().x - 80.0)
	var waited := 0.0
	while waited < 6.0:
		await UiKit.wait(self, 0.2)
		waited += 0.2
		if not is_instance_valid(c) or not is_instance_valid(door):
			return
		if c.state != Creature.State.WALK:
			break
	c.look_at_global(door.global_position + door.size * Vector2(0.5, 0.5))
	c.show_hint(door.icon + "❓", 2.6)
	c.say("hello")
	c.jump(0.35)
	await UiKit.wait(self, 2.8)
	if is_instance_valid(c):
		c.auto_wander = true


func _on_door(hid: String) -> void:
	var d: Dictionary = {}
	if is_instance_valid(_focus):
		d = _focus.data
	elif not creatures.is_empty():
		d = creatures[0].data
	var card := ShowParentCard.new(hid, d)
	card.unlocked.connect(func(_id):
		if is_instance_valid(door):
			var sp := UiKit.sparkles(60)
			sp.position = door.global_position + door.size * 0.5
			add_child(sp)
			sp.emitting = true
			door.queue_free()
			door = null
		_pit.say("PIT_WOW", 3.0))
	add_child(card)


func dream_icon(d: Dictionary) -> String:
	var known: Array = d.get("words", []).filter(func(w): return GameData.WORD_ICONS.has(w))
	if known.is_empty():
		# nothing learned yet: it dreams of its favourite food (an empty 💭
		# in the bubble looked like nothing at all)
		var p: Variant = d.get("personality")
		var fav := str(p.get("fav_food", "")) if p is Dictionary else ""
		return "💭" + GameData.word_icon(fav) if GameData.WORD_ICONS.has(fav) else "💭"
	return "💭" + GameData.word_icon(known[randi() % known.size()])


## Two awake creatures walk up to each other and hug, dance or giggle.
func _social() -> void:
	if _socializing or _night_on:
		return
	var free := creatures.filter(func(c): return c.visible and c.auto_wander and c.state in [Creature.State.IDLE, Creature.State.WALK])
	if free.size() < 2:
		return
	_socializing = true
	free.shuffle()
	var a: Creature = free[0]
	var b: Creature = free[1]
	_social_pair = [a, b]
	if a.position.x > b.position.x:
		var tmp := a
		a = b
		b = tmp
	for c in [a, b]:
		c.auto_wander = false
	var mid := (a.position.x + b.position.x) / 2.0
	a.walk_to(mid - _half_width(a) - 6.0)
	b.walk_to(mid + _half_width(b) + 6.0)
	var waited := 0.0
	while waited < 5.0:
		await UiKit.wait(self, 0.2)
		waited += 0.2
		if not (is_instance_valid(a) and is_instance_valid(b)):
			_socializing = false
			_social_pair = []
			return
		if a.state != Creature.State.WALK and b.state != Creature.State.WALK:
			break
	if _night_on or a.state == Creature.State.SLEEP or b.state == Creature.State.SLEEP:
		_end_social(a, b)
		return
	a.look_at_global(b.face.global_position if b.face else b.global_position)
	b.look_at_global(a.face.global_position if a.face else a.global_position)
	match randi() % 3:
		0:  # hug: lean in, hearts
			a.show_hint("❤️", 1.6)
			b.show_hint("❤️", 1.6)
			for pair in [[a, 0.14], [b, -0.14]]:
				var c: Creature = pair[0]
				var t := c.create_tween()
				t.tween_property(c, "rotation", float(pair[1]), 0.25).set_trans(Tween.TRANS_SINE)
				t.tween_interval(0.8)
				t.tween_property(c, "rotation", 0.0, 0.25)
			a.say("happy")
		1:  # dance together: alternate hops
			a.show_hint("🎵", 2.2)
			for k in 4:
				var c: Creature = a if k % 2 == 0 else b
				if is_instance_valid(c):
					c.jump(0.6)
				await UiKit.wait(self, 0.4)
		_:  # giggle and jump together
			a.say("giggle")
			a.jump(0.8)
			b.jump(0.8)
			await UiKit.wait(self, 0.3)
			if is_instance_valid(b):
				b.say("giggle")
	await UiKit.wait(self, 1.6)
	_end_social(a, b)


func _end_social(a: Creature, b: Creature) -> void:
	for c in [a, b]:
		if is_instance_valid(c):
			c.auto_wander = true
			CreatureBrain.add(c.data, "joy", 0.08)
	_socializing = false
	_social_pair = []


func _half_width(c: Creature) -> float:
	return Creature.BODY_PX * 0.45 * c.growth_scale() * c.scale.x


# --- family: two creatures make an egg, the baby mixes their drawings -------------------------

func start_family() -> void:
	_show_tray(null)
	_games_panel.visible = false
	if creatures.size() < 2:
		_pit.say("PIT_FAMILY_NEED2", 4.0)
		UiKit.pulse(_new_btn).set_loops(3)
		return
	if _night_on:
		_pit.say("PIT_FAMILY_NIGHT", 3.0)
		return
	if is_instance_valid(egg):
		_pit.say("PIT_EGG_TAP", 3.0)
		return
	if family_mode:  # 🥚 again: never mind
		_cancel_family()
		return
	family_mode = true
	family_pick.clear()
	_pit.say("PIT_FAMILY_PICK", 5.0)
	# don't leave the nest stuck in picking mode (petting is off meanwhile)
	var token := Time.get_ticks_msec()
	_family_token = token
	await UiKit.wait(self, 20.0)
	if family_mode and _family_token == token:
		_cancel_family()


func _cancel_family() -> void:
	family_mode = false
	family_pick.clear()


func pick_parent(c: Creature) -> void:
	if c in family_pick or c.state == Creature.State.SLEEP:
		return
	_attend(c)
	family_pick.append(c)
	c.show_hint("❤️", 3.0)
	c.say("happy")
	c.jump(0.5)
	if family_pick.size() == 2:
		family_mode = false
		_make_egg(family_pick[0], family_pick[1])


func _make_egg(a: Creature, b: Creature) -> void:
	if a.position.x > b.position.x:
		var tmp := a
		a = b
		b = tmp
	_egg_parents = [a, b]
	for c in [a, b]:
		c.auto_wander = false
	var vp := get_viewport_rect().size
	var mid := clampf((a.position.x + b.position.x) / 2.0, 260.0, vp.x - 260.0)
	var gap := 80.0
	a.walk_to(mid - _half_width(a) - gap)
	b.walk_to(mid + _half_width(b) + gap)
	var waited := 0.0
	while waited < 5.0:
		await UiKit.wait(self, 0.2)
		waited += 0.2
		if not (is_instance_valid(a) and is_instance_valid(b)):
			return
		if a.state != Creature.State.WALK and b.state != Creature.State.WALK:
			break
	a.look_at_global(b.global_position)
	b.look_at_global(a.global_position)
	a.show_hint("❤️", 1.8)
	b.show_hint("❤️", 1.8)
	a.say("happy")
	for pair in [[a, 0.14], [b, -0.14]]:
		var c: Creature = pair[0]
		var t := c.create_tween()
		t.tween_property(c, "rotation", float(pair[1]), 0.25).set_trans(Tween.TRANS_SINE)
		t.tween_interval(0.8)
		t.tween_property(c, "rotation", 0.0, 0.25)
	await UiKit.wait(self, 1.0)
	egg = FamilyEgg.new()
	egg.colors = [CreatureFamily.main_color(a.data), CreatureFamily.main_color(b.data)]
	egg.position = Vector2(mid, _ground + 10)
	egg.scale = Vector2.ZERO
	world.add_child(egg)
	var pop := egg.create_tween()
	pop.tween_property(egg, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var sp := UiKit.sparkles(30, [Color("#F28DB2"), Color("#FFD23F")])
	sp.position = egg.position + Vector2(0, -70)
	add_child(sp)
	sp.emitting = true
	_pit.say("PIT_EGG_TAP", 4.0)
	for c in [a, b]:
		c.look_at_global(egg.global_position + Vector2(0, -60))


func tap_egg() -> void:
	if not is_instance_valid(egg) or egg.scale.x < 0.9:
		return
	for c in _egg_parents:
		if is_instance_valid(c):
			c.jump(0.4)
	if not egg.tap():
		if is_instance_valid(_egg_parents[0]):
			_egg_parents[0].say("giggle")
		return
	await UiKit.wait(self, 0.35)
	_hatch()


func _hatch() -> void:
	var a: Creature = _egg_parents[0]
	var b: Creature = _egg_parents[1]
	if not (is_instance_valid(a) and is_instance_valid(b)):
		egg.queue_free()
		return
	var baby := CreatureFamily.make_baby(a.data, b.data)
	baby["played"] = int(Time.get_unix_time_from_system())   # (out first: MAX_OUT)
	SaveManager.save_creature(baby)
	Journal.log_creature()
	var pos := egg.position
	Music.play_jingle()
	var sp := UiKit.sparkles(70)
	sp.position = pos + Vector2(0, -70)
	add_child(sp)
	sp.emitting = true
	egg.queue_free()
	egg = null
	var c := _add_creature(baby, pos)
	c.scale = Vector2.ZERO
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * 0.72, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for p in [a, b]:
		CreatureBrain.add(p.data, "joy", 0.2)
		give_xp(p, 2)
		p.be_happy()
	_pit.say("PIT_BABY", 5.0, [baby["name"]])
	await UiKit.wait(self, 0.6)
	if is_instance_valid(c):
		c.say("hello")
		c.jump(0.7)
	await UiKit.wait(self, 3.0)
	for p in [a, b]:
		if is_instance_valid(p):
			p.auto_wander = true
	# a full nest: one goes to rest in the tent, after the birth (MAX_OUT)
	_make_room([c, a, b].filter(func(n): return is_instance_valid(n)))
	_welcome_new(baby["id"])


# --- washing --------------------------------------------------------------------------------

func _on_scrub(pos: Vector2, dist: float) -> void:
	var c: Creature = null
	for cr in creatures:
		if cr.hit_test(pos):
			c = cr
			break
	_soap.bubbles.emitting = c != null
	if c == null:
		return
	_attend(c)
	var id: String = c.data["id"]
	_scrub[id] = float(_scrub.get(id, 0.0)) + dist
	# name the body part being scrubbed (body words, spec 3.2)
	var named: Array = _scrub_words.get(id, [])
	for p in c.all_parts():
		if p.hit(pos) and not named.has(p.kind):
			named.append(p.kind)
			_scrub_words[id] = named
			p.poke_at(pos)
			c.say("giggle")
			CreatureBrain.learn(c.data, p.kind)
			_show_word(p.kind, c)
			break
	if float(_scrub[id]) >= SCRUB_TO_CLEAN:
		_scrub[id] = -99999.0  # once per drag
		_scrub_words.erase(id)
		CreatureBrain.add(c.data, "joy", 0.35)
		CreatureBrain.learn(c.data, "bubble")
		c.shine()
		var sp := UiKit.sparkles(40, [Color("#BFE7FF"), Color.WHITE])
		sp.position = c.global_position + Vector2(0, -c.height * 0.5)
		add_child(sp)
		sp.emitting = true
		c.be_happy()
		c.jump()
		give_xp(c, 2)


# --- sleeping ---------------------------------------------------------------------------------

func toggle_night() -> void:
	_toggle_night()


## Time reminder reached (spec 8.2): everyone falls asleep till the next day;
## only a grown-up (hold lock + sum) can start a new session sooner.
func _bedtime() -> void:
	# (a nest already left: a scene change takes it out of the tree at once
	# and frees it at the end of the frame; the next nest puts everyone to bed)
	if not is_inside_tree() or is_instance_valid(_bed_blocker):
		return
	_napping = false
	Music.play_habitat("lullaby")
	if not _night_on:
		_toggle_night()
	_pit.say("PIT_BEDTIME", 8.0)
	_bed_blocker = Control.new()
	_bed_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bed_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bed_blocker)
	var moon := Label.new()
	moon.text = "🌙"
	moon.add_theme_font_size_override("font_size", 140)
	moon.position = Vector2(get_viewport_rect().size.x / 2 - 80, 90)
	_bed_blocker.add_child(moon)
	UiKit.pulse(moon)
	var lock := UiKit.round_button("🔒", 64, Color(1, 1, 1, 0.7), 28)
	var vp := get_viewport_rect().size
	lock.position = Vector2(vp.x - 84, vp.y - 84)
	_bed_blocker.add_child(lock)
	lock.button_down.connect(func():
		await UiKit.wait(self, 2.0)
		# (everyone may have woken up meanwhile: the sleep screen is gone)
		if is_instance_valid(lock) and lock.button_pressed:
			var gate := ParentGate.new()
			gate.passed.connect(Journal.reset_session)  # -> _wake_up
			add_child(gate))


## A grown-up's OK, or the next morning came with the nest on screen.
func _wake_up() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_bed_blocker):
		_bed_blocker.queue_free()
	_bed_blocker = null
	if _night_on:
		_toggle_night()


func _toggle_night() -> void:
	_night_on = not _night_on
	var t := create_tween()
	t.tween_property(_night, "color:a", 0.55 if _night_on else 0.0, 0.8)
	UiKit.set_icon(_sleep_btn, "☀️" if _night_on else "🌙")
	if _night_on:
		_napping = false   # (off to bed for the night instead)
		_night_started = Time.get_ticks_msec() / 1000.0
		_pit.say("PIT_GOODNIGHT", 2.5)
		Music.play_habitat("lullaby")
		for c in creatures:
			c.auto_wander = false
			c.sleep()
			# first dreams a few seconds after falling asleep, staggered
			_hint_cooldown[c.data["id"]] = _night_started + randf_range(2.5, 6.0)
	else:
		Music.play_habitat(habitat)
		var slept := Time.get_ticks_msec() / 1000.0 - _night_started
		for i in creatures.size():
			var c := creatures[i]
			c.auto_wander = i < MAX_ANIMATED
			c.wake()
			if slept > 5.0:
				CreatureBrain.learn(c.data, "sleep")
				give_xp(c, 1, false)   # (written in turn, not all at once: SAVE_STEP)
		if _card_owed() != null:
			_show_id_card(_card_owed(), 1.5)


## Back after a long time (Journal.LONG_AWAY): everyone napped while the
## child was away (spec 1, principle 2) and wakes up glad to see them. A
## tap wakes one at once; after a moment the rest wake by themselves, one
## after another from the left, each with a yawn, a hop and hearts.
func _welcome_back() -> void:
	if _night_on or creatures.is_empty():
		return
	_napping = true
	for c in creatures:
		c.auto_wander = false
		c.set_state(Creature.State.SLEEP)
	var keys := welcome_keys(creatures.size())
	_pit.say(keys[0], NAP_SECONDS + 0.5)
	await UiKit.wait(self, NAP_SECONDS)
	var order := creatures.duplicate()
	order.sort_custom(func(a, b): return a.position.x < b.position.x)
	var woken := 0
	for c in order:
		if not _napping:
			return   # (night came, or bedtime)
		if is_instance_valid(c) and c.state == Creature.State.SLEEP:
			_wake_glad(c, true, woken < 4)   # (a few yawns are heard, not a choir)
			woken += 1
			await UiKit.wait(self, 0.35)
	if _napping:
		_napping = false
		_pit.say(keys[1], 3.0)


## Pıtpıt's two lines for the nap and the glad wake-up, for one creature or more.
static func welcome_keys(count: int) -> Array:
	return ["PIT_ASLEEP_ONE", "PIT_WELCOME_BACK_ONE"] if count == 1 else ["PIT_ASLEEP", "PIT_WELCOME_BACK"]


## One napping creature wakes, glad: a stretch and a yawn (`stretch`, heard
## when `sound`), then a hop with hearts.
func _wake_glad(c: Creature, stretch: bool, sound: bool = true) -> void:
	c.set_state(Creature.State.IDLE)
	c.auto_wander = not _night_on and creatures.find(c) < MAX_ANIMATED
	if stretch:
		c.yawn(sound)
	await UiKit.wait(self, 0.9 if stretch else 0.4)
	if is_instance_valid(c) and c.state != Creature.State.SLEEP:
		c.jump(1.0)
		c.float_hearts(3)


## The app stayed open on the nest and the child is back after a long time:
## the same glad wake-up.
func _on_came_back_long() -> void:
	if is_inside_tree() and not Journal.is_bedtime() and not _night_on and not _napping \
			and not creatures.is_empty() and Journal.take_welcome():
		_welcome_back()


# --- play ---------------------------------------------------------------------------------------

func _start_game(scene: String) -> void:
	if creatures.is_empty():
		UiKit.pulse(_new_btn)
		return
	var c := _focus if is_instance_valid(_focus) else creatures[randi() % creatures.size()]
	_attend(c)   # (a game is care too: it stays out, MAX_OUT; written as the nest is left)
	get_tree().set_meta("play_creature", c.data["id"])
	get_tree().change_scene_to_file(scene)
