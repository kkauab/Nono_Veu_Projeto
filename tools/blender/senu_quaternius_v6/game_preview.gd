extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	root.mode=Window.MODE_MINIMIZED
	var demo=load("res://scenes/art/senu_quaternius_v6/demo.tscn").instantiate();root.add_child(demo)
	await process_frame;demo.player.set_physics_process(false);demo.set_mode(1);demo.player.equip_weapon(1);demo.player.presentation.set_weapon(1)
	var sheet:=Image.create(320,160,false,Image.FORMAT_RGBA8)
	for view in range(8):
		demo.player.presentation.pose_at("idle",0,view)
		for f in range(3):await process_frame
		RenderingServer.force_draw(false)
		var crop:Image=demo.world.get_texture().get_image().get_region(Rect2i(350,195,80,80))
		sheet.blit_rect(crop,Rect2i(0,0,80,80),Vector2i(view%4*80,view/4*80))
	sheet.resize(960,480,Image.INTERPOLATE_NEAREST)
	sheet.save_png("res://qa/senu_quaternius_v6/capa_no_jogo_oito_vistas.png")
	demo.queue_free();await process_frame;quit()

