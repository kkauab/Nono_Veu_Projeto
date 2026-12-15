extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new()
	root.add_child(p);p.set_mode(1)
	var sheet:=Image.create(1024,128*6,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("14242b"))
	for weapon in range(3):
		p.set_weapon(weapon)
		for row in range(2):
			for direction in range(8):
				var action:String=("spear_idle" if weapon==2 else "idle") if row==0 else p.WEAPONS[weapon]+"_light"
				var at:float=0 if row==0 else p.specification.contacts[action][0]
				p.pose_at(action,at,direction)
				for i in range(2):await process_frame
				await RenderingServer.frame_post_draw
				sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(direction*128,(weapon*2+row)*128))
	sheet.save_png("res://qa/senu_quaternius_v5/arsenal_oito_direcoes.png")
	p.viewport.size=Vector2i(512,512)
	p.set_weapon(0)
	var studio:=Image.create(2048,512,false,Image.FORMAT_RGBA8);studio.fill(Color("14242b"))
	for direction in range(4):
		p.pose_at("idle",0,direction*2)
		for i in range(3):await process_frame
		await RenderingServer.frame_post_draw
		studio.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(direction*512,0))
	studio.save_png("res://qa/senu_quaternius_v5/studio.png")
	print("STUDIO_ARSENAL_OK")
	p.queue_free();await process_frame;quit()
