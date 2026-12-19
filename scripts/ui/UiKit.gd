class_name UiKit
extends RefCounted
## Shared look: big, soft, rounded, touch-friendly controls (min 88 px).

const INK := Color("#2E2335")
const CREAM := Color("#FFF6E3")
const ACCENT := Color("#FF7A3D")
const GO := Color("#5CC26B")
const SKY := Color("#CDEBF7")

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font_size = 30
	_theme.set_color("font_color", "Label", INK)
	_theme.set_color("font_color", "Button", INK)
	_theme.set_color("font_hover_color", "Button", INK)
	_theme.set_color("font_pressed_color", "Button", INK)
	_theme.set_color("font_focus_color", "Button", INK)
	var panel := box(Color(1, 1, 1, 0.98), 28)
	_theme.set_stylebox("panel", "PanelContainer", panel)
	return _theme


static func box(color: Color, radius: int, border: int = 0, border_color: Color = INK, shadow: bool = true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_color
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.18)
		s.shadow_size = 6
		s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s


## Big round icon button. `icon` is any short text (emoji or symbol).
static func round_button(icon: String, diameter: float = 96.0, color: Color = Color.WHITE, font_size: int = 44) -> Button:
	var b := Button.new()
	b.button_down.connect(func(): sound("tap"))
	b.custom_minimum_size = Vector2(diameter, diameter)
	set_icon(b, icon, font_size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	var r := int(diameter / 2)
	b.add_theme_stylebox_override("normal", box(color, r, 4))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.08), r, 4))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.12), r, 4, INK, false))
	b.add_theme_stylebox_override("disabled", box(Color(color, 0.45), r, 4, Color(INK, 0.3), false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pivot_offset = Vector2(diameter, diameter) / 2
	b.button_down.connect(pop.bind(b, 0.9))  # bound, not captured: see pop()
	b.button_up.connect(pop.bind(b, 1.0))
	return b


## A round button's emoji, or its drawn icon once there is one (spec 10,
## art/icons/<name>.png): about as big as the emoji would be.
static func set_icon(b: Button, emoji: String, font_size: int = -1) -> void:
	var tex := Art.icon(emoji)
	b.text = "" if tex else emoji
	b.icon = tex
	b.expand_icon = tex != null
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	if tex:
		if font_size < 0:
			font_size = b.get_theme_font_size("font_size")
		b.add_theme_constant_override("icon_max_width", int(font_size * 1.25))
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # a big picture drawn small
	b.set_meta("emoji", emoji)


static func pill_button(text: String, color: Color = GO, font_size: int = 34) -> Button:
	var b := Button.new()
	b.button_down.connect(func(): sound("tap"))
	b.text = text
	b.custom_minimum_size = Vector2(180, 92)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", box(color, 46, 4))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.08), 46, 4))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.12), 46, 4, INK, false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.resized.connect(func(): b.pivot_offset = b.size / 2)
	b.button_down.connect(pop.bind(b, 0.92))
	b.button_up.connect(pop.bind(b, 1.0))
	return b


## `c` is untyped on purpose: delayed pops are bound to timers, and the node
## may be freed by then (a scene change); a typed CanvasItem parameter would
## fail to convert the freed object before this check runs.
## "1 word" / "3 words": the line KEY_ONE when n is 1. English needs it;
## Turkish says "1 kelime" and "3 kelime" alike, so its two lines match.
static func count(key: String, n: int) -> String:
	return TranslationServer.translate(key + "_ONE" if n == 1 else key) % n


## Plays one of the little sounds (Sfx.gd: tap, pop, star, crack, blup,
## stick). The Sfx node is found at run time: scripts that run with -s are
## compiled before the autoloads exist, and they use UiKit too.
static func sound(name: String, pitch: float = 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sfx: Node = tree.root.get_node_or_null("Sfx") if tree else null
	if sfx:
		sfx.play(name, pitch)


static func pop(c, to: float, dur: float = 0.08) -> void:
	if not is_instance_valid(c) or not (c is CanvasItem) or not c.is_inside_tree():
		return
	var t: Tween = c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * to, dur).set_trans(Tween.TRANS_BACK)


## `await UiKit.wait(self, sec)`: a pause on the node's own clock (a child
## Timer). Unlike get_tree().create_timer() it needs no get_tree() (null once
## a scene change has taken the node out of the tree) and never resumes the
## coroutine on a node that has left: it is simply dropped with the node.
static func wait(node: Node, sec: float) -> Signal:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = maxf(sec, 0.001)
	t.autostart = true
	t.timeout.connect(t.queue_free)
	node.add_child(t)
	return t.timeout


## Gentle attention pulse (e.g. the "new creature" button in an empty nest).
static func pulse(c: CanvasItem) -> Tween:
	var t := c.create_tween().set_loops()
	t.tween_property(c, "scale", Vector2.ONE * 1.12, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	return t


static func sparkle_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t


static func sparkles(amount: int = 40, colors: Array = []) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 1.2
	p.one_shot = true
	p.explosiveness = 0.85
	p.texture = sparkle_texture()
	p.spread = 180.0
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 420.0
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.damping_min = 40.0
	p.damping_max = 80.0
	var ramp := Gradient.new()
	if colors.is_empty():
		colors = [Color("#FFD23F"), Color("#F28DB2"), Color("#4D9DE0"), Color("#7BD389")]
	ramp.colors = PackedColorArray(colors)
	p.color_initial_ramp = ramp
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.emitting = false
	return p
