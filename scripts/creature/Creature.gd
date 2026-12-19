class_name Creature
extends Node2D
## A living creature assembled from the child's drawings.
## Origin = the point on the ground under the creature.
## Node tree:  Creature -> visual (turn + jump) -> rig (squash, growth) -> parts
## All motion is procedural (spec 6.4) so it fits any drawing.

signal tapped(creature: Creature)

enum State { IDLE, WALK, JUMP, HAPPY, EAT, SLEEP, FROZEN }

const BODY_PX := 200.0
const GRAVITY := 2400.0
const FLY_HOVER := 1.0     # seconds a flying creature hangs at the top
const FLY_TOP := 170.0     # how high it flies, in its own pixels, in every world
const GROWTH_SCALE := [1.0, 1.2, 1.44]
const HINT_GAP := 14.0     # between a hint bubble and the face under it

var data: Dictionary = {}
var skel_id := "blob"
var move_kind := "walk"

var visual: Node2D
var rig: Node2D
var body: PartMesh
var head: PartMesh
var tail: PartMesh
var legs: Array[PartMesh] = []
var arms: Array[PartMesh] = []
var wings: Array[PartMesh] = []
var fins: Array[PartMesh] = []
var face: CreatureFace
var voice: CreatureVoice

var state := State.IDLE
var state_time := 0.0
var auto_wander := true
## Habitat gravity (space = low): jumps go higher and float longer.
var gravity_scale := 1.0
## Ice habitat: after a walk the creature keeps sliding a little and wobbles.
var slippery := false
var _slide_v := 0.0
var wander_bounds := Vector2(-450, 450)
var facing := 1.0
var leg_len := 0.0
var height := 0.0

var _t := 0.0
var _walk_target := 0.0
var _idle_wait := 2.0
var _jump_h := 0.0
var _jump_v := 0.0
var _airborne := false
var _jump_delay := -1.0
var _squash := 0.0
var _squash_v := 0.0
var _speed := 90.0
var _jump_power := 1.0
var _hover := 0.0
var _next_state_after := State.IDLE
var _hop_timer := 0.0
var _spin := -1.0          # >= 0 while doing a somersault (stage 1+ trick)
var _fly := -1.0           # flying (last stage's trick): -1 off, 0 on the way up, then seconds since the top
var _trail: CPUParticles2D  # sparkly dust falling from a flying creature
var _zzz_timer := 0.0
var _glow := 0.0     # 0..1, eased up while it is happy (spec 6.4 "mutlu = parlak")
var _shine := 0.0    # a bath's sparkle on top of that, fading out
var _bright := 1.0   # the brightness its parts were last given
var _hint_label: Label
var _rng := RandomNumberGenerator.new()


func assemble(images: Dictionary) -> void:
	_rng.randomize()
	skel_id = data.get("skeleton", "blob")
	var skel := GameData.skeleton(skel_id)
	move_kind = skel.get("move", "walk")
	var wob := float(skel.get("wobble", 0.01))
	var pers: Dictionary = data.get("personality", {})
	_speed = 90.0 * float(pers.get("speed", 1.0))
	_jump_power = float(pers.get("jump", 1.0))

	visual = Node2D.new()
	visual.name = "Visual"
	add_child(visual)
	rig = Node2D.new()
	rig.name = "Rig"
	visual.add_child(rig)

	match skel_id:
		"biped":
			_layout_biped(images, wob)
		"quadruped":
			_layout_quad(images, wob)
		"flyer":
			_layout_flyer(images, wob)
		"swimmer":
			_layout_swimmer(images, wob)
		_:
			_layout_blob(images, wob)

	_ground_legs()
	_sort_layers()
	_setup_face(skel)
	for p in all_parts():
		var s := minf(absf(p.base_scale.x), absf(p.base_scale.y))
		p.set_outline(3.5, s)
	voice = CreatureVoice.new()
	voice.pitch = float(pers.get("pitch", 1.0))
	add_child(voice)
	apply_growth()
	_idle_wait = _rng.randf_range(0.8, 2.5)


func _sort_layers() -> void:
	var kids: Array = []
	var i := 0
	for k in rig.get_children():
		kids.append([k.layer * 1000 + i, k])
		i += 1
	kids.sort_custom(func(a, b): return a[0] < b[0])
	for j in kids.size():
		rig.move_child(kids[j][1], j)


func all_parts() -> Array[PartMesh]:
	var out: Array[PartMesh] = []
	for p in [body, head, tail]:
		if p:
			out.append(p)
	out.append_array(legs)
	out.append_array(arms)
	out.append_array(wings)
	out.append_array(fins)
	return out


func apply_growth() -> void:
	var stage := int(data.get("growth", {}).get("stage", 0))
	rig.set_meta("growth", GROWTH_SCALE[clampi(stage, 0, 2)])
	if voice:
		voice.pitch = float(data.get("personality", {}).get("pitch", 1.0)) * (1.0 - 0.1 * stage)
		voice._cache.clear()


