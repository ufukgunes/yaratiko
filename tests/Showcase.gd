extends Node2D
## Visual check: builds one creature per skeleton from fake child drawings,
## lets them animate, saves screenshots to tests/out/, then quits.
## Run: godot --path . res://tests/Showcase.tscn

var creatures: Array[Creature] = []
var frame := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	var bg := ColorRect.new()
	bg.color = Color("#CDEBF7")
	bg.size = Vector2(1280, 720)
	bg.z_index = -100
	add_child(bg)
	var ground := ColorRect.new()
	ground.color = Color("#9BD47A")
	ground.position = Vector2(0, 560)
	ground.size = Vector2(1280, 160)
	ground.z_index = -99
	add_child(ground)
	var fake := FakeDrawings.new(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 3)
	var skels := ["blob", "biped", "quadruped", "flyer", "swimmer"]
	for i in skels.size():
		var t := Time.get_ticks_msec()
		var c := CreatureBuilder.build(fake.creature(skels[i], i), false)
		print("%s built in %d ms" % [skels[i], Time.get_ticks_msec() - t])
		c.position = Vector2(130 + i * 255, 580)
		c.scale = Vector2.ONE * 0.85
		c.auto_wander = false
		add_child(c)
		creatures.append(c)


func _process(_delta: float) -> void:
	frame += 1
	if frame == 40:
		_shot("showcase_idle")
		for c in creatures:
			c.jump()
	if frame == 52:
		_shot("showcase_jump")
		for c in creatures:
			c.walk_to(c.position.x + 200)
	if frame == 75:
		_shot("showcase_walk")
		for c in creatures:
			c.be_happy()
	if frame == 90:
		_shot("showcase_happy")
		get_tree().quit()


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % name)
	print("saved ", name)
