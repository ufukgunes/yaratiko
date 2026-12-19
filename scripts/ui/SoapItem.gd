class_name SoapItem
extends Label
## Drag the soap over a creature to wash it (spec 3.2 "Yıka").
## Emits scrub events while moving over the screen; Home decides what was hit.

signal scrubbing(global_pos: Vector2, distance: float)
signal released

var home_pos := Vector2.ZERO
var _dragging := false
var _grab := Vector2.ZERO
var _last := Vector2.ZERO
var bubbles: CPUParticles2D


func _init() -> void:
	text = "🧼"
	add_theme_font_size_override("font_size", 70)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(110, 110)
	size = custom_minimum_size
	pivot_offset = size / 2
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	bubbles = CPUParticles2D.new()
	bubbles.amount = 24
	bubbles.lifetime = 1.0
	bubbles.texture = UiKit.sparkle_texture()
	bubbles.emitting = false
	bubbles.direction = Vector2(0, -1)
	bubbles.spread = 70.0
	bubbles.initial_velocity_min = 40.0
	bubbles.initial_velocity_max = 120.0
	bubbles.gravity = Vector2(0, -60)
	bubbles.scale_amount_min = 0.6
	bubbles.scale_amount_max = 1.6
	bubbles.color = Color(0.85, 0.95, 1.0, 0.9)
	bubbles.position = size / 2
	add_child(bubbles)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_dragging = true
		_grab = e.position
		_last = e.global_position
		home_pos = position
		z_index = 50
		UiKit.pop(self, 1.2)
		accept_event()


func _input(e: InputEvent) -> void:
	if not _dragging:
		return
	if e is InputEventMouseMotion:
		global_position = e.position - _grab * scale
		var d: float = e.position.distance_to(_last)
		_last = e.position
		scrubbing.emit(e.position, d)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_dragging = false
		bubbles.emitting = false
		z_index = 0
		UiKit.pop(self, 1.0)
		var t := create_tween()
		t.tween_property(self, "position", home_pos, 0.3).set_trans(Tween.TRANS_BACK)
		released.emit()