## Grow-up moment: pulse, then settle at the new size (spec 3.4: +20%, deeper voice).
func grow_to(stage: int) -> void:
	data["growth"]["stage"] = stage
	var from := growth_scale()
	var to: float = GROWTH_SCALE[clampi(stage, 0, 2)]
	var t := create_tween()
	t.tween_method(func(v: float): rig.set_meta("growth", v), from, to * 1.15, 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_method(func(v: float): rig.set_meta("growth", v), to * 1.15, to, 0.3).set_trans(Tween.TRANS_BACK)
	t.tween_callback(func():
		apply_growth()
		show_new_move(stage))


## Right after growing it shows off the move it has just learned (spec 3.4):
## a somersault at the middle stage, flying at the last.
func show_new_move(stage: int) -> void:
	set_state(State.HAPPY)
	if voice:
		voice.play("giggle")
	if stage >= 2:
		fly()
	else:
		jump(1.2)
		_spin = 0.0


## Small thought bubble above the head with an icon (hungry, sleepy…).
## `word`: the word the icon stands for, when it says one (its drawn picture
## is shown in the bubble once it comes, Art.gd).
func show_hint(icon: String, seconds: float = 2.5, word: String = "") -> void:
	if _hint_label == null:
		_hint_label = Label.new()
		_hint_label.add_theme_font_size_override("font_size", 44)
		_hint_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 30, 3))
		_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_hint_label)
	_hint_label.text = icon
	_hint_label.reset_size()
	# a word it says: the word's drawn picture in the bubble, once it comes
	Art.dress(_hint_label, Art.word(word) if word != "" else null, true)
	_hint_label.visible = true
	_place_hint()
	_hint_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_hint_label, "modulate:a", 1.0, 0.2)
	t.tween_interval(seconds)
	t.tween_property(_hint_label, "modulate:a", 0.0, 0.3)
	t.tween_callback(func(): _hint_label.visible = false)


## Above the head wherever the head is: it rises with a jump, a walk's bob
## and a flyer's or swimmer's hover (they move `visual`, the bubble is not in
## it). And above the face wherever it is this frame (high on the head where
## the child put it, lifted by a jump's stretch, a flip or a swimmer's tilt),
## so it never sits on the face; never above the top of the screen (up
## there, beside the face).
func _place_hint() -> void:
	var size := _hint_label.size
	var p := Vector2(-size.x / 2, visual.position.y - height * growth_scale() - 110.0)
	if not is_inside_tree():
		_hint_label.position = p
		return
	var fb := _face_box() if face else Rect2()
	if face:
		p.y = minf(p.y, fb.position.y - HINT_GAP - size.y)
	var xf := get_global_transform_with_canvas()
	var top := (xf * p).y
	if top < 6.0:
		p.y += (6.0 - top) / maxf(0.01, xf.get_scale().y)
		if face and p.y + size.y > fb.position.y - HINT_GAP:
			# no room above it: beside the face, on the roomier side
			if (xf * fb.get_center()).x < get_viewport_rect().size.x * 0.5:
				p.x = fb.end.x + HINT_GAP
			else:
				p.x = fb.position.x - HINT_GAP - size.x
	_hint_label.position = p


## The face (eyes and mouth) in the creature's own coordinates, as it is
## drawn this frame.
func _face_box() -> Rect2:
	var xf := get_global_transform().affine_inverse() * face.get_global_transform()
	var box := Rect2(xf * face.eye_rect().position, Vector2.ZERO)
	for r: Rect2 in [face.eye_rect(), face.mouth_rect()]:
		for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			box = box.expand(xf * corner)
	return box


func growth_scale() -> float:
	return float(rig.get_meta("growth", 1.0))


# --- layout ------------------------------------------------------------------

func _part(kind: String, img: Image, pivot: Vector2, wob: float) -> PartMesh:
	var p := PartMesh.new()
	p.name = kind.capitalize()
	p.setup(kind, img, pivot, wob)
	rig.add_child(p)
	return p


func _cs(img: Image) -> Vector2:
	return CreatureBuilder.content_size(img)


## A point on the body image -> rig coordinates.
func _on_body(p: Vector2) -> Vector2:
	return body.base_position + (p - body.pivot) * body.base_scale.y


func _layout_blob(images: Dictionary, wob: float) -> void:
	var img: Image = images["body"]
	var s := BODY_PX * 1.1 / maxf(_cs(img).x, _cs(img).y)
	# stand on the lowest ink, not on wherever the middle column ends
	# (a slanted or lopsided blob would otherwise sink into the ground)
	var piv := Vector2(CreatureBuilder.col_bottom(img, 0.5).x, CreatureBuilder.bottom_center(img).y)
	body = _part("body", img, piv, wob)
	body.place(Vector2.ZERO, s)
	height = _cs(img).y * s


