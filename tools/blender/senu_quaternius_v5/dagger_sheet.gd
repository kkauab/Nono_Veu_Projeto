extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	root.add_child(p);p.set_mode(1);p.set_weapon(1);p.viewport.size=Vector2i(256,256)
	var sheet:=Image.create(1024,512,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	var times:Array=[.025,.075,.115,.17]
	for view in range(2):
		for i in range(4):
			p.pose_at("daggers_light",times[i],view)
			for frame in range(2):await process_frame
			await RenderingServer.frame_post_draw
			sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,256,256),Vector2i(i*256,view*256))
	sheet.save_png("res://qa/senu_quaternius_v5/adagas_direita_esquerda.png")
	print("DAGGER_SHEET_OK windup/right/left windup/left")
	p.queue_free();await process_frame;quit()
