class_name FakeDrawings
extends RefCounted
## Synthetic, deliberately imperfect "child drawings" for pipeline tests:
## wobbly outlines, gaps, overshoot, off-centre placement.

var rng := RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


func wobbly_blob(c: Vector2, r: Vector2, wobble: float = 0.12, gap_deg: float = 0.0, n: int = 60) -> Array:
	var pts: Array = []
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var start := deg_to_rad(gap_deg * 0.5)
	var overshoot := 0.0 if gap_deg > 0.0 else rng.randf_range(0.05, 0.3)
	var end := TAU - deg_to_rad(gap_deg * 0.5) + overshoot
	for i in n + 1:
		var a := lerpf(start, end, float(i) / n)
		var k := 1.0 + wobble * (0.6 * sin(a * 3.0 + ph1) + 0.4 * sin(a * 5.0 + ph2))
		var jitter := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.004
		pts.append([c.x + cos(a) * r.x * k + jitter.x, c.y + sin(a) * r.y * k + jitter.y])
	return pts


func stroke(pts: Array, col: String, w: float = 0.03) -> Dictionary:
	return {"brush": "round", "color": col, "width": w, "points": pts}


func fill(seed: Vector2, col: String) -> Dictionary:
	return {"brush": "fill", "color": col, "seed": [seed.x, seed.y]}


func filled_blob(c: Vector2, r: Vector2, line: String, fill_col: String, wobble: float = 0.12, gap: float = 0.0) -> Array:
	return [stroke(wobbly_blob(c, r, wobble, gap), line, 0.03), fill(c, fill_col)]


func spots(c: Vector2, r: float, col: String, count: int) -> Array:
	var out: Array = []
	for i in count:
		var p := c + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))
		out.append(stroke([[p.x, p.y], [p.x + 0.01, p.y + 0.005]], col, 0.05))
	return out


func scribble_line(a: Vector2, b: Vector2, col: String, w: float) -> Dictionary:
	var pts: Array = []
	for i in 13:
		var t := i / 12.0
		var p := a.lerp(b, t) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.012
		pts.append([p.x, p.y])
	return stroke(pts, col, w)


func creature(skel: String, palette_i: int) -> Dictionary:
	var cols := [["#2E2335", "#7BD389"], ["#2E2335", "#FF7A3D"], ["#7B61FF", "#F28DB2"], ["#2A9D8F", "#4D9DE0"], ["#A0522D", "#FFD23F"]]
	var c: Array = cols[palette_i % cols.size()]
	var data := GameData.new_creature(skel)
	data["name"] = GameData.random_name(rng)
	var parts := {}
	var body: Array = filled_blob(Vector2(0.5, 0.52), Vector2(rng.randf_range(0.25, 0.38), rng.randf_range(0.22, 0.34)), c[0], c[1], 0.15, rng.randf_range(0.0, 8.0))
	body.append_array(spots(Vector2(0.5, 0.55), 0.12, c[0], 3))
	parts["body"] = {"strokes": body}
	match skel:
		"biped", "quadruped", "flyer":
			parts["head"] = {"strokes": filled_blob(Vector2(0.45, 0.5), Vector2(0.28, 0.25), c[0], c[1], 0.1)}
	match skel:
		"biped", "quadruped":
			parts["leg"] = {"strokes": [scribble_line(Vector2(0.5, 0.15), Vector2(0.52, 0.8), c[0], 0.14), scribble_line(Vector2(0.5, 0.8), Vector2(0.64, 0.82), c[0], 0.12)]}
	if skel == "biped":
		parts["arm"] = {"strokes": [scribble_line(Vector2(0.15, 0.5), Vector2(0.8, 0.45), c[0], 0.09)]}
	if skel == "quadruped":
		var tail_pts: Array = []
		for i in 15:
			var t := i / 14.0
			tail_pts.append([0.85 - t * 0.7, 0.5 - sin(t * PI * 2.0) * 0.12])
		parts["tail"] = {"strokes": [stroke(tail_pts, c[0], 0.07)]}
	if skel == "swimmer":
		var tp: Array = []
		for i in 15:
			var t := i / 14.0
			tp.append([0.85 - t * 0.7, 0.5 - sin(t * PI * 2.0) * 0.12])
		parts["tail"] = {"strokes": [stroke(tp, c[0], 0.09)]}
		parts["fin"] = {"strokes": PartRenderer.default_ops("fin", Color(c[0]))}
	if skel == "flyer":
		parts["wing"] = {"strokes": filled_blob(Vector2(0.5, 0.5), Vector2(0.35, 0.2), c[0], "#FFFFFF", 0.2)}
	data["parts"] = parts
	data["face"]["eyes"] = GameData.EYES[rng.randi() % GameData.EYES.size()]
	data["face"]["mouth"] = GameData.MOUTHS[rng.randi() % GameData.MOUTHS.size()]
	return data