func _layout_biped(images: Dictionary, wob: float) -> void:
	var bimg: Image = images["body"]
	var bc := _cs(bimg)
	var sb := BODY_PX * 0.8 / maxf(bc.x, bc.y)
	leg_len = BODY_PX * 0.4
	body = _part("body", bimg, CreatureBuilder.col_bottom(bimg, 0.5), wob)
	body.place(Vector2(0, -leg_len), sb)
	_add_legs(images["leg"], [0.28, 0.72], [true, false], [-1, -1], wob)
	# arms
	var aimg: Image = images["arm"]
	var apiv := CreatureBuilder.left_center(aimg)
	var alen := maxf(8.0, aimg.get_width() - PartRenderer.PAD - apiv.x)
	var sa := minf(BODY_PX * 0.4 / alen, BODY_PX * 0.32 / maxf(_cs(aimg).y, 1.0))
	for side in [1, -1]:
		var bp := CreatureBuilder.row_right(bimg, 0.4) if side == 1 else CreatureBuilder.row_left(bimg, 0.4)
		var pos := _on_body(bp) + Vector2(-side * alen * sa * 0.15, 0)
		var arm := _part("arm", aimg, apiv, wob)
		arm.place(pos, sa, -1, side == -1)
		arm.base_rotation = 0.55 * side
		arm.rotation = arm.base_rotation
		arms.append(arm)
	_add_head(images["head"], 0.5, Vector2.ZERO, clampf(bc.x * sb * 0.95, BODY_PX * 0.5, BODY_PX * 0.8), wob)


func _layout_quad(images: Dictionary, wob: float) -> void:
	var bimg: Image = images["body"]
	var bc := _cs(bimg)
	var sb := BODY_PX * 0.95 / maxf(bc.x, bc.y)
	leg_len = BODY_PX * 0.32
	body = _part("body", bimg, CreatureBuilder.col_bottom(bimg, 0.5), wob)
	body.place(Vector2(0, -leg_len), sb)
	# far legs darker and behind, near legs in front of them
	_add_legs(images["leg"], [0.2, 0.68, 0.32, 0.8], [false, false, false, false], [-3, -3, -2, -2], wob)
	legs[0].color = Color(0.78, 0.78, 0.86)
	legs[1].color = Color(0.78, 0.78, 0.86)
	# tail: drawn extending left, joint at its right end
	var timg: Image = images["tail"]
	var tpiv := CreatureBuilder.right_center(timg)
	var tlen := maxf(8.0, tpiv.x - PartRenderer.PAD)
	var st := minf(BODY_PX * 0.5 / tlen, BODY_PX * 0.35 / maxf(_cs(timg).y, 1.0))
	tail = _part("tail", timg, tpiv, wob * 2.0)
	tail.place(_on_body(CreatureBuilder.row_left(bimg, 0.35)) + Vector2(tlen * st * 0.12, 0), st, -1)
	_add_head(images["head"], 0.84, Vector2(BODY_PX * 0.06, 0), BODY_PX * 0.62, wob)


func _layout_flyer(images: Dictionary, wob: float) -> void:
	var bimg: Image = images["body"]
	var bc := _cs(bimg)
	var sb := BODY_PX * 0.75 / maxf(bc.x, bc.y)
	_hover = BODY_PX * 0.55
	body = _part("body", bimg, CreatureBuilder.col_bottom(bimg, 0.5), wob)
	body.place(Vector2.ZERO, sb)
	var wimg: Image = images["wing"]
	var wpiv := CreatureBuilder.left_center(wimg)
	var wlen := maxf(8.0, wimg.get_width() - PartRenderer.PAD - wpiv.x)
	var sw := minf(BODY_PX * 0.6 / wlen, BODY_PX * 0.5 / maxf(_cs(wimg).y, 1.0))
	for side in [1, -1]:
		var bp := CreatureBuilder.row_right(bimg, 0.35) if side == 1 else CreatureBuilder.row_left(bimg, 0.35)
		var w := _part("wing", wimg, wpiv, wob)
		w.place(_on_body(bp) + Vector2(-side * wlen * sw * 0.2, 0), sw, -1, side == -1)
		w.base_rotation = -0.35 * side
		wings.append(w)
	_add_head(images["head"], 0.5, Vector2.ZERO, clampf(bc.x * sb * 0.95, BODY_PX * 0.5, BODY_PX * 0.75), wob)


