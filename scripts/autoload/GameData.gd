extends Node
## Static game content loaded from res://data + shared constants.

const PALETTE := [
	"#2E2335", "#FFFFFF", "#E63946", "#FF7A3D", "#FFD23F", "#7BD389",
	"#2A9D8F", "#4D9DE0", "#7B61FF", "#F28DB2", "#A0522D", "#9AA5B1",
]
## Brush widths (normalized to canvas): thin, medium, thick.
const BRUSH_WIDTHS := [0.018, 0.04, 0.075]
const ERASER_WIDTH := 0.08

## Face stickers (spec 4: 40 for the meadow), in picker order: 5 a row.
const EYES := [
	"round", "googly", "big", "oval", "dot",
	"sleepy", "wink", "lashes", "brows", "glasses",
	"star", "heart", "spiral", "cat", "robot",
	"cyclops", "three", "four", "stalk", "mask",
]
const MOUTHS := [
	"smile", "open", "grin", "tongue", "o",
	"teeth", "gap", "buck", "fang", "zigzag",
	"cat", "whiskers", "beak", "snout", "kiss",
	"wavy", "smirk", "mustache", "tusks", "robot",
]

const NAME_SYLLABLES := ["bo", "zu", "pi", "ka", "mo", "ri", "lu", "ti", "po", "nu", "fi", "ba", "zi", "mu", "ko", "la", "pa", "do", "ki", "ru"]

## Target on-screen sizes (px at growth stage 0) used to size part textures.
const PART_TARGET_PX := {"body": 200, "head": 150, "leg": 110, "arm": 110, "tail": 120, "wing": 150, "fin": 120}

