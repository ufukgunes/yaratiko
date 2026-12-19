class_name HabitatBackground
extends Control
## Habitat backdrops, drawn procedurally (placeholders for art):
## "meadow" (free Çayır), "space" (Uzay), "ocean" (Okyanus), "dino" (Dino Vadisi), "ice" (Buz Diyarı),
## "candy" (Şeker Kasabası) and "lava" (Ateş Dağı). Others fall back to meadow
## tinted, so a habitat can be previewed before its art exists.
## ground_y: fraction of height where creatures stand.
##
## Each backdrop is a stack of child layers. Still layers (sky, hills, ground)
## are drawn once and kept by the renderer; only the moving layers (clouds,
## fish, flowers...) redraw each frame. Things that only travel, turn or pulse
## (waves, lollipop swirls, lava glow) are drawn once on a Prop that the
## background moves. Re-recording the whole scene every frame cost 1.5–3.7 ms
## on desktop, mostly polygons and antialiased lines.
## Draw helpers take the layer as `ci` and read the background's size.
##
## Drawn art (spec 10) takes over once it arrives: art/backgrounds/<habitat>.png
## replaces the whole stack, and an optional <habitat>_drift.png (clouds,
## stars, fish on a clear picture) slides slowly across it. See art_rect().

@export var ground_y := 0.8
@export var habitat := "meadow":
	set(v):
		habitat = v
		if is_inside_tree():
			_build_layers()
## Ground props that could be mistaken for game objects (dino footprints).
@export var ground_props := true

## The drawn backdrop's size and its ground line, where creatures stand
## (pictures twice as big are fine: everything scales with the height).
const ART_SIZE := Vector2(1920, 1440)
const ART_GROUND := 1000.0
## How fast the drift picture slides, in picture pixels a second.
const ART_DRIFT_SPEED := 14.0

var _t := 0.0
var _flowers: Array = []
var _clouds: Array = []
var _stars: Array = []
var _craters: Array = []
var _bubbles: Array = []
var _weeds: Array = []
var _fish: Array = []
var _moving: Array[Layer] = []
## Props moved instead of redrawn: [prop, mover Callable(prop)].
var _props: Array = []


## One drawing surface of the stack.
class Layer extends Control:
	var fn: Callable

	func _init(draw_fn: Callable) -> void:
		fn = draw_fn
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # SoftShapes dots

	func _draw() -> void:
		# not laid out yet (inside a container it starts at size zero): a hill
		# would fold over its own bottom edge, and there is nothing to see
		if size.x >= 8.0 and size.y >= 8.0:
			fn.call(self)


