class_name HabitatDoor
extends Control
## Spec 5.3: a locked world's door in the nest. It stands ajar, the other
## world's light glows through the gap and its icon bobs above. Creatures
## sometimes go and peek in. Tapping it opens the "show a grown-up" card.
## No pop-up, no price, nothing the child loses by ignoring it.

signal tapped(habitat_id: String)

const W := 110.0
const H := 160.0

var habitat_id := ""
var glow := Color("#5B4BA6")
var icon := "?"
var _t := 0.0
## The world's drawn icon once it comes (Art.gd), kept here: a drawing holds
## only its id.
var _pic: Texture2D


func _init(p_habitat: String) -> void:
	habitat_id = p_habitat
	var h := GameData.habitat(habitat_id)
	icon = h.get("icon", "?")
	_pic = Art.icon(icon)
	if _pic:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glow = CardExporter.CARD_STRIPES.get(habitat_id, glow)
	size = Vector2(W + 40, H + 70)
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			UiKit.pop(self, 1.08)
			get_tree().create_timer(0.15).timeout.connect(UiKit.pop.bind(self, 1.0))
			tapped.emit(habitat_id))


## Where a curious creature stands to peek in (global).
func peek_spot() -> Vector2:
	return global_position + Vector2(size.x * 0.5, size.y)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var base := Vector2(size.x * 0.5, size.y)  # bottom centre
	var ink := UiKit.INK
	var arch := PackedVector2Array()
	arch.append(base + Vector2(-W * 0.5, 0))
	for i in 17:
		var a := PI + PI * i / 16.0
		arch.append(base + Vector2(cos(a) * W * 0.5, -H + W * 0.5 + sin(a) * W * 0.5))
	arch.append(base + Vector2(W * 0.5, 0))
	# the other world shining through
	var pulse := 0.85 + 0.15 * sin(_t * 2.2)
	draw_colored_polygon(arch, glow.lightened(0.25) * Color(1, 1, 1, pulse))
	for k in 5:
		var p := base + Vector2(sin(_t * 0.9 + k * 1.7) * W * 0.3, -H * (0.2 + 0.15 * k) - fmod(_t * 18.0 + k * 13.0, 30.0))
		SoftShapes.disc(self, p, 3.0 + (k % 2) * 2.0, Color(1, 1, 1, 0.75))
	# the door leaf, swung open a little
	var leaf := PackedVector2Array()
	var hinge := -W * 0.5
	var open_w := W * 0.62
	leaf.append(base + Vector2(hinge, 0))
	leaf.append(base + Vector2(hinge + open_w, -10))
	leaf.append(base + Vector2(hinge + open_w, -H + 34))
	for i in range(8, -1, -1):  # top of the arch back down to the hinge side
		var a := PI + PI * 0.5 * i / 8.0
		leaf.append(base + Vector2(hinge + W * 0.5 + cos(a) * W * 0.5, -H + W * 0.5 + sin(a) * W * 0.5))
	draw_colored_polygon(leaf, Color("#B5713B"))
	var leaf_closed := leaf.duplicate()
	leaf_closed.append(leaf[0])
	draw_polyline(leaf_closed, ink, 3.0, true)
	SoftShapes.disc(self, base + Vector2(hinge + open_w - 14, -H * 0.42), 6.0, Color("#FFD23F"))
	# frame
	var frame := arch.duplicate()
	draw_polyline(frame, ink, 7.0, true)
	draw_line(base + Vector2(-W * 0.6, 0), base + Vector2(W * 0.6, 0), ink, 6.0)
	# the world's icon bobbing above, so even a pre-reader knows where it goes
	var bob := sin(_t * 2.0) * 5.0
	Art.draw_emoji(self, _pic, icon, base + Vector2(-26, -H - 12 + bob), 46)
