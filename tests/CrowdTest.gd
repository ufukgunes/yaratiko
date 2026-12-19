extends Node
## A crowded nest: 30 creatures, frame times + screenshot.
## Run: godot --path . --audio-driver Dummy res://tests/CrowdTest.tscn -- --test
## `--count=N` for another number of creatures.

var count := 30

var fake := FakeDrawings.new(9)


func _ready() -> void:
	if get_tree().current_scene == self:
		# survive the scene change: hand over to a copy living under root
		var driver := Node.new()
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--count="):
			count = maxi(1, a.get_slice("=", 1).to_int())
	SaveManager.switch_profile("p0")
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	Settings.onboarding_done = true
	Settings.session_limit_min = 0  # (a monkey run that stopped at bedtime leaves its reminder)
	Journal.reset_session()
	Settings.first_meal_done = true
	Settings.habitat = "meadow"
	Settings.voice = false
	Settings.sound = false
	var skels := ["blob", "biped", "quadruped", "flyer", "swimmer"]
	for i in count:
		var d := fake.creature(skels[i % skels.size()], i)
		d["needs"] = {"hunger": 0.725, "energy": 0.825, "joy": 0.775}   # (as a creature that lived in the nest)
		SaveManager.save_creature(d)
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # real cost, not 16.7 ms
	var t0 := Time.get_ticks_msec()
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	print("home with %d creatures built in %d ms (cold part cache)" % [count, Time.get_ticks_msec() - t0])
	await get_tree().create_timer(0.5).timeout
	t0 = Time.get_ticks_msec()
	get_tree().change_scene_to_file("res://scenes/Home.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	print("home with %d creatures built in %d ms (warm)" % [count, Time.get_ticks_msec() - t0])
	await get_tree().create_timer(2.0).timeout
	var times: Array[float] = []
	var cpu := 0.0
	var last := Time.get_ticks_usec()
	for i in 240:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		last = now
	print("script+physics ms/frame: %.1f  draw calls: %d" % [cpu * 1000.0 / 240.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	times.sort()
	var avg := 0.0
	for t in times:
		avg += t
	avg /= times.size()
	print("frame ms: avg %.1f  p95 %.1f  worst %.1f" % [avg, times[int(times.size() * 0.95)], times[-1]])
	print("memory MB: engine %.0f, textures %.0f, part pictures kept for the next return %.0f" % [
		OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		SaveManager._mem_bytes / 1048576.0])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/crowd.png")
	var home = get_tree().current_scene
	# the rest are in the tent (Home.MAX_OUT)
	if not home._resting.is_empty():
		home.open_tent()
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/out/crowd_tent.png")
		for t in home.get_children().filter(func(n): return n is TentPanel):
			t.queue_free()
		await get_tree().process_frame
	# the grown-ups' corner lists every creature with its picture
	var t1 := Time.get_ticks_msec()
	home.open_parent_zone()
	var built := Time.get_ticks_msec() - t1
	await get_tree().process_frame
	print("grown-ups' corner with %d creatures opened in %d ms (%d ms of it building)" % [count, Time.get_ticks_msec() - t1, built])
	var zone = home.find_children("*", "ParentZone", true, false)[0]
	var frames := 1
	while not zone._thumbs.is_empty() or zone._drawing_thumbs:
		await get_tree().process_frame
		frames += 1
	print("... and all its pictures drawn after %d ms, over %d frames" % [Time.get_ticks_msec() - t1, frames])
	for z in home.find_children("*", "ParentZone", true, false):
		z.queue_free()
	await get_tree().process_frame
	# what the nest's save every 20 s costs at once
	var t2 := Time.get_ticks_usec()
	home._save_all()
	print("saving all %d creatures at once: %.0f ms" % [count, (Time.get_ticks_usec() - t2) / 1000.0])
	# where does the time go? switch pieces off one by one
	print("phase normal: %.1f ms" % await _avg_frame(90))
	var saved := []
	for c in home.creatures:
		saved.append([c.face.eyes, c.face.mouth])
		c.face.eyes = "none"
		c.face.mouth = "none"
	print("phase faces blank but redrawing: %.1f ms" % await _avg_frame(90))
	for i in home.creatures.size():
		home.creatures[i].face.eyes = saved[i][0]
		home.creatures[i].face.mouth = saved[i][1]
	for c in home.creatures:
		c.face.set_process(false)
		c.face.queue_redraw()
	print("phase face process off, one redraw: %.1f ms" % await _avg_frame(90))
	for c in home.creatures:
		c.face.set_process(true)
	for c in home.creatures:
		if c.face:
			c.face.animate = false
	print("phase faces still: %.1f ms" % await _avg_frame(90))
	for c in home.creatures:
		c.set_process(false)
		for p in c.all_parts():
			p.set_process(false)
	print("phase creatures still: %.1f ms" % await _avg_frame(90))
	home.set_process(false)
	print("phase home still: %.1f ms" % await _avg_frame(90))
	var mats := []
	for c in home.creatures:
		for p in c.all_parts():
			mats.append(p.material)
			p.material = null
	print("phase parts without outline shader: %.1f ms" % await _avg_frame(90))
	var mi := 0
	for c in home.creatures:
		for p in c.all_parts():
			p.material = mats[mi]
			mi += 1
	print("phase parts with shader again: %.1f ms" % await _avg_frame(90))
	for c in home.creatures:
		c.visible = false
	print("phase creatures hidden: %.1f ms" % await _avg_frame(90))
	var bg = home.find_children("*", "HabitatBackground", true, false)
	for b in bg:
		b.set_process(false)
	print("phase background still: %.1f ms" % await _avg_frame(90))
	for n in home.find_children("*", "PitPit", true, false):
		n.set_process(false)
	print("phase pitpit still: %.1f ms" % await _avg_frame(90))
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	print("CROWD DONE")
	get_tree().quit()


func _avg_frame(n: int) -> float:
	await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n
