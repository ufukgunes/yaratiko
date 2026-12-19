class_name FamilyEgg
extends Node2D
## The egg two creatures make together. It wobbles, spotted in both parents'
## colours; every tap cracks it a bit more and the third tap hatches it.

signal hatched

const TAPS := 3
const W := 110.0
const H := 140.0

var colors: Array = [Color("#FFD23F"), Color("#7BD389")]
var cracks := 0
var _t := 0.0
var _kick := 0.0
var _spots: Array = []
var _crack_lines: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(colors))
	for i in 9:
		var p := Vector2(rng.randf_range(-0.7, 0.7) * W * 0.5, rng.randf_range(-0.85, 0.6) * H * 0.5)
		_spots.append([p, rng.randf_range(9.0, 17.0), colors[i % colors.size()]])


func hit_test(global_pos: Vector2) -> bool:
	var p := to_local(global_pos)
	return absf(p.x) < W * 0.65 and p.y > -H * 1.05 and p.y < H * 0.1


## Returns true when this tap hatched the egg.
func tap() -> bool:
	if cracks >= TAPS:
		return false
	cracks += 1
	_kick = 1.0
	UiKit.sound("crack", 0.9 + cracks * 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = cracks * 31
	var start := Vector2(rng.randf_range(-0.3, 0.3) * W, -H * 0.55)
	var pts := PackedVector2Array([start])
	for i in 4:
		start += Vector2(rng.randf_range(10, 20) * (1 if i % 2 == 0 else -1), rng.randf_range(6, 14))
		pts.append(start)
	_crack_lines.append(pts)
	queue_redraw()
	if cracks >= TAPS:
		hatched.emit()
		return true
	return false


func _process(delta: float) -> void:
	_t += delta
	_kick = maxf(0.0, _kick - delta * 2.5)
	# gentle idle rock, a big shake right after each tap
	rotation = sin(_t * 2.2) * 0.06 + sin(_t * 28.0) * 0.18 * _kick
	queue_redraw()


func _draw() -> void:
	var outline := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var r := Vector2(W * 0.5, H * 0.5)
		# egg: narrower on top
		var y := -sin(a)
		var x := cos(a) * (1.0 - 0.18 * maxf(0.0, y))
		outline.append(Vector2(x * r.x, -y * r.y - H * 0.5))
	draw_colored_polygon(outline, Color("#FFF8EC"))
	for s in _spots:
		var p: Vector2 = s[0] + Vector2(0, -H * 0.5)
		SoftShapes.disc(self, p, s[1], (s[2] as Color).lerp(Color.WHITE, 0.15))
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, Color("#2E2335"), 5.0, true)
	for pts in _crack_lines:
		draw_polyline(pts, Color("#2E2335"), 4.0, true)
