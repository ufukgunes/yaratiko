extends Node
## "Monkey" test: random taps, drags, long presses and back-key presses on the
## real app, the way a 4-year-old might. Counts script/engine errors.
## Run: godot --headless --path . res://tests/Monkey.tscn -- --test [--seconds=60] [--seed=7] [--fresh]
## [--creatures=16] (a crowded nest: past Home.MAX_OUT the rest wait in the tent)
## [--lang=bi] (tr, en or bi: the game in that language mode; Turkish again after)
## [--children=3] (new brothers and sisters: "who's playing?" now and then, their eggs)
## Exit code 0 = no errors.

func _ready() -> void:
	var driver := Node.new()
	driver.set_script(load("res://tests/MonkeyDriver.gd"))
	get_tree().root.add_child.call_deferred(driver)
