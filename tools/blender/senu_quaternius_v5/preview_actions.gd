extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	root.add_child(p);p.set_mode(1);p.set_weapon(1);p.viewport.size=Vector2i(512,512)
	var sheet:=Image.create(2048,1024,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	var entries:Array=[["daggers_light",.075],["daggers_light",.17],["daggers_heavy",.24],["dodge",.16]]
	var original:PackedByteArray=p._cloth_bytes
	for i in range(4):
		for view in range(2):
			p._cloth_bytes=original;p.pose_at(entries[i][0],entries[i][1],view*2)
			for pair in [["cloth_positions","positions"],["cloth_normals","normals"]]:
				var bytes:=FileAccess.get_file_as_bytes("res://qa/senu_quaternius_v5/preview_%d_%s.bin"%[i,pair[1]])
				var im:=Image.create_from_data(1024,1,false,Image.FORMAT_RGBAF,bytes)
				p.cloth_material.set_shader_parameter(pair[0],ImageTexture.create_from_image(im))
				if pair[1]=="positions":p._cloth_bytes=bytes
			p.cloth_material.set_shader_parameter("cloth_frame_a",0);p.cloth_material.set_shader_parameter("cloth_frame_b",0)
			p._pose_attachment(0,0,0)
			for j in range(3):await process_frame
			await RenderingServer.frame_post_draw
			sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(i*512,view*512))
	sheet.save_png("res://qa/senu_quaternius_v5/capa_preview_acoes.png")
	p.queue_free();await process_frame;quit()
