extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var old=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	var p=preload("res://scripts/art/senu_quaternius_v6/presentation.gd").new()
	root.add_child(old);root.add_child(p)
	var sheet:=Image.create(2048,1024,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	var native:=Image.create(512,256,false,Image.FORMAT_RGBA8);native.fill(Color("14242b"))
	for row in range(2):
		var actor=old if row==0 else p;actor.set_mode(1);actor.set_weapon(1)
		for i in range(4):
			var view:int=[0,1,2,7][i]
			actor.viewport.size=Vector2i(512,512);actor.pose_at("idle",0,view)
			for j in range(3):await process_frame
			RenderingServer.force_draw(false)
			sheet.blend_rect(actor.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(i*512,row*512))
			actor.viewport.size=Vector2i(128,128)
			for j in range(2):await process_frame
			RenderingServer.force_draw(false)
			native.blend_rect(actor.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(i*128,row*128))
	sheet.save_png("res://qa/senu_quaternius_v6/encaixe_antes_depois.png")
	native.save_png("res://qa/senu_quaternius_v6/encaixe_nativo.png")
	print("DIRECT_SHOULDER_PREVIEW_OK")
	old.queue_free();p.queue_free();await process_frame;quit()
