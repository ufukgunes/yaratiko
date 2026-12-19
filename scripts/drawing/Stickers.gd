class_name Stickers
extends RefCounted
## Ready-made part stickers (spec 4: "parça çıkartmaları — çizime eklenebilir").
## A sticker is just more vector ops (filled polygons + ink outlines) grouped
## into one undo step, so it renders, caches, zooms and animates exactly like
## the child's own strokes. Shapes live in a unit box centred on 0 (-0.5..0.5).

## Free for everyone (the Meadow set).
const IDS := ["horn", "antenna", "fin", "spikes", "crown", "star", "heart", "ear", "bow"]
## World packs bring their own part stickers (spec 4); the first of each pack is
## the free trial (spec 5.3 "1 parça ücretsiz deneme"). Which pack owns which
## is in habitats.json ("stickers").
const PACK_IDS := ["helmet", "planet", "ufo", "rocket", "moon", "comet", "jetpack", "satellite", "eye_stalk", "telescope", "astro_boot", "constellation", "alien", "flag", "galaxy",
	"tentacle", "shell", "starfish", "claw", "bubbles", "clam", "mermaid_tail", "anchor", "seaweed", "coral", "jellyfish", "fish", "chest", "lighthouse", "sailboat",
	"plates", "bone", "frill", "tail_club", "dino_egg", "fern", "nest", "tiny_arm", "footprint", "palm", "long_neck", "ammonite", "hatched_egg", "drumstick", "dino_claws",
	"snowflake", "icicles", "beanie", "scarf", "mitten", "carrot_nose", "earmuffs", "goggles", "ice_cube", "igloo", "snowman", "sled", "ice_skate", "cocoa", "snow_globe",
	"lollipop", "candy", "cupcake", "donut", "cherry", "cone", "candy_cane", "gummy_bear", "macaron", "popsicle", "chocolate", "cookie", "cake_slice", "jelly_bean", "gumdrop",
	"flame", "crystal", "dragon_wing", "bolt", "lava_rock", "volcano", "dragon_horns", "feather", "torch", "meteor", "chili", "sun", "campfire", "dragon_tail", "lantern"]
const INK := "#2E2335"
const INK_ON_DARK := "#EDE6F2"
const OUTLINE := 0.016
## Sticker size (fraction of the canvas) for the small / medium / big brush.
const SIZES := [0.2, 0.3, 0.42]
const WING_JOINT := Vector2(-0.48, -0.1)
const CONSTELLATION := [Vector2(-0.36, 0.3), Vector2(-0.08, -0.02), Vector2(0.3, 0.12), Vector2(0.2, -0.36)]
const WING_TIPS := [Vector2(0.5, -0.3), Vector2(0.44, 0.12), Vector2(0.14, 0.4), Vector2(-0.24, 0.46)]


## One "group" op: the sticker at `center` (normalized canvas coords).
static func make(id: String, center: Vector2, size: float, color: Color) -> Dictionary:
	var hex := "#" + color.to_html(false)
	var ops: Array = []
	var shapes := _shapes(id)
	for shape in shapes:
		var pts := _place(shape, center, size)
		ops.append({"brush": "poly", "color": hex, "points": pts})
		var ring := pts.duplicate()
		ring.append(pts[0])
		ops.append({"brush": "round", "color": INK, "width": OUTLINE, "points": ring})
	# On a very dark sticker the inner lines (eyes, windows, stripes) would
	# vanish in ink: those go light. Lines reaching outside it (stalks, legs,
	# steam) stay ink, or they would vanish on the light canvas instead.
	var dark := color.get_luminance() <= 0.2
	for line in _lines(id):
		var ink := INK_ON_DARK if dark and _on_sticker(line, shapes) else INK
		ops.append({"brush": "round", "color": ink, "width": OUTLINE * 1.6, "points": _place(line, center, size)})
	return {"brush": "group", "ops": ops}


## Every point of the line, and the middle of every piece of it, lies on one
## of the shapes (or right at its edge).
static func _on_sticker(line: Array, shapes: Array) -> bool:
	var probes: Array = line.duplicate()
	for i in range(1, line.size()):
		probes.append((line[i - 1] + line[i]) / 2)
	for q: Vector2 in probes:
		var hit := false
		for d in [Vector2.ZERO, Vector2(0.02, 0), Vector2(-0.02, 0), Vector2(0, 0.02), Vector2(0, -0.02)]:
			for shape in shapes:
				if Geometry2D.is_point_in_polygon(q + d, PackedVector2Array(shape)):
					hit = true
					break
			if hit:
				break
		if not hit:
			return false
	return true


## Small preview image for the sticker picker.
static func preview(id: String, color: Color, px: int = 96) -> ImageTexture:
	var img := DrawOps.render([make(id, Vector2(0.5, 0.5), 0.8, color)], px * 2)
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func _place(shape: Array, center: Vector2, size: float) -> Array:
	var out: Array = []
	for q in shape:
		var p: Vector2 = center + Vector2(q) * size
		out.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
	return out