## Picture for every vocabulary word (no reading needed in the word book).
const WORD_ICONS := {
	"apple": "🍎", "banana": "🍌", "carrot": "🥕", "strawberry": "🍓", "cheese": "🧀",
	"pear": "🍐", "watermelon": "🍉", "tangerine": "🍊", "tomato": "🍅", "cucumber": "🥒", "broccoli": "🥦", "bread": "🍞", "egg": "🍳", "peach": "🍑", "pineapple": "🍍",
	"head": "🙂", "body": "🧍", "leg": "🦵", "arm": "💪", "tail": "🐒", "wing": "🪽", "fin": "🦈",
	"bubble": "🫧", "balloon": "🎈", "sleep": "😴",
	"red": "🔴", "blue": "🔵", "yellow": "🟡", "green": "🟢",
	"one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
	"behind": "🙈", "in": "📦", "under": "⬇️", "dance": "💃", "music": "🎵",
	"star_cookie": "🍪", "moon_cheese": "🌕", "comet_candy": "🍬", "planet_pie": "🥧", "space_milk": "🥛",
	"moon_croissant": "🥐", "space_lunchbox": "🍱", "alien_jelly": "🍮", "space_noodles": "🍜", "meteor_cracker": "🍘",
	"star": "⭐", "moon": "🌙", "planet": "🪐", "rocket": "🚀", "astronaut": "🧑‍🚀",
	"seaweed": "🌿", "pearl_berry": "🫐", "coral_cake": "🍰", "sea_grape": "🍇", "shell_cookie": "🐚",
	"sushi": "🍣", "fish_cake": "🍥", "rice_ball": "🍙", "shrimp": "🦐", "kelp_noodles": "🍝",
	"fish": "🐟", "octopus": "🐙", "whale": "🐳", "crab": "🦀", "turtle": "🐢",
	"leaf_salad": "🥗", "dino_egg": "🥚", "giant_berry": "🍒", "coconut": "🥥", "corn": "🌽",
	"giant_drumstick": "🍗", "fern_wrap": "🌯", "chestnut": "🌰", "swamp_melon": "🍈", "sweet_potato": "🍠",
	"dinosaur": "🦕", "footprint": "👣", "bone": "🦴", "palm_tree": "🌴", "rock": "🪨", "big": "🐘", "small": "🐭",
	"ice_cream": "🍦", "hot_cocoa": "☕", "snow_cone": "🍧", "fish_stick": "🍤", "gingerbread": "🍪",
	"sundae": "🍨", "warm_tea": "🍵", "warm_soup": "🍲", "warm_milk": "🍼", "rice_pudding": "🍚",
	"snow": "🌨️", "snowman": "⛄", "penguin": "🐧", "cold": "🥶", "mitten": "🧤",
	"cupcake": "🧁", "donut": "🍩", "lollipop": "🍭", "chocolate": "🍫", "honey": "🍯",
	"sour_apple": "🍏", "milkshake": "🥤", "candied_peanuts": "🥜", "fruit_skewer": "🍢", "syrup_pancake": "🥞",
	"sweet": "😋", "healthy": "💚", "sour": "🍋", "pink": "🩷", "purple": "🟣", "orange": "🟠", "cake": "🎂",
	"chili": "🌶️", "pizza": "🍕", "popcorn": "🍿", "baked_potato": "🥔", "toasted_marshmallow": "🍡",
	"hot_dog": "🌭", "burger": "🍔", "fries": "🍟", "stew": "🥘", "taco": "🌮",
	"fire": "🔥", "hot": "🥵", "volcano": "🌋", "smoke": "💨", "dragon": "🐉",
	"cat": "🐱", "dog": "🐶", "rabbit": "🐰", "bird": "🐦", "duck": "🦆", "frog": "🐸",
	"cow": "🐮", "horse": "🐴", "sheep": "🐑", "chicken": "🐔", "bee": "🐝", "ladybug": "🐞",
	"snail": "🐌", "butterfly": "🦋", "ant": "🐜", "flower": "🌸", "tree": "🌳", "sun": "☀️",
	"cloud": "☁️", "rain": "🌧️", "rainbow": "🌈", "mushroom": "🍄", "leaf": "🍃", "sprout": "🌱",
	"ball": "⚽", "kite": "🪁", "house": "🏠", "car": "🚗", "bicycle": "🚲", "hat": "👒",
	"shoe": "👟", "sock": "🧦", "umbrella": "☂️", "drum": "🥁", "guitar": "🎸", "bell": "🔔",
	"house_key": "🔑", "clock": "⏰", "glasses": "👓", "train": "🚂", "airplane": "✈️", "bus": "🚌",
	"hand": "✋", "foot": "🦶", "eye": "👁️", "ear": "👂", "nose": "👃", "tooth": "🦷",
	"alien": "👽", "robot": "🤖", "ufo": "🛸", "satellite": "🛰️", "telescope": "🔭", "comet": "☄️",
	"galaxy": "🌌", "shooting_star": "🌠", "magnet": "🧲", "battery": "🔋", "light_bulb": "💡", "gear": "⚙️",
	"satellite_dish": "📡", "flashlight": "🔦", "compass": "🧭", "dark": "🌑", "computer": "💻", "parachute": "🪂",
	"flag": "🚩", "camera": "📷", "radio": "📻", "night": "🌃", "headphones": "🎧", "up": "⬆️",
	"dolphin": "🐬", "seal": "🦭", "jellyfish": "🪼", "squid": "🦑", "lobster": "🦞", "tropical_fish": "🐠",
	"blowfish": "🐡", "coral": "🪸", "wave": "🌊", "sailboat": "⛵", "anchor": "⚓", "island": "🏝️",
	"beach": "🏖️", "diving_mask": "🤿", "otter": "🦦", "ship": "🚢", "fishing_rod": "🎣", "treasure": "💎",
	"mermaid": "🧜", "swim": "🏊", "water": "💧", "sunglasses": "🕶️", "lifebuoy": "🛟", "flamingo": "🦩",
	"map": "🗺️",
	"t_rex": "🦖", "crocodile": "🐊", "lizard": "🦎", "snake": "🐍", "mammoth": "🦣", "rhino": "🦏",
	"hippo": "🦛", "giraffe": "🦒", "zebra": "🦓", "gorilla": "🦍", "feather": "🪶", "nest": "🪺",
	"mountain": "⛰️", "magnifier": "🔍", "log": "🪵", "spider": "🕷️", "sloth": "🦥", "kangaroo": "🦘",
	"parrot": "🦜", "tiger": "🐯", "lion": "🦁", "leopard": "🐆",
	"polar_bear": "🐻‍❄️", "ice_cube": "🧊", "snowflake": "❄️", "skis": "🎿", "sled": "🛷", "ice_skate": "⛸️",
	"scarf": "🧣", "coat": "🧥", "boot": "🥾", "snowy_mountain": "🏔️", "wolf": "🐺", "deer": "🦌",
	"owl": "🦉", "candle": "🕯️", "thermometer": "🌡️", "wind": "🌬️", "snowboard": "🏂", "hedgehog": "🦔",
	"squirrel": "🐿️", "fog": "🌫️", "goat": "🐐", "hockey": "🏒",
	"unicorn": "🦄", "castle": "🏰", "crown": "👑", "carousel": "🎠", "ferris_wheel": "🎡", "roller_coaster": "🎢",
	"circus": "🎪", "magic_wand": "🪄", "ribbon": "🎀", "heart": "❤️", "teapot": "🫖", "spoon": "🥄",
	"tulip": "🌷", "rose": "🌹", "sunflower": "🌻", "confetti": "🎉", "gift": "🎁", "nesting_doll": "🪆",
	"yoyo": "🪀", "puzzle": "🧩", "pinata": "🪅", "party": "🥳",
	"lightning": "⚡", "storm": "⛈️", "desert": "🏜️", "camel": "🐪", "cactus": "🌵", "scorpion": "🦂",
	"fire_truck": "🚒", "firefighter": "🧑‍🚒", "fire_extinguisher": "🧯", "fireworks": "🎆", "hot_spring": "♨️", "lantern": "🏮",
	"phoenix": "🐦‍🔥", "explosion": "💥", "tornado": "🌪️", "hammer": "🔨", "pickaxe": "⛏️", "gold": "🪙",
	"sunrise": "🌅", "bricks": "🧱",
	"earth": "🌍", "microscope": "🔬", "robot_arm": "🦾",
	"surf": "🏄", "canoe": "🛶",
	"backpack": "🎒", "bat": "🦇", "hourglass": "⏳",
	"fox": "🦊", "pine_tree": "🎄", "yarn": "🧶", "curling_stone": "🥌", "cable_car": "🚡",
	"teddy_bear": "🧸", "fairy": "🧚", "palette": "🎨", "crayon": "🖍️",
	"trophy": "🏆", "crystal_ball": "🔮", "rescue_helmet": "⛑️", "ladder": "🪜", "helicopter": "🚁", "siren": "🚨",
	"bucket": "🪣",
}
const COLOR_WORDS := {"red": "#E63946", "blue": "#4D9DE0", "yellow": "#FFD23F", "green": "#5CC26B",
	"pink": "#F28DB2", "purple": "#7B61FF", "orange": "#FF7A3D"}