## Fish-like: wide body, a dorsal fin on top, a side fin, tail on the left.
func _layout_swimmer(images: Dictionary, wob: float) -> void:
	var bimg: Image = images["body"]
	var bc := _cs(bimg)
	var sb := BODY_PX * 0.95 / maxf(bc.x, bc.y)
	_hover = BODY_PX * 0.3
	body = _part("body", bimg, CreatureBuilder.col_bottom(bimg, 0.5), wob)
	body.place(Vector2.ZERO, sb)
	var fimg: Image = images["fin"]
	var fc := _cs(fimg)
	var fpiv := CreatureBuilder.bottom_center(fimg)
	var sf := BODY_PX * 0.42 / maxf(fc.x, fc.y)
	# dorsal fin behind the body, sticking out of the top
	var dorsal := _part("fin", fimg, fpiv, wob * 1.5)
	dorsal.place(_on_body(CreatureBuilder.col_top(bimg, 0.45)) + Vector2(0, fc.y * sf * 0.3), sf, -1)
	fins.append(dorsal)
	# side fin in front, lying along the belly, pointing back
	var side := _part("fin", fimg, fpiv, wob * 1.5)
	side.place(_on_body(CreatureBuilder.col_bottom(bimg, 0.36)) + Vector2(0, -bc.y * sb * 0.22), sf * 0.6, 1)
	side.base_rotation = -2.3
	side.rotation = side.base_rotation
	fins.append(side)
	var timg: Image = images["tail"]
	var tpiv := CreatureBuilder.right_center(timg)
	var tlen := maxf(8.0, tpiv.x - PartRenderer.PAD)
	var st := minf(BODY_PX * 0.5 / tlen, BODY_PX * 0.45 / maxf(_cs(timg).y, 1.0))
	tail = _part("tail", timg, tpiv, wob * 2.0)
	tail.place(_on_body(CreatureBuilder.row_left(bimg, 0.5)) + Vector2(tlen * st * 0.12, 0), st, -1)
	height = bc.y * sb


func _add_legs(limg: Image, xfs: Array, mirrors: Array, zs: Array, wob: float) -> void:
	var piv := CreatureBuilder.top_center(limg)
	var below := maxf(8.0, limg.get_height() - PartRenderer.PAD - piv.y)
	var cw := maxf(8.0, _cs(limg).x)
	var max_w := BODY_PX * (0.45 if skel_id == "biped" else 0.3)
	for i in xfs.size():
		var attach := _on_body(CreatureBuilder.col_bottom(body.image, xfs[i])) + Vector2(0, -leg_len * 0.18)
		var s_len := maxf(-attach.y, leg_len * 0.5) / below
		# a leg drawn wide/flat must not become a giant: cap the width,
		# then stretch it (at most 3x) so the foot still reaches the ground
		var sx := minf(s_len, max_w / cw)
		var sy := minf(s_len, sx * 3.0)
		# a leg that would sink below the ground is raised (its top hides
		# behind the body); one that falls short is handled by _ground_legs
		var foot := attach.y + below * sy
		if foot > 0.0:
			attach.y -= foot
		var leg := _part("leg", limg, piv, wob * 0.5)
		leg.place_xy(attach, Vector2(sx, sy), zs[i], mirrors[i])
		legs.append(leg)


## Lowest point of a leg in rig coordinates.
func _foot_y(leg: PartMesh) -> float:
	return leg.base_position.y + (leg.image.get_height() - PartRenderer.PAD - leg.pivot.y) * leg.base_scale.y


## Short legs (a wide or flat drawing, capped so it does not turn into a
## giant) must not leave the creature hovering: it sits down until the
## nearest foot touches the ground, and the other feet stretch the
## remaining little way (the body is not flat underneath).
func _ground_legs() -> void:
	if legs.is_empty():
		return
	var lift := INF
	for leg in legs:
		lift = minf(lift, -_foot_y(leg))
	if lift > 0.0:
		for p in rig.get_children():
			p.base_position.y += lift
			p.position.y += lift
		height -= lift
	for leg in legs:
		var gap := -_foot_y(leg)
		var reach := _foot_y(leg) - leg.base_position.y
		if gap > 0.5 and reach > 0.0:
			leg.base_scale.y *= (reach + gap) / reach
			leg.scale = leg.base_scale


func _add_head(himg: Image, body_xf: float, offset: Vector2, target: float, wob: float) -> void:
	var hc := _cs(himg)
	var sh := target / maxf(hc.x, hc.y)
	head = _part("head", himg, CreatureBuilder.bottom_center(himg), wob)
	var attach := _on_body(CreatureBuilder.col_top(body.image, body_xf))
	head.place(attach + offset + Vector2(0, hc.y * sh * 0.18), sh, 1)
	height = -(head.base_position.y - hc.y * sh * 0.82)


