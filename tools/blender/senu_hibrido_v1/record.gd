extends SceneTree
## Use --write-movie ...avi --fixed-fps 60. 3 × 8 seconds, normal game speed.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1);return
	var demo = load("res://scenes/art/senu_hibrido_v1/demo.tscn").instantiate()
	root.add_child(demo)
	demo.recording = true
	await process_frame
	var contacts: Array = []
	for mode in range(3):
		demo.set_mode(mode)
		demo.clock=0
		demo._script_step=-1
		demo.automation=true
		var last_hits: int = demo.target.hits
		for f in range(480):
			await process_frame
			if demo.target.hits > last_hits:
				last_hits=demo.target.hits
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://qa/senu_hibrido_v1/contact_%d_%d.png"%[mode,last_hits])
				contacts.append(demo._hits.back())
	var report := FileAccess.open("res://qa/senu_hibrido_v1/record_contacts.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(contacts,"\t"))
	print("RECORD_OK contacts=",contacts.size())
	demo.queue_free()
	await process_frame
	quit()
