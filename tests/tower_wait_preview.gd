extends "res://tests/day_night_preview.gd"
## Fotos da animação de esperar na torre (precisa de renderizador gráfico), no save de QA.
## Argumentos depois de "--": --qa --saida=<pasta> --de=<hora> --ate=<amanhecer|anoitecer> [--torre=hub]

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var world := ProbeWorld.new()
	world.qa_save_path = "user://qa/tower_wait_preview_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	world.day_night.hour = float(_argument("de"))
	world.day_night.announce(true)
	world.day_night.day = 3
	var tower := _argument("torre") if _argument("torre") != "" else "hub"
	for item in get_nodes_in_group("interactables"):
		if item.kind == "shrine" and item.item_id == tower:
			world.player.position = item.position + Vector2(20, 20)
			world.player.get_node("IsometricCamera").reset_smoothing()
			for step in range(5): await process_frame
			world.activate(item)
	for step in range(10): await process_frame
	var panel: Control = world.hud.find_child("TowerPanel", true, false)
	panel.mode = "esperar"
	panel._rebuild()
	await _photo("0_menu")
	panel.selected = 0 if _argument("ate") == "amanhecer" else 1
	panel.choose()
	var frame := 0
	while panel.waiting != null and frame < 600:
		await process_frame
		if frame in [130, 200]: await _photo("%d_q%03d" % [1, frame])
		frame += 1
	for step in range(30): await process_frame
	await _photo("2_fim")
	quit()

func _photo(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_argument("saida"), name])
