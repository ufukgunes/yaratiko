extends Node2D
## Yaratık Ailesi: baby data checks + a picture of parents and their babies.
## Run: godot --path . res://tests/FamilyTest.tscn -- --test
## (headless: the checks only, no picture). Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL ", msg)


func _ready() -> void:
	OS.add_logger(script_errors)
	_test_family()
	if DisplayServer.get_name() != "headless":
		await _picture()
	failures += script_errors.report()
	print("FAMILY RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_family() -> void:
	print("-- family")
	var fk := FakeDrawings.new(9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mixed := 0
	for pair in [["biped", "quadruped"], ["blob", "blob"], ["flyer", "swimmer"], ["biped", "biped"], ["quadruped", "flyer"]]:
		var a := fk.creature(pair[0], 1)
		var b := fk.creature(pair[1], 2)
		a["name"] = "Zuzu"
		b["name"] = "Polu"
		for k in 6:
			var baby := CreatureFamily.make_baby(a, b, rng)
			var skel: String = baby["skeleton"]
			check(skel in pair, "baby skeleton from a parent")
			var kinds: Array = GameData.skeleton(skel)["parts"]
			var from_a := 0
			var from_b := 0
			for kind in baby["parts"]:
				check(kind in kinds, "baby part kind fits skeleton")
				var pd: Dictionary = baby["parts"][kind]
				if a["parts"].get(kind, {}) == pd:
					from_a += 1
				elif b["parts"].get(kind, {}) == pd:
					from_b += 1
				else:
					check(false, "part copied from a parent")
			if from_a > 0 and from_b > 0:
				mixed += 1
			if pair == ["biped", "biped"]:
				check(from_a > 0 and from_b > 0, "same skeleton -> parts from both parents")
			check(baby["parents"] == [a["id"], b["id"]], "parents recorded")
			check(baby["name"] != "Zuzu" and baby["name"] != "Polu" and baby["name"].length() >= 4, "mixed name " + baby["name"])
			check(baby["growth"]["stage"] == 0, "baby starts small")
		# deep copy: editing the baby must not touch the parent
		var bb := CreatureFamily.make_baby(a, b, rng)
		(bb["parts"]["body"]["strokes"] as Array).clear()
		check(not (a["parts"]["body"]["strokes"] as Array).is_empty() and not (b["parts"]["body"]["strokes"] as Array).is_empty(), "parents untouched")
	print("    mixed babies: %d / 30" % mixed)
	check(mixed >= 12, "babies usually mix both parents")
	var imgs := CreatureBuilder.part_images(CreatureFamily.make_baby(fk.creature("biped", 3), fk.creature("quadruped", 4), rng))
	check(imgs.has("body") and imgs["body"] is Image, "baby renders")


func _picture() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#CDEBF7")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var fk := FakeDrawings.new(21)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rows := [["biped", "quadruped"], ["flyer", "blob"]]
	for r in rows.size():
		var a := fk.creature(rows[r][0], r * 2 + 1)
		var b := fk.creature(rows[r][1], r * 2 + 2)
		var y := 300.0 + r * 330.0
		var row: Array = [a, b]
		for k in 3:
			row.append(CreatureFamily.make_baby(a, b, rng))
		for i in row.size():
			var c := CreatureBuilder.build(row[i], true)
			c.auto_wander = false
			c.position = Vector2(130 + i * 255, y)
			c.scale = Vector2.ONE * (0.6 if i < 2 else 0.5)
			add_child(c)
			var l := Label.new()
			l.text = ("👪 " if i < 2 else "🍼 ") + str(row[i]["name"])
			l.position = c.position + Vector2(-60, 12)
			l.add_theme_font_size_override("font_size", 22)
			l.add_theme_color_override("font_color", Color("#2E2335"))
			add_child(l)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/family.png")
