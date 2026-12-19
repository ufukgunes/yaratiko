class_name CreatureFace
extends Node2D
## Procedurally drawn eyes + mouth ("stickers" until real art arrives).
## Eyes blink, pupils follow a target, mouth reacts to mood.
## All sizes are relative to face_width (local px).

const INK := Color("#2E2335")
const WHITE := Color("#FFFFFF")
const MOUTH_DARK := Color("#7A1F2B")
const TONGUE := Color("#F28DB2")
# colours of the coloured stickers; a colouring page draws them white
const GOLD := Color("#FFC93C")
const HEART_RED := Color("#E63946")
const CAT_IRIS := Color("#B9D84A")
const SCREEN := Color("#283445")
const SCREEN_GLOW := Color("#5CE1E6")
const MASK_RED := Color("#E63946")
const LENS := Color(0.75, 0.9, 1.0, 0.45)
const BEAK := Color("#FFA62B")
const BEAK_LOW := Color("#E88A12")
const LIPS := Color("#E8506A")
const SNOUT := Color("#F7A8C6")
const IVORY := Color("#FFF6DC")
const MUSTACHE := Color("#5B3A29")

## Mouths that are a plain mouth plus something that stays through every mood
## (eating, sleeping, "bleh"): the plain mouth under it.
const MOUTH_BASE := {"mustache": "smile", "snout": "smile", "whiskers": "cat", "tusks": "smile"}
## Plain mouths that open into a laugh when happy.
const LAUGHS := ["smile", "cat", "smirk", "wavy", "kiss"]
## Superhero mask, in face widths.
const MASK_SHAPE := [
	Vector2(-0.46, -0.03), Vector2(-0.4, -0.13), Vector2(-0.22, -0.16), Vector2(-0.07, -0.13),
	Vector2(0.0, -0.09), Vector2(0.07, -0.13), Vector2(0.22, -0.16), Vector2(0.4, -0.13),
	Vector2(0.46, -0.03), Vector2(0.39, 0.1), Vector2(0.22, 0.14), Vector2(0.07, 0.1),
	Vector2(0.0, 0.05), Vector2(-0.07, 0.1), Vector2(-0.22, 0.14), Vector2(-0.39, 0.1),
]

@export var eyes := "round"
@export var mouth := "smile"
@export var face_width := 100.0
## "", "happy", "eat", "sleep", "surprised", "yuck", "yawn"
var mood := ""
var blink := 0.0           # 0 open .. 1 closed
var look := Vector2.ZERO   # -1..1
var chew := 0.0            # 0..1 mouth opening while eating
var drowsy := false        # eyes half shut (a yawn)
var animate := true
## Colouring page: coloured fills (star pupils, beak, mask…) turn white.
var coloring := false

var _blink_timer := 2.0
var _googly := Vector2.ZERO
var _googly_v := Vector2.ZERO
var _look_target := Vector2.ZERO
var _last_sig := []

static var _star := PackedVector2Array()
static var _heart := PackedVector2Array()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if not animate:
		return
	_blink_timer -= delta
	if mood == "sleep":
		blink = move_toward(blink, 1.0, delta * 4.0)
	elif drowsy:
		blink = move_toward(blink, 0.6, delta * 6.0)
	elif _blink_timer <= 0.0:
		blink = move_toward(blink, 1.0, delta * 14.0)
		if blink >= 1.0:
			_blink_timer = randf_range(1.8, 4.5)
	else:
		blink = move_toward(blink, 0.0, delta * 10.0)
	look = look.lerp(_look_target, minf(1.0, delta * 8.0))
	# googly pupils: spring towards look with overshoot
	var target := look
	_googly_v += (target - _googly) * 60.0 * delta
	_googly_v *= exp(-5.0 * delta)
	_googly += _googly_v * delta
	# redraw only when something visible moved: look 1.0 ~ 0.1 * face_width px,
	# so these steps are ~0.3 px
	var step := Vector2.ONE * 3.0 / maxf(10.0, face_width)
	var sig := [snappedf(blink, 0.02), look.snapped(step), _googly.snapped(step),
		mood, snappedf(chew, 0.03), eyes, mouth, face_width, coloring]
	if sig != _last_sig:
		_last_sig = sig
		queue_redraw()


