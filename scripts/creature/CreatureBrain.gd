class_name CreatureBrain
extends RefCounted
## Needs + growth rules (spec 3.2, 3.4, 9.4) working on a creature data dict.
## Guilt-free by design: needs only drop while the app is open, slowly, and
## never cause anything bad — the creature just hints (growl, yawn).

## Interaction XP needed to reach stage 1 / 2 (no real-time waiting, no timers).
const STAGE_XP := [0, 12, 30]
## Per second while the app is open: hunger empties in ~20 min, energy ~30 min.
const DECAY := {"hunger": 0.0008, "energy": 0.00055, "joy": 0.0007}
const HINT_BELOW := 0.35


static func needs(data: Dictionary) -> Dictionary:
	if not data.has("needs"):
		data["needs"] = {"hunger": 0.7, "energy": 0.9, "joy": 0.8}
	return data["needs"]


static func decay(data: Dictionary, dt: float, sleeping: bool) -> void:
	var n := needs(data)
	n["hunger"] = clampf(float(n.get("hunger", 0.7)) - DECAY["hunger"] * dt, 0.0, 1.0)
	n["joy"] = clampf(float(n.get("joy", 0.8)) - DECAY["joy"] * dt, 0.0, 1.0)
	if sleeping:
		n["energy"] = clampf(float(n.get("energy", 0.9)) + 0.02 * dt, 0.0, 1.0)
	else:
		n["energy"] = clampf(float(n.get("energy", 0.9)) - DECAY["energy"] * dt, 0.0, 1.0)


static func add(data: Dictionary, need: String, amount: float) -> void:
	var n := needs(data)
	n[need] = clampf(float(n.get(need, 0.5)) + amount, 0.0, 1.0)


## The need to hint about, or "" if all fine.
static func hint(data: Dictionary) -> String:
	var n := needs(data)
	var worst := ""
	var lowest := HINT_BELOW
	for k in ["hunger", "energy", "joy"]:
		if float(n.get(k, 1.0)) < lowest:
			lowest = float(n[k])
			worst = k
	return worst


## The one basic food this creature makes a funny face at (spec 3.2). Fixed per
## creature (from its id) so it is always the same, never the favourite.
static func dislike(data: Dictionary) -> String:
	var p: Dictionary = data.get("personality", {})
	if p.has("dislike"):
		return str(p["dislike"])
	var fav := str(p.get("fav_food", ""))
	var pool := ["apple", "banana", "carrot", "strawberry", "cheese"].filter(func(f): return f != fav)
	return pool[absi(hash(str(data.get("id", "")))) % pool.size()]


static func stage(data: Dictionary) -> int:
	return int(data.get("growth", {}).get("stage", 0))


## Adds XP; returns the new stage if the creature just grew, else -1.
static func add_xp(data: Dictionary, amount: int) -> int:
	var g: Dictionary = data.get("growth", {"stage": 0, "xp": 0})
	g["xp"] = int(g.get("xp", 0)) + amount
	var st := int(g.get("stage", 0))
	var grew := -1
	while st < STAGE_XP.size() - 1 and int(g["xp"]) >= STAGE_XP[st + 1]:
		st += 1
		grew = st
	g["stage"] = st
	data["growth"] = g
	return grew


static func learn(data: Dictionary, word_key: String) -> bool:
	var words: Array = data.get("words", [])
	if words.has(word_key):
		return false
	words.append(word_key)
	data["words"] = words
	Journal.log_word(word_key, str(data.get("id", "")))
	return true
