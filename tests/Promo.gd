extends Node
## Promo video (spec 13): see PromoDriver.gd. The driver lives on the root so
## it survives the scene changes.

func _ready() -> void:
	var driver := Node.new()
	driver.set_script(load("res://tests/PromoDriver.gd"))
	get_tree().root.add_child.call_deferred(driver)