## Look at a global point (clamped).
func look_at_point(global_point: Vector2) -> void:
	var d := global_point - global_position
	var flip := signf(get_global_transform().get_scale().x)
	d.x *= flip
	_look_target = (d / 250.0).limit_length(1.0)


func look_ahead() -> void:
	_look_target = Vector2.ZERO


## Local area the eyes take up (brows, stalks, glasses and mask included).
func eye_rect() -> Rect2:
	var w := face_width
	var out := Rect2()
	var grow := 2.0 if eyes == "brows" else 1.55 if eyes in ["lashes", "glasses"] else 1.1
	for e in _eye_positions(w):
		var r: float = e[1] * grow
		var er := Rect2(e[0] - Vector2(r, r), Vector2(r, r) * 2.0)
		out = er if out.size == Vector2.ZERO else out.merge(er)
	match eyes:
		"mask", "glasses":
			out = out.merge(Rect2(-0.47 * w, -0.17 * w, 0.94 * w, 0.32 * w))
		"stalk":
			out = out.merge(Rect2(-0.1 * w, -0.08 * w, 0.2 * w, 0.1 * w))
	return out


## Local area the mouth takes up (snout, whiskers, mustache, tusks included).
func mouth_rect() -> Rect2:
	var mw := face_width * 0.16
	var c := Vector2(0, face_width * 0.3)
	var half := mw * (2.05 if mouth == "whiskers" else 1.3)
	var top := mw * (1.1 if mouth in ["snout", "mustache", "whiskers", "tusks", "beak"] else 0.45)
	return Rect2(c.x - half, c.y - top, half * 2.0, top + mw * 1.0)


## Textured disc: ~50x cheaper than draw_circle (see SoftShapes).
func _disc(c: Vector2, r: float, col: Color) -> void:
	SoftShapes.disc(self, c, r, col)


func _paint(col: Color) -> Color:
	return WHITE if coloring else col


## A filled outlined shape made from a unit outline (radius ~1).
func _shape(unit: PackedVector2Array, at: Vector2, size: float, col: Color, line: float) -> void:
	var pts: PackedVector2Array = Transform2D(0.0, Vector2(size, size), 0.0, at) * unit
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, INK, line, true)


static func _unit_star() -> PackedVector2Array:
	if _star.is_empty():
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			_star.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.48))
	return _star


static func _unit_heart() -> PackedVector2Array:
	if _heart.is_empty():
		for i in 28:
			var t := TAU * i / 28.0
			var x := 16.0 * pow(sin(t), 3)
			var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
			_heart.append(Vector2(x, -y - 2.5) / 16.0)
	return _heart


func _draw() -> void:
	var w := face_width
	var lw := maxf(2.0, w * 0.035)
	_draw_eyes(w, lw)
	_draw_mouth(w, lw)


func _eye_positions(w: float) -> Array:
	match eyes:
		"cyclops":
			return [[Vector2(0, -w * 0.02), w * 0.24]]
		"three":
			return [[Vector2(-w * 0.27, 0), w * 0.11], [Vector2(0, -w * 0.12), w * 0.12], [Vector2(w * 0.27, 0), w * 0.11]]
		"four":
			return [[Vector2(-w * 0.31, -w * 0.15), w * 0.075], [Vector2(-w * 0.15, w * 0.02), w * 0.12],
				[Vector2(w * 0.15, w * 0.02), w * 0.12], [Vector2(w * 0.31, -w * 0.15), w * 0.075]]
		"googly":
			return [[Vector2(-w * 0.21, -w * 0.02), w * 0.18], [Vector2(w * 0.21, 0), w * 0.16]]
		"big":
			return [[Vector2(-w * 0.22, 0), w * 0.19], [Vector2(w * 0.22, 0), w * 0.19]]
		"dot":
			return [[Vector2(-w * 0.18, 0), w * 0.07], [Vector2(w * 0.18, 0), w * 0.07]]
		"oval":
			return [[Vector2(-w * 0.12, -w * 0.02), w * 0.1], [Vector2(w * 0.12, -w * 0.02), w * 0.1]]
		"stalk":
			# the stalks sway with the googly spring
			var sway := _googly * w * 0.06
			return [[Vector2(-w * 0.22, -w * 0.5) + sway, w * 0.13], [Vector2(w * 0.22, -w * 0.5) + sway * 0.8, w * 0.13]]
		"glasses":
			return [[Vector2(-w * 0.2, 0), w * 0.12], [Vector2(w * 0.2, 0), w * 0.12]]
		"brows":
			return [[Vector2(-w * 0.2, w * 0.02), w * 0.13], [Vector2(w * 0.2, w * 0.02), w * 0.13]]
		"cat", "spiral":
			return [[Vector2(-w * 0.2, 0), w * 0.15], [Vector2(w * 0.2, 0), w * 0.15]]
		"robot":
			return [[Vector2(-w * 0.2, 0), w * 0.13], [Vector2(w * 0.2, 0), w * 0.13]]
		"mask":
			return [[Vector2(-w * 0.19, 0), w * 0.1], [Vector2(w * 0.19, 0), w * 0.1]]
	return [[Vector2(-w * 0.2, 0), w * 0.14], [Vector2(w * 0.2, 0), w * 0.14]]