const NUMBER_WORDS := ["one", "two", "three", "four", "five"]

var skeletons: Dictionary = {}
var habitats: Dictionary = {}
## Spec 13: the studio's other apps, listed behind the parent gate.
var other_apps: Dictionary = {}
var words: Dictionary = {}  # key -> {"tr": .., "en": ..}

## Creature currently being built in the Draw Studio (saved by SaveManager,
## see save_draft). "_step"/"_part" say where the child was; "_open" is true
## while the studio shows it, so it is still true after the app was killed.
var draft: Dictionary = {}


func _ready() -> void:
	skeletons = _load_json("res://data/skeletons.json")
	habitats = _load_json("res://data/habitats.json")
	other_apps = _load_json("res://data/other_apps.json")
	_load_translations("res://data/translations.csv")


## Skeletons the child can pick: enabled, and its pack owned if it has one.
func available_skeletons() -> Array:
	var out: Array = []
	for id in skeleton_ids():
		var s: Dictionary = skeletons[id]
		if s.get("enabled", true) and (s.get("habitat", "") == "" or Store.owns_habitat(s["habitat"])):
			out.append(id)
	return out


func skeleton_ids() -> Array:
	var ids := skeletons.keys()
	ids.sort_custom(func(a, b): return skeletons[a].get("order", 0) < skeletons[b].get("order", 0))
	return ids


func habitat_ids() -> Array:
	var ids := habitats.keys()
	ids.sort_custom(func(a, b): return habitats[a].get("order", 0) < habitats[b].get("order", 0))
	return ids


func habitat(id: String) -> Dictionary:
	return habitats.get(id, habitats.get("meadow", {}))


## Habitat the nest is in, falling back to the meadow if it isn't owned.
func current_habitat() -> String:
	var h := Settings.habitat
	if not habitats.has(h) or not Store.owns_habitat(h):
		return "meadow"
	return h


## Foods offered in a habitat: its own + one free taste of each paid world
## (spec 5.3 "1 parça + 1 yiyecek ücretsiz deneme").
func foods_for(habitat_id: String) -> Array:
	var out: Array = habitat(habitat_id).get("foods", []).duplicate()
	if habitat_id == "meadow":
		for id in habitat_ids():
			var t: String = habitats[id].get("trial_food", "")
			if t != "" and not out.has(t):
				out.append(t)
	return out


## Special brushes the child can use: glitter is free; each world pack brings
## its brushes (spec 4: "2–3 yeni özel fırça"), and the Magic Brush Set
## (`brush_magic`) unlocks all of them.
func special_brushes() -> Array:
	var all_set := Store.owns("brush_magic")
	var out: Array = ["glitter"]
	for id in habitat_ids():
		for b in habitats[id].get("brushes", []):
			if not out.has(b) and (all_set or Store.owns_habitat(id)):
				out.append(b)
	return out


## Which world pack a part sticker comes from ("" = free Meadow set).
func sticker_pack(id: String) -> String:
	for hid in habitat_ids():
		if habitats[hid].get("stickers", []).has(id):
			return hid
	return ""


## Free set, owned packs, and the first sticker of every pack (the free trial).
func sticker_unlocked(id: String) -> bool:
	var hid := sticker_pack(id)
	if hid == "":
		return true
	var pack: Array = habitats[hid].get("stickers", [])
	return Store.owns_habitat(hid) or (not pack.is_empty() and pack[0] == id)