## Filled outlines (each closed).
static func _shapes(id: String) -> Array:
	match id:
		"horn":
			return [[Vector2(-0.22, 0.5), Vector2(-0.2, 0.2), Vector2(-0.1, -0.1), Vector2(0.05, -0.35), Vector2(0.18, -0.5),
				Vector2(0.14, -0.25), Vector2(0.14, 0.05), Vector2(0.22, 0.5)]]
		"antenna":
			return [_circle(Vector2(0.0, -0.3), 0.18)]
		"fin":
			return [[Vector2(-0.45, 0.5), Vector2(-0.32, 0.05), Vector2(-0.12, -0.32), Vector2(0.1, -0.5),
				Vector2(0.12, -0.2), Vector2(0.28, 0.12), Vector2(0.45, 0.5)]]
		"spikes":
			return [[Vector2(-0.5, 0.35), Vector2(-0.34, -0.35), Vector2(-0.17, 0.35), Vector2(0.0, -0.48),
				Vector2(0.17, 0.35), Vector2(0.34, -0.35), Vector2(0.5, 0.35)]]
		"crown":
			return [[Vector2(-0.45, 0.32), Vector2(-0.45, -0.32), Vector2(-0.22, 0.0), Vector2(0.0, -0.42),
				Vector2(0.22, 0.0), Vector2(0.45, -0.32), Vector2(0.45, 0.32)]]
		"star":
			var s: Array = []
			for i in 10:
				var r := 0.5 if i % 2 == 0 else 0.22
				var a := -PI / 2 + i * PI / 5
				s.append(Vector2(cos(a), sin(a)) * r + Vector2(0, 0.04))
			return [s]
		"heart":
			var h: Array = []
			for i in 32:
				var t := TAU * i / 32.0
				var x := 16.0 * pow(sin(t), 3)
				var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
				h.append(Vector2(x, -y) / 34.0 + Vector2(0, 0.03))
			return [h]
		"ear":
			return [_circle(Vector2.ZERO, 0.42)]
		"bow":
			return [[Vector2(-0.05, 0.0), Vector2(-0.5, -0.32), Vector2(-0.5, 0.32)],
				[Vector2(0.05, 0.0), Vector2(0.5, -0.32), Vector2(0.5, 0.32)],
				_circle(Vector2.ZERO, 0.12)]
		"helmet":  # a space bubble helmet: dome + collar
			var d: Array = []
			for i in 17:
				var a := PI + PI * i / 16.0
				d.append(Vector2(cos(a) * 0.45, 0.2 + sin(a) * 0.62))
			return [d, [Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(0.46, 0.42), Vector2(-0.46, 0.42)]]
		"planet":
			return [_circle(Vector2.ZERO, 0.3)]
		"tentacle":
			var tl: Array = []
			var tr_: Array = []
			for i in 13:
				var t := i / 12.0
				var y := 0.5 - t * 1.0
				var x := sin(t * PI * 1.6) * 0.2
				var w := lerpf(0.16, 0.02, t)
				tl.append(Vector2(x - w, y))
				tr_.append(Vector2(x + w, y))
			tr_.reverse()
			return [tl + tr_]
		"shell":
			var sh: Array = [Vector2(0.0, 0.45)]
			for i in 11:
				var a := PI * 1.15 + PI * 0.7 * i / 10.0
				var r := 0.62 + (0.05 if i % 2 == 0 else 0.0)
				sh.append(Vector2(cos(a), sin(a)) * r + Vector2(0, 0.45))
			return [sh]
		"plates":  # stegosaurus back plates
			var out: Array = []
			for k in 3:
				var cx := -0.32 + k * 0.32
				var h := 0.42 if k == 1 else 0.32
				out.append([Vector2(cx - 0.15, 0.45), Vector2(cx - 0.1, 0.45 - h * 0.9), Vector2(cx, 0.45 - h * 2.0),
					Vector2(cx + 0.1, 0.45 - h * 0.9), Vector2(cx + 0.15, 0.45)])
			return out
		"bone":
			return [[Vector2(-0.3, -0.07), Vector2(0.3, -0.07), Vector2(0.3, 0.07), Vector2(-0.3, 0.07)],
				_circle(Vector2(-0.36, -0.1), 0.12), _circle(Vector2(-0.36, 0.1), 0.12),
				_circle(Vector2(0.36, -0.1), 0.12), _circle(Vector2(0.36, 0.1), 0.12)]
		"snowflake":
			var sf: Array = []
			for i in 24:
				var a := -PI / 2 + i * TAU / 24.0
				var r := 0.5 if i % 4 == 0 else (0.16 if i % 2 == 0 else 0.22)
				sf.append(Vector2(cos(a), sin(a)) * r)
			return [sf]
		"icicles":
			return [[Vector2(-0.5, -0.4), Vector2(0.5, -0.4), Vector2(0.42, -0.25), Vector2(0.3, 0.2), Vector2(0.2, -0.2),
				Vector2(0.05, 0.5), Vector2(-0.08, -0.2), Vector2(-0.2, 0.25), Vector2(-0.32, -0.22), Vector2(-0.42, 0.05)]]
		"lollipop":
			return [_circle(Vector2(0, -0.18), 0.3), [Vector2(-0.035, 0.1), Vector2(0.035, 0.1), Vector2(0.035, 0.5), Vector2(-0.035, 0.5)]]
		"candy":
			return [[Vector2(-0.22, 0.0), Vector2(-0.5, -0.24), Vector2(-0.5, 0.24)],
				[Vector2(0.22, 0.0), Vector2(0.5, -0.24), Vector2(0.5, 0.24)],
				_ellipse(Vector2.ZERO, Vector2(0.28, 0.2))]
		"flame":  # round bottom, two flickering tongues on top
			var fl: Array = []
			for k in 13:
				var a := PI * k / 12.0  # lower half circle, right to left
				fl.append(Vector2(cos(a) * 0.3, 0.18 + sin(a) * 0.3))
			fl.append_array([Vector2(-0.3, 0.1), Vector2(-0.26, -0.12), Vector2(-0.12, -0.3), Vector2(-0.14, -0.08),
				Vector2(-0.02, -0.2), Vector2(0.02, -0.5), Vector2(0.14, -0.28), Vector2(0.26, -0.36), Vector2(0.24, -0.1), Vector2(0.3, 0.1)])
			return [fl]
		"crystal":
			return [[Vector2(0.0, -0.5), Vector2(0.28, -0.2), Vector2(0.22, 0.45), Vector2(-0.22, 0.45), Vector2(-0.28, -0.2)]]
		# --- space ---
		"ufo":  # glass dome on a saucer
			return [_arc(Vector2(0, 0.02), Vector2(0.22, 0.26), PI, TAU), _ellipse(Vector2(0, 0.1), Vector2(0.5, 0.15))]
		"rocket":
			return [[Vector2(-0.15, 0.05), Vector2(-0.34, 0.34), Vector2(-0.15, 0.28)],
				[Vector2(0.15, 0.05), Vector2(0.34, 0.34), Vector2(0.15, 0.28)],
				[Vector2(0.0, -0.5), Vector2(0.12, -0.36), Vector2(0.16, -0.15), Vector2(0.16, 0.32), Vector2(-0.16, 0.32),
					Vector2(-0.16, -0.15), Vector2(-0.12, -0.36)],
				[Vector2(-0.1, 0.32), Vector2(0.1, 0.32), Vector2(0.0, 0.5)]]
		"moon":  # a crescent: the outer arc, then the inner one back
			var outer := _arc(Vector2.ZERO, Vector2(0.45, 0.45), PI * 0.38, PI * 1.62)
			var inner := _arc(Vector2(0.2, 0.0), Vector2(0.36, 0.36), PI * 0.42, PI * 1.58)
			inner.reverse()
			return [outer + inner]
		"comet":
			return [[Vector2(-0.5, 0.5), Vector2(0.02, 0.02), Vector2(0.18, 0.2), Vector2(-0.2, 0.42)],
				[Vector2(-0.38, 0.5), Vector2(0.02, 0.02), Vector2(-0.1, -0.08)], _star(Vector2(0.18, -0.16), 0.3, 0.14)]
		# --- ocean ---
		"starfish":  # five soft arms
			var sf: Array = []
			for i in 40:
				var a := -PI / 2 + TAU * i / 40.0
				sf.append(Vector2(cos(a), sin(a)) * (0.33 + 0.17 * cos(5 * (a + PI / 2))) + Vector2(0, 0.03))
			return [sf]
		"claw":  # a crab's pincer: a round claw with a notch, on an arm
			var cl := _arc(Vector2(0.04, -0.08), Vector2(0.4, 0.38), -0.55, 0.2 - TAU)
			cl.append(Vector2(0.1, -0.1))
			return [[Vector2(-0.3, 0.12), Vector2(-0.12, 0.26), Vector2(-0.34, 0.5), Vector2(-0.48, 0.4)], cl]
		"bubbles":
			return [_circle(Vector2(-0.16, 0.2), 0.24), _circle(Vector2(0.22, -0.06), 0.17), _circle(Vector2(-0.06, -0.34), 0.12)]
		"clam":  # an open shell with a pearl
			return [_arc(Vector2(0, -0.04), Vector2(0.46, 0.36), PI, TAU), _arc(Vector2(0, 0.08), Vector2(0.46, 0.36), 0.0, PI),
				_circle(Vector2(0, 0.06), 0.11)]
		# --- dino ---
		"frill":  # triceratops: a scalloped frill and two horns
			var fr: Array = []
			for i in 25:
				var a := PI + PI * i / 24.0
				fr.append(Vector2(cos(a), sin(a)) * (0.47 + (0.04 if i % 2 == 0 else 0.0)) + Vector2(0, 0.34))
			return [fr, [Vector2(-0.24, 0.3), Vector2(-0.3, -0.42), Vector2(-0.1, 0.24)],
				[Vector2(0.24, 0.3), Vector2(0.3, -0.42), Vector2(0.1, 0.24)]]
		"tail_club":  # ankylosaurus
			return [[Vector2(-0.5, -0.07), Vector2(0.06, -0.05), Vector2(0.06, 0.05), Vector2(-0.5, 0.07)],
				_ellipse(Vector2(0.24, 0.0), Vector2(0.24, 0.2)),
				[Vector2(0.14, -0.16), Vector2(0.2, -0.32), Vector2(0.28, -0.17)], [Vector2(0.14, 0.16), Vector2(0.2, 0.32), Vector2(0.28, 0.17)]]
		"dino_egg":
			return [_ellipse(Vector2(0, 0.06), Vector2(0.33, 0.43))]
		"fern":  # a big leaf
			var lf: Array = []
			var rt: Array = []
			for i in 13:
				var t := i / 12.0
				var w := sin(t * PI) * 0.26 * (1.0 - t * 0.3)
				lf.append(Vector2(-w, 0.5 - t))
				rt.append(Vector2(w, 0.5 - t))
			rt.reverse()
			return [lf + rt]
		# --- ice ---
		"beanie":  # a bobble hat
			return [_circle(Vector2(0, -0.34), 0.13), _arc(Vector2(0, 0.18), Vector2(0.42, 0.5), PI, TAU),
				[Vector2(-0.46, 0.12), Vector2(0.46, 0.12), Vector2(0.46, 0.38), Vector2(-0.46, 0.38)]]
		"scarf":
			return [[Vector2(0.1, 0.0), Vector2(0.34, 0.0), Vector2(0.38, 0.44), Vector2(0.16, 0.44)],
				[Vector2(-0.5, -0.2), Vector2(0.0, -0.12), Vector2(0.5, -0.2), Vector2(0.5, 0.04), Vector2(0.0, 0.12), Vector2(-0.5, 0.04)]]
		"mitten":
			return [[Vector2(-0.24, 0.24), Vector2(-0.3, -0.12), Vector2(-0.2, -0.4), Vector2(0.0, -0.48), Vector2(0.2, -0.38),
				Vector2(0.24, -0.12), Vector2(0.38, -0.2), Vector2(0.46, -0.06), Vector2(0.28, 0.12), Vector2(0.24, 0.24)],
				[Vector2(-0.28, 0.22), Vector2(0.28, 0.22), Vector2(0.28, 0.48), Vector2(-0.28, 0.48)]]
		"carrot_nose":  # a snowman's
			return [[Vector2(-0.34, -0.18), Vector2(-0.24, -0.2), Vector2(0.5, -0.02), Vector2(0.5, 0.02), Vector2(-0.24, 0.2),
				Vector2(-0.34, 0.18)]]
		# --- candy ---
		"cupcake":
			var top: Array = []
			for i in 25:
				var a := PI + PI * i / 24.0
				top.append(Vector2(cos(a) * 0.38, sin(a) * 0.36) * (1.0 + (0.06 if i % 4 == 2 else 0.0)) + Vector2(0, 0.06))
			return [_circle(Vector2(0, -0.36), 0.09), top,
				[Vector2(-0.34, 0.06), Vector2(0.34, 0.06), Vector2(0.24, 0.48), Vector2(-0.24, 0.48)]]
		"donut":
			return [_circle(Vector2.ZERO, 0.45)]
		"cherry":
			return [_circle(Vector2(-0.2, 0.26), 0.2), _circle(Vector2(0.2, 0.2), 0.2),
				[Vector2(0.06, -0.44), Vector2(0.34, -0.48), Vector2(0.22, -0.34)]]
		"cone":  # an ice-cream cone
			return [_circle(Vector2(0, -0.16), 0.32), [Vector2(-0.3, -0.02), Vector2(0.3, -0.02), Vector2(0.0, 0.5)]]
		# --- lava ---
		"dragon_wing":  # bat-like: an arched top, the skin scalloped between the finger tips
			var wing := _curve(WING_JOINT, Vector2(-0.05, -0.62), WING_TIPS[0])
			for k in range(1, WING_TIPS.size()):  # each scallop bows in towards the joint
				var mid: Vector2 = (WING_TIPS[k - 1] + WING_TIPS[k]) / 2
				wing.append_array(_curve(WING_TIPS[k - 1], mid.lerp(WING_JOINT, 0.38), WING_TIPS[k]))
			var last: Vector2 = (WING_TIPS[-1] + WING_JOINT) / 2
			wing.append_array(_curve(WING_TIPS[-1], last + Vector2(-0.06, 0.04), WING_JOINT))
			return [wing]
		"bolt":
			return [[Vector2(0.12, -0.5), Vector2(-0.28, 0.06), Vector2(-0.02, 0.06), Vector2(-0.14, 0.5), Vector2(0.3, -0.1),
				Vector2(0.04, -0.1), Vector2(0.24, -0.5)]]
		"lava_rock":
			return [[Vector2(-0.46, 0.3), Vector2(-0.4, -0.08), Vector2(-0.16, -0.34), Vector2(0.14, -0.3), Vector2(0.4, -0.12),
				Vector2(0.48, 0.2), Vector2(0.3, 0.38), Vector2(-0.2, 0.4)]]
		"volcano":  # a tiny volcano to wear
			return [[Vector2(-0.5, 0.45), Vector2(-0.16, -0.26), Vector2(-0.06, -0.2), Vector2(0.06, -0.26), Vector2(0.16, -0.2),
				Vector2(0.5, 0.45)], _circle(Vector2(-0.08, -0.42), 0.07), _circle(Vector2(0.1, -0.46), 0.05)]
		# --- space, more ---
		"jetpack":  # two tanks on a strap, flames below
			return [[Vector2(-0.04, -0.22), Vector2(0.04, -0.22), Vector2(0.04, 0.12), Vector2(-0.04, 0.12)],
				[Vector2(-0.27, 0.22), Vector2(-0.05, 0.22), Vector2(-0.16, 0.5)], [Vector2(0.05, 0.22), Vector2(0.27, 0.22), Vector2(0.16, 0.5)],
				_capsule(Vector2(-0.15, -0.12), 0.25, 0.62), _capsule(Vector2(0.15, -0.12), 0.25, 0.62)]
		"satellite":  # a dish on a box with two solar panels
			return [[Vector2(-0.5, -0.1), Vector2(-0.2, -0.1), Vector2(-0.2, 0.12), Vector2(-0.5, 0.12)],
				[Vector2(0.2, -0.1), Vector2(0.5, -0.1), Vector2(0.5, 0.12), Vector2(0.2, 0.12)],
				[Vector2(-0.13, -0.12), Vector2(0.13, -0.12), Vector2(0.13, 0.14), Vector2(-0.13, 0.14)],
				_arc(Vector2(0, -0.36), Vector2(0.18, 0.12), 0.0, PI)]
		"eye_stalk":  # an alien's eye on a wobbly stalk
			return [_circle(Vector2(0.04, -0.22), 0.26)]
		"telescope":
			var tube: Array = []
			for q in [Vector2(-0.4, -0.07), Vector2(0.36, -0.13), Vector2(0.36, 0.13), Vector2(-0.4, 0.07)]:
				tube.append(q.rotated(-0.45) + Vector2(0, -0.14))
			return [tube]
		# --- ocean, more ---
		"mermaid_tail":  # a narrow tail fanning out into two lobes
			var tail: Array = [Vector2(-0.12, -0.5), Vector2(0.12, -0.5)]
			tail.append_array(_curve(Vector2(0.07, 0.08), Vector2(0.3, -0.06), Vector2(0.5, 0.18)))
			tail.append_array(_curve(Vector2(0.5, 0.18), Vector2(0.34, 0.46), Vector2(0.0, 0.3)))
			tail.append_array(_curve(Vector2(0.0, 0.3), Vector2(-0.34, 0.46), Vector2(-0.5, 0.18)))
			tail.append_array(_curve(Vector2(-0.5, 0.18), Vector2(-0.3, -0.06), Vector2(-0.07, 0.08)))
			return [tail]
		"anchor":
			var outer := _arc(Vector2(0, 0.1), Vector2(0.38, 0.32), 0.0, PI)
			var inner := _arc(Vector2(0, 0.1), Vector2(0.28, 0.22), 0.0, PI)
			inner.reverse()
			return [[Vector2(-0.05, -0.32), Vector2(0.05, -0.32), Vector2(0.05, 0.4), Vector2(-0.05, 0.4)],
				[Vector2(-0.24, -0.22), Vector2(0.24, -0.22), Vector2(0.24, -0.13), Vector2(-0.24, -0.13)],
				outer + inner, [Vector2(0.24, 0.12), Vector2(0.48, 0.12), Vector2(0.36, -0.06)],
				[Vector2(-0.24, 0.12), Vector2(-0.48, 0.12), Vector2(-0.36, -0.06)], _circle(Vector2(0, -0.4), 0.1)]
		"seaweed":  # two wavy strands
			return [_strand(-0.14, 1.0, 0.0), _strand(0.16, 0.78, 1.4)]
		"coral":  # a branchy one
			var left := Vector2(-0.24, -0.12)
			var right := Vector2(0.22, -0.08)
			return [_stick(left, Vector2(-0.4, -0.42), 0.065), _stick(left, Vector2(-0.08, -0.44), 0.065),
				_stick(right, Vector2(0.4, -0.34), 0.065), _stick(right, Vector2(0.12, -0.46), 0.065), _stick(right, Vector2(0.44, 0.04), 0.06),
				_stick(Vector2(0, 0.16), left, 0.08), _stick(Vector2(0, 0.16), right, 0.08), _stick(Vector2(0, 0.48), Vector2(0, 0.14), 0.1)]
		# --- dino, more ---
		"nest":  # three eggs in a nest of twigs
			return [_ellipse(Vector2(-0.2, -0.1), Vector2(0.14, 0.19)), _ellipse(Vector2(0.2, -0.1), Vector2(0.14, 0.19)),
				_ellipse(Vector2(0, -0.2), Vector2(0.15, 0.21)), _arc(Vector2(0, 0.0), Vector2(0.5, 0.42), 0.0, PI)]
		"tiny_arm":  # a T. rex's: short, bent, two claws
			return [[Vector2(0.28, -0.2), Vector2(0.48, -0.3), Vector2(0.36, -0.1)], [Vector2(0.34, -0.08), Vector2(0.5, -0.02), Vector2(0.32, 0.04)],
				_stick(Vector2(0.06, 0.08), Vector2(0.3, -0.12), 0.09), _stick(Vector2(-0.42, -0.24), Vector2(0.06, 0.08), 0.12)]
		"footprint":  # three toes and a pad
			var foot: Array = _arc(Vector2(0, 0.22), Vector2(0.27, 0.25), PI * 0.05, PI * 0.95)
			foot.append_array([Vector2(-0.28, 0.08), Vector2(-0.47, -0.3), Vector2(-0.14, -0.06), Vector2(-0.09, -0.22), Vector2(0, -0.5),
				Vector2(0.09, -0.22), Vector2(0.14, -0.06), Vector2(0.47, -0.3), Vector2(0.28, 0.08)])
			return [foot]
		"palm":  # a little palm tree
			var leaves: Array = [_stick(Vector2(0.06, 0.5), Vector2(0, -0.2), 0.06)]
			for tip in [Vector2(-0.5, -0.02), Vector2(-0.3, -0.48), Vector2(0.3, -0.48), Vector2(0.5, -0.02)]:
				leaves.append(_leaf(Vector2(0, -0.24), tip, 0.32))
			leaves.append(_circle(Vector2(-0.07, -0.16), 0.06))
			leaves.append(_circle(Vector2(0.07, -0.17), 0.06))
			return leaves
		# --- ice, more ---
		"earmuffs":
			var band := _arc(Vector2(0, 0.16), Vector2(0.42, 0.6), PI, TAU)
			var band_in := _arc(Vector2(0, 0.16), Vector2(0.33, 0.51), PI, TAU)
			band_in.reverse()
			return [band + band_in, _circle(Vector2(-0.36, 0.2), 0.17), _circle(Vector2(0.36, 0.2), 0.17)]
		"goggles":  # ski goggles on a strap
			return [[Vector2(-0.5, -0.06), Vector2(0.5, -0.06), Vector2(0.5, 0.06), Vector2(-0.5, 0.06)],
				_ellipse(Vector2(-0.2, 0), Vector2(0.2, 0.17)), _ellipse(Vector2(0.2, 0), Vector2(0.2, 0.17))]
		"ice_cube":
			return [[Vector2(-0.36, -0.12), Vector2(0.14, -0.12), Vector2(0.14, 0.42), Vector2(-0.36, 0.42)],
				[Vector2(-0.36, -0.12), Vector2(-0.12, -0.36), Vector2(0.38, -0.36), Vector2(0.14, -0.12)],
				[Vector2(0.14, -0.12), Vector2(0.38, -0.36), Vector2(0.38, 0.18), Vector2(0.14, 0.42)]]
		"igloo":
			return [_arc(Vector2(0, 0.4), Vector2(0.48, 0.7), PI, TAU), _arc(Vector2(0, 0.4), Vector2(0.14, 0.2), PI, TAU)]
		# --- candy, more ---
		"candy_cane":
			var hook := _arc(Vector2(-0.06, -0.14), Vector2(0.27, 0.27), 0.0, -PI)
			var hook_in := _arc(Vector2(-0.06, -0.14), Vector2(0.09, 0.09), 0.0, -PI)
			hook_in.reverse()
			return [_stick(Vector2(0.12, 0.46), Vector2(0.12, -0.14), 0.09), hook + hook_in]
		"gummy_bear":
			return [_circle(Vector2(-0.15, -0.4), 0.08), _circle(Vector2(0.15, -0.4), 0.08),
				_circle(Vector2(-0.26, 0.06), 0.09), _circle(Vector2(0.26, 0.06), 0.09),
				_circle(Vector2(-0.16, 0.42), 0.1), _circle(Vector2(0.16, 0.42), 0.1),
				_ellipse(Vector2(0, 0.17), Vector2(0.25, 0.29)), _circle(Vector2(0, -0.24), 0.2)]
		"macaron":
			return [_ellipse(Vector2(0, 0.16), Vector2(0.44, 0.17)), [Vector2(-0.38, -0.05), Vector2(0.38, -0.05), Vector2(0.38, 0.08), Vector2(-0.38, 0.08)],
				_ellipse(Vector2(0, -0.14), Vector2(0.44, 0.17))]
		"popsicle":  # an ice lolly on its stick
			var top := _arc(Vector2(0, -0.22), Vector2(0.24, 0.24), PI, TAU)
			top.append_array([Vector2(0.24, 0.22), Vector2(-0.24, 0.22)])
			return [[Vector2(-0.06, 0.1), Vector2(0.06, 0.1), Vector2(0.06, 0.5), Vector2(-0.06, 0.5)], top]
		# --- lava, more ---
		"dragon_horns":  # two curved horns
			var horns: Array = []
			for sx in [-1.0, 1.0]:
				var h := _curve(Vector2(-0.36 * sx, 0.42), Vector2(-0.52 * sx, -0.02), Vector2(-0.4 * sx, -0.5))
				h.append_array(_curve(Vector2(-0.4 * sx, -0.5), Vector2(-0.24 * sx, -0.02), Vector2(-0.12 * sx, 0.42)))
				horns.append(h)
			return horns
		"feather":  # a phoenix feather
			return [_leaf(Vector2(0.08, 0.36), Vector2(-0.08, -0.5), 0.8)]
		"torch":
			var fire: Array = []
			for q in _shapes("flame")[0]:
				fire.append(q * 0.62 + Vector2(0, -0.24))
			return [[Vector2(-0.07, 0.5), Vector2(0.07, 0.5), Vector2(0.13, 0.04), Vector2(-0.13, 0.04)],
				fire, [Vector2(-0.2, -0.06), Vector2(0.2, -0.06), Vector2(0.17, 0.06), Vector2(-0.17, 0.06)]]
		"meteor":  # a rock with a fiery tail
			return [[Vector2(0.02, -0.36), Vector2(-0.42, 0.02), Vector2(-0.2, 0.02), Vector2(-0.5, 0.38), Vector2(-0.12, 0.18),
				Vector2(-0.18, 0.46), Vector2(0.16, 0.06)],
				[Vector2(0.0, -0.2), Vector2(0.12, -0.42), Vector2(0.34, -0.42), Vector2(0.46, -0.24), Vector2(0.4, -0.02),
					Vector2(0.18, 0.06), Vector2(0.02, -0.02)]]
		# --- space, 15 ---
		"astro_boot":
			return [[Vector2(-0.24, -0.36), Vector2(0.12, -0.36), Vector2(0.14, 0.06), Vector2(0.44, 0.14), Vector2(0.47, 0.36), Vector2(-0.26, 0.36)],
				[Vector2(-0.3, 0.34), Vector2(0.5, 0.34), Vector2(0.5, 0.48), Vector2(-0.3, 0.48)],
				[Vector2(-0.28, -0.5), Vector2(0.16, -0.5), Vector2(0.16, -0.34), Vector2(-0.28, -0.34)]]
		"constellation":
			var st: Array = []
			for c in CONSTELLATION:
				st.append(_star(c, 0.13, 0.06))
			return st
		"alien":
			return [_circle(Vector2(-0.24, -0.44), 0.06), _circle(Vector2(0.24, -0.44), 0.06), _ellipse(Vector2(0, 0.08), Vector2(0.4, 0.36))]
		"flag":  # planted on the moon
			var fl := _curve(Vector2(-0.3, -0.46), Vector2(0.08, -0.6), Vector2(0.46, -0.44))
			fl.append_array([Vector2(0.46, -0.44), Vector2(0.46, -0.04)])
			fl.append_array(_curve(Vector2(0.46, -0.04), Vector2(0.08, -0.2), Vector2(-0.3, -0.06)))
			return [fl, _star(Vector2(0.08, -0.26), 0.1, 0.045), [Vector2(-0.37, -0.5), Vector2(-0.29, -0.5), Vector2(-0.29, 0.5), Vector2(-0.37, 0.5)]]
		"galaxy":
			return [_ellipse(Vector2.ZERO, Vector2(0.48, 0.3)), _circle(Vector2.ZERO, 0.1)]
		# --- ocean, 15 ---
		"jellyfish":
			var jf := _arc(Vector2(0, 0.0), Vector2(0.4, 0.44), PI, TAU)
			for k in range(1, 9):
				jf.append(Vector2(0.4 - k * 0.1, 0.06 if k % 2 == 1 else 0.0))
			return [jf]
		"fish":
			return [[Vector2(0.2, 0.0), Vector2(0.5, -0.26), Vector2(0.44, 0.0), Vector2(0.5, 0.26)],
				[Vector2(-0.16, -0.2), Vector2(0.04, -0.36), Vector2(0.1, -0.18)], _ellipse(Vector2(-0.08, 0.0), Vector2(0.36, 0.24))]
		"chest":  # a treasure chest
			return [[Vector2(-0.44, -0.04), Vector2(0.44, -0.04), Vector2(0.44, 0.42), Vector2(-0.44, 0.42)],
				_arc(Vector2(0, -0.04), Vector2(0.44, 0.32), PI, TAU),
				[Vector2(-0.08, -0.12), Vector2(0.08, -0.12), Vector2(0.08, 0.08), Vector2(-0.08, 0.08)]]
		"lighthouse":
			return [[Vector2(-0.2, 0.5), Vector2(0.2, 0.5), Vector2(0.12, -0.2), Vector2(-0.12, -0.2)],
				[Vector2(-0.14, -0.35), Vector2(0.14, -0.35), Vector2(0.14, -0.2), Vector2(-0.14, -0.2)],
				[Vector2(-0.2, -0.33), Vector2(0.2, -0.33), Vector2(0.0, -0.5)]]
		"sailboat":
			return [[Vector2(0.02, -0.5), Vector2(0.02, 0.12), Vector2(0.38, 0.12)], [Vector2(-0.04, -0.34), Vector2(-0.04, 0.12), Vector2(-0.34, 0.12)],
				[Vector2(-0.48, 0.2), Vector2(0.48, 0.2), Vector2(0.32, 0.44), Vector2(-0.32, 0.44)]]
		# --- dino, 15 ---
		"long_neck":  # a brachiosaurus neck and head
			return [_band(Vector2(-0.2, 0.5), Vector2(-0.26, -0.12), Vector2(0.02, -0.3), 0.15, 0.08),
				_ellipse(Vector2(0.14, -0.32), Vector2(0.22, 0.13))]
		"ammonite":  # a fossil shell
			return [_circle(Vector2.ZERO, 0.44)]
		"hatched_egg":  # the cracked shell: the cup, and its lid tipped up
			var cup: Array = []
			for k in 9:
				cup.append(Vector2(-0.36 + k * 0.09, 0.02 if k % 2 == 0 else -0.08))
			cup.append_array(_arc(Vector2(0, 0.02), Vector2(0.36, 0.46), 0.0, PI))
			var lid := _arc(Vector2.ZERO, Vector2(0.3, 0.34), PI, TAU)
			for k in range(1, 7):
				lid.append(Vector2(0.3 - k * 0.1, 0.0 if k % 2 == 0 else 0.08))
			for i in lid.size():
				lid[i] = (lid[i] as Vector2).rotated(-0.35) + Vector2(0.08, -0.2)
			return [cup, lid]
		"drumstick":  # meat on the bone
			return [_stick(Vector2(0.1, -0.04), Vector2(0.34, -0.28), 0.06), _circle(Vector2(0.32, -0.4), 0.08), _circle(Vector2(0.46, -0.27), 0.08),
				_ellipse(Vector2(-0.12, 0.1), Vector2(0.34, 0.28))]
		"dino_claws":  # three big hooked claws
			var cw: Array = []
			for k in 3:
				var x0 := -0.34 + k * 0.3
				cw.append(_band(Vector2(x0, 0.46), Vector2(x0 - 0.02, -0.3), Vector2(x0 + 0.24, -0.46), 0.1, 0.012))
			return cw
		# --- ice, 15 ---
		"snowman":
			return [_circle(Vector2(0, 0.26), 0.24), _circle(Vector2(0, -0.06), 0.18), _circle(Vector2(0, -0.32), 0.14)]
		"sled":
			return [[Vector2(-0.42, -0.1), Vector2(0.32, -0.1), Vector2(0.32, 0.06), Vector2(-0.42, 0.06)]]
		"ice_skate":
			return [[Vector2(-0.3, -0.5), Vector2(0.06, -0.5), Vector2(0.08, -0.06), Vector2(0.4, 0.04), Vector2(0.42, 0.24), Vector2(-0.32, 0.24)]]
		"cocoa":  # a hot mug
			var hd := _arc(Vector2(0.22, 0.16), Vector2(0.2, 0.17), -PI / 2, PI / 2)
			var hd_in := _arc(Vector2(0.22, 0.16), Vector2(0.1, 0.08), -PI / 2, PI / 2)
			hd_in.reverse()
			return [hd + hd_in, [Vector2(-0.3, -0.1), Vector2(0.24, -0.1), Vector2(0.21, 0.46), Vector2(-0.27, 0.46)]]
		"snow_globe":
			return [_circle(Vector2(0, -0.1), 0.36), [Vector2(-0.32, 0.2), Vector2(0.32, 0.2), Vector2(0.4, 0.48), Vector2(-0.4, 0.48)]]
		# --- candy, 15 ---
		"chocolate":  # a bar, half unwrapped
			return [[Vector2(-0.34, -0.48), Vector2(0.34, -0.48), Vector2(0.34, 0.2), Vector2(-0.34, 0.2)],
				[Vector2(-0.4, 0.04), Vector2(-0.27, 0.1), Vector2(-0.13, 0.02), Vector2(0.0, 0.1), Vector2(0.13, 0.02), Vector2(0.27, 0.1),
					Vector2(0.4, 0.04), Vector2(0.4, 0.5), Vector2(-0.4, 0.5)]]
		"cookie":  # with a bite out of it
			var ck: Array = []
			var bite := Vector2(0.4, -0.28)
			for i in 40:
				var q := Vector2.from_angle(TAU * i / 40.0) * 0.44
				if q.distance_to(bite) < 0.2:
					q = bite + (q - bite).normalized() * 0.2
				ck.append(q)
			return [ck]
		"cake_slice":
			return [[Vector2(-0.46, 0.12), Vector2(0.42, -0.16), Vector2(0.42, 0.42), Vector2(-0.46, 0.42)],
				[Vector2(-0.46, 0.12), Vector2(0.42, -0.16), Vector2(0.42, -0.04), Vector2(-0.4, 0.2)], _circle(Vector2(0.24, -0.24), 0.09)]
		"jelly_bean":
			var jb: Array = []
			for i in 32:
				var a := TAU * i / 32.0
				jb.append(Vector2(cos(a) * 0.44, sin(a) * 0.22 + 0.14 * sin(a) * sin(a) - 0.06).rotated(-0.3))
			return [jb]
		"gumdrop":
			return [_arc(Vector2(0, 0.38), Vector2(0.4, 0.74), PI, TAU)]
		# --- lava, 15 ---
		"chili":  # a hot pepper
			var body := _curve(Vector2(-0.3, -0.3), Vector2(0.26, -0.24), Vector2(0.46, 0.44))
			body.append_array(_curve(Vector2(0.46, 0.44), Vector2(-0.12, 0.24), Vector2(-0.3, 0.02)))
			return [body, _ellipse(Vector2(-0.32, -0.14), Vector2(0.08, 0.17))]
		"sun":
			var rays: Array = []
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0)
				rays.append([d * 0.26 + d.orthogonal() * 0.1, d * 0.5, d * 0.26 - d.orthogonal() * 0.1])
			rays.append(_circle(Vector2.ZERO, 0.3))
			return rays
		"campfire":
			var fire: Array = []
			for q in _shapes("flame")[0]:
				fire.append(q * 0.72 + Vector2(0, -0.12))
			return [fire, _stick(Vector2(-0.42, 0.42), Vector2(0.38, 0.22), 0.08), _stick(Vector2(0.42, 0.42), Vector2(-0.38, 0.22), 0.08)]
		"dragon_tail":  # ending in a spade
			var end := Vector2(0.28, -0.12)
			var d := (end - Vector2(0.02, 0.44)).normalized()
			var n := d.orthogonal()
			return [_band(Vector2(-0.5, 0.28), Vector2(0.02, 0.6), end, 0.13, 0.06),
				[end - n * 0.22 - d * 0.06, end + d * 0.34, end + n * 0.22 - d * 0.06, end + d * 0.06]]
		"lantern":
			return [[Vector2(-0.2, -0.3), Vector2(0.2, -0.3), Vector2(0.12, -0.4), Vector2(-0.12, -0.4)],
				[Vector2(-0.24, -0.3), Vector2(0.24, -0.3), Vector2(0.24, 0.36), Vector2(-0.24, 0.36)],
				[Vector2(-0.3, 0.36), Vector2(0.3, 0.36), Vector2(0.3, 0.46), Vector2(-0.3, 0.46)]]
	return [_circle(Vector2.ZERO, 0.4)]


