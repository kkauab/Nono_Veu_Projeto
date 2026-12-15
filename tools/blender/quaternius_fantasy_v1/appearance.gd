extends SceneTree
## Compare the actual 2D drawing and new 3D in precisely the same game camera.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var demo = load("res://scenes/art/quaternius_fantasy_v1/demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.player.set_physics_process(false)
	var sheet := Image.create(192*2,180*2,false,Image.FORMAT_RGBA8)
	var native := Image.create(96*2,90*2,false,Image.FORMAT_RGBA8)
	for view in range(2):
		demo.player.facing = Vector2.RIGHT if view==0 else Vector2(1,1).normalized()
		demo.player.presentation.observe(demo.player)
		for mode in [0,1]:
			demo.set_mode(mode)
			for i in range(5):await process_frame
			await RenderingServer.frame_post_draw
			var im:Image=demo.world.get_texture().get_image()
			var crop := im.get_region(Rect2i(342,185,96,90))
			native.blit_rect(crop,Rect2i(0,0,96,90),Vector2i(mode*96,view*90))
			crop.resize(192,180,Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(crop,Rect2i(0,0,192,180),Vector2i(mode*192,view*180))
			if mode==1:
				demo.player.presentation.viewport.get_texture().get_image().save_png("res://qa/quaternius_fantasy_v1/model_%d.png"%view)
	native.save_png("res://qa/quaternius_fantasy_v1/comparison_native.png")
	sheet.resize(768,720,Image.INTERPOLATE_NEAREST)
	sheet.save_png("res://qa/quaternius_fantasy_v1/comparison_enlarged.png")
	print("APPEARANCE_COMPARISON_OK left=current 2D right=new 3D; top=profile bottom=diagonal")
	demo.queue_free()
	await process_frame
	quit()
