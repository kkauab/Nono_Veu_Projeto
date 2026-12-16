extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v6/presentation.gd").new();root.add_child(p);p.set_mode(1);p.set_weapon(1);p.viewport.size=Vector2i(512,512)
	root.mode=Window.MODE_MINIMIZED
	var sheet:=Image.create(2048,1024,false,Image.FORMAT_RGBA8);sheet.fill(Color("8f998b"))
	var actions:Array=[["daggers_light",.025],["daggers_light",.075],["daggers_light",.17],["dodge",.16]]
	for view in range(2):
		for i in range(4):
			p.pose_at(actions[i][0],actions[i][1],0 if view==0 else 7)
			await process_frame
			RenderingServer.force_draw(false)
			var im:Image=p.viewport.get_texture().get_image()
			print("MANUAL_FRAME ",view," ",i," ",im.get_used_rect())
			sheet.blend_rect(im,Rect2i(0,0,512,512),Vector2i(i*512,view*512))
	sheet.save_png("res://qa/senu_quaternius_v6/tecido_fisico_preview.png")
	p.queue_free();await process_frame;quit()
