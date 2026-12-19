extends Node2D
## A hint bubble (😋, a word, a wish) never sits on a creature's face: every
## skeleton, small and grown, while it jumps, flies and flips; one jumping
## up to the top of the screen (the bubble goes beside the face there); one
## whose face the child put high on its head. Every frame for 3 s, all at
## once; the bubble also stays on the screen.
## Run: godot --headless --path . --audio-driver Dummy res://tests/HintTest.tscn -- --test
## Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const SCALE := 0.72   # (as in the nest)

var failures := 0
var script_errors := ScriptErrors.new()
var fake := FakeDrawings.new(9)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])


func _ready() -> void:
	OS.add_logger(script_errors)
	Engine.max_fps = 60   # (real time: a headless run is not capped)
	Settings.voice = false
	Settings.sound = false
	var vp := get_viewport_rect().size
	var cases := []   # [name, creature, move]
	var skels := ["blob", "biped", "quadruped", "flyer", "swimmer"]
	for i in skels.size():
		for stage in [0, 2]:
			for move in ["jump", "fly", "flip"]:
				cases.append(["%s %d %s" % [skels[i], stage, move], _make(skels[i], i, stage, Vector2(vp.x * 0.5, vp.y * 0.8)), move])
		# high on the screen: no room above the face at the top of a jump
		for x in [0.2, 0.8]:
			cases.append(["%s 2 jump near the top (%s)" % [skels[i], "left" if x < 0.5 else "right"],
				_make(skels[i], i, 2, Vector2(vp.x * x, vp.y * 0.42)), "jump"])
		# the face dragged up to the top of the head
		var c := _make(skels[i], i, 0, Vector2(vp.x * 0.5, vp.y * 0.8))
		c.set_face_pos(Vector2(0.5, 0.1))
		cases.append(["%s 0 face high, jump" % skels[i], c, "jump"])
	await get_tree().process_frame
	for k in cases:
		var c: Creature = k[1]
		c.show_hint("😋", 3.0)
		match k[2]:
			"jump": c.jump(1.3)
			"fly": c.fly()
			"flip":
				c.jump(1.2)
				c._spin = 0.0
	var gap := Creature.HINT_GAP * SCALE - 0.5
	var worst := {}   # name -> [closest px, hint top]
	for f in 180:
		await get_tree().process_frame
		for k in cases:
			var c: Creature = k[1]
			var h: Label = c._hint_label
			if not h.visible:
				continue
			var m := _apart(c)
			var top := (h.get_global_transform_with_canvas() * Vector2.ZERO).y
			var w: Array = worst.get(k[0], [INF, INF])
			worst[k[0]] = [minf(w[0], m), minf(w[1], top)]
	var bad := worst.keys().filter(func(n): return worst[n][0] < gap)
	check(worst.size() == cases.size() and bad.is_empty(),
		"%d creatures, every frame: the bubble %.0f px or more from the face (closest %.1f px%s)" % [cases.size(), gap + 0.5,
			worst.values().map(func(w): return w[0]).min(), "; on the face: %s" % ", ".join(bad.map(func(n): return "%s %.1f" % [n, worst[n][0]])) if not bad.is_empty() else ""])
	var high := worst.keys().filter(func(n): return worst[n][1] < 0.0)
	check(high.is_empty(), "and on the screen (%s)" % (", ".join(high) if not high.is_empty() else "highest top %.0f px" % worst.values().map(func(w): return w[1]).min()))
	failures += script_errors.report()
	print("HINT RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _make(skel: String, i: int, stage: int, at: Vector2) -> Creature:
	var d := fake.creature(skel, i)
	d["growth"] = {"stage": stage, "xp": 0}
	var c := CreatureBuilder.build(d, true)
	c.auto_wander = false
	c.position = at
	c.scale = Vector2.ONE * SCALE
	add_child(c)
	return c


## How far apart the bubble and the face are this frame, on the screen:
## above it or beside it (negative: on it).
func _apart(c: Creature) -> float:
	var face := Rect2()
	var fx: Transform2D = c.face.get_global_transform_with_canvas()
	var first := true
	for r: Rect2 in [c.face.eye_rect(), c.face.mouth_rect()]:
		for p in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			face = Rect2(fx * p, Vector2.ZERO) if first else face.expand(fx * p)
			first = false
	var h: Label = c._hint_label
	var hx: Transform2D = h.get_global_transform_with_canvas()
	var hint := Rect2(hx * Vector2.ZERO, Vector2.ZERO).expand(hx * h.size)
	return maxf(face.position.y - hint.end.y, maxf(face.position.x - hint.end.x, hint.position.x - face.end.x))
