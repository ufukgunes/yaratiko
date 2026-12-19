class_name FoodItem
extends Label
## A draggable food. Drop it on a creature to feed it (spec 3.2 "Besle").

signal dropped(item: FoodItem, global_pos: Vector2)

var food_id := "apple"
var home_pos := Vector2.ZERO
var _dragging := false
var _grab := Vector2.ZERO



func _init(id: String = "apple") -> void:
	food_id = id
	text = GameData.word_icon(id)
	add_theme_font_size_override("font_size", 64)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(96, 96)
	size = custom_minimum_size
	pivot_offset = size / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	Art.word_label(self, id)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_dragging = true
		_grab = e.position
		home_pos = position
		z_index = 50
		UiKit.pop(self, 1.25)
		Speech.say_key(food_id)
		accept_event()


func _input(e: InputEvent) -> void:
	if not _dragging:
		return
	if e is InputEventMouseMotion:
		global_position = e.position - _grab * scale
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_dragging = false
		z_index = 0
		UiKit.pop(self, 1.0)
		dropped.emit(self, e.position)


func fly_home() -> void:
	var t := create_tween()
	t.tween_property(self, "position", home_pos, 0.3).set_trans(Tween.TRANS_BACK)


## Shrinks into the creature's mouth.
func eaten_at(global_target: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "global_position", global_target - size / 2, 0.25)
	t.tween_property(self, "scale", Vector2.ONE * 0.1, 0.35)
	t.chain().tween_callback(queue_free)
