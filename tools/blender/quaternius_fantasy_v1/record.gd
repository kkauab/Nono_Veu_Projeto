extends SceneTree
## Eight seconds at 60 fps, normal controls/physics and actual combat events.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/quaternius_fantasy_v1/demo.tscn").instantiate()
	root.add_child(demo)
	demo.recording=true
	await process_frame
	demo.set_mode(1)
	demo.clock=0
	demo._script_step=-1
	demo.automation=true
	var contacts:Array=[]
	var last_hits:int=demo.target.hits
	for frame in range(480):
		await process_frame
		if demo.target.hits>last_hits:
			last_hits=demo.target.hits
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://qa/quaternius_fantasy_v1/contact_%d.png"%last_hits)
			contacts.append(demo._hits.back())
	var report:=FileAccess.open("res://qa/quaternius_fantasy_v1/record_contacts.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(contacts,"\t"))
	print("RECORD_RANGER_OK contacts=",contacts.size())
	demo.queue_free()
	await process_frame
	quit()
