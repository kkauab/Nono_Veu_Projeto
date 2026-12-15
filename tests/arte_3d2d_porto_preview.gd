extends SceneTree
## Captura do Porto em jogo para comparar a arte antiga e a 3D+2D (inimigos e moradores).
## Abre o mundo real com slot de QA (user://qa/), nunca o progresso do jogador.
##   godot --path . -s res://tests/arte_3d2d_porto_preview.gd -- --qa                 -> qa/integracao_3d2d/novo
##   godot --path . -s res://tests/arte_3d2d_porto_preview.gd -- --qa --arte-antiga   -> qa/integracao_3d2d/antigo
const Main = preload("res://scenes/boot/main.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var out := "res://qa/integracao_3d2d/" + ("antigo" if "--arte-antiga" in args else "novo")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(out)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(out).path_join(file))
	Engine.max_fps = 30
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var victim: VeilEnemy
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		if enemy.enemy_id == "marinheiro_01":
			victim = enemy
	if victim == null:
		push_error("captura esperava marinheiro_01")
		quit(1)
		return
	var player: Node2D = world.player
	var camera: Camera2D = player.get_node("IsometricCamera")
	# 1) Combate: o inimigo vem, prepara, golpeia; Senu acerta duas vezes.
	player.position = victim.position - Vector2(46, 0)
	player.facing = Vector2.RIGHT
	player.controls_enabled = false
	camera.reset_smoothing()
	camera.force_update_scroll()
	victim.target = player
	victim.set_physics_process(true)
	victim.state = VeilEnemy.State.CHASE
	var shot := 0
	for frame in range(150):
		if frame == 70 or frame == 100:
			player.controls_enabled = true
			player.try_attack(frame == 100)
			player.controls_enabled = false
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % 2 == 0:
			root.get_texture().get_image().save_png(out + "/f_%03d.png" % shot)
			shot += 1
	victim.set_physics_process(false)
	# 2) Moradores: Senu parado no meio do maior grupo do Porto.
	var folk: Array = get_nodes_in_group("townsfolk")
	var best: Vector2 = player.position
	var best_count := -1
	for a in folk:
		var count := 0
		for b in folk:
			if a.position.distance_to(b.position) < 150.0:
				count += 1
		if count > best_count:
			best_count = count
			best = a.position
	player.position = best + Vector2(0, 40)
	camera.reset_smoothing()
	camera.force_update_scroll()
	for frame in range(180):
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % 2 == 0:
			root.get_texture().get_image().save_png(out + "/f_%03d.png" % shot)
			shot += 1
	print("ARTE_3D2D_PREVIEW %s quadros=%d moradores_no_grupo=%d" % [out, shot, best_count])
	world.queue_free()
	await process_frame
	quit()
