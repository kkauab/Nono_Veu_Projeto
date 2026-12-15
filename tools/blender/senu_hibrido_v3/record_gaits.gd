extends SceneTree
## Same real player, speeds and floor, showing v2/v3 walk/run and stops.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_hibrido_v3/demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.toggle_effects();demo.recording=true
	var refined=demo.player.presentation
	var previous=preload("res://scripts/art/senu_hibrido_v2/presentation.gd").new()
	demo.player.add_child(previous)
	await process_frame
	for segment in [[false,false],[true,false],[false,true],[true,true]]:
		demo._release_inputs();demo.automation=false
		var use_new:bool=segment[0];var run:bool=segment[1]
		var active=refined if use_new else previous
		var inactive=previous if use_new else refined
		inactive.set_mode(0)
		demo.player.presentation=active
		demo.set_mode(1)
		demo.status.text=("DEPOIS · corpo inteiro" if use_new else "ANTES · v2")+ (" / CORRIDA" if run else " / CAMINHADA")
		demo.player.position=Vector2(60,140)
		demo.player.facing=Vector2(1,1).normalized()
		active._last_speed=0
		if use_new:active._last_distance=demo.player._visual_distance;active.phase=0
		Input.action_press("move_right");Input.action_press("move_down")
		if run:Input.action_press("sprint")
		for frame in range(150):
			if frame==120:demo._release_inputs()
			await process_frame
			if frame==65:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://qa/senu_hibrido_v3/gait_%s_%s.png"%["new" if use_new else "old","run" if run else "walk"])
	demo._release_inputs();demo.player.presentation=refined
	demo.queue_free();await process_frame
	print("GAIT_RECORD_OK before/after walk/run, fixed speeds, no combat effects")
	quit()