func _draw_eyes(w: float, lw: float) -> void:
	if eyes == "none":
		return
	var happy_closed := mood == "happy"
	var list := _eye_positions(w)
	match eyes:
		"mask":
			_draw_mask(w, lw)
		"stalk":
			for e in list:
				_draw_stalk(e[0], w, lw)
		"glasses":
			if not coloring:
				for e in list:
					_disc(e[0], e[1] * 1.45, LENS)
	for e in list:
		var c: Vector2 = e[0]
		var r: float = e[1]
		var closed := blink
		if eyes == "sleepy":
			closed = maxf(closed, 0.45)
		if mood == "yuck":
			# squeezed > < eyes
			var sx := -1.0 if c.x < 0.0 else 1.0
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7 * sx, -r * 0.5), c + Vector2(r * 0.5 * sx, 0), c + Vector2(-r * 0.7 * sx, r * 0.5)]), INK, lw * 1.3, true)
			continue
		var winking := eyes == "wink" and c.x < 0.0
		if happy_closed or winking or closed > 0.85:
			# closed eye: a curve (^ when happy or winking, u when sleeping/blinking)
			var up := happy_closed or winking
			var pts := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				var x := lerpf(-r, r, t)
				var y := -sin(t * PI) * r * 0.45 if up else sin(t * PI) * r * 0.3
				pts.append(c + Vector2(x, y))
			draw_polyline(pts, INK, lw * 1.3, true)
			if eyes == "lashes":
				for i in [2, 4, 6]:
					var p: Vector2 = pts[i]
					var out := Vector2((i - 4) * r * 0.1, -r * 0.38 if up else r * 0.34)
					draw_line(p, p + out, INK, lw * 0.8, true)
			continue
		match eyes:
			"dot":
				draw_set_transform(c + look * r * 0.6, 0, Vector2(1, 1.0 - closed))
				_disc(Vector2.ZERO, r, INK)
				_disc(Vector2(-r * 0.3, -r * 0.35), r * 0.3, WHITE)
				draw_set_transform(Vector2.ZERO)
			"oval":
				# classic cartoon eyes: black ovals, the whole oval looks around
				draw_set_transform(c + look * r * 0.3, 0, Vector2(0.72, 1.3 * (1.0 - closed)))
				_disc(Vector2.ZERO, r, INK)
				_disc(Vector2(-r * 0.32, -r * 0.42), r * 0.34, WHITE)
				draw_set_transform(Vector2.ZERO)
			"cat":
				_draw_cat_eye(c, r, closed, lw)
			"robot":
				_draw_robot_eye(c, r, closed, lw)
			_:
				_draw_round_eye(c, r, closed, lw)
		if eyes == "sleepy":
			# heavy lid line
			draw_line(c + Vector2(-r, -r * 0.1), c + Vector2(r, -r * 0.1), INK, lw, true)
	match eyes:
		"glasses":
			_draw_glasses(list, w, lw)
		"brows":
			_draw_brows(list, lw)