## A drawing that is moved, turned or faded as a whole. A Node2D, because a
## Control redraws itself when it is turned.
class Prop extends Node2D:
	var fn: Callable

	func _init(draw_fn: Callable) -> void:
		fn = draw_fn
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var bg := get_parent() as Control   # redraws it once it has a size
		if bg and bg.size.x >= 8.0 and bg.size.y >= 8.0:
			fn.call(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 26:
		_flowers.append([rng.randf(), rng.randf_range(0.0, 1.0), rng.randi() % 4, rng.randf_range(0.7, 1.2)])
	for i in 4:
		_clouds.append([rng.randf(), rng.randf_range(0.06, 0.3), rng.randf_range(0.7, 1.3), rng.randf_range(6.0, 14.0)])
	for i in 70:
		_stars.append([rng.randf(), rng.randf() * 0.7, rng.randf_range(1.0, 3.2), rng.randf() * TAU])
	for i in 9:
		_craters.append([rng.randf(), rng.randf(), rng.randf_range(18.0, 46.0)])
	for i in 28:
		_bubbles.append([rng.randf(), rng.randf(), rng.randf_range(3.0, 11.0), rng.randf_range(25.0, 60.0)])
	for i in 11:
		_weeds.append([rng.randf(), rng.randf_range(70.0, 170.0), rng.randi() % 3, rng.randf() * TAU])
	for i in 4:
		_fish.append([rng.randf(), rng.randf_range(0.12, 0.5), rng.randf_range(35.0, 80.0), [Color("#FF9F1C"), Color("#F28DB2"), Color("#FFD23F"), Color("#7BD389")][i], 1.0 if i % 2 == 0 else -1.0])
	resized.connect(_on_resized)
	_build_layers()


func _process(delta: float) -> void:
	_t += delta
	for l in _moving:
		l.queue_redraw()
	for p in _props:
		p[1].call(p[0])


## Back to front. The second value says how a layer moves: false (still),
## true (redrawn every frame) or a mover Callable(prop) for a Prop.
func _stack() -> Array:
	var art := Art.texture("backgrounds/" + habitat)
	if art:
		var s := [[_art_backdrop.bind(art), false]]
		var drift := Art.texture("backgrounds/%s_drift" % habitat)
		if drift:
			s.append([_art_drift.bind(drift), _art_slide.bind(drift)])
		return s
	match habitat:
		"space":
			return [[_space_sky, false], [_space_stars, true], [_space_planet_ground, false]]
		"ocean":
			return [[_ocean_water, false], [_ocean_surface, _slide.bind(TAU / 0.02, 80.0)], [_ocean_swimmers, true],
				[_ocean_sand, false], [_ocean_weeds, true]]
		"dino":
			return [[_dino_sky, false], [_dino_walker, true], [_dino_ground, false], [_dino_plants, true]]
		"ice":
			return [[_ice_sky, false], [_ice_aurora, _slide.bind(TAU / 0.006, 0.5 / 0.006)], [_ice_land, false], [_ice_snow, true]]
		"candy":
			var s := [[_candy_sky, false], [_candy_clouds, true], [_candy_hills, false],
				[_candy_river, _slide.bind(TAU / 0.01, 1.0 / 0.01)], [_candy_jelly, _slide.bind(TAU / 0.012, 2.0 / 0.012)],
				[_candy_trees, false]]
			for i in LOLLIPOPS.size():
				s.append([_candy_swirl, _spin_lollipop.bind(i)])
			return s
		"lava":
			return [[_lava_mountain, false], [_lava_smoke, true], [_lava_ground, false], [_lava_cracks, _pulse],
				[_lava_bubbles, true]]
	return [[_meadow_sky, false], [_meadow_clouds, true], [_meadow_ground, false], [_meadow_flowers, true]]


## A wave sin(x * f + t * v) is the same curve shifted, so its Prop is drawn
## one period wider than the screen and slid left.
func _slide(n: Node2D, period: float, speed: float) -> void:
	n.position.x = -fmod(_t * speed, period)


func _spin_lollipop(n: Node2D, i: int) -> void:
	n.position = _lollipop_top(i)
	n.rotation = _t * 0.6


func _pulse(n: Node2D) -> void:
	n.modulate.a = 0.75 + 0.25 * sin(_t * 2.0)


func _build_layers() -> void:
	for c in get_children():
		if c is Layer or c is Prop:
			remove_child(c)
			c.queue_free()
	_moving.clear()
	_props.clear()
	var at := 0  # layers stay behind anything else put on the backdrop
	for entry in _stack():
		var node: CanvasItem
		if entry[1] is Callable:
			node = Prop.new(entry[0])
			_props.append([node, entry[1]])
			entry[1].call(node)
		else:
			node = Layer.new(entry[0])
			if entry[1]:
				_moving.append(node)
		add_child(node)
		move_child(node, at)
		at += 1
		if node is Layer:
			node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_resized() -> void:
	for p in _props:
		p[0].queue_redraw()
		p[1].call(p[0])


## Where a drawn backdrop of size `pic` goes on a `screen`: it covers the
## whole screen and its ground line lands on `gy` (the scene's ground_y).
## Scenes stand their creatures from 62 % (Dino Tracks) to 90 % (Lava Jump)
## of the height, so the picture reaches well above and below its ground
## line; on a screen it does not fill both ways it is made a little bigger
## and its sides are cut evenly.
static func art_rect(pic: Vector2, screen: Vector2, gy: float) -> Rect2:
	var ground := ART_GROUND * pic.y / ART_SIZE.y
	var k := maxf(maxf(screen.x / pic.x, screen.y / pic.y),
		maxf(gy * screen.y / ground, (1.0 - gy) * screen.y / (pic.y - ground)))
	var sz := pic * k
	return Rect2(Vector2((screen.x - sz.x) / 2.0, gy * screen.y - ground * k), sz)


func _art_backdrop(ci: CanvasItem, art: Texture2D) -> void:
	ci.draw_texture_rect(art, art_rect(Vector2(art.get_size()), size, ground_y), false)


## The drift picture, placed like the backdrop and drawn twice side by side;
## its Prop slides one picture-width and starts over, so its left and right
## edges must meet.
func _art_drift(ci: CanvasItem, art: Texture2D) -> void:
	var r := art_rect(Vector2(art.get_size()), size, ground_y)
	ci.draw_texture_rect(art, r, false)
	ci.draw_texture_rect(art, Rect2(r.position + Vector2(r.size.x, 0), r.size), false)


func _art_slide(n: Node2D, art: Texture2D) -> void:
	var r := art_rect(Vector2(art.get_size()), size, ground_y)
	var k := r.size.x / art.get_width()
	n.position.x = -fmod(_t * ART_DRIFT_SPEED * k, r.size.x)


func _hill(ci: CanvasItem, y: float, color: Color, freq: float, amp: float, ph: float) -> void:
	var pts := PackedVector2Array()
	var w := size.x
	pts.append(Vector2(0, size.y))
	var x := 0.0
	while x <= w + 20:
		# kept above the bottom edge: in a small window the wave would cross it
		var top := y + sin(x * freq + ph) * amp + sin(x * freq * 2.3 + ph) * amp * 0.4
		pts.append(Vector2(x, minf(top, size.y - 1.0)))
		x += 20.0
	pts.append(Vector2(w, size.y))
	ci.draw_colored_polygon(pts, color)


func _drifting_clouds(ci: CanvasItem, color: Color, puffs: Array) -> void:
	var w := size.x
	var h := size.y
	for c in _clouds:
		var x := fmod(float(c[0]) * w + _t * float(c[3]), w + 300.0) - 150.0
		var y := float(c[1]) * h
		var s := float(c[2])
		for o in puffs:
			SoftShapes.disc(ci, Vector2(x + o[0] * s, y + o[1] * s), o[2] * s, color)


# --- meadow ---------------------------------------------------------------

func _meadow_sky(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# sky gradient (two bands are enough at this stage)
	ci.draw_rect(Rect2(0, 0, w, h), Color("#CDEBF7"))
	ci.draw_rect(Rect2(0, h * 0.35, w, h * 0.65), Color("#DDF2F7"))
	# sun
	SoftShapes.disc(ci, Vector2(w * 0.88, h * 0.14), 52, Color("#FFE38A"))
	SoftShapes.disc(ci, Vector2(w * 0.88, h * 0.14), 40, Color("#FFD23F"))


func _meadow_clouds(ci: CanvasItem) -> void:
	_drifting_clouds(ci, Color(1, 1, 1, 0.95), [[-40, 8, 32], [0, -6, 42], [42, 6, 30], [10, 14, 34]])


func _meadow_ground(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# far hills
	_hill(ci, h * 0.62, Color("#B9E3A0"), 0.004, 40.0, 0.0)
	_hill(ci, h * 0.7, Color("#A5D98C"), 0.006, 28.0, 2.0)
	# ground
	var gy := h * ground_y
	ci.draw_rect(Rect2(0, gy - 30, w, h - gy + 30), Color("#9BD47A"))
	_hill(ci, gy - 30, Color("#9BD47A"), 0.01, 12.0, 4.0)


func _meadow_flowers(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var gy := h * ground_y
	var petals := [Color("#F28DB2"), Color("#FFFFFF"), Color("#FFD23F"), Color("#7B61FF")]
	for f in _flowers:
		var fx := float(f[0]) * w
		var fy := gy - 20 + float(f[1]) * (h - gy + 10)
		var s := float(f[3]) * (0.7 + float(f[1]) * 0.5)
		var sway := sin(_t * 1.5 + fx * 0.05) * 2.0
		ci.draw_line(Vector2(fx, fy), Vector2(fx + sway, fy - 16 * s), Color("#5FA84A"), 3.0)
		var top := Vector2(fx + sway, fy - 16 * s)
		for k in 5:
			var a := TAU * k / 5.0
			SoftShapes.disc(ci, top + Vector2(cos(a), sin(a)) * 6 * s, 5 * s, petals[int(f[2])])
		SoftShapes.disc(ci, top, 4 * s, Color("#FF9A4D"))


# --- space ----------------------------------------------------------------

func _space_sky(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var bands := [Color("#1B1340"), Color("#241A55"), Color("#2E2268"), Color("#3A2C7A")]
	for i in bands.size():
		ci.draw_rect(Rect2(0, h * i / 4.0, w, h / 4.0 + 1), bands[i])


func _space_stars(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# twinkling stars
	for st in _stars:
		var a := 0.5 + 0.5 * sin(_t * 2.0 + float(st[3]))
		SoftShapes.disc(ci, Vector2(float(st[0]) * w, float(st[1]) * h), float(st[2]), Color(1, 1, 0.85, 0.35 + 0.65 * a))
	# shooting star (passes behind the planet)
	var sx := fmod(_t * 260.0, w + 600.0) - 300.0
	ci.draw_line(Vector2(sx, h * 0.08 + sx * 0.12), Vector2(sx - 90, h * 0.08 + (sx - 90) * 0.12), Color(1, 1, 1, 0.7), 3.0, true)


func _space_planet_ground(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# ringed planet
	var pc := Vector2(w * 0.82, h * 0.2)
	SoftShapes.disc(ci, pc, 62, Color("#F28DB2"))
	SoftShapes.disc(ci, pc + Vector2(-18, -16), 20, Color(1, 1, 1, 0.25))
	ci.draw_set_transform(pc, -0.3, Vector2(1.0, 0.28))
	ci.draw_arc(Vector2.ZERO, 105, 0, TAU, 48, Color("#FFD23F"), 9.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	SoftShapes.disc(ci, Vector2(w * 0.14, h * 0.16), 26, Color("#7BD389"))
	# moon ground with craters
	var gy := h * ground_y
	var pts := PackedVector2Array([Vector2(0, h)])
	var x := 0.0
	while x <= w + 20:
		pts.append(Vector2(x, gy - 30 + sin(x * 0.006) * 18.0))
		x += 20.0
	pts.append(Vector2(w, h))
	ci.draw_colored_polygon(pts, Color("#C9C3D9"))
	ci.draw_polyline(pts.slice(1, pts.size() - 1), Color("#8F86A8"), 4.0, true)
	for c in _craters:
		var cp := Vector2(float(c[0]) * w, gy + float(c[1]) * (h - gy) * 0.9)
		ci.draw_set_transform(cp, 0, Vector2(1.0, 0.4))
		SoftShapes.disc(ci, Vector2.ZERO, float(c[2]), Color("#ABA3C2"))
		ci.draw_arc(Vector2.ZERO, float(c[2]), PI, TAU, 16, Color("#8F86A8"), 3.0, true)
		ci.draw_set_transform(Vector2.ZERO)


# --- ocean ----------------------------------------------------------------

func _ocean_water(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var bands := [Color("#7FD3F0"), Color("#5BBDE4"), Color("#3FA2D4"), Color("#2C86BE")]
	for i in bands.size():
		ci.draw_rect(Rect2(0, h * i / 4.0, w, h / 4.0 + 1), bands[i])


func _ocean_swimmers(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# light rays (draw_primitive: no triangulation for 3–4 points)
	var ray := PackedColorArray([Color(1, 1, 1, 0.07)])
	for i in 5:
		var rx := w * (0.1 + i * 0.2) + sin(_t * 0.4 + i) * 30.0
		ci.draw_primitive(PackedVector2Array([Vector2(rx - 30, 0), Vector2(rx + 30, 0), Vector2(rx + 140, h * 0.8), Vector2(rx + 40, h * 0.8)]), ray, PackedVector2Array())
	# fish swimming across
	for f in _fish:
		var dir := float(f[4])
		var span := w + 200.0
		var fx := fmod(float(f[0]) * span + _t * float(f[2]), span) - 100.0
		if dir < 0:
			fx = w - fx
		var fy := float(f[1]) * h + sin(_t * 2.0 + float(f[0]) * 9.0) * 8.0
		var col: Color = f[3]
		ci.draw_set_transform(Vector2(fx, fy), 0, Vector2(dir, 1.0))
		ci.draw_primitive(PackedVector2Array([Vector2(-22, 0), Vector2(-38, -13), Vector2(-38, 13)]), PackedColorArray([col.darkened(0.15)]), PackedVector2Array())
		ci.draw_set_transform(Vector2(fx, fy), 0, Vector2(dir * 1.0, 0.62))
		SoftShapes.disc(ci, Vector2.ZERO, 26, col)
		ci.draw_set_transform(Vector2(fx, fy), 0, Vector2(dir, 1.0))
		SoftShapes.disc(ci, Vector2(12, -4), 4.5, Color.WHITE)
		SoftShapes.disc(ci, Vector2(13, -4), 2.5, UiKit.INK)
		ci.draw_set_transform(Vector2.ZERO)


## Surface shimmer, slid by _slide.
func _ocean_surface(ci: CanvasItem) -> void:
	var surf := PackedVector2Array()
	var x := 0.0
	while x <= size.x + TAU / 0.02 + 20:
		surf.append(Vector2(x, 14 + sin(x * 0.02) * 6.0))
		x += 20.0
	ci.draw_polyline(surf, Color(1, 1, 1, 0.55), 5.0, true)


func _ocean_sand(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var gy := h * ground_y
	var pts := PackedVector2Array([Vector2(0, h)])
	var x := 0.0
	while x <= w + 20:
		pts.append(Vector2(x, gy - 26 + sin(x * 0.008 + 1.0) * 14.0))
		x += 20.0
	pts.append(Vector2(w, h))
	ci.draw_colored_polygon(pts, Color("#F3DDA0"))
	ci.draw_polyline(pts.slice(1, pts.size() - 1), Color("#D9BC78"), 4.0, true)


func _ocean_weeds(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var gy := h * ground_y
	# swaying seaweed
	var greens := [Color("#3BAA6B"), Color("#58C27D"), Color("#2E8B57")]
	for wd in _weeds:
		var bx := float(wd[0]) * w
		var hh := float(wd[1])
		var col: Color = greens[int(wd[2])]
		# separate segments with round joints: a polyline call costs ~70 µs
		var prev := Vector2(bx, gy - 10)
		for k in range(1, 9):
			var t := k / 8.0
			var p := Vector2(bx + sin(_t * 1.3 + float(wd[3]) + t * 3.0) * 14.0 * t, gy - 10 - hh * t)
			ci.draw_line(prev, p, col, 12.0)
			SoftShapes.disc(ci, p, 6.0, col)
			prev = p
	# rising bubbles
	for b in _bubbles:
		var by := fmod(float(b[1]) * h - _t * float(b[3]) + h * 4.0, h)
		var bx2 := float(b[0]) * w + sin(_t * 2.0 + float(b[1]) * 20.0) * 6.0
		SoftShapes.ring(ci, Vector2(bx2, by), float(b[2]) + 1.0, Color(1, 1, 1, 0.6))
		SoftShapes.disc(ci, Vector2(bx2 - float(b[2]) * 0.35, by - float(b[2]) * 0.35), float(b[2]) * 0.25, Color(1, 1, 1, 0.6))


# --- dino valley ----------------------------------------------------------

func _dino_sky(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	ci.draw_rect(Rect2(0, 0, w, h), Color("#FFE2B8"))
	ci.draw_rect(Rect2(0, h * 0.3, w, h * 0.7), Color("#FFD59A"))
	# big low sun
	SoftShapes.disc(ci, Vector2(w * 0.78, h * 0.3), 90, Color("#FFB86B"))
	SoftShapes.disc(ci, Vector2(w * 0.78, h * 0.3), 70, Color("#FF9F4A"))
	# distant mountains
	var m := PackedVector2Array([Vector2(0, h * 0.62)])
	var peaks := [[0.0, 0.62], [0.12, 0.38], [0.26, 0.55], [0.4, 0.32], [0.55, 0.58], [0.7, 0.42], [0.86, 0.56], [1.0, 0.4]]
	for p in peaks:
		m.append(Vector2(float(p[0]) * w, float(p[1]) * h))
	m.append(Vector2(w, h))
	m.append(Vector2(0, h))
	ci.draw_colored_polygon(m, Color("#C9A27A"))


func _dino_walker(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# long-neck dinosaur silhouette strolling far away
	var dx := fmod(_t * 18.0, w + 400.0) - 200.0
	var dy := h * 0.6
	var sil := Color("#9A7B5C")
	ci.draw_set_transform(Vector2(dx, dy), 0, Vector2(1.0, 0.55))
	SoftShapes.disc(ci, Vector2.ZERO, 60, sil)
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_line(Vector2(dx + 40, dy - 10), Vector2(dx + 85, dy - 85), sil, 16.0, true)
	SoftShapes.disc(ci, Vector2(dx + 92, dy - 90), 14, sil)
	ci.draw_line(Vector2(dx - 50, dy + 5), Vector2(dx - 110, dy + 20), sil, 12.0, true)
	var step := sin(_t * 3.0) * 6.0
	for lx in [-30.0, -12.0, 18.0, 36.0]:
		ci.draw_line(Vector2(dx + lx, dy + 20), Vector2(dx + lx + step, dy + 52), sil, 11.0, true)


func _palm_top(px: float) -> Vector2:
	var base := Vector2(px * size.x, size.y * ground_y - 10)
	return base + Vector2(30 if px < 0.5 else -30, -260)


func _dino_ground(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# hills
	_hill(ci, h * 0.7, Color("#A0C25A"), 0.005, 26.0, 1.0)
	var gy := h * ground_y
	ci.draw_rect(Rect2(0, gy - 30, w, h - gy + 30), Color("#8DB548"))
	_hill(ci, gy - 30, Color("#8DB548"), 0.01, 10.0, 3.0)
	# palm trunks
	for px in [0.07, 0.93]:
		ci.draw_line(Vector2(px * w, gy - 10), _palm_top(px), Color("#8A5A35"), 22.0, true)
	# giant footprints on the ground
	for k in (4 if ground_props else 0):
		var fp := Vector2(w * (0.27 + k * 0.15), gy + 30 + (k % 2) * 34)
		ci.draw_set_transform(fp, 0, Vector2(1.0, 0.45))
		SoftShapes.disc(ci, Vector2.ZERO, 24, Color("#76A13A"))
		for tdx in [-20.0, 0.0, 20.0]:
			SoftShapes.disc(ci, Vector2(tdx, -34), 9, Color("#76A13A"))
		ci.draw_set_transform(Vector2.ZERO)


func _dino_plants(ci: CanvasItem) -> void:
	var w := size.x
	var gy := size.y * ground_y
	# palm fronds
	for px in [0.07, 0.93]:
		var top := _palm_top(px)
		for k in 5:
			var a := -PI + k * PI / 4.0 + sin(_t * 1.2 + k) * 0.06
			var tip := top + Vector2(cos(a), sin(a) * 0.5 + 0.35) * 120.0
			ci.draw_line(top, tip, Color("#3E9A4A"), 18.0, true)
		SoftShapes.disc(ci, top + Vector2(6, 14), 12, Color("#7A4E2A"))
	# ferns
	for fx in [0.2, 0.38, 0.62, 0.8]:
		var b := Vector2(fx * w, gy - 18)
		for k in 5:
			var a := -PI * 0.85 + k * PI * 0.175 + sin(_t + fx * 10.0) * 0.05
			ci.draw_line(b, b + Vector2(cos(a), sin(a)) * 60.0, Color("#4E9F3D"), 9.0, true)


# --- ice land -------------------------------------------------------------

func _ice_sky(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	ci.draw_rect(Rect2(0, 0, w, h), Color("#CFE8F7"))
	ci.draw_rect(Rect2(0, h * 0.4, w, h * 0.6), Color("#E3F2FB"))


func _ice_aurora(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	for k in 3:
		var pts := PackedVector2Array()
		var x := 0.0
		while x <= w + TAU / 0.006 + 24:
			pts.append(Vector2(x, h * (0.1 + k * 0.06) + sin(x * 0.006 + k) * 22.0))
			x += 24.0
		ci.draw_polyline(pts, [Color(0.5, 0.9, 0.7, 0.35), Color(0.6, 0.7, 1.0, 0.3), Color(0.9, 0.6, 1.0, 0.25)][k], 18.0, true)


func _ice_land(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# snowy mountains
	var m := PackedVector2Array([Vector2(0, h * 0.64)])
	for p in [[0.0, 0.64], [0.15, 0.36], [0.3, 0.6], [0.48, 0.3], [0.66, 0.58], [0.82, 0.4], [1.0, 0.6]]:
		m.append(Vector2(float(p[0]) * w, float(p[1]) * h))
	m.append(Vector2(w, h))
	m.append(Vector2(0, h))
	ci.draw_colored_polygon(m, Color("#A9CDE6"))
	for p in [[0.15, 0.36], [0.48, 0.3], [0.82, 0.4]]:
		var top := Vector2(float(p[0]) * w, float(p[1]) * h)
		ci.draw_colored_polygon(PackedVector2Array([top, top + Vector2(-48, 58), top + Vector2(-16, 46), top + Vector2(10, 62), top + Vector2(46, 52)]), Color.WHITE)
	# snow ground + shiny ice pond
	var gy := h * ground_y
	_hill(ci, gy - 30, Color("#F7FBFF"), 0.008, 12.0, 2.0)
	ci.draw_rect(Rect2(0, gy - 20, w, h - gy + 20), Color("#F7FBFF"))
	ci.draw_set_transform(Vector2(w * 0.5, gy + 40), 0, Vector2(1.0, 0.22))
	SoftShapes.disc(ci, Vector2.ZERO, w * 0.3, Color("#BFE3F5"))
	ci.draw_set_transform(Vector2.ZERO)
	for k in 3:
		var sx := w * (0.32 + k * 0.12)
		ci.draw_line(Vector2(sx, gy + 34), Vector2(sx + 50, gy + 30), Color(1, 1, 1, 0.85), 4.0, true)
	# snowman
	var sm := Vector2(w * 0.9, gy - 10)
	SoftShapes.disc(ci, sm + Vector2(0, -40), 44, Color.WHITE)
	SoftShapes.disc(ci, sm + Vector2(0, -112), 32, Color.WHITE)
	ci.draw_arc(sm + Vector2(0, -40), 44, 0, TAU, 32, Color("#A9CDE6"), 3.0, true)
	ci.draw_arc(sm + Vector2(0, -112), 32, 0, TAU, 32, Color("#A9CDE6"), 3.0, true)
	SoftShapes.disc(ci, sm + Vector2(-10, -120), 4, UiKit.INK)
	SoftShapes.disc(ci, sm + Vector2(10, -120), 4, UiKit.INK)
	ci.draw_colored_polygon(PackedVector2Array([sm + Vector2(0, -110), sm + Vector2(28, -106), sm + Vector2(0, -102)]), Color("#FF7A3D"))
	ci.draw_rect(Rect2(sm + Vector2(-24, -150), Vector2(48, 10)), UiKit.INK)
	ci.draw_rect(Rect2(sm + Vector2(-16, -180), Vector2(32, 32)), UiKit.INK)


func _ice_snow(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	# falling snow (reuses the star seeds)
	for st in _stars:
		var fx := float(st[0]) * w + sin(_t + float(st[3])) * 14.0
		var fy := fmod(float(st[1]) * h + _t * (20.0 + float(st[2]) * 10.0), h)
		SoftShapes.disc(ci, Vector2(fx, fy), float(st[2]) + 1.0, Color(1, 1, 1, 0.9))


# --- candy town -----------------------------------------------------------

const LOLLIPOPS := [0.08, 0.3, 0.72, 0.92]


func _candy_sky(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	ci.draw_rect(Rect2(0, 0, w, h), Color("#FFE3F1"))
	ci.draw_rect(Rect2(0, h * 0.35, w, h * 0.65), Color("#FFEFF7"))


func _candy_clouds(ci: CanvasItem) -> void:
	_drifting_clouds(ci, Color("#F7C6E0"), [[-40, 8, 32], [0, -6, 42], [42, 6, 30]])


func _candy_hills(ci: CanvasItem) -> void:
	var h := size.y
	_hill(ci, h * 0.6, Color("#C8A2F0"), 0.006, 34.0, 0.5)
	_hill(ci, h * 0.68, Color("#9FE0D0"), 0.008, 24.0, 2.5)


## Chocolate river, slid by _slide.
func _candy_river(ci: CanvasItem) -> void:
	var gy := size.y * ground_y
	var river := PackedVector2Array()
	var x := 0.0
	while x <= size.x + TAU / 0.01 + 20:
		river.append(Vector2(x, gy - 48 + sin(x * 0.01) * 4.0))
		x += 20.0
	ci.draw_polyline(river, Color("#7A4A2A"), 22.0, true)


## Jelly ground that wobbles a little, slid by _slide.
func _candy_jelly(ci: CanvasItem) -> void:
	var h := size.y
	var gy := h * ground_y
	var right := size.x + TAU / 0.012 + 20
	var pts := PackedVector2Array([Vector2(0, h)])
	var x := 0.0
	while x <= right:
		pts.append(Vector2(x, gy - 30 + sin(x * 0.012) * 5.0))
		x += 20.0
	pts.append(Vector2(x - 20.0, h))
	ci.draw_colored_polygon(pts, Color("#FFB3D1"))


func _lollipop_top(i: int) -> Vector2:
	return Vector2(float(LOLLIPOPS[i]) * size.x, size.y * ground_y - 210)


func _candy_trees(ci: CanvasItem) -> void:
	var w := size.x
	var gy := size.y * ground_y
	# sprinkles on the jelly
	for k in 14:
		var sx := fmod(k * 97.0, w)
		var sy := gy + 10 + (k % 4) * 22.0
		ci.draw_line(Vector2(sx, sy), Vector2(sx + 14, sy - 6), [Color("#FFD23F"), Color("#7BD389"), Color("#4D9DE0"), Color.WHITE][k % 4], 5.0, true)
	# lollipop trees (their swirls are separate turning layers)
	for i in LOLLIPOPS.size():
		var lx: float = LOLLIPOPS[i]
		var top := _lollipop_top(i)
		ci.draw_line(Vector2(lx * w, gy - 20), top, Color.WHITE, 10.0, true)
		SoftShapes.disc(ci, top, 52, [Color("#FF7A3D"), Color("#7B61FF"), Color("#2A9D8F"), Color("#E63946")][int(lx * 10) % 4])


func _candy_swirl(ci: CanvasItem) -> void:
	for k in 3:
		ci.draw_arc(Vector2.ZERO, 14.0 + k * 13.0, k, k + PI * 1.3, 18, Color(1, 1, 1, 0.75), 5.0, true)


# --- fire mountain --------------------------------------------------------

func _lava_mountain(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var bands := [Color("#3A1424"), Color("#5A1E2A"), Color("#83302C"), Color("#B5482E")]
	for i in bands.size():
		ci.draw_rect(Rect2(0, h * i / 4.0, w, h / 4.0 + 1), bands[i])
	# volcano
	var base_y := h * 0.66
	var vx := w * 0.62
	ci.draw_colored_polygon(PackedVector2Array([Vector2(vx - 380, base_y), Vector2(vx - 70, h * 0.22), Vector2(vx + 70, h * 0.22), Vector2(vx + 380, base_y)]), Color("#3B2A2E"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(vx - 70, h * 0.22), Vector2(vx + 70, h * 0.22), Vector2(vx + 40, h * 0.3), Vector2(vx - 20, h * 0.36), Vector2(vx - 50, h * 0.28)]), Color("#FF8A3D"))


func _lava_smoke(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var vx := w * 0.62
	# smoke puffs rising
	for k in 5:
		var ph := fmod(_t * 0.25 + k * 0.2, 1.0)
		var p := Vector2(vx + sin(ph * 6.0 + k) * 30.0, h * 0.2 - ph * h * 0.25)
		SoftShapes.disc(ci, p, 24.0 + ph * 40.0, Color(0.35, 0.3, 0.32, 0.55 * (1.0 - ph)))
	# glowing sparks
	for st in _stars:
		if float(st[0]) > 0.4:
			continue
		var ph := fmod(_t * (0.3 + float(st[2]) * 0.1) + float(st[3]), 1.0)
		var p := Vector2(vx + (float(st[0]) - 0.2) * 300.0 * ph, h * 0.22 - sin(ph * PI) * 120.0)
		SoftShapes.disc(ci, p, float(st[2]), Color(1.0, 0.75, 0.3, 1.0 - ph))


func _lava_ground(ci: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var gy := h * ground_y
	_hill(ci, gy - 30, Color("#4A3A3E"), 0.01, 12.0, 1.0)
	ci.draw_rect(Rect2(0, gy - 20, w, h - gy + 20), Color("#4A3A3E"))


## Glowing cracks and the lava pool; _pulse fades the whole Prop.
func _lava_cracks(ci: CanvasItem) -> void:
	var w := size.x
	var gy := size.y * ground_y
	for k in 5:
		var cx := w * (0.1 + k * 0.2)
		var crack := PackedVector2Array([Vector2(cx - 60, gy + 30), Vector2(cx - 20, gy + 44), Vector2(cx + 10, gy + 36), Vector2(cx + 60, gy + 52)])
		ci.draw_polyline(crack, Color(1.0, 0.5, 0.15), 7.0, true)
	ci.draw_set_transform(Vector2(w * 0.1, gy + 4), 0, Vector2(1.0, 0.28))
	SoftShapes.disc(ci, Vector2.ZERO, 110, Color(1.0, 0.45, 0.12))
	ci.draw_set_transform(Vector2.ZERO)


func _lava_bubbles(ci: CanvasItem) -> void:
	var w := size.x
	var gy := size.y * ground_y
	for k in 3:
		var ph := fmod(_t * 0.8 + k * 0.33, 1.0)
		SoftShapes.disc(ci, Vector2(w * 0.1 + (k - 1) * 50.0, gy - ph * 20.0), 8.0 * (1.0 - ph), Color(1.0, 0.75, 0.3, 1.0 - ph))
