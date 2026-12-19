extends Control
## Pıtpıt's 8 poses side by side -> tests/out/pit_poses.png
## Run: godot --path . res://tests/PitPoses.tscn -- --test


func _ready() -> void:
	theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = UiKit.CREAM
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var checks := {
		"PIT_WOW": "cheer", "PIT_BEDTIME": "sleepy", "PIT_EGG_TAP": "wow", "PIT_HUNGRY": "point",
		"PIT_FAMILY_PICK": "point", "PIT_DRAW_ANOTHER": "think",
	}
	var bad := 0
	for k in checks:
		var got := PitPit.pose_for(k, tr(k))
		if got != checks[k]:
			bad += 1
			print("  FAIL pose_for(%s) = %s, want %s" % [k, got, checks[k]])
	for i in PitPit.POSES.size():
		var p := PitPit.new()
		p.custom_minimum_size = Vector2(220, 220)
		p.size = p.custom_minimum_size
		p.position = Vector2(60 + (i % 4) * 300, 70 + (i / 4) * 330)
		add_child(p)
		p.set_pose(PitPit.POSES[i], 999.0)
		var l := Label.new()
		l.text = PitPit.POSES[i]
		l.add_theme_font_size_override("font_size", 28)
		l.position = p.position + Vector2(70, 230)
		add_child(l)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/pit_poses.png")
	print("POSES RESULT: %s" % ("OK" if bad == 0 else "FAILED"))
	get_tree().quit()
