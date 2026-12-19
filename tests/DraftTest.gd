extends Node
## A half-made drawing outlives the app: saved while drawing, back on the same
## part after a relaunch, kept when the child walks away, gone once born.
## Run: godot --headless --path . --audio-driver Dummy res://tests/DraftTest.tscn -- --test
## Exit code 0 = all checks passed.

func _ready() -> void:
	var driver := Node.new()
	driver.set_script(load("res://tests/DraftDriver.gd"))
	get_tree().root.add_child.call_deferred(driver)
