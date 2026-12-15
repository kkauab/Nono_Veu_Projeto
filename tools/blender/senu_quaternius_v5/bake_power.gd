extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	root.add_child(p);p.set_mode(1);p.set_weapon(1)
	var atlas:=Image.load_from_file("res://assets/models/senu_quaternius_v5/poses_1.png")
	var count:=0
	for view in range(8):
		var entries:Array=p.manifest["1"]["daggers_power"][str(view)]
		for entry:Array in entries:
			p.pose_at("daggers_power",float(entry[0]),view)
			await process_frame;await RenderingServer.frame_post_draw
			var index:=int(entry[1])
			atlas.blit_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(index%32*128,index/32*128));count+=1
	atlas.save_png("res://assets/models/senu_quaternius_v5/poses_1.png")
	print("BAKE_POWER_PATCH_OK ",count)
	p.queue_free();await process_frame;quit()
