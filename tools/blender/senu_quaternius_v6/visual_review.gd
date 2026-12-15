extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	root.mode=Window.MODE_MINIMIZED
	var old=preload("res://scripts/art/senu_quaternius_v4/presentation.gd").new()
	var p=preload("res://scripts/art/senu_quaternius_v6/presentation.gd").new()
	root.add_child(old);root.add_child(p)
	for actor in [old,p]:actor.set_mode(1);actor.set_weapon(1);actor.viewport.size=Vector2i(256,256)
	var sheet:=Image.create(1792,1024,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	for row in range(4):
		var actor=old if row%2==0 else p
		var action:="daggers_light" if row<2 else "daggers_heavy"
		var times:Array=[0,.025,.075,.115,.17,.205,.29] if row<2 else [0,.10,.19,.24,.30,.40,.5075]
		for i in range(7):
			actor.pose_at(action,times[i],1)
			for frame in range(2):await process_frame
			RenderingServer.force_draw(false)
			sheet.blend_rect(actor.viewport.get_texture().get_image(),Rect2i(0,0,256,256),Vector2i(i*256,row*256))
	sheet.save_png("res://qa/senu_quaternius_v6/corpo_antes_depois.png")
	var cape:=Image.create(1024,1024,false,Image.FORMAT_RGBA8);cape.fill(Color("14242b"));p.viewport.size=Vector2i(128,128)
	var actions:Array=["idle","walk","run","dodge","daggers_light","daggers_heavy","spear_run","spear_power"]
	for row in range(8):
		p.set_weapon(2 if row>=6 else 1)
		for view in range(8):
			p.pose_at(actions[row],float(p.specification.clips[actions[row]])*.5,view)
			for frame in range(2):await process_frame
			RenderingServer.force_draw(false)
			cape.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(view*128,row*128))
	cape.save_png("res://qa/senu_quaternius_v6/capa_acoes_oito_vistas.png")
	print("BODY_CLOTH_VISUAL_OK")
	old.queue_free();p.queue_free();await process_frame;quit()
