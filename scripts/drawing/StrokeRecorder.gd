class_name StrokeRecorder
extends RefCounted
## Turns raw touch samples into a compact, normalized stroke.
## Uses Ramer–Douglas–Peucker to drop redundant points.

var points := PackedVector2Array()  # normalized 0..1


func begin(p: Vector2) -> void:
	points = PackedVector2Array([p])


## Returns true if the point was far enough from the last one to be kept.
func add(p: Vector2, min_dist: float = 0.002) -> bool:
	if points.is_empty():
		points.append(p)
		return true
	if points[points.size() - 1].distance_to(p) < min_dist:
		return false
	points.append(p)
	return true


## Builds the JSON-friendly op. epsilon in normalized units (0.0015 ≈ 0.8px at 512).
func finish(brush: String, color: Color, width: float, epsilon: float = 0.0015) -> Dictionary:
	var simple := simplify(points, epsilon)
	var arr: Array = []
	for p in simple:
		arr.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
	var op := {"brush": brush, "width": snappedf(width, 0.0001), "points": arr}
	if brush != "eraser":  # round and special brushes carry a colour
		op["color"] = "#" + color.to_html(false)
	return op


static func simplify(pts: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var keep := PackedByteArray()
	keep.resize(pts.size())
	keep[0] = 1
	keep[pts.size() - 1] = 1
	var stack := [[0, pts.size() - 1]]
	while not stack.is_empty():
		var seg: Array = stack.pop_back()
		var a: int = seg[0]
		var b: int = seg[1]
		var max_d := 0.0
		var idx := -1
		for i in range(a + 1, b):
			var d := _seg_dist(pts[i], pts[a], pts[b])
			if d > max_d:
				max_d = d
				idx = i
		if idx != -1 and max_d > epsilon:
			keep[idx] = 1
			stack.append([a, idx])
			stack.append([idx, b])
	var out := PackedVector2Array()
	for i in pts.size():
		if keep[i] == 1:
			out.append(pts[i])
	return out


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
