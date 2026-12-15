extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var p = preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	root.add_child(p)
	p.set_mode(1)
	p.viewport.size=Vector2i(512,512)
	var out:=Image.create(512*4,512,false,Image.FORMAT_RGBA8)
	out.fill(Color("14242b"))
	for i in range(4):
		p.pose_at("idle",0,0)
		p.model.rotation.y=float(i)*PI/4
		for n in range(3):await process_frame
		await RenderingServer.frame_post_draw
		var im:Image=p.viewport.get_texture().get_image()
		out.blend_rect(im,Rect2i(0,0,512,512),Vector2i(i*512,0))
	out.save_png("res://qa/quaternius_fantasy_v1/studio.png")
	print("STUDIO_OK front, diagonal, profile, back diagonal")
	p.queue_free()
	await process_frame
	quit()
