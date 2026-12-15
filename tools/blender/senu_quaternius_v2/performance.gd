extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v2/demo.tscn").instantiate()
	root.add_child(demo);await process_frame;demo.toggle_effects();demo.set_mode(1)
	for i in range(90):await process_frame
	demo.clock=0;demo._script_step=-1;demo.automation=true
	var samples:Array[float]=[]
	var before:=Time.get_ticks_usec();var until:=before+42100000
	while Time.get_ticks_usec()<until:
		await process_frame
		var now:=Time.get_ticks_usec();samples.append((now-before)/1000.0);before=now
	var total:=0.0
	for value in samples:total+=value
	samples.sort()
	var report:={"gpu":RenderingServer.get_video_adapter_name(),"renderer":"gl_compatibility","window":str(DisplayServer.window_get_size()),"world":"640x360","rig":"128x128","vsync":DisplayServer.window_get_vsync_mode(),"mode":"B 3D live, FX off","route":"three weapons; eight headings; walk/run/dodge/light/heavy/power","seconds":total/1000,"frames":samples.size(),"mean_ms":total/samples.size(),"fps":samples.size()*1000/total,"p95_ms":samples[int(samples.size()*.95)],"over_16_67_ms":samples.filter(func(x):return x>16.67).size()}
	var f:=FileAccess.open("res://qa/senu_quaternius_v2/performance.json",FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"))
	print("SENU_PERFORMANCE ",JSON.stringify(report))
	demo.queue_free();await process_frame;quit()