## Every special brush, owned or not (the picker shows locked ones with a ⭐).
func all_special_brushes() -> Array:
	var out: Array = ["glitter"]
	for id in habitat_ids():
		for b in habitats[id].get("brushes", []):
			if not out.has(b):
				out.append(b)
	return out


func skeleton(id: String) -> Dictionary:
	return skeletons.get(id, skeletons.get("blob", {}))


## Any part of the creature has something drawn on it.
static func has_ink(c: Dictionary) -> bool:
	for p in c.get("parts", {}).values():
		if p is Dictionary and not (p.get("strokes", []) as Array).is_empty():
			return true
	return false


## The app stopped (closed, or killed in the background) while the studio
## was showing this drawing: it opens straight back into it.
func draft_open() -> bool:
	return draft.get("_open", false) and has_ink(draft) and available_skeletons().has(draft.get("skeleton", ""))


func new_creature(skeleton_id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return {
		"id": "c_%08x" % rng.randi(),
		"name": "",
		"skeleton": skeleton_id,
		"created": Time.get_date_string_from_system(),
		"parts": {},
		"stickers": [],
		"face": {"eyes": "round", "mouth": "smile", "pos": skeleton(skeleton_id).get("face_pos", [0.5, 0.42]).duplicate()},
		"personality": {
			"speed": snappedf(rng.randf_range(0.75, 1.3), 0.01),
			"jump": snappedf(rng.randf_range(0.8, 1.3), 0.01),
			"pitch": snappedf(rng.randf_range(0.85, 1.35), 0.01),
			"fav_food": ["apple", "banana", "carrot", "strawberry", "cheese"][rng.randi() % 5],
		},
		"growth": {"stage": 0, "xp": 0},
		"needs": {"hunger": 0.7, "energy": 0.9, "joy": 0.8},
		"words": [],
	}


func random_name(rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a: String = NAME_SYLLABLES[rng.randi() % NAME_SYLLABLES.size()]
	var b: String = a if rng.randf() < 0.35 else NAME_SYLLABLES[rng.randi() % NAME_SYLLABLES.size()]
	return (a + b).capitalize()


## Text in the UI language, or both for bilingual word moments.
func word(key: String, mode: String = "") -> String:
	if mode == "":
		mode = Settings.language_mode
	var w: Dictionary = words.get(key, {})
	if w.is_empty():
		return key
	match mode:
		"en":
			return w["en"]
		"bi":
			return "%s! %s!" % [w["en"], w["tr"]]
	return w["tr"]


## A word called out on screen: "Under!" (bilingual "Under! Altında!", with
## no second "!").
func word_call(key: String) -> String:
	var w := word(key)
	return w if w.ends_with("!") else w + "!"


## Spec 3.2 "sağlıklı-tatlı ayrımı": fruit and vegetables are healthy, sweets
## are sweet, the rest (bread, cheese, noodles, pizza...) is neither.
const HEALTHY_FOODS := ["apple", "banana", "carrot", "strawberry", "pear", "watermelon", "tangerine", "tomato",
	"cucumber", "broccoli", "peach", "pineapple", "seaweed", "pearl_berry", "sea_grape", "leaf_salad", "giant_berry",
	"coconut", "corn", "swamp_melon", "sweet_potato", "chestnut", "sour_apple", "fruit_skewer", "chili", "warm_soup"]
const SWEET_FOODS := ["star_cookie", "comet_candy", "planet_pie", "alien_jelly", "coral_cake", "shell_cookie",
	"ice_cream", "snow_cone", "gingerbread", "sundae", "rice_pudding", "hot_cocoa", "cupcake", "donut", "lollipop",
	"chocolate", "honey", "milkshake", "candied_peanuts", "syrup_pancake", "toasted_marshmallow"]


## "healthy", "sweet" or "".
func food_kind(id: String) -> String:
	if id in HEALTHY_FOODS:
		return "healthy"
	if id in SWEET_FOODS:
		return "sweet"
	return ""


func word_icon(key: String) -> String:
	return WORD_ICONS.get(key, "⭐")


func _load_json(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary:
		return d
	push_error("GameData: cannot parse %s" % path)
	return {}


func _load_translations(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("GameData: missing %s" % path)
		return
	var header := f.get_csv_line()
	var tr_t := Translation.new()
	tr_t.locale = "tr"
	var en_t := Translation.new()
	en_t.locale = "en"
	var i_tr := header.find("tr")
	var i_en := header.find("en")
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() <= maxi(i_tr, i_en) or row[0].is_empty():
			continue
		tr_t.add_message(row[0], row[i_tr])
		en_t.add_message(row[0], row[i_en])
		words[row[0]] = {"tr": row[i_tr], "en": row[i_en]}
	TranslationServer.add_translation(tr_t)
	TranslationServer.add_translation(en_t)
