class_name DecorItem
extends Label
## A placed nest decoration. Drag to move; drop on the bottom bar area or the
## decoration tray to put it away.

signal released(item: DecorItem, global_pos: Vector2)

var decor_id := ""
var _dragging := false
var _grab := Vector2.ZERO


func _init(id: String = "") -> void:
	decor_id = id
	text = Nest.icon(id)
	add_theme_font_size_override("font_size", 96)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(130, 130)
	size = custom_minimum_size
	pivot_offset = Vector2(size.x / 2, size.y)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Position by the item's foot point (bottom centre), in viewport pixels.
func set_foot(p: Vector2) -> void:
	position = p - Vector2(size.x / 2, size.y)


func foot() -> Vector2:
	return position + Vector2(size.x / 2, size.y)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_dragging = true
		_grab = e.position
		UiKit.pop(self, 1.15)
		accept_event()


func _input(e: InputEvent) -> void:
	if not _dragging:
		return
	if e is InputEventMouseMotion:
		position = e.position - _grab - get_parent().global_position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_dragging = false
		UiKit.pop(self, 1.0)
		released.emit(self, e.position)


func wiggle() -> void:
	var t := create_tween()
	for k in 4:
		t.tween_property(self, "rotation", 0.15 if k % 2 == 0 else -0.15, 0.07)
	t.tween_property(self, "rotation", 0.0, 0.07)
