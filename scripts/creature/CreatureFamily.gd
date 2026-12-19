class_name CreatureFamily
extends RefCounted
## Yaratık Ailesi (spec 15 backlog): two creatures make an egg, and the baby is
## built from both parents' drawings. The baby takes one parent's skeleton, then
## each part comes from either parent when that parent has one of the same kind
## (always at least one from each, if possible). Eyes from one, mouth from the
## other, a name mixed from both names. Parts are deep copies of the vector ops,
## so the baby is a real creature: it renders, grows and saves like any other.


static func make_baby(a: Dictionary, b: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var main := a if rng.randf() < 0.5 else b
	var other := b if main == a else a
	var skel_id: String = main.get("skeleton", "blob")
	var baby := GameData.new_creature(skel_id)
	var kinds: Array = GameData.skeleton(skel_id).get("parts", ["body"])
	var main_parts: Dictionary = main.get("parts", {})
	var other_parts: Dictionary = other.get("parts", {})

	var from_other: Array = []
	for k in kinds:
		if other_parts.has(k) and main_parts.has(k):
			from_other.append(rng.randf() < 0.5)
		else:
			from_other.append(other_parts.has(k) and not main_parts.has(k))
	# a baby should look like both parents: force a mix when the dice did not
	var shared: Array = []
	for i in kinds.size():
		if other_parts.has(kinds[i]) and main_parts.has(kinds[i]):
			shared.append(i)
	if shared.size() >= 2:
		if not from_other.has(true):
			from_other[shared[rng.randi() % shared.size()]] = true
		elif not from_other.has(false):
			from_other[shared[rng.randi() % shared.size()]] = false
	elif shared.size() == 1:
		# only the body is shared (a Zıpzıp parent): the other parent's body, the
		# main parent's limbs; for a Zıpzıp baby: the other's body, a mixed face
		from_other[shared[0]] = true

	var parts := {}
	for i in kinds.size():
		var src: Dictionary = other_parts if from_other[i] else main_parts
		if src.has(kinds[i]):
			parts[kinds[i]] = (src[kinds[i]] as Dictionary).duplicate(true)
	baby["parts"] = parts

	var face_a: Dictionary = main.get("face", {})
	var face_b: Dictionary = other.get("face", {})
	var eyes_from_main := rng.randf() < 0.5
	baby["face"]["eyes"] = (face_a if eyes_from_main else face_b).get("eyes", "round")
	baby["face"]["mouth"] = (face_b if eyes_from_main else face_a).get("mouth", "smile")
	baby["face"]["pos"] = face_a.get("pos", baby["face"]["pos"])

	var pa: Dictionary = main.get("personality", {})
	var pb: Dictionary = other.get("personality", {})
	for key in ["speed", "jump", "pitch"]:
		var avg := (float(pa.get(key, 1.0)) + float(pb.get(key, 1.0))) * 0.5
		# babies are a little higher-pitched and bouncier
		var bias := 1.12 if key == "pitch" else (1.05 if key == "jump" else 1.0)
		baby["personality"][key] = snappedf(clampf(avg * bias * rng.randf_range(0.95, 1.05), 0.7, 1.5), 0.01)
	baby["personality"]["fav_food"] = (pa if rng.randf() < 0.5 else pb).get("fav_food", "apple")

	baby["name"] = mix_names(str(a.get("name", "")), str(b.get("name", "")), rng)
	baby["parents"] = [a.get("id", ""), b.get("id", "")]
	return baby


## "Zuzu" + "Polu" -> "Zulu": the first syllable of one, the last of the other.
static func mix_names(a: String, b: String, rng: RandomNumberGenerator) -> String:
	if a.length() < 2 or b.length() < 2:
		return GameData.random_name(rng)
	var first := a if rng.randf() < 0.5 else b
	var second := b if first == a else a
	var n := (first.substr(0, 2) + second.substr(second.length() - 2)).to_lower().capitalize()
	if n == a or n == b:
		n = (second.substr(0, 2) + first.substr(first.length() - 2)).to_lower().capitalize()
	if n == a or n == b:
		n = GameData.random_name(rng)
	return n


## The colour a creature is mostly made of (its body's first fill, else first line).
static func main_color(d: Dictionary) -> Color:
	var ops: Array = d.get("parts", {}).get("body", {}).get("strokes", [])
	for op in ops:
		if op is Dictionary and op.get("brush", "") == "fill":
			return Color(str(op.get("color", "#FFD23F")))
	for op in ops:
		if op is Dictionary and op.has("color"):
			return Color(str(op["color"]))
	return Color("#FFD23F")
