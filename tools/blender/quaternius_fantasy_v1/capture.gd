extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1);return
	var demo = load("res://scenes/art/quaternius_fantasy_v1/demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	print("WORLD_SIZE ",demo.world.size," TRANSFORM ",demo.world.canvas_transform)
	for mode in range(3):
		demo.set_mode(mode)
		for i in range(5):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/quaternius_fantasy_v1/demo_%d.png"%mode)
	demo.player.set_physics_process(false)
	demo.set_mode(1)
	for spec in [["behind",Vector2(300,192)],["front",Vector2(300,231)]]:
		demo.player.position=spec[1]
		for i in range(5):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/quaternius_fantasy_v1/wall_%s.png"%spec[0])
	demo.queue_free()
	await process_frame
	quit()