func _setup_face(skel: Dictionary) -> void:
	var host: PartMesh = head if head else body
	var fd: Dictionary = data.get("face", {})
	var fp: Array = fd.get("pos", skel.get("face_pos", [0.5, 0.42]))
	face = CreatureFace.new()
	face.name = "Face"
	face.eyes = fd.get("eyes", "round")
	face.mouth = fd.get("mouth", "smile")
	var cs := _cs(host.image)
	face.face_width = clampf(cs.x * 0.62, 60.0, cs.y * 1.1)
	host.add_child(face)
	var n := Vector2(float(fp[0]), float(fp[1]))
	# left at the default spot (not dragged by the child): keep it on the ink
	var dflt: Array = skel.get("face_pos", [0.5, 0.42])
	if n.is_equal_approx(Vector2(float(dflt[0]), float(dflt[1]))):
		n = CreatureBuilder.face_spot(host.image, n)
	set_face_pos(n)


func face_host() -> PartMesh:
	return head if head else body


## Normalized position on the host part's content -> face node position.
func set_face_pos(n: Vector2) -> void:
	var host := face_host()
	var cs := _cs(host.image)
	var p := Vector2(PartRenderer.PAD, PartRenderer.PAD) + n.clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9)) * cs
	face.position = host.tex_to_local(p)


func face_pos_from_global(gp: Vector2) -> Vector2:
	var host := face_host()
	var local := host.to_local(gp) + host.pivot - Vector2(PartRenderer.PAD, PartRenderer.PAD)
	return (local / _cs(host.image)).clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))


# --- behaviour -----------------------------------------------------------------

func set_state(s: State) -> void:
	state = s
	state_time = 0.0
	if face:
		match s:
			State.HAPPY:
				face.mood = "happy"
			State.EAT:
				face.mood = "eat"
			State.SLEEP:
				face.mood = "sleep"
			_:
				face.mood = ""


func freeze(on: bool) -> void:
	set_state(State.FROZEN if on else State.IDLE)
	if face:
		face.animate = not on
		face.blink = 0.0
		face.queue_redraw()


## Body centre in global coords, including the current jump height.
func body_center_global() -> Vector2:
	return to_global(Vector2(0, -_jump_h - height * growth_scale() * 0.5))


## Current jump height in global pixels.
func jump_height_global() -> float:
	return _jump_h * global_scale.y


## A harmless bump: squash and wobble.
func bump() -> void:
	_squash_v += 3.0
	say("giggle")


func is_airborne() -> bool:
	return _airborne or _jump_delay >= 0.0


## personal: scale by the creature's jumpiness (0.8–1.3). Games where the
## jump must clear or reach something pass false, so every creature gets
## the same fair jump.
func jump(power: float = 1.0, personal: bool = true) -> void:
	if _airborne or _jump_delay >= 0.0:
		return
	_squash_v += 2.2
	_jump_delay = 0.11
	_jump_v = 820.0 * (_jump_power if personal else 1.0) * power
	if voice:
		voice.play("jump")


func be_happy() -> void:
	set_state(State.HAPPY)
	if voice:
		voice.play("giggle")
	# grown-up creatures know tricks: a somersault, and at the last stage
	# flying and a song (spec 3.4)
	var st := CreatureBrain.stage(data)
	if st >= 2 and _rng.randf() < 0.3:
		sing()
	elif st >= 2 and _rng.randf() < 0.3 and not is_airborne():
		fly()
	elif st >= 1 and _rng.randf() < 0.4 and not _airborne:
		jump(1.15)
		_spin = 0.0


## The last stage's trick (spec 3.4 "uçma"): up it goes, hangs in the air a
## moment flapping whatever it has (arms, wings, legs paddling), then glides
## down. It rises to the same height (FLY_TOP) in every world, low gravity or
## not, so it stays on the screen; caught in the middle of a little jump, it
## flaps on up from there.
func fly() -> void:
	if not is_airborne():
		_squash_v += 2.2
		_jump_delay = 0.11
		_jump_h = 0.0
	_jump_v = sqrt(2.0 * GRAVITY * gravity_scale * maxf(0.0, FLY_TOP - _jump_h))
	_fly = 0.0
	if voice:
		voice.play("whee")
	if _trail == null:
		_trail = UiKit.sparkles(16)
		_trail.one_shot = false
		_trail.explosiveness = 0.0
		_trail.lifetime = 0.9
		_trail.direction = Vector2.DOWN
		_trail.spread = 35.0
		_trail.initial_velocity_min = 40.0
		_trail.initial_velocity_max = 110.0
		_trail.gravity = Vector2(0, 140)
		_trail.scale_amount_min = 0.55
		_trail.scale_amount_max = 1.05
		_trail.local_coords = false   # the dust stays where it fell
		_trail.show_behind_parent = true
		add_child(_trail)


func is_flying() -> bool:
	return _fly > 0.0 and _airborne


## Hungry (spec 3.2 "karnı guruldar"): a ripple through its tummy, a little
## squash and a low gurgle; it looks at `food` (the 🍎 button) when given.
func rumble(food: Vector2 = Vector2.INF) -> void:
	if body:
		body.poke_at(body_center_global())
	_squash_v += 1.2
	if voice:
		voice.play("rumble")
	if food != Vector2.INF:
		look_at_global(food)


