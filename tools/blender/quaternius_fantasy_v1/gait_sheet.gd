extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	root.add_child(p)
	p.set_mode(1)
	var out:=Image.create(512,256,false,Image.FORMAT_RGBA8)
	out.fill(Color("14242b"))
	for row in range(2):
		for column in range(4):
			p.pose_at("walk" if row==0 else "run",column*.25,0)
			for i in range(2):await process_frame
			await RenderingServer.frame_post_draw
			out.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(column*128,row*128))
	out.resize(1024,512,Image.INTERPOLATE_NEAREST)
	out.save_png("res://qa/quaternius_fantasy_v1/gait_sheet.png")
	p.queue_free()
	await process_frame
	quit()