## Extra ink lines drawn on top (stalks, fin ribs, inner ear).
static func _lines(id: String) -> Array:
	match id:
		"antenna":
			return [[Vector2(0.0, 0.5), Vector2(0.06, 0.2), Vector2(0.0, -0.12)]]
		"fin":
			return [[Vector2(-0.2, 0.45), Vector2(-0.02, -0.05)], [Vector2(0.05, 0.45), Vector2(0.1, 0.0)]]
		"planet":  # the ring
			var ring: Array = []
			for i in 25:
				var a := TAU * i / 24.0
				ring.append(Vector2(cos(a) * 0.5, sin(a) * 0.12).rotated(-0.35))
			return [ring]
		"helmet":
			return [[Vector2(-0.18, -0.2), Vector2(-0.08, -0.32)]]  # shine
		"shell":
			return [[Vector2(0, 0.45), Vector2(-0.3, -0.05)], [Vector2(0, 0.45), Vector2(0, -0.15)], [Vector2(0, 0.45), Vector2(0.3, -0.05)]]
		"lollipop":
			var sp: Array = []
			for i in 30:
				var a := i * 0.45
				sp.append(Vector2(cos(a), sin(a)) * (0.02 + i * 0.008) + Vector2(0, -0.18))
			return [sp]
		"crystal":
			return [[Vector2(0.0, -0.5), Vector2(0.0, 0.45)], [Vector2(-0.28, -0.2), Vector2(0.28, -0.2)]]
		"flame":
			return [[Vector2(0, 0.3), Vector2(-0.05, 0.0), Vector2(0.04, -0.2)]]
		"ear":
			var inner: Array = []
			for i in 21:
				var a := PI * 0.15 + i * PI * 0.7 / 20.0
				inner.append(Vector2(cos(a), sin(a)) * 0.24)
			return [inner]
		"ufo":  # little lights
			return [[Vector2(-0.3, 0.1), Vector2(-0.24, 0.1)], [Vector2(-0.03, 0.14), Vector2(0.03, 0.14)], [Vector2(0.24, 0.1), Vector2(0.3, 0.1)]]
		"rocket":  # a round window
			return [_ring(Vector2(0, -0.12), 0.07)]
		"starfish":
			return [[Vector2(-0.08, 0.0), Vector2(-0.06, 0.0)], [Vector2(0.06, 0.0), Vector2(0.08, 0.0)], [Vector2(-0.05, 0.1), Vector2(0.05, 0.1)]]
		"bubbles":  # shine
			return [[Vector2(-0.28, 0.1), Vector2(-0.22, 0.02)], [Vector2(0.14, -0.12), Vector2(0.18, -0.16)]]
		"clam":
			return [[Vector2(0, 0.42), Vector2(-0.2, 0.18)], [Vector2(0, 0.42), Vector2(0.2, 0.18)], [Vector2(0, -0.38), Vector2(0, -0.22)]]
		"dino_egg":  # cracked, with spots
			return [[Vector2(-0.31, -0.06), Vector2(-0.18, -0.16), Vector2(-0.06, -0.04), Vector2(0.06, -0.16), Vector2(0.18, -0.04),
				Vector2(0.31, -0.13)], _ring(Vector2(-0.12, 0.2), 0.05), _ring(Vector2(0.14, 0.26), 0.04)]
		"fern":
			var veins: Array = [[Vector2(0, 0.5), Vector2(0, -0.45)]]
			for k in 4:
				var y := 0.3 - k * 0.2
				veins.append([Vector2(0, y), Vector2(-0.15, y - 0.1)])
				veins.append([Vector2(0, y), Vector2(0.15, y - 0.1)])
			return veins
		"beanie":
			return [[Vector2(-0.3, 0.12), Vector2(-0.3, 0.38)], [Vector2(-0.1, 0.12), Vector2(-0.1, 0.38)],
				[Vector2(0.1, 0.12), Vector2(0.1, 0.38)], [Vector2(0.3, 0.12), Vector2(0.3, 0.38)]]
		"scarf":  # stripes and a fringe
			return [[Vector2(0.17, 0.2), Vector2(0.36, 0.2)], [Vector2(0.18, 0.44), Vector2(0.16, 0.5)],
				[Vector2(0.27, 0.44), Vector2(0.27, 0.5)], [Vector2(0.37, 0.44), Vector2(0.39, 0.5)],
				[Vector2(-0.3, -0.16), Vector2(-0.3, 0.07)], [Vector2(0.3, -0.16), Vector2(0.3, 0.07)]]
		"carrot_nose":
			return [[Vector2(-0.1, -0.14), Vector2(-0.04, 0.0)], [Vector2(0.12, -0.08), Vector2(0.16, 0.02)]]
		"cupcake":  # paper folds
			return [[Vector2(-0.16, 0.08), Vector2(-0.12, 0.46)], [Vector2(0.0, 0.08), Vector2(0.0, 0.46)], [Vector2(0.16, 0.08), Vector2(0.12, 0.46)]]
		"donut":  # the hole and sprinkles
			var dl: Array = [_ring(Vector2.ZERO, 0.14)]
			for k in 8:
				var a := TAU * k / 8.0 + 0.3
				var c := Vector2(cos(a), sin(a)) * 0.3
				dl.append([c - Vector2(0.04, 0).rotated(a * 2), c + Vector2(0.04, 0).rotated(a * 2)])
			return dl
		"cherry":  # stems
			return [[Vector2(-0.18, 0.07), Vector2(-0.04, -0.2), Vector2(0.08, -0.44)], [Vector2(0.2, 0.0), Vector2(0.12, -0.24), Vector2(0.08, -0.44)]]
		"cone":  # waffle
			return [[Vector2(-0.2, 0.06), Vector2(0.06, 0.34)], [Vector2(0.0, 0.0), Vector2(0.14, 0.16)],
				[Vector2(0.2, 0.06), Vector2(-0.06, 0.34)], [Vector2(0.0, 0.0), Vector2(-0.14, 0.16)]]
		"dragon_wing":  # finger bones
			return [[WING_JOINT, WING_TIPS[1]], [WING_JOINT, WING_TIPS[2]], [WING_JOINT, WING_TIPS[3]]]
		"lava_rock":  # glowing cracks
			return [[Vector2(-0.3, 0.3), Vector2(-0.12, 0.06), Vector2(-0.18, -0.16)], [Vector2(-0.12, 0.06), Vector2(0.16, 0.0), Vector2(0.3, 0.2)],
				[Vector2(0.16, 0.0), Vector2(0.1, -0.22)]]
		"volcano":  # lava running down
			return [[Vector2(-0.08, -0.22), Vector2(-0.14, 0.0), Vector2(-0.08, 0.1)], [Vector2(0.08, -0.22), Vector2(0.16, 0.04)]]
		"jetpack":  # bands round the tanks
			return [[Vector2(-0.26, -0.2), Vector2(-0.04, -0.2)], [Vector2(0.04, -0.2), Vector2(0.26, -0.2)],
				[Vector2(-0.26, 0.04), Vector2(-0.04, 0.04)], [Vector2(0.04, 0.04), Vector2(0.26, 0.04)]]
		"satellite":  # panel cells, the dish's stick
			return [[Vector2(-0.39, -0.1), Vector2(-0.39, 0.12)], [Vector2(-0.29, -0.1), Vector2(-0.29, 0.12)], [Vector2(-0.5, 0.01), Vector2(-0.2, 0.01)],
				[Vector2(0.29, -0.1), Vector2(0.29, 0.12)], [Vector2(0.39, -0.1), Vector2(0.39, 0.12)], [Vector2(0.2, 0.01), Vector2(0.5, 0.01)],
				[Vector2(0, -0.24), Vector2(0, -0.12)], [Vector2(0, -0.36), Vector2(0.0, -0.44)]]
		"eye_stalk":  # the stalk and a big pupil
			return [[Vector2(0.0, 0.5), Vector2(-0.08, 0.26), Vector2(0.0, 0.04)], _ring(Vector2(0.08, -0.2), 0.09), _ring(Vector2(0.08, -0.2), 0.05),
				_ring(Vector2(0.08, -0.2), 0.02), [Vector2(-0.08, -0.32), Vector2(-0.02, -0.38)]]
		"telescope":  # bands and a tripod
			var tl: Array = []
			for x in [-0.22, 0.18]:
				tl.append([Vector2(x, -0.1).rotated(-0.45) + Vector2(0, -0.14), Vector2(x, 0.1).rotated(-0.45) + Vector2(0, -0.14)])
			tl.append_array([[Vector2(0.02, -0.12), Vector2(-0.24, 0.5)], [Vector2(0.02, -0.12), Vector2(0.02, 0.5)], [Vector2(0.02, -0.12), Vector2(0.28, 0.5)]])
			return tl
		"mermaid_tail":  # fin ribs and scales
			return [[Vector2(0.14, 0.12), Vector2(0.36, 0.15)], [Vector2(0.14, 0.18), Vector2(0.3, 0.26)],
				[Vector2(-0.14, 0.12), Vector2(-0.36, 0.15)], [Vector2(-0.14, 0.18), Vector2(-0.3, 0.26)],
				_arc(Vector2(-0.04, -0.36), Vector2(0.05, 0.05), 0.0, PI), _arc(Vector2(0.04, -0.22), Vector2(0.05, 0.05), 0.0, PI),
				_arc(Vector2(-0.03, -0.08), Vector2(0.05, 0.05), 0.0, PI)]
		"anchor":
			return [_ring(Vector2(0, -0.4), 0.04)]
		"nest":  # twigs, spots on the middle egg
			return [[Vector2(-0.4, 0.1), Vector2(0.1, 0.2)], [Vector2(-0.2, 0.3), Vector2(0.36, 0.12)], [Vector2(-0.3, 0.2), Vector2(0.24, 0.32)],
				_ring(Vector2(-0.04, -0.28), 0.03), _ring(Vector2(0.06, -0.16), 0.025)]
		"tiny_arm":  # the elbow crease
			return [[Vector2(0.02, 0.0), Vector2(0.1, 0.08)]]
		"palm":  # rings on the trunk
			return [[Vector2(-0.03, 0.06), Vector2(0.07, 0.04)], [Vector2(-0.02, 0.22), Vector2(0.08, 0.2)], [Vector2(-0.01, 0.38), Vector2(0.1, 0.36)]]
		"earmuffs":  # fluff
			return [_ring(Vector2(-0.36, 0.2), 0.08), _ring(Vector2(0.36, 0.2), 0.08)]
		"goggles":  # shine
			return [[Vector2(-0.3, -0.06), Vector2(-0.24, -0.1)], [Vector2(0.1, -0.06), Vector2(0.16, -0.1)]]
		"ice_cube":  # shine
			return [[Vector2(-0.26, 0.0), Vector2(-0.26, 0.16)], [Vector2(-0.18, -0.22), Vector2(-0.06, -0.3)]]
		"igloo":  # snow blocks
			return [[Vector2(-0.45, 0.15), Vector2(-0.15, 0.15)], [Vector2(0.15, 0.15), Vector2(0.45, 0.15)], [Vector2(-0.34, -0.1), Vector2(0.34, -0.1)],
				[Vector2(-0.3, 0.15), Vector2(-0.3, 0.4)], [Vector2(0.3, 0.15), Vector2(0.3, 0.4)], [Vector2(-0.18, -0.1), Vector2(-0.2, 0.15)],
				[Vector2(0.18, -0.1), Vector2(0.2, 0.15)], [Vector2(0.0, -0.3), Vector2(0.0, -0.1)]]
		"candy_cane":  # stripes
			var cl: Array = []
			for y in [0.42, 0.26, 0.1, -0.06]:
				cl.append([Vector2(0.04, y), Vector2(0.2, y - 0.08)])
			for ang in [-0.5, -1.4, -2.4]:
				var d := Vector2.from_angle(ang)
				cl.append([Vector2(-0.06, -0.14) + d * 0.1, Vector2(-0.06, -0.14) + d * 0.26])
			return cl
		"gummy_bear":  # eyes, nose, tummy
			return [[Vector2(-0.08, -0.28), Vector2(-0.07, -0.27)], [Vector2(0.08, -0.28), Vector2(0.09, -0.27)],
				_arc(Vector2(0, -0.2), Vector2(0.06, 0.04), 0.2, PI - 0.2), _ring(Vector2(0, 0.2), 0.11)]
		"popsicle":  # two flavours, a drip
			return [[Vector2(-0.24, -0.08), Vector2(0.24, -0.14)], [Vector2(-0.24, 0.08), Vector2(0.24, 0.02)],
				[Vector2(0.14, 0.22), Vector2(0.14, 0.3)]]
		"macaron":  # the frilly feet
			return [[Vector2(-0.3, 0.0), Vector2(-0.3, 0.06)], [Vector2(-0.15, 0.0), Vector2(-0.15, 0.06)], [Vector2(0.0, 0.0), Vector2(0.0, 0.06)],
				[Vector2(0.15, 0.0), Vector2(0.15, 0.06)], [Vector2(0.3, 0.0), Vector2(0.3, 0.06)]]
		"dragon_horns":  # ridges
			var rl: Array = []
			for sx in [-1.0, 1.0]:
				for y in [0.22, 0.0, -0.22]:
					rl.append([Vector2(-0.4 * sx - (0.02 if y < 0 else 0.0) * sx, y), Vector2(-0.26 * sx + 0.03 * sx * (y - 0.22) / 0.22, y + 0.03)])
			return rl
		"feather":  # the shaft and a few notches
			var fl: Array = [[Vector2(0.12, 0.5), Vector2(0.08, 0.36), Vector2(-0.06, -0.4)]]
			for t in [0.25, 0.45, 0.65]:
				var p := Vector2(0.08, 0.36).lerp(Vector2(-0.06, -0.4), t)
				fl.append([p, p + Vector2(-0.13, -0.1)])
				fl.append([p, p + Vector2(0.13, -0.12)])
			return fl
		"torch":  # the wrap
			return [[Vector2(-0.1, 0.2), Vector2(0.1, 0.26)], [Vector2(-0.09, 0.32), Vector2(0.09, 0.38)]]
		"meteor":  # craters
			return [_ring(Vector2(0.2, -0.26), 0.06), _ring(Vector2(0.32, -0.1), 0.04)]
		"astro_boot":  # straps
			return [[Vector2(-0.22, -0.18), Vector2(0.12, -0.18)], [Vector2(-0.22, -0.02), Vector2(0.12, -0.02)]]
		"constellation":  # the lines between the stars
			var cl: Array = []
			for k in range(1, CONSTELLATION.size()):
				var a: Vector2 = CONSTELLATION[k - 1]
				var b: Vector2 = CONSTELLATION[k]
				var d := (b - a).normalized()
				cl.append([a + d * 0.16, b - d * 0.16])
			return cl
		"alien":  # stalks, big eyes, a smile
			return [[Vector2(-0.12, -0.26), Vector2(-0.22, -0.39)], [Vector2(0.12, -0.26), Vector2(0.22, -0.39)],
				_ring(Vector2(-0.15, 0.0), 0.1), _ring(Vector2(0.15, 0.0), 0.1), _ring(Vector2(-0.13, 0.02), 0.03), _ring(Vector2(0.17, 0.02), 0.03),
				_arc(Vector2(0, 0.2), Vector2(0.1, 0.05), 0.2, PI - 0.2)]
		"galaxy":  # two spiral arms
			var arms: Array = []
			for k in 2:
				var arm: Array = []
				for i in 30:
					var t := i / 29.0
					var a := t * PI * 2.2 + k * PI
					arm.append(Vector2(cos(a), sin(a) * 0.6) * (0.1 + t * 0.32))
				arms.append(arm)
			return arms
		"jellyfish":  # wavy tentacles, eyes
			var jl: Array = [[Vector2(-0.12, -0.2), Vector2(-0.11, -0.19)], [Vector2(0.12, -0.2), Vector2(0.13, -0.19)]]
			for x0 in [-0.24, -0.08, 0.08, 0.24]:
				var tl: Array = []
				for i in 7:
					tl.append(Vector2(x0 + sin(i * 1.3 + x0 * 9.0) * 0.04, 0.1 + i * 0.065))
				jl.append(tl)
			return jl
		"fish":  # eye, gill, smile
			return [_ring(Vector2(-0.26, -0.05), 0.045), [Vector2(-0.08, -0.15), Vector2(-0.03, 0.0), Vector2(-0.08, 0.15)],
				[Vector2(-0.42, 0.06), Vector2(-0.36, 0.08)]]
		"chest":  # bands, keyhole
			return [[Vector2(-0.3, -0.27), Vector2(-0.3, 0.42)], [Vector2(0.3, -0.27), Vector2(0.3, 0.42)], [Vector2(0, -0.04), Vector2(0, 0.03)]]
		"lighthouse":  # stripes, rays
			return [[Vector2(-0.17, 0.26), Vector2(0.17, 0.26)], [Vector2(-0.15, 0.04), Vector2(0.15, 0.04)],
				[Vector2(-0.2, -0.28), Vector2(-0.36, -0.3)], [Vector2(0.2, -0.28), Vector2(0.36, -0.3)]]
		"sailboat":  # the mast
			return [[Vector2(-0.01, -0.5), Vector2(-0.01, 0.2)]]
		"long_neck":  # eye, smile, spots
			return [[Vector2(0.18, -0.36), Vector2(0.19, -0.35)], [Vector2(0.26, -0.27), Vector2(0.32, -0.29)],
				_ring(Vector2(-0.18, 0.2), 0.04), _ring(Vector2(-0.22, -0.02), 0.03)]
		"ammonite":  # the coil and its ribs
			var coil: Array = []
			for i in 40:
				var t := i / 39.0
				coil.append(Vector2.from_angle(t * TAU * 2.2) * lerpf(0.04, 0.36, t))
			var al: Array = [coil]
			for k in 10:
				var d := Vector2.from_angle(TAU * k / 10.0 + 0.3)
				al.append([d * 0.3, d * 0.42])
			return al
		"drumstick":  # shine
			return [_arc(Vector2(-0.12, 0.1), Vector2(0.22, 0.17), PI * 1.1, PI * 1.45)]
		"snowman":  # eyes, nose, buttons, twig arms
			return [[Vector2(-0.05, -0.35), Vector2(-0.04, -0.34)], [Vector2(0.05, -0.35), Vector2(0.06, -0.34)], [Vector2(0.0, -0.3), Vector2(0.1, -0.28)],
				[Vector2(0, -0.1), Vector2(0.01, -0.09)], [Vector2(0, 0.02), Vector2(0.01, 0.03)], [Vector2(0, 0.2), Vector2(0.01, 0.21)],
				[Vector2(-0.17, -0.08), Vector2(-0.4, -0.24)], [Vector2(-0.32, -0.19), Vector2(-0.36, -0.28)],
				[Vector2(0.17, -0.08), Vector2(0.4, -0.24)], [Vector2(0.32, -0.19), Vector2(0.36, -0.28)]]
		"sled":  # legs and a curled runner
			return [[Vector2(-0.3, 0.06), Vector2(-0.3, 0.3)], [Vector2(0.2, 0.06), Vector2(0.2, 0.3)], [Vector2(-0.46, 0.3), Vector2(0.32, 0.3)],
				_arc(Vector2(0.32, 0.18), Vector2(0.12, 0.12), PI / 2, -PI / 2)]
		"ice_skate":  # laces and the blade
			return [[Vector2(-0.2, -0.3), Vector2(0.02, -0.3)], [Vector2(-0.2, -0.16), Vector2(0.04, -0.16)],
				[Vector2(-0.24, 0.24), Vector2(-0.24, 0.4)], [Vector2(0.26, 0.24), Vector2(0.26, 0.4)], [Vector2(-0.38, 0.4), Vector2(0.4, 0.4)],
				_arc(Vector2(0.4, 0.32), Vector2(0.08, 0.08), PI / 2, -PI / 2)]
		"cocoa":  # steam
			var sl: Array = []
			for x0 in [-0.14, 0.06]:
				var w: Array = []
				for i in 7:
					w.append(Vector2(x0 + sin(i * 1.1) * 0.05, -0.18 - i * 0.05))
				sl.append(w)
			return sl
		"snow_globe":  # a little tree, snowflakes
			return [[Vector2(-0.12, 0.12), Vector2(0, -0.22), Vector2(0.12, 0.12), Vector2(-0.12, 0.12)], [Vector2(0, 0.12), Vector2(0, 0.2)],
				[Vector2(-0.22, -0.24), Vector2(-0.21, -0.23)], [Vector2(0.2, -0.3), Vector2(0.21, -0.29)], [Vector2(0.22, 0.0), Vector2(0.23, 0.01)],
				[Vector2(-0.24, 0.02), Vector2(-0.23, 0.03)]]
		"chocolate":  # squares
			return [[Vector2(0, -0.48), Vector2(0, 0.04)], [Vector2(-0.34, -0.24), Vector2(0.34, -0.24)]]
		"cookie":  # chips
			return [_ring(Vector2(-0.2, -0.14), 0.04), _ring(Vector2(0.06, 0.18), 0.04), _ring(Vector2(-0.12, 0.26), 0.03),
				_ring(Vector2(0.2, -0.02), 0.03), _ring(Vector2(-0.02, -0.26), 0.03)]
		"cake_slice":  # the cream between the layers
			return [[Vector2(-0.36, 0.28), Vector2(0.42, 0.16)]]
		"jelly_bean":  # shine
			return [[Vector2(-0.26, -0.02), Vector2(-0.1, -0.08)]]
		"gumdrop":  # sugar
			return [[Vector2(-0.2, 0.1), Vector2(-0.18, 0.12)], [Vector2(0.1, -0.12), Vector2(0.12, -0.1)], [Vector2(0.2, 0.2), Vector2(0.22, 0.22)],
				[Vector2(-0.06, 0.26), Vector2(-0.04, 0.28)], [Vector2(-0.12, -0.14), Vector2(-0.1, -0.12)]]
		"chili":  # a curly stalk, shine
			return [[Vector2(-0.36, -0.22), Vector2(-0.44, -0.36), Vector2(-0.36, -0.46), Vector2(-0.26, -0.44)],
				[Vector2(-0.1, -0.14), Vector2(0.1, -0.06)]]
		"sun":  # a happy face
			return [[Vector2(-0.1, -0.06), Vector2(-0.09, -0.05)], [Vector2(0.1, -0.06), Vector2(0.11, -0.05)], _arc(Vector2(0, 0.04), Vector2(0.14, 0.1), 0.3, PI - 0.3)]
		"lantern":  # handle, bars, a flame inside
			return [_arc(Vector2(0, -0.4), Vector2(0.1, 0.1), PI, TAU), [Vector2(-0.16, -0.3), Vector2(-0.16, 0.36)], [Vector2(0.16, -0.3), Vector2(0.16, 0.36)],
				[Vector2(0, 0.2), Vector2(-0.07, 0.1), Vector2(0, -0.1), Vector2(0.07, 0.1), Vector2(0, 0.2)]]
	return []