## A big yawn: eyes half shut, mouth wide open, a stretch up, then back to
## normal. Its first one when it comes alive (spec 3.1), and when it is sleepy.
func yawn(sound: bool = true) -> void:
	if voice and sound:
		voice.play("yawn")
	_squash_v -= 1.4   # (negative squash: taller and thinner)
	if face == null:
		return
	face.mood = "yawn"
	face.drowsy = true
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(func():
		face.drowsy = false
		if face.mood == "yawn":
			face.mood = "")


## Content and cared for (spec 3.2): a few little hearts rise around it. No
## number anywhere: these and its face are how happy it is.
func float_hearts(count: int = 3) -> void:
	var top := height * growth_scale()
	for i in count:
		var hl := Label.new()
		hl.text = "❤️"
		hl.add_theme_font_size_override("font_size", 36 - i * 5)
		# from just over its head, so they never cross its face
		hl.position = Vector2(-70.0 + i * 50.0 + _rng.randf_range(-12.0, 12.0), visual.position.y - top - 50.0 - (i % 2) * 24.0)
		hl.modulate.a = 0.0
		add_child(hl)
		var d := i * 0.35
		var t := hl.create_tween().set_parallel(true)
		t.tween_property(hl, "modulate:a", 1.0, 0.2).set_delay(d)
		t.tween_property(hl, "position", hl.position + Vector2(_rng.randf_range(-30.0, 30.0), -130.0), 1.8).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(hl, "modulate:a", 0.0, 0.4).set_delay(d + 1.4)
		t.chain().tween_callback(hl.queue_free)
	if state == State.IDLE:
		set_state(State.HAPPY)   # its happy face (and glow) while they rise


## Clean and sparkling after a bath (spec 3.2 "renkleri parlar").
func shine(amount: float = 0.35) -> void:
	_shine = amount


## Happy: a touch brighter, eased in and out; a bath's shine adds to it.
func _update_glow(delta: float) -> void:
	_glow = move_toward(_glow, 1.0 if state == State.HAPPY else 0.0, delta * 2.5)
	_shine = move_toward(_shine, 0.0, delta * 0.6)
	var b := 1.0 + 0.1 * _glow + _shine
	if absf(b - _bright) > 0.002 or (b == 1.0 and _bright != 1.0):
		_bright = b
		for p in all_parts():
			p.set_brightness(b)


func eat() -> void:
	set_state(State.EAT)
	if voice:
		voice.play("munch")


## A food it doesn't like: a funny "bleh", a head shake, then back to normal.
func yuck() -> void:
	set_state(State.HAPPY)
	if face:
		face.mood = "yuck"
	if voice:
		voice.play("yuck")
	var t := create_tween()
	for i in 6:
		t.tween_property(self, "rotation", 0.12 if i % 2 == 0 else -0.12, 0.07)
	t.tween_property(self, "rotation", 0.0, 0.07)
	t.tween_interval(0.6)
	t.tween_callback(func():
		if state == State.HAPPY:
			set_state(State.IDLE))


## Grown-ups (stage 2) learn to sing: a little tune and floating notes.
func sing() -> void:
	set_state(State.HAPPY)
	if voice:
		voice.play("sing")
	for i in 4:
		var n := Label.new()
		n.text = ["♪", "♫", "♪", "♬"][i]
		n.add_theme_font_size_override("font_size", 72)
		n.add_theme_color_override("font_outline_color", Color.WHITE)
		n.add_theme_constant_override("outline_size", 10)
		n.add_theme_color_override("font_color", Color("#7B61FF").lerp(Color("#E63946"), i / 3.0))
		n.position = Vector2(-30 + i * 14, -height * growth_scale() - 60)
		n.modulate.a = 0.0
		add_child(n)
		var t := n.create_tween()
		t.tween_interval(i * 0.3)
		t.tween_property(n, "modulate:a", 1.0, 0.1)
		t.parallel().tween_property(n, "position", n.position + Vector2(-50 + i * 35, -110), 1.4)
		t.tween_property(n, "modulate:a", 0.0, 0.3)
		t.tween_callback(n.queue_free)


func sleep() -> void:
	set_state(State.SLEEP)
	if voice:
		voice.play("yawn")


func wake() -> void:
	set_state(State.IDLE)
	if voice:
		voice.play("hello")


func say(kind: String) -> void:
	if voice:
		voice.play(kind)


func walk_to(x: float) -> void:
	_walk_target = clampf(x, wander_bounds.x, wander_bounds.y)
	set_state(State.WALK)


func look_at_global(p: Vector2) -> void:
	if face:
		face.look_at_point(p)


