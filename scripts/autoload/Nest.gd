extends Node
## Stars + nest decorations (spec 3.3 / 3.6). Stars are only ever earned by
## playing mini-games — never sold (spec 5.1 rule 4). Decorations are toy
## stickers unlocked with stars and placed freely in each habitat's nest.

signal stars_changed(n: int)

## id, icon, star cost
const DECOR := [
	["sunflower", "🌻", 1], ["ball", "⚽", 1], ["teddy", "🧸", 2], ["kite", "🪁", 2], ["mushroom", "🍄", 2],
	["slide", "🛝", 3], ["tent", "⛺", 3], ["carousel", "🎠", 4], ["fountain", "⛲", 4], ["castle", "🏰", 5],
]

var stars := 0
var unlocked: Array = []
## habitat id -> {decor id: [x, y]} (x, y normalized to the viewport)
var placed := {}
var _path := ""


func _ready() -> void:
	reload()


## (Re)reads the current child profile's stars and decorations.
func reload() -> void:
	_path = SaveManager.ROOT.path_join("nest.json")
	stars = 0
	unlocked = []
	placed = {}
	var d: Variant = SafeFile.read_json(_path)
	if d is Dictionary:
		stars = int(d.get("stars", 0))
		if d.get("unlocked") is Array:
			unlocked = d["unlocked"]
		if d.get("placed") is Dictionary:
			placed = d["placed"]
	stars_changed.emit(stars)


func reset_all() -> void:
	stars = 0
	unlocked = []
	placed = {}
	_save()
	stars_changed.emit(stars)


func add_stars(n: int) -> void:
	if n > 0:
		UiKit.sound("star")   # a game won
	stars += n
	_save()
	stars_changed.emit(stars)


func cost(id: String) -> int:
	for d in DECOR:
		if d[0] == id:
			return int(d[2])
	return 99


func icon(id: String) -> String:
	for d in DECOR:
		if d[0] == id:
			return d[1]
	return "?"


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


## Spends stars; false if there are not enough.
func unlock(id: String) -> bool:
	if is_unlocked(id):
		return true
	var c := cost(id)
	if stars < c:
		return false
	stars -= c
	unlocked.append(id)
	_save()
	stars_changed.emit(stars)
	return true


func placed_in(habitat_id: String) -> Dictionary:
	return placed.get(habitat_id, {})


func place(habitat_id: String, id: String, pos: Vector2) -> void:
	var p: Dictionary = placed.get(habitat_id, {})
	p[id] = [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001)]
	placed[habitat_id] = p
	_save()


func remove(habitat_id: String, id: String) -> void:
	var p: Dictionary = placed.get(habitat_id, {})
	p.erase(id)
	placed[habitat_id] = p
	_save()


func _save() -> void:
	SafeFile.write_json(_path, {"stars": stars, "unlocked": unlocked, "placed": placed})
