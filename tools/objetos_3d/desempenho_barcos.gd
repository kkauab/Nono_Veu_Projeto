extends SceneTree
## Medição (com janela): carga do mundo e tempo médio de quadro com o navio atracado na tela.
## godot --path . --script res://tools/objetos_3d/desempenho_barcos.gd -- --qa [--objetos-antigos]
const MainScene = preload("res://scenes/boot/main.tscn")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_msec()
	var world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	var load_ms := Time.get_ticks_msec() - t0
	world.hud.visible = false
	for ship in get_nodes_in_group("trade_ships"):
		if ship.ship_id == "embarcadouro":
			for i in 4000:
				if ship.state == "docked": break
				ship.advance(.25)
			ship.dock_time = 9999.0
			world.player.global_position = ship.global_position + Vector2(-60, -40)
	for i in 60: await process_frame
	var t := Time.get_ticks_usec()
	for i in 600: await process_frame
	print("DESEMPENHO carga_ms=%d quadro_ms=%.2f" % [load_ms, (Time.get_ticks_usec() - t) / 600000.0])
	quit()
