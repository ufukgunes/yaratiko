extends SceneTree
## Stand-ins for every picture in the art list (ArtList.gd), to see the whole
## game with a full set of drawn art before the real one comes:
##   godot --headless --path . -s res://tests/fake_art.gd
##   godot --path . res://tests/Tour.tscn -- --test --art=user://test_data/fake_art
## (the tour's shots are then tests/out/tour_art_*.png).
## Plain, but each tells what it is and where its edges are: Pıtpıt is an
## orange ball standing on the bottom edge, with as many dots as his pose's
## number (a talking frame has an open mouth, a blinking one shut eyes); an
## icon or a word a coloured shape of its own; a backdrop the sky over the
## ground, the ground line a dark stripe at y = 1000, the area seen on every
## screen a thin frame; a drifting layer a few clouds clear of both edges.

const OUT := "user://test_data/fake_art/"
const INK := Color("#2E2335")
const FUR := Color("#FF9A4D")
## sky, ground: one look per world
const WORLDS := {
	"meadow": [Color("#CDEBF7"), Color("#9BD47A")],
	"space": [Color("#1B1E3D"), Color("#6B6F8E")],
	"ocean": [Color("#3BA7D9"), Color("#E9D7A1")],
	"dino": [Color("#F6D8A8"), Color("#A9C46C")],
	"ice": [Color("#BFE6FF"), Color("#F4FBFF")],
	"candy": [Color("#FFD6E8"), Color("#FFB3D1")],
	"lava": [Color("#3A1F2B"), Color("#5B3A33")],
}


func _initialize() -> void:
	await process_frame  # the autoloads are ready (the list reads GameData)
	var rows: Array[Dictionary] = load("res://scripts/ui/ArtList.gd").all()
	var poses: Array = load("res://scripts/ui/PitPit.gd").POSES
	var n := 0
	for r in rows:
		var file: String = r.file
		var name := file.get_file().get_basename()
		var img: Image
		match file.get_slice("/", 0):
			"pitpit":
				img = _pitpit(poses.find(name.get_slice("_", 0)) + 1, name.ends_with("_talk"), name.ends_with("_blink"))
			"icons":
				img = _shape(name, 256, false)
			"words":
				img = _shape(name, 256, true)
			"backgrounds":
				img = _drift() if name.ends_with("_drift") else _backdrop(WORLDS.get(name, WORLDS["meadow"]))
		DirAccess.make_dir_recursive_absolute((OUT + file).get_base_dir())
		img.save_png(OUT + file)
		n += 1
	print("FAKE ART: %d pictures in %s" % [n, ProjectSettings.globalize_path(OUT)])
	quit()


## A disc, painted a row at a time.
func _disc(img: Image, c: Vector2, r: float, color: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		var dy := y + 0.5 - c.y
		if absf(dy) > r:
			continue
		var w := sqrt(r * r - dy * dy)
		img.fill_rect(Rect2i(int(c.x - w), y, int(2.0 * w), 1).intersection(Rect2i(Vector2i.ZERO, img.get_size())), color)


func _pitpit(dots: int, talk: bool, blink: bool) -> Image:
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var c := Vector2(256, 300)
	_disc(img, c, 211, INK)
	_disc(img, c, 203, FUR)
	for side in [-1, 1]:
		var eye := c + Vector2(side * 70, -60)
		if blink:
			img.fill_rect(Rect2i(int(eye.x) - 30, int(eye.y) - 4, 60, 9), INK)
		else:
			_disc(img, eye, 34, Color.WHITE)
			_disc(img, eye + Vector2(0, 6), 16, INK)
	if talk:
		_disc(img, c + Vector2(0, 30), 36, INK)
	else:
		img.fill_rect(Rect2i(int(c.x) - 40, int(c.y) + 26, 80, 9), INK)
	for i in dots:   # the pose's number, on his belly
		_disc(img, c + Vector2((i - (dots - 1) / 2.0) * 34, 110), 12, Color.WHITE)
	return img


## An icon or a word: a coloured disc, tile or diamond, its colour and shape
## from its name; a word has a shine, like a sticker.
func _shape(name: String, s: int, shine: bool) -> Image:
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var h := name.hash()
	var color := Color.from_hsv(float(h % 360) / 360.0, 0.55, 0.92)
	var c := Vector2(s, s) / 2.0
	var r := s * 0.4
	match absi(h / 360) % 3:
		0:
			_disc(img, c, r, INK)
			_disc(img, c, r - 8, color)
		1:
			img.fill_rect(Rect2i(Vector2i(c - Vector2(r, r) * 0.85), Vector2i(Vector2(r, r) * 1.7)), INK)
			img.fill_rect(Rect2i(Vector2i(c - Vector2(r, r) * 0.85 + Vector2(8, 8)), Vector2i(Vector2(r, r) * 1.7 - Vector2(16, 16))), color)
		2:
			for y in range(int(c.y - r), int(c.y + r)):
				var w := r - absf(y + 0.5 - c.y)
				img.fill_rect(Rect2i(int(c.x - w), y, int(2.0 * w), 1), INK)
				if w > 11.0:
					img.fill_rect(Rect2i(int(c.x - w + 11.0), y, int(2.0 * w - 22.0), 1), color)
	if shine:   # (opaque: Gölge Eşle's shadow shows any see-through spot)
		_disc(img, c + Vector2(-r, -r) * 0.35, r * 0.16, color.lerp(Color.WHITE, 0.85))
	return img


## The sky fading towards the horizon, the ground below y = 1000 with a dark
## stripe on the line, a sun inside the area every screen shows, and that
## area as a thin frame (x 220-1700, y 490-1080).
func _backdrop(look: Array) -> Image:
	var img := Image.create(1920, 1440, false, Image.FORMAT_RGBA8)
	var sky: Color = look[0]
	for y in range(0, 1000, 20):
		img.fill_rect(Rect2i(0, y, 1920, 20), sky.lerp(Color.WHITE, 0.35 * y / 1000.0))
	var ground: Color = look[1]
	img.fill_rect(Rect2i(0, 1000, 1920, 440), ground)
	img.fill_rect(Rect2i(0, 1150, 1920, 290), ground.darkened(0.12))
	img.fill_rect(Rect2i(0, 996, 1920, 8), INK)
	_disc(img, Vector2(1480, 640), 90, Color("#FFD23F"))
	var frame := Color(INK, 0.5)
	for rect in [Rect2i(220, 490, 1480, 4), Rect2i(220, 1076, 1480, 4), Rect2i(220, 490, 4, 590), Rect2i(1696, 490, 4, 590)]:
		img.fill_rect(rect, frame)
	return img


## Clouds, none of them across the left or right edge: no seam when the
## layer comes round.
func _drift() -> Image:
	var img := Image.create(1920, 1440, false, Image.FORMAT_RGBA8)
	var white := Color(1, 1, 1, 0.9)
	for i in 5:
		var at := Vector2(260 + i * 340, 200 + (i % 3) * 120)
		for puff in [Vector2(-60, 10), Vector2(0, -20), Vector2(60, 10)]:
			_disc(img, at + puff, 55, white)
	return img
