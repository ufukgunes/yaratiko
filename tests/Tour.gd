extends Node
## End-to-end visual tour of the app with fake drawings; screenshots to tests/out/.
## Run: godot --path . res://tests/Tour.tscn -- --test

func _ready() -> void:
	var driver := Node.new()
	driver.set_script(load("res://tests/TourDriver.gd"))
	get_tree().root.add_child.call_deferred(driver)