## White eye with a pupil (round, star, heart or a spiral) that looks around.
func _draw_round_eye(c: Vector2, r: float, closed: float, lw: float) -> void:
	draw_set_transform(c, 0, Vector2(1, 1.0 - closed))
	_disc(Vector2.ZERO, r + lw * 0.5, INK)
	_disc(Vector2.ZERO, r - lw * 0.5, WHITE)
	if eyes == "spiral":
		# a dizzy spiral that turns as the creature looks around
		var pts := PackedVector2Array()
		var turn := look.x * 2.5 + look.y
		for i in 33:
			var t := float(i) / 32.0
			var a := turn + t * TAU * 2.5
			pts.append(Vector2(cos(a), sin(a)) * r * 0.82 * t)
		draw_polyline(pts, INK, lw * 0.9, true)
	else:
		var pr := r * (0.62 if eyes == "big" else 0.5)
		# how far the pupil reaches from its centre: it stays inside the white
		var reach := pr * (1.25 if eyes == "star" else 1.1 if eyes == "heart" else 1.0)
		var lk := (_googly if eyes == "googly" else look) * (r - reach) * 0.9
		match eyes:
			"star":
				_shape(_unit_star(), lk, pr * 1.25, _paint(GOLD), lw * 0.5)
			"heart":
				_shape(_unit_heart(), lk, pr * 1.1, _paint(HEART_RED), lw * 0.5)
			_:
				_disc(lk, pr, INK)
		_disc(lk + Vector2(-pr * 0.35, -pr * 0.4), pr * 0.32, WHITE)
		if eyes == "big":
			_disc(lk + Vector2(pr * 0.35, pr * 0.3), pr * 0.15, WHITE)
	if eyes == "lashes":
		# three lashes on the outer top of each eye
		var side := -1.0 if c.x < 0.0 else 1.0
		for a in [0.42, 0.62, 0.82]:
			var d := Vector2(-cos(a * PI) * side, -sin(a * PI))
			draw_line(d * (r + lw * 0.3), d * (r * 1.42 + lw), INK, lw * 0.8, true)
	draw_set_transform(Vector2.ZERO)


## Yellow-green eye with an upright slit.
func _draw_cat_eye(c: Vector2, r: float, closed: float, lw: float) -> void:
	var sy := 1.0 - closed
	var lk := look * r * 0.3
	var at := c + Vector2(lk.x, lk.y * 0.82 * sy)
	draw_set_transform(c, 0, Vector2(1, 0.82 * sy))
	_disc(Vector2.ZERO, r + lw * 0.5, INK)
	_disc(Vector2.ZERO, r - lw * 0.5, _paint(CAT_IRIS))
	draw_set_transform(at, 0, Vector2(0.24, 0.78 * sy))
	_disc(Vector2.ZERO, r * 0.85, INK)
	draw_set_transform(at, 0, Vector2(1, sy))
	_disc(Vector2(-r * 0.3, -r * 0.32), r * 0.16, WHITE)
	draw_set_transform(Vector2.ZERO)


## Square screen with a glowing square pupil.
func _draw_robot_eye(c: Vector2, r: float, closed: float, lw: float) -> void:
	var lk := look * r * 0.32
	var p := r * 0.42
	draw_set_transform(c, 0, Vector2(1, 1.0 - closed))
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0).grow(lw * 0.5), INK)
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0).grow(-lw * 0.5), _paint(SCREEN))
	var pupil := Rect2(lk - Vector2(p, p), Vector2(p, p) * 2.0)
	draw_rect(pupil, _paint(SCREEN_GLOW))
	if coloring:
		draw_rect(pupil, INK, false, lw * 0.6)
	else:
		draw_rect(Rect2(lk - Vector2(p, p) * 0.7, Vector2(p, p) * 0.55), WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_mask(w: float, lw: float) -> void:
	var pts := PackedVector2Array()
	for v in MASK_SHAPE:
		pts.append(v * w)
	draw_colored_polygon(pts, _paint(MASK_RED))
	pts.append(pts[0])
	draw_polyline(pts, INK, lw, true)


func _draw_stalk(tip: Vector2, w: float, lw: float) -> void:
	var side := signf(tip.x)
	var base := Vector2(side * w * 0.09, -w * 0.06)
	var ctrl := Vector2(side * w * 0.08, -w * 0.32)
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(base.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t))
	draw_polyline(pts, INK, lw * 1.6, true)