func _float_zzz() -> void:
	var z := Label.new()
	z.text = "z"
	z.add_theme_font_size_override("font_size", 40)
	z.add_theme_color_override("font_color", Color("#7B61FF"))
	z.position = Vector2(30, -height * growth_scale() * 0.9)
	add_child(z)
	var t := z.create_tween().set_parallel(true)
	t.tween_property(z, "position", z.position + Vector2(40, -80), 1.6)
	t.tween_property(z, "modulate:a", 0.0, 1.6)
	t.tween_property(z, "scale", Vector2.ONE * 1.6, 1.6)
	t.chain().tween_callback(z.queue_free)


## Returns true if the tap hit this creature (and reacts).
func handle_tap(global_pos: Vector2) -> bool:
	if not hit_test(global_pos):
		return false
	for p in all_parts():
		if p.hit(global_pos):
			p.poke_at(global_pos)
	body.poke_at(global_pos)
	if state == State.SLEEP:
		wake()
	elif _rng.randf() < 0.45:
		jump(0.9)
		be_happy()
	else:
		be_happy()
	tapped.emit(self)
	return true


func hit_test(global_pos: Vector2) -> bool:
	for p in all_parts():
		if p.hit(global_pos):
			return true
	if face and face.global_position.distance_to(global_pos) < face.face_width * absf(face.global_scale.y) * 0.5:
		return true
	return false


func _process(delta: float) -> void:
	if rig == null:
		return
	_t += delta
	state_time += delta
	if state == State.FROZEN:
		rig.scale = Vector2.ONE * growth_scale()
		return
	_update_brain(delta)
	if state == State.SLEEP:
		_zzz_timer -= delta
		if _zzz_timer <= 0.0:
			_zzz_timer = 1.3
			_float_zzz()
	if absf(_slide_v) > 2.0:
		position.x = clampf(position.x + _slide_v * delta, wander_bounds.x, wander_bounds.y)
		_slide_v = move_toward(_slide_v, 0.0, 140.0 * delta)
		rotation = -_slide_v * 0.0009
	elif _slide_v != 0.0:
		_slide_v = 0.0
		rotation = 0.0
	_update_jump(delta)
	_update_squash(delta)
	_animate(delta)
	_update_glow(delta)


func _update_brain(delta: float) -> void:
	match state:
		State.IDLE:
			_idle_wait -= delta
			if _idle_wait <= 0.0:
				_idle_wait = _rng.randf_range(1.5, 4.5)
				var r := _rng.randf()
				if auto_wander and r < 0.6:
					walk_to(position.x + _rng.randf_range(-320.0, 320.0))
				elif r < 0.75:
					jump(0.7)
				elif r < 0.9:
					say("babble")
		State.WALK:
			var dx := _walk_target - position.x
			if absf(dx) < 6.0:
				if slippery and move_kind != "hop" and move_kind != "fly":
					_slide_v = facing * _speed * 1.4
					_squash_v -= 0.6
				set_state(State.IDLE)
			else:
				facing = signf(dx)
				if move_kind == "hop":
					_hop_timer -= delta
					if not _airborne and _hop_timer <= 0.0 and _jump_delay < 0.0:
						_hop_timer = 0.25
						_squash_v += 1.2
						_jump_delay = 0.06
						_jump_v = 420.0 * _jump_power
					if _airborne:
						position.x += facing * _speed * 1.6 * delta
				else:
					position.x += facing * _speed * delta
		State.HAPPY:
			if state_time > 1.3:
				set_state(State.IDLE)
		State.EAT:
			if face:
				face.chew = absf(sin(state_time * 9.0))
			if state_time > 1.6:
				set_state(State.HAPPY)
				if voice:
					voice.play("happy")


func _update_jump(delta: float) -> void:
	if _jump_delay >= 0.0:
		_jump_delay -= delta
		if _jump_delay < 0.0:
			_airborne = true
			_squash_v -= 3.0
	if _airborne:
		if _fly >= 0.0 and (_jump_v <= 0.0 or _fly > 0.0):
			# flying: from the top it hangs in the air bobbing, then glides down
			_fly += delta
			if _fly < FLY_HOVER:
				_jump_v = 0.0
				_jump_h += sin(_fly * 5.0) * 30.0 * delta
				if auto_wander:
					position.x = clampf(position.x + facing * 70.0 * delta, wander_bounds.x, wander_bounds.y)
			else:
				_jump_v = maxf(_jump_v - GRAVITY * gravity_scale * 0.3 * delta, -300.0)
				_jump_h += _jump_v * delta
		else:
			_jump_v -= GRAVITY * gravity_scale * delta
			_jump_h += _jump_v * delta
		if _jump_h <= 0.0:
			_jump_h = 0.0
			_airborne = false
			_squash_v += 0.012 * absf(_jump_v)
			_jump_v = 0.0
			_fly = -1.0


