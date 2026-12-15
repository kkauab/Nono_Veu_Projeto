extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1);return
	var demo = load("res://scenes/art/quaternius_fantasy_v1/demo.tscn").instantiate()
	root.add_child(demo)
	demo.toggle_effects()
	var report := {"gpu":RenderingServer.get_video_adapter_name(),"renderer":"gl_compatibility","window":str(DisplayServer.window_get_size()),"world":"640x360","rig":"128x128","modes":[],"vsync":DisplayServer.window_get_vsync_mode()}
	for mode in range(3):
		demo.set_mode(mode)
		demo.clock=0
		demo._script_step=-1
		demo.automation=true
		for i in range(90): await process_frame
		demo.clock=0
		demo._script_step=-1
		var samples: Array[float] = []
		var before := Time.get_ticks_usec()
		var deadline:=before+8100000
		while Time.get_ticks_usec()<deadline or samples.size()<360:
			await process_frame
			var now := Time.get_ticks_usec()
			samples.append((now-before)/1000.0)
			before=now
		var total:=0.0
		for s in samples:total+=s
		samples.sort()
		report.modes.append({"mode":mode,"frames":samples.size(),"mean_ms":total/samples.size(),"fps":samples.size()*1000.0/total,"p50_ms":samples[samples.size()/2],"p95_ms":samples[int(samples.size()*.95)],"over_16_67_ms":samples.filter(func(s):return s>16.67).size()})
	var f:=FileAccess.open("res://qa/quaternius_fantasy_v1/performance.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	print("PERFORMANCE ",JSON.stringify(report))
	demo.queue_free()
	await process_frame
	quit()
