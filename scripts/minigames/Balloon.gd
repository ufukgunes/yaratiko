class_name Balloon
extends Node2D
## A floating balloon (procedural art).

var color_key := "red"
var color := Color.RED
var velocity := Vector2(0, 110)
var radius := 46.0
var _t := randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	position += velocity * delta
	position.x += sin(_t * 1.6) * 30.0 * delta
	rotation = sin(_t * 1.3) * 0.08
	queue_redraw()


func _draw() -> void:
	var ink := UiKit.INK
	# string
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(Vector2(sin(t * 6.0 + _t * 3.0) * 6.0, radius * 1.15 + t * 70.0))
	draw_polyline(pts, Color(ink, 0.6), 2.0, true)
	# body
	draw_set_transform(Vector2.ZERO, 0, Vector2(0.86, 1.0))
	SoftShapes.disc(self, Vector2.ZERO, radius + 3.0, ink)
	SoftShapes.disc(self, Vector2.ZERO, radius, color)
	SoftShapes.disc(self, Vector2(-radius * 0.35, -radius * 0.4), radius * 0.2, Color(1, 1, 1, 0.55))
	draw_set_transform(Vector2.ZERO)
	# knot
	draw_colored_polygon(PackedVector2Array([Vector2(-7, radius + 10), Vector2(7, radius + 10), Vector2(0, radius - 2)]), color.darkened(0.2))