func _update_squash(delta: float) -> void:
	# damped spring around 0; + = squashed (wide), - = stretched (tall)
	_squash_v += (-220.0 * _squash - 14.0 * _squash_v) * delta
	_squash += _squash_v * delta
	_squash = clampf(_squash, -0.35, 0.35)


func _animate(delta: float) -> void:
	var g := growth_scale()
	var walking := state == State.WALK and move_kind != "hop"
	var flying := is_flying()
	var phase := _t * _speed * 0.085
	var breathe := sin(_t * (1.2 if state == State.SLEEP else 2.4)) * (0.035 if move_kind == "hop" else 0.02)
	var sq := _squash + breathe
	rig.scale = Vector2(1.0 + sq, 1.0 - sq) * g
	# turn around smoothly (squeezes through 0 like a paper cut-out turning)
	visual.scale.x = move_toward(visual.scale.x, facing, delta * 6.0)
	var bob := 0.0
	if walking:
		bob = absf(sin(phase)) * 7.0
	var hover := 0.0
	if move_kind == "fly":
		hover = _hover + sin(_t * 2.2) * 12.0
	elif move_kind == "swim":
		hover = _hover + sin(_t * 1.6) * 16.0
	visual.position.y = -(_jump_h + bob + hover) * 1.0
	if _trail:
		_trail.position = visual.position
		_trail.emitting = flying
	rig.rotation = 0.0
	if _spin >= 0.0:
		_spin += delta * 2.2
		rig.rotation = -TAU * minf(_spin, 1.0) * facing
		if _spin >= 1.0 or (not _airborne and _jump_delay < 0.0 and _spin > 0.3):
			_spin = -1.0
	elif flying:
		rig.rotation = sin(_fly * 3.4) * 0.12
	elif state == State.HAPPY:
		rig.rotation = sin(state_time * 14.0) * 0.07
	elif move_kind == "swim":
		rig.rotation = sin(_t * (5.0 if state == State.WALK else 2.0)) * 0.06
	elif walking:
		rig.rotation = sin(phase) * 0.04
	# rotate around the body's middle, not the feet
	var mid := Vector2(0, -height * 0.5 * g)
	rig.position = mid - mid.rotated(rig.rotation)

	# legs
	for i in legs.size():
		var leg := legs[i]
		var rot := 0.0
		var lift := 0.0
		if flying:
			rot = sin(_t * 12.0 + (PI if i % 2 == 1 else 0.0)) * 0.4
		elif _airborne:
			rot = 0.35 * (1.0 if i % 2 == 0 else -1.0)
		elif walking:
			var ph := phase + (PI if (i % 2 == 1) else 0.0)
			if skel_id == "quadruped":
				ph = phase + (PI if i in [1, 2] else 0.0)
			rot = sin(ph) * 0.35
			lift = maxf(0.0, sin(ph)) * leg_len * 0.12
		leg.rotation = lerp_angle(leg.rotation, leg.base_rotation + rot, minf(1.0, delta * 18.0))
		leg.position = leg.base_position + Vector2(0, -lift)

	# arms
	for i in arms.size():
		var arm := arms[i]
		var side := 1.0 if i == 0 else -1.0
		var target := arm.base_rotation + sin(_t * 1.7 + i) * 0.06 * side
		if flying:
			# both arms up and down together, like wings
			target = (-1.0 + sin(_t * 20.0) * 0.55) * side
		elif state == State.HAPPY or _airborne:
			target = -0.9 * side + sin(state_time * 16.0 + i * PI) * 0.35
		elif walking:
			target = arm.base_rotation + sin(phase + (0.0 if i == 0 else PI)) * 0.3
		arm.rotation = lerp_angle(arm.rotation, target, minf(1.0, delta * 12.0))

	# wings
	for i in wings.size():
		var w := wings[i]
		var side := 1.0 if i == 0 else -1.0
		var speed := 16.0 if (state == State.WALK or state == State.HAPPY or _airborne) else 9.0
		if flying:
			speed = 24.0
		w.rotation = w.base_rotation + sin(_t * speed) * 0.55 * side

	for i in fins.size():
		var f := fins[i]
		var fs := 10.0 if state == State.WALK else 4.0
		f.rotation = f.base_rotation + sin(_t * fs + i * 1.3) * (0.08 if i == 0 else 0.25)
	if tail:
		var wag := 9.0 if (state == State.HAPPY or flying) else 3.0
		if move_kind == "swim":
			wag = 12.0 if state == State.WALK else 5.0
		tail.rotation = tail.base_rotation + sin(_t * wag) * (0.35 if state == State.HAPPY else 0.18)
	if head:
		var nod := sin(phase * 2.0) * 0.04 if walking else sin(_t * 1.3) * 0.05
		head.rotation = lerp_angle(head.rotation, head.base_rotation + nod, minf(1.0, delta * 8.0))
	# last: where every part is this frame
	if _hint_label and _hint_label.visible:
		_place_hint()
