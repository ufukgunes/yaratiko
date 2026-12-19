extends Node
## Android back button (and Esc on desktop). Godot quits on back by default,
## which a small child presses by accident; here it means "one step back":
## 1. the topmost open panel in group "back_closes" closes (its back_close()
##    if it has one, otherwise queue_free);
## 2. otherwise the current scene's go_back(), if it has one;
## 3. otherwise nothing (the nest never quits on back).

const GROUP := "back_closes"


func _ready() -> void:
	get_tree().quit_on_go_back = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		go_back()


## Returns what was done: "panel", "scene" or "" (nothing to go back from).
func go_back() -> String:
	var panels := get_tree().get_nodes_in_group(GROUP)
	for i in range(panels.size() - 1, -1, -1):
		var p: Node = panels[i]
		if p.is_queued_for_deletion() or (p is CanvasItem and not p.is_visible_in_tree()):
			continue
		if p.has_method("back_close"):
			p.back_close()
		else:
			p.queue_free()
		return "panel"
	var scene := get_tree().current_scene
	if scene and scene.has_method("go_back"):
		scene.go_back()
		return "scene"
	return ""