## Part of an ellipse, from angle a to b.
static func _arc(c: Vector2, r: Vector2, a: float, b: float) -> Array:
	var out: Array = []
	for i in 17:
		var t := lerpf(a, b, i / 16.0)
		out.append(c + Vector2(cos(t) * r.x, sin(t) * r.y))
	return out


static func _star(c: Vector2, r_out: float, r_in: float) -> Array:
	var out: Array = []
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		out.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return out


## A quadratic curve from a to b, pulled towards c.
static func _curve(a: Vector2, c: Vector2, b: Vector2) -> Array:
	var out: Array = []
	for i in 9:
		var t := i / 8.0
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	out.pop_back()  # (the next piece starts there)
	return out


## An upright pill: w wide, h tall.
static func _capsule(c: Vector2, w: float, h: float) -> Array:
	var r := w / 2
	return _arc(c + Vector2(0, -h / 2 + r), Vector2(r, r), PI, TAU) + _arc(c + Vector2(0, h / 2 - r), Vector2(r, r), 0.0, PI)


## A thick line from a to b with round ends (branches, arms, toes).
static func _stick(a: Vector2, b: Vector2, w: float) -> Array:
	var ang := (b - a).angle()
	return _arc(b, Vector2(w, w), ang - PI / 2, ang + PI / 2) + _arc(a, Vector2(w, w), ang + PI / 2, ang + PI * 1.5)


