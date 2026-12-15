extends SceneTree
## Captura do combate no Porto para comparar o ritmo dos inimigos (scripts/actors/enemy_tempo.gd).
## Guarda, corredor, lanceiro e guardião atacam Senu parado por 6 s. Slot de QA (user://qa/), nunca o progresso real.
##   godot --path . -s res://tests/ritmo_combate_preview.gd -- --qa                  -> qa/ritmo_combate/depois
##   godot --path . -s res://tests/ritmo_combate_preview.gd -- --qa --ritmo-antigo   -> qa/ritmo_combate/antes
const Main = preload("res://scenes/boot/main.tscn")
const Tempo = preload("res://scripts/actors/enemy_tempo.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var out := "res://qa/ritmo_combate/" + ("antes" if Tempo.antigo() else "depois")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(out)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(out).path_join(file))
	Engine.max_fps = 30
	Engine.physics_ticks_per_second = 30
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var anchor: VeilEnemy
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		if enemy.enemy_id == "marinheiro_01":
			anchor = enemy
	if anchor == null:
		push_error("captura esperava marinheiro_01")
		quit(1)
		return
	anchor.visible = false
	var player = world.player
	var camera: Camera2D = player.get_node("IsometricCamera")
	player.position = anchor.position
	player.facing = Vector2.DOWN
	player.controls_enabled = false
	player.health = 100000
	camera.reset_smoothing()
	camera.force_update_scroll()
	var gang: Array[VeilEnemy] = []
	var spots := {"guard": Vector2(-70, -10), "runner": Vector2(78, 6), "lancer": Vector2(-8, 52), "keeper": Vector2(30, -50)}
	for kind in spots:
		var e := VeilEnemy.new()
		e.archetype = kind
		e.enemy_id = "ritmo_" + kind
		e.position = player.position + spots[kind]
		e.target = player
		anchor.get_parent().add_child(e)
		gang.append(e)
	await process_frame
	var hits := 0
	var attacks := 0
	var last_state := {}
	var shot := 0
	for frame in range(180):
		for e in gang:
			if e.state == VeilEnemy.State.WINDUP and last_state.get(e, -1) != VeilEnemy.State.WINDUP:
				attacks += 1
			if e.state == VeilEnemy.State.STRIKE and last_state.get(e, -1) != VeilEnemy.State.STRIKE:
				hits += 1
			last_state[e] = e.state
		player.health = 100000
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/f_%03d.png" % shot)
		shot += 1
	print("RITMO_COMBATE %s quadros=%d preparacoes=%d golpes=%d em 6 s" % [out, shot, attacks, hits])
	world.queue_free()
	await process_frame
	quit()
