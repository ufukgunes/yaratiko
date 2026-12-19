extends Node
## Loads every script so parse errors surface without opening each scene.
## Run: godot --headless --path . res://tests/CheckScripts.tscn

func _ready() -> void:
	var bad := 0
	for path in _scan("res://scripts") + _scan("res://tests"):
		var s = load(path)
		if s == null or (s is GDScript and not s.can_instantiate() and not path.ends_with("check_scripts.gd")):
			print("BROKEN ", path)
			bad += 1
	print("CHECK: %d broken" % bad)
	get_tree().quit(1 if bad else 0)


func _scan(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_scan(dir.path_join(sub)))
	return out