func _draw_glasses(list: Array, w: float, lw: float) -> void:
	var rr: float = list[0][1] * 1.45
	var l: Vector2 = list[0][0]
	var r: Vector2 = list[1][0]
	for c in [l, r]:
		draw_arc(c, rr, 0.0, TAU, 28, INK, lw * 1.1, true)
	var a := l + Vector2(rr, 0)
	var b := r - Vector2(rr, 0)
	draw_polyline(PackedVector2Array([a, a.lerp(b, 0.5) - Vector2(0, rr * 0.22), b]), INK, lw * 1.1, true)
	draw_line(l - Vector2(rr, 0), l - Vector2(rr + w * 0.08, w * 0.04), INK, lw * 1.1, true)
	draw_line(r + Vector2(rr, 0), r + Vector2(rr + w * 0.08, -w * 0.04), INK, lw * 1.1, true)


func _draw_brows(list: Array, lw: float) -> void:
	var lift := 0.0
	match mood:
		"surprised":
			lift = 0.35
		"yawn":
			lift = 0.25
		"happy":
			lift = 0.15
		"yuck":
			lift = -0.15
	for e in list:
		var c: Vector2 = e[0]
		var r: float = e[1]
		var y := c.y - r * (1.5 + lift)
		var pts := PackedVector2Array()
		for i in 7:
			var t := float(i) / 6.0
			pts.append(Vector2(c.x + lerpf(-r, r, t), y - sin(t * PI) * r * 0.3))
		draw_polyline(pts, INK, lw * 1.7, true)


func _draw_mouth(w: float, lw: float) -> void:
	if mouth == "none":
		return
	var c := Vector2(0, w * 0.3)
	var mw := w * 0.16
	match mouth:
		"beak":
			_draw_beak(c, mw, lw)
			return
		"robot":
			_draw_robot_mouth(c, mw, lw)
			return
	var m: String = MOUTH_BASE.get(mouth, mouth)
	if mood == "eat":
		_draw_open_mouth(c, mw * 0.8, mw * (0.15 + chew * 0.8), lw, false)
	elif mood == "sleep":
		_disc(c, mw * 0.25 + lw * 0.4, INK)
		_disc(c, mw * 0.25 - lw * 0.4, MOUTH_DARK)
	elif mood == "yawn":
		_draw_yawn(c, mw, lw)
	elif mood == "yuck":
		# wobbly "bleh" mouth with the tongue out
		var pts := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			pts.append(c + Vector2(lerpf(-mw, mw, t), sin(t * TAU * 1.5) * mw * 0.18))
		var tc := c + Vector2(mw * 0.3, mw * 0.32)
		_disc(tc, mw * 0.34, _paint(TONGUE))
		draw_arc(tc, mw * 0.34, 0, PI, 12, INK, lw * 0.8, true)
		draw_polyline(pts, INK, lw * 1.2, true)
	else:
		if mood == "surprised":
			m = "o"
		elif mood == "happy" and m in LAUGHS:
			m = "open"
		_draw_plain_mouth(m, c, mw, lw)
	match mouth:
		"mustache":
			_draw_mustache(c, mw, lw)
		"snout":
			_draw_snout(c, mw, lw)
		"whiskers":
			_draw_whiskers(c, mw, lw)
		"tusks":
			_draw_tusks(c, mw, lw)


