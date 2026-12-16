extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	root.add_child(p);p.set_mode(1);p.viewport.size=Vector2i(512,512)
	for pair in [["cloth_positions","preview_positions.bin"],["cloth_normals","preview_normals.bin"]]:
		var im:=Image.create_from_data(1024,1,false,Image.FORMAT_RGBAF,FileAccess.get_file_as_bytes("res://qa/senu_quaternius_v5/"+pair[1]))
		p.cloth_material.set_shader_parameter(pair[0],ImageTexture.create_from_image(im))
	var sheet:=Image.create(2048,512,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	for i in range(4):
		p.pose_at("idle",0,i*2)
		for j in range(3):await process_frame
		await RenderingServer.frame_post_draw
		sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(i*512,0))
	sheet.save_png("res://qa/senu_quaternius_v5/capa_preview.png")
	p.queue_free();await process_frame;quit()
