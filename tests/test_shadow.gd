extends SceneTree
## Gölge Eşle asks "whose shadow is this?" with three pictures to choose from.
## With 40-80 words per world some shadows look alike (cat / tiger, apple /
## tomato, soup / noodles): a round never offers two of those, and two words
## of one pool never share a picture.
## Run: godot --headless --path . -s res://tests/test_shadow.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const ROUNDS := 400

var failures := 0
var script_errors := ScriptErrors.new()


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # GameData has loaded the data files
	var gd: Node = root.get_node("GameData")
	# (loaded now: compiled before the autoloads, it would not know GameData)
	var ShadowMatch: GDScript = load("res://scripts/minigames/ShadowMatch.gd")
	var unknown: Array[String] = []
	for group: Array in ShadowMatch.LOOK_ALIKE:
		for w: String in group:
			if not gd.WORD_ICONS.has(w):
				unknown.append(w)
	check(unknown.is_empty(), "every look-alike is a word with a picture" + ("" if unknown.is_empty() else ": " + ", ".join(unknown)))
	check(ShadowMatch.looks_like("cat", "tiger") and ShadowMatch.looks_like("tiger", "leopard")
		and not ShadowMatch.looks_like("cat", "leopard") and not ShadowMatch.looks_like("cat", "cat"),
		"look-alikes: cat ~ tiger ~ leopard, not cat ~ leopard")

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for hid: String in gd.habitats:
		var pool: Array = ShadowMatch.picture_words(hid)
		var by_icon := {}
		var twins: Array[String] = []
		for w: String in pool:
			var icon: String = gd.word_icon(w)
			if by_icon.has(icon):
				twins.append("%s %s/%s" % [icon, by_icon[icon], w])
			by_icon[icon] = w
		check(twins.is_empty(), "%s: %d pictures, none shared" % [hid, pool.size()] + ("" if twins.is_empty() else ": " + ", ".join(twins)))
		var bad: Array[String] = []
		var seen := {}
		for i in ROUNDS:
			var pick: Array = ShadowMatch.pick_choices(pool, ShadowMatch.CHOICES, rng)
			for w in pick:
				seen[w] = true
			var dup := false
			for a in pick.size():
				for b in range(a + 1, pick.size()):
					dup = dup or pick[a] == pick[b] or ShadowMatch.looks_like(pick[a], pick[b])
			if pick.size() != ShadowMatch.CHOICES or dup:
				bad.append(str(pick))
		check(bad.is_empty(), "%s: %d rounds of %d different-looking choices" % [hid, ROUNDS, ShadowMatch.CHOICES]
			+ ("" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 5))))
		check(seen.size() > pool.size() * 0.9, "%s: the rounds reach the whole pool (%d of %d)" % [hid, seen.size(), pool.size()])

	failures += script_errors.report()
	print("SHADOW RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