func _draw_plain_mouth(m: String, c: Vector2, mw: float, lw: float) -> void:
	match m:
		"smile":
			draw_arc(c - Vector2(0, mw * 0.5), mw, PI * 0.15, PI * 0.85, 16, INK, lw * 1.2, true)
		"open":
			_draw_open_mouth(c, mw, mw * 0.9, lw, true)
		"tongue":
			draw_arc(c - Vector2(0, mw * 0.5), mw, PI * 0.15, PI * 0.85, 16, INK, lw * 1.2, true)
			var tc := c + Vector2(mw * 0.2, mw * 0.55)
			_disc(tc, mw * 0.35, _paint(TONGUE))
			draw_arc(tc, mw * 0.35, 0, PI, 12, INK, lw * 0.8, true)
		"teeth":
			var rect := Rect2(c - Vector2(mw * 1.1, mw * 0.25), Vector2(mw * 2.2, mw * 0.7))
			draw_rect(rect, MOUTH_DARK)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45)), WHITE)
			for i in range(1, 4):
				var x := rect.position.x + rect.size.x * i / 4.0
				draw_line(Vector2(x, rect.position.y), Vector2(x, rect.position.y + rect.size.y * 0.45), INK, lw * 0.6)
			draw_rect(rect, INK, false, lw)
		"o":
			draw_set_transform(c, 0, Vector2(0.8, 1.0))
			_disc(Vector2.ZERO, mw * 0.45 + lw * 0.5, INK)
			_disc(Vector2.ZERO, mw * 0.45 - lw * 0.5, MOUTH_DARK)
			draw_set_transform(Vector2.ZERO)
		"cat":
			draw_arc(c + Vector2(-mw * 0.4, -mw * 0.2), mw * 0.4, 0, PI, 12, INK, lw * 1.1, true)
			draw_arc(c + Vector2(mw * 0.4, -mw * 0.2), mw * 0.4, 0, PI, 12, INK, lw * 1.1, true)
		"fang":
			draw_arc(c - Vector2(0, mw * 0.5), mw, PI * 0.15, PI * 0.85, 16, INK, lw * 1.2, true)
			var f0 := c + Vector2(mw * 0.2, mw * 0.4)
			var tri := PackedVector2Array([f0, f0 + Vector2(mw * 0.42, -mw * 0.07), f0 + Vector2(mw * 0.25, mw * 0.5)])
			draw_colored_polygon(tri, WHITE)
			draw_polyline(PackedVector2Array([tri[0], tri[2], tri[1]]), INK, lw * 0.7, true)
		"grin", "gap":
			_draw_grin(c, mw, lw, m == "gap")
		"buck":
			# bunny teeth under a flat smile
			for x: float in [-mw * 0.36, mw * 0.02]:
				var tooth := Rect2(x, c.y + mw * 0.05, mw * 0.34, mw * 0.55)
				draw_rect(tooth, WHITE)
				draw_rect(tooth, INK, false, lw * 0.7)
			draw_arc(c - Vector2(0, mw * 1.1), mw * 1.25, PI * 0.28, PI * 0.72, 12, INK, lw * 1.2, true)
		"wavy":
			var pts := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				pts.append(c + Vector2(lerpf(-mw, mw, t), sin(t * TAU * 2.0) * mw * 0.13 + mw * 0.1))
			draw_polyline(pts, INK, lw * 1.2, true)
		"kiss":
			var k := c + Vector2(mw * 0.15, mw * 0.12)
			_shape(_unit_heart(), k, mw * 0.5, _paint(LIPS), lw * 0.8)
			draw_line(k + Vector2(-mw * 0.2, mw * 0.04), k + Vector2(mw * 0.2, mw * 0.04), INK, lw * 0.6, true)
		"zigzag":
			_draw_monster_grin(c, mw, lw)
		"smirk":
			var pts := PackedVector2Array()
			for i in 11:
				var t := float(i) / 10.0
				pts.append(c + Vector2(lerpf(-mw * 0.8, mw * 0.9, t), sin(t * PI * 0.8) * mw * 0.3 - t * t * mw * 0.35 + mw * 0.05))
			draw_polyline(pts, INK, lw * 1.2, true)
			var e: Vector2 = pts[pts.size() - 1]
			draw_line(e + Vector2(-mw * 0.04, -mw * 0.14), e + Vector2(mw * 0.1, mw * 0.1), INK, lw * 0.8, true)


## A big yawn: a tall dark oval, the tongue at its bottom.
func _draw_yawn(c: Vector2, mw: float, lw: float) -> void:
	var rx := mw * 0.66
	var ry := mw * 0.95
	var o := c + Vector2(0, ry * 0.2)
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(o + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, MOUTH_DARK)
	_disc(o + Vector2(0, ry * 0.5), rx * 0.6, _paint(TONGUE))
	pts.append(pts[0])
	draw_polyline(pts, INK, lw, true)


func _draw_open_mouth(c: Vector2, mw: float, depth: float, lw: float, with_tongue: bool) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		pts.append(c + Vector2(lerpf(-mw, mw, t), sin(t * PI) * depth - depth * 0.25))
	draw_colored_polygon(pts, MOUTH_DARK)
	if with_tongue and depth > mw * 0.4:
		_disc(c + Vector2(0, depth * 0.5), mw * 0.4, _paint(TONGUE))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, INK, lw, true)