## A leaf from a to b, `w` of its length wide.
static func _leaf(a: Vector2, b: Vector2, w: float) -> Array:
	var mid := (a + b) / 2
	var side := (b - a).orthogonal() * w / 2
	return _curve(a, mid + side, b) + _curve(b, mid - side, a)


## A thick quadratic curve from a to b, pulled towards c, w0 wide at a and w1 at b.
static func _band(a: Vector2, c: Vector2, b: Vector2, w0: float, w1: float) -> Array:
	var left: Array = []
	var right: Array = []
	for i in 13:
		var t := i / 12.0
		var p := a.lerp(c, t).lerp(c.lerp(b, t), t)
		var n := (c - a).lerp(b - c, t).normalized().orthogonal() * lerpf(w0, w1, t)
		left.append(p + n)
		right.append(p - n)
	right.reverse()
	return left + right


## A wavy strand rising from the bottom (seaweed).
static func _strand(x: float, height: float, phase: float) -> Array:
	var left: Array = []
	var right: Array = []
	for i in 13:
		var t := i / 12.0
		var cx := x + sin(t * PI * 2.0 + phase) * 0.07
		var w := lerpf(0.11, 0.03, t)
		left.append(Vector2(cx - w, 0.5 - t * height))
		right.append(Vector2(cx + w, 0.5 - t * height))
	right.reverse()
	return left + right


## A closed circle as an ink line (windows, holes, spots).
static func _ring(c: Vector2, r: float) -> Array:
	var out := _circle(c, r)
	out.append(out[0])
	return out


static func _ellipse(c: Vector2, r: Vector2) -> Array:
	var out: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		out.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return out


static func _circle(c: Vector2, r: float) -> Array:
	var out: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out
