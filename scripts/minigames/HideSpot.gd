class_name HideSpot
extends Node2D
## A place to hide (procedural art). kind: "bush" | "box" | "table" | "tree",
## underwater: "coral" | "shell" | "rock" | "seaweed".
## word: the spatial word it teaches (behind / in / under).

const WORDS := {"bush": "behind", "tree": "behind", "box": "in", "table": "under",
	"coral": "behind", "seaweed": "behind", "shell": "in", "rock": "under"}

var kind := "bush"
var size := Vector2(240, 230)
var open := 0.0      # 0..1 reveal animation (box lid, cloth lift, leaves part)
var _wiggle := 0.0
var _t := 0.0


func _init(p_kind: String = "bush") -> void:
	kind = p_kind
	match kind:
		"tree":
			size = Vector2(220, 380)
		"box":
			size = Vector2(250, 200)
		"table":
			size = Vector2(300, 210)
		"seaweed":
			size = Vector2(220, 340)
		"shell":
			size = Vector2(260, 190)
		"rock":
			size = Vector2(290, 200)


func word() -> String:
	return WORDS.get(kind, "behind")


func wiggle() -> void:
	_wiggle = 1.0


func contains(global_point: Vector2) -> bool:
	var p := to_local(global_point)
	return Rect2(Vector2(-size.x / 2, -size.y), size).grow(20).has_point(p)


func _process(delta: float) -> void:
	_t += delta
	_wiggle = maxf(0.0, _wiggle - delta * 2.0)
	rotation = sin(_t * 30.0) * 0.04 * _wiggle
	queue_redraw()


