extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v2/demo.tscn").instantiate()
	root.add_child(demo);demo.recording=true
	await process_frame
	demo.set_mode(1);demo.clock=0;demo._script_step=-1;demo.automation=true
	for frame in range(42*60):await process_frame
	var f:=FileAccess.open("res://qa/senu_quaternius_v2/record_contacts.json",FileAccess.WRITE);f.store_string(JSON.stringify(demo._hits,"\t"))
	print("RECORD_SENU_OK three weapons, eight headings, dodge, light/heavy/power; hits=",demo._hits.size())
	demo.queue_free();await process_frame;quit()