## Wide toothy grin; with a gap where a front tooth fell out.
func _draw_grin(c: Vector2, mw: float, lw: float, gap: bool) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var mid := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var x := lerpf(-mw * 1.15, mw * 1.15, t)
		top.append(c + Vector2(x, sin(t * PI) * mw * 0.15 - mw * 0.3))
		bottom.append(c + Vector2(x, sin(t * PI) * mw * 1.05 - mw * 0.3))
		mid.append(top[i].lerp(bottom[i], 0.5))
	var shape := top.duplicate()
	for i in range(12, -1, -1):
		shape.append(bottom[i])
	draw_colored_polygon(shape, WHITE)
	if gap:
		draw_colored_polygon(PackedVector2Array([top[6], top[7], top[8], top[9], mid[9], mid[8], mid[7], mid[6]]), MOUTH_DARK)
	draw_polyline(mid, INK, lw * 0.5, true)
	for i in [3, 6, 9]:
		draw_line(top[i], bottom[i], INK, lw * 0.5, true)
	shape.append(shape[0])
	draw_polyline(shape, INK, lw * 0.8, true)


## Friendly monster: wide open mouth with pointy teeth top and bottom.
func _draw_monster_grin(c: Vector2, mw: float, lw: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		pts.append(c + Vector2(lerpf(-mw * 1.2, mw * 1.2, t), sin(t * PI) * mw * 0.95 - mw * 0.25))
	draw_colored_polygon(pts, MOUTH_DARK)
	var top_y := c.y - mw * 0.25
	for k in 4:
		var x := lerpf(-mw * 0.8, mw * 0.4, k / 3.0)
		_tooth(PackedVector2Array([Vector2(x, top_y), Vector2(x + mw * 0.4, top_y), Vector2(x + mw * 0.2, top_y + mw * 0.34)]), lw)
	for x: float in [-mw * 0.5, 0.0, mw * 0.5]:
		var t := (x + mw * 1.2) / (mw * 2.4)
		var by := c.y + sin(t * PI) * mw * 0.95 - mw * 0.25
		_tooth(PackedVector2Array([Vector2(x - mw * 0.17, by), Vector2(x + mw * 0.17, by), Vector2(x, by - mw * 0.3)]), lw)
	pts.append(pts[0])
	draw_polyline(pts, INK, lw * 0.8, true)


func _tooth(tri: PackedVector2Array, lw: float) -> void:
	draw_colored_polygon(tri, WHITE)
	tri.append(tri[0])
	draw_polyline(tri, INK, lw * 0.5, true)


## Front-facing bird beak; opens to eat, laugh, gasp and say "bleh".
func _draw_beak(c: Vector2, mw: float, lw: float) -> void:
	var open := 0.0
	match mood:
		"eat":
			open = 0.15 + chew * 0.8
		"surprised":
			open = 0.85
		"yawn":
			open = 1.0
		"happy":
			open = 0.55
		"yuck":
			open = 0.5
	var top := c + Vector2(0, -mw * 0.45)
	var drop := open * mw * 0.55
	var low := PackedVector2Array([top + Vector2(-mw * 0.5, mw * 0.25 + drop), top + Vector2(mw * 0.5, mw * 0.25 + drop), top + Vector2(0, mw * 0.85 + drop)])
	if open > 0.0:
		draw_colored_polygon(PackedVector2Array([top + Vector2(-mw * 0.55, mw * 0.2), top + Vector2(mw * 0.55, mw * 0.2), low[1], low[2], low[0]]), MOUTH_DARK)
		if mood == "yuck":
			_disc(low[2] + Vector2(mw * 0.12, -mw * 0.05), mw * 0.22, _paint(TONGUE))
	draw_colored_polygon(low, _paint(BEAK_LOW))
	low.append(low[0])
	draw_polyline(low, INK, lw * 0.8, true)
	var up := PackedVector2Array([top + Vector2(-mw * 0.75, 0), top + Vector2(mw * 0.75, 0), top + Vector2(0, mw * 0.7)])
	draw_colored_polygon(up, _paint(BEAK))
	up.append(up[0])
	draw_polyline(up, INK, lw * 0.8, true)
	for s in [-1.0, 1.0]:
		_disc(top + Vector2(s * mw * 0.2, mw * 0.14), mw * 0.05, INK)


## LED grill; its height follows chewing, it squeezes into a line asleep.
func _draw_robot_mouth(c: Vector2, mw: float, lw: float) -> void:
	var hw := mw * 1.05
	var h := mw * 0.62
	match mood:
		"eat":
			h = mw * (0.3 + chew * 0.7)
		"sleep":
			h = mw * 0.16
		"surprised":
			hw = mw * 0.45
			h = mw * 0.7
		"yawn":
			hw = mw * 0.5
			h = mw * 0.95
		"happy":
			h = mw * 0.75
	var rect := Rect2(c.x - hw, c.y - h * 0.5, hw * 2.0, h)
	draw_rect(rect.grow(lw * 0.5), INK)
	draw_rect(rect.grow(-lw * 0.5), _paint(SCREEN))
	var glow := _paint(SCREEN_GLOW)
	if mood == "happy" and not coloring:
		glow = glow.lightened(0.4)
	if mood == "yuck":
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(Vector2(lerpf(rect.position.x + lw, rect.end.x - lw, i / 8.0), c.y + (h * 0.22 if i % 2 == 0 else -h * 0.22)))
		draw_polyline(pts, glow if not coloring else INK, lw * 0.7, true)
	elif mood != "sleep":
		var n := 5 if hw > mw * 0.6 else 2
		var bw := rect.size.x / n * 0.5
		for i in n:
			var x := rect.position.x + rect.size.x * (i + 0.5) / n
			var bar := Rect2(x - bw * 0.5, rect.position.y + lw * 1.2, bw, maxf(1.0, h - lw * 2.4))
			draw_rect(bar, glow)
			if coloring:
				draw_rect(bar, INK, false, lw * 0.4)


func _draw_mustache(c: Vector2, mw: float, lw: float) -> void:
	for s in [-1.0, 1.0]:
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var x: float = s * (mw * 0.04 + t * mw * 1.25)
			var y := c.y - mw * 0.45 + sin(t * PI) * mw * 0.1 - t * t * t * mw * 0.45
			var h := mw * 0.26 * (1.0 - t * 0.85)
			upper.append(Vector2(x, y - h * 0.6))
			lower.append(Vector2(x, y + h))
		lower.reverse()
		upper.append_array(lower)
		draw_colored_polygon(upper, _paint(MUSTACHE))
		upper.append(upper[0])
		draw_polyline(upper, INK, lw * 0.7, true)


func _draw_snout(c: Vector2, mw: float, lw: float) -> void:
	var s := c + Vector2(0, -mw * 0.62)
	draw_set_transform(s, 0, Vector2(1, 0.68))
	_disc(Vector2.ZERO, mw * 0.62 + lw * 0.5, INK)
	_disc(Vector2.ZERO, mw * 0.62 - lw * 0.5, _paint(SNOUT))
	for k in [-1.0, 1.0]:
		draw_set_transform(s + Vector2(k * mw * 0.22, 0), 0, Vector2(0.6, 1))
		_disc(Vector2.ZERO, mw * 0.13, INK)
	draw_set_transform(Vector2.ZERO)


func _draw_whiskers(c: Vector2, mw: float, lw: float) -> void:
	var n := c + Vector2(0, -mw * 0.45)
	_shape(PackedVector2Array([Vector2(-1, -0.55), Vector2(1, -0.55), Vector2(0, 0.6)]), n, mw * 0.18, _paint(TONGUE), lw * 0.6)
	for s in [-1.0, 1.0]:
		for k in [-1.0, 0.0, 1.0]:
			draw_line(Vector2(s * mw * 0.95, c.y - mw * 0.2 + k * mw * 0.16), Vector2(s * mw * 2.0, c.y - mw * 0.3 + k * mw * 0.38), INK, lw * 0.6, true)


func _draw_tusks(c: Vector2, mw: float, lw: float) -> void:
	for s in [-1.0, 1.0]:
		var b := c + Vector2(s * mw * 0.62, mw * 0.28)
		var tri := PackedVector2Array([b + Vector2(-s * mw * 0.18, 0), b + Vector2(s * mw * 0.17, 0), b + Vector2(s * mw * 0.15, -mw * 0.8)])
		draw_colored_polygon(tri, _paint(IVORY))
		tri.append(tri[0])
		draw_polyline(tri, INK, lw * 0.7, true)
