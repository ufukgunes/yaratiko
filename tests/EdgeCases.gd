extends Node2D
## Spec 6.6 risk table: weird drawings must still give a cute creature.
## Run: godot --path . res://tests/EdgeCases.tscn -- --test

var frame := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#CDEBF7")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var f := FakeDrawings.new(9)
	var cases := []
	# 1. a single dot as the whole blob
	var d1 := GameData.new_creature("blob")
	d1["parts"] = {"body": {"strokes": [f.stroke([[0.2, 0.2]], "#E63946", 0.02)]}}
	cases.append(["tek nokta", d1])
	# 2. scattered separate blobs
	var d2 := GameData.new_creature("blob")
	var ops: Array = []
	for p in [Vector2(0.25, 0.3), Vector2(0.7, 0.35), Vector2(0.45, 0.75)]:
		ops.append_array(f.filled_blob(p, Vector2(0.1, 0.09), "#2E2335", "#7B61FF"))
	d2["parts"] = {"body": {"strokes": ops}}
	cases.append(["dağınık", d2])
	# 3. biped with every part skipped except a huge body
	var d3 := GameData.new_creature("biped")
	d3["parts"] = {"body": {"strokes": [f.stroke([[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0], [0.0, 0.0]], "#2A9D8F", 0.08), f.fill(Vector2(0.5, 0.5), "#2A9D8F")]}}
	cases.append(["dev gövde + atlanan parçalar", d3])
	# 4. quadruped with hair-thin scribbles everywhere
	var d4 := f.creature("quadruped", 2)
	for k in d4["parts"]:
		for op in d4["parts"][k]["strokes"]:
			if op.has("width"):
				op["width"] = 0.006
	cases.append(["ince çizgiler", d4])
	# 5. legs drawn as a horizontal line (wrong orientation)
	var d5 := f.creature("biped", 4)
	d5["parts"]["leg"] = {"strokes": [f.stroke([[0.1, 0.5], [0.9, 0.5]], "#A0522D", 0.08)]}
	cases.append(["yatay bacak", d5])
	for i in cases.size():
		var t := Time.get_ticks_msec()
		var c := CreatureBuilder.build(cases[i][1], false)
		print("%s: %d ms" % [cases[i][0], Time.get_ticks_msec() - t])
		c.auto_wander = false
		c.scale = Vector2.ONE * 0.75
		c.position = Vector2(140 + i * 250, 560)
		add_child(c)
		var l := Label.new()
		l.text = cases[i][0]
		l.add_theme_color_override("font_color", Color.BLACK)
		l.position = Vector2(70 + i * 250, 600)
		add_child(l)


func _process(_d: float) -> void:
	frame += 1
	if frame == 30:
		get_viewport().get_texture().get_image().save_png("res://tests/out/edge_cases.png")
		get_tree().quit()
