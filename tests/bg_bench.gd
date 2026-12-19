## Per-habitat backdrop cost: ms of layer redraws per frame, plus a
## screenshot per habitat in tests/out/bg_<id>.png. Run windowed:
##   godot --audio-driver Dummy -s tests/bg_bench.gd
extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for hab in ["meadow", "space", "ocean", "dino", "ice", "candy", "lava"]:
		var bg := HabitatBackground.new()
		bg.habitat = hab
		root.add_child(bg)
		var acc := [0, 0]
		var per := {}
		for l in bg.get_children():
			var orig: Callable = l.fn
			var nm := orig.get_method()
			per[nm] = 0
			l.fn = func(ci):
				var t0 := Time.get_ticks_usec()
				orig.call(ci)
				acc[0] += Time.get_ticks_usec() - t0
				per[nm] += Time.get_ticks_usec() - t0
		for i in 60:
			await process_frame
		acc[0] = 0
		for k in per: per[k] = 0
		for i in 120:
			await process_frame
		print("%-7s %.3f ms/frame" % [hab, acc[0] / 1000.0 / 120.0])
		for k in per: if per[k] > 0: print("   %s %.3f" % [k, per[k] / 1000.0 / 120.0])
		var img := root.get_texture().get_image()
		img.save_png("res://tests/out/bg_%s.png" % hab)
		bg.queue_free()
		await process_frame
	quit()
