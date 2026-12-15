extends SceneTree
## Before/after, same physical player/speeds/floor; focus on cloth and silhouette.
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v3/demo.tscn").instantiate()
	root.add_child(demo);await process_frame;demo.toggle_effects();demo.recording=true
	var refined=demo.player.presentation
	var previous=preload("res://scripts/art/senu_quaternius_v2/presentation.gd").new()
	demo.player.add_child(previous)
	for version in range(2):
		var active=previous if version==0 else refined
		var inactive=refined if version==0 else previous
		inactive.set_mode(0);demo.player.presentation=active;demo.set_mode(1)
		demo.status.text="ANTES · capa/cabelo v2" if version==0 else "DEPOIS · capa flexível / cabelo ajustado"
		demo.player.position=Vector2(95,240);demo.player.facing=Vector2.RIGHT
		demo._release_inputs();demo.player.cancel_actions()
		active.phase=0;active._last_distance=demo.player._visual_distance;active._last_speed=0
		Input.action_press("move_right")
		for frame in range(360):
			if frame==90:Input.action_press("sprint")
			if frame==165:
				demo.player.position=Vector2(145,245)
				Input.action_press("move_up")
			if frame==240:demo._release_inputs()
			await process_frame
			if frame in [45,135,200,255]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://qa/senu_quaternius_v3/%s_%d.png"%["antes" if version==0 else "depois",frame])
	demo._release_inputs();demo.player.presentation=refined
	print("REFINEMENT_VIDEO_OK before/after walk/run/turn/stop; 12 s, no FX")
	demo.queue_free();await process_frame;quit()