func _draw() -> void:
	var ink := UiKit.INK
	var w := size.x
	var h := size.y
	match kind:
		"bush":
			var g := Color("#4FA850")
			var g2 := Color("#6CC46A")
			var spread := open * 60.0
			for c in [[-0.28, 0.45, 0.36], [0.28, 0.45, 0.36], [0.0, 0.62, 0.42], [-0.15, 0.25, 0.3], [0.17, 0.25, 0.3]]:
				var side := signf(float(c[0])) if c[0] != 0.0 else 0.0
				var pos := Vector2(float(c[0]) * w + side * spread, -float(c[1]) * h)
				SoftShapes.disc(self, pos, float(c[2]) * w * 0.55 + 4, ink)
			for c in [[-0.28, 0.45, 0.36], [0.28, 0.45, 0.36], [0.0, 0.62, 0.42], [-0.15, 0.25, 0.3], [0.17, 0.25, 0.3]]:
				var side := signf(float(c[0])) if c[0] != 0.0 else 0.0
				var pos := Vector2(float(c[0]) * w + side * spread, -float(c[1]) * h)
				SoftShapes.disc(self, pos, float(c[2]) * w * 0.55, g)
				SoftShapes.disc(self, pos + Vector2(-8, -10), float(c[2]) * w * 0.25, g2)
		"tree":
			draw_rect(Rect2(-w * 0.13, -h * 0.55, w * 0.26, h * 0.55), Color("#8B5A2B"))
			draw_rect(Rect2(-w * 0.13, -h * 0.55, w * 0.26, h * 0.55), ink, false, 4.0)
			for c in [[0.0, 0.72, 0.5], [-0.25, 0.6, 0.35], [0.25, 0.6, 0.35]]:
				SoftShapes.disc(self, Vector2(float(c[0]) * w, -float(c[1]) * h), float(c[2]) * w + 4, ink)
			for c in [[0.0, 0.72, 0.5], [-0.25, 0.6, 0.35], [0.25, 0.6, 0.35]]:
				SoftShapes.disc(self, Vector2(float(c[0]) * w, -float(c[1]) * h), float(c[2]) * w, Color("#5CB85C"))
		"box":
			var r := Rect2(-w / 2, -h * 0.8, w, h * 0.8)
			draw_rect(r, Color("#D9A066"))
			draw_rect(r, ink, false, 4.0)
			draw_line(Vector2(-w / 2, -h * 0.55), Vector2(w / 2, -h * 0.55), Color(ink, 0.4), 3.0)
			# lid flaps open
			var a := -open * 2.2
			for side in [-1.0, 1.0]:
				var hinge := Vector2(side * w / 2, -h * 0.8)
				var tip := hinge + Vector2(-side * w * 0.5, 0).rotated(a * side)
				var tip2 := tip + Vector2(0, -12).rotated(a * side)
				var pts := PackedVector2Array([hinge, tip, tip2, hinge + Vector2(0, -12).rotated(a * side)])
				draw_colored_polygon(pts, Color("#C68A50"))
				pts.append(hinge)
				draw_polyline(pts, ink, 3.0)
		"table":
			var top := -h
			draw_rect(Rect2(-w / 2, top, w, 22), Color("#A0522D"))
			draw_rect(Rect2(-w / 2, top, w, 22), ink, false, 4.0)
			# tablecloth hides what is underneath; lifts when opened
			var cloth_h := (h - 22) * (1.0 - open * 0.85)
			var cloth := PackedVector2Array()
			cloth.append(Vector2(-w / 2 - 10, top + 18))
			cloth.append(Vector2(w / 2 + 10, top + 18))
			var n := 10
			for i in n + 1:
				var x := lerpf(w / 2 + 10, -w / 2 - 10, float(i) / n)
				cloth.append(Vector2(x, top + 18 + cloth_h + sin(i * 1.7 + _t * 2.0) * 4.0))
			draw_colored_polygon(cloth, Color("#F28DB2"))
			cloth.append(cloth[0])
			draw_polyline(cloth, ink, 3.0)
			for i in 5:
				SoftShapes.disc(self, Vector2(-w * 0.35 + i * w * 0.175, top + 18 + cloth_h * 0.5), 9, Color(1, 1, 1, 0.7))
		"coral":
			var spread := open * 50.0
			var pink := Color("#F27BA0")
			for b in [[-0.3, 0.9, -0.35], [0.0, 1.0, 0.0], [0.3, 0.85, 0.35], [-0.15, 0.6, -0.15], [0.18, 0.62, 0.2]]:
				var side := signf(float(b[0]))
				var root := Vector2(0, 0)
				var tip := Vector2(float(b[0]) * w + side * spread, -float(b[1]) * h)
				draw_line(root, tip, ink, 34.0, true)
				draw_line(root, tip, pink, 26.0, true)
				SoftShapes.disc(self, tip, 26, ink)
				SoftShapes.disc(self, tip, 22, pink.lightened(0.2))
			SoftShapes.disc(self, Vector2(0, -h * 0.35), w * 0.3 + 4, ink)
			SoftShapes.disc(self, Vector2(0, -h * 0.35), w * 0.3, pink)
			for k in 6:
				SoftShapes.disc(self, Vector2(-w * 0.18 + k * w * 0.07, -h * 0.35 + sin(k * 2.0) * 20.0), 5, Color(1, 1, 1, 0.6))
		"seaweed":
			var spread := open * 70.0
			var greens := [Color("#3BAA6B"), Color("#58C27D"), Color("#2E8B57")]
			for k in 6:
				var bx := (-0.35 + k * 0.14) * w
				var side := -1.0 if bx < 0 else 1.0
				var pts := PackedVector2Array()
				for j in 10:
					var t := j / 9.0
					pts.append(Vector2(bx + side * spread * t + sin(_t * 1.5 + k + t * 3.0) * 14.0 * t, -h * t))
				draw_polyline(pts, ink, 30.0, true)
				draw_polyline(pts, greens[k % 3], 24.0, true)
		"shell":
			var body := Color("#F5D3B3")
			# bottom half
			draw_set_transform(Vector2(0, -h * 0.25), 0, Vector2(1.0, 0.55))
			SoftShapes.disc(self, Vector2.ZERO, w * 0.5 + 4, ink)
			SoftShapes.disc(self, Vector2.ZERO, w * 0.5, body)
			draw_set_transform(Vector2.ZERO)
			SoftShapes.disc(self, Vector2(0, -h * 0.3), 16, Color("#FFFFFF"))
			# top half lifts open around the back hinge
			var lid := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				lid.append(Vector2(cos(a) * w * 0.5, sin(a) * h * 0.75))
			var hinge := Vector2(0, -h * 0.25)
			var out := PackedVector2Array()
			for q in lid:
				out.append(hinge + Vector2(q.x, q.y * (1.0 - open * 0.6) - open * h * 0.5))
			draw_colored_polygon(out, body.darkened(0.08))
			out.append(out[0])
			draw_polyline(out, ink, 4.0, true)
			for k in 5:
				var a := PI + PI * (k + 1) / 6.0
				draw_line(hinge + Vector2(0, -open * h * 0.5), hinge + Vector2(cos(a) * w * 0.45, sin(a) * h * 0.65 * (1.0 - open * 0.6) - open * h * 0.5), Color(ink, 0.35), 3.0, true)
		"rock":
			var lift := open * h * 0.9
			var r := PackedVector2Array()
			for i in 15:
				var a := PI + PI * i / 14.0
				r.append(Vector2(cos(a) * w * 0.5, sin(a) * h * 0.95 - lift + sin(i * 2.3) * 6.0))
			draw_colored_polygon(r, Color("#8C8FA6"))
			r.append(r[0])
			draw_polyline(r, ink, 4.0, true)
			SoftShapes.disc(self, Vector2(-w * 0.15, -h * 0.55 - lift), 18, Color(1, 1, 1, 0.25))
			SoftShapes.disc(self, Vector2(w * 0.2, -h * 0.35 - lift), 12, Color(0, 0, 0, 0.12))
