extends SceneTree
## Selo das Catacumbas: fechado até o Porteiro cair, desfeito depois. Rode com -- --qa.
## Sem --headless, também grava as imagens em qa/selo_catacumbas/.
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: _run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	for piece in ["mec_selo", "mec_selo_aberto"]:
		var art := Bairros3D.entry(piece)
		check(not art.is_empty() and art["texture"] != null and art["ancoras"].has("disco"), "%s tem imagem e âncora" % piece)
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1920, 1080)
	var game: Node2D = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.hud.show_overlay("")
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	var seal: PortInteractable
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "selo": seal = item
	check(seal != null and not seal.opened and seal._mech_piece() == "mec_selo", "A jornada começa com o selo inteiro")
	check(seal.footprint().is_empty(), "O selo continua sem colisão")
	await _shot(game, seal, "fechado")
	for id in ["seal_bells", "seal_water", "seal_stars"]: game.store.data["flags"][id] = true
	game.refresh_seals()
	check(not seal.opened, "Abrir a arena não desfaz o selo")
	game.gatekeeper_encounter.set_process(false)
	game.boss.begin_intro()
	game.gatekeeper_encounter._process(.02)
	game.gatekeeper_encounter.finish_sequence(true)
	game.boss.receive_hit(9999, game.player.position)
	game.gatekeeper_encounter._process(.02)
	game.gatekeeper_encounter.finish_sequence(true)
	game.boss.receive_hit(9999, game.player.position)
	game.gatekeeper_encounter._process(.02)
	game.gatekeeper_encounter.finish_sequence(true)
	check(game.store.data["flags"]["boss"], "O Porteiro cai")
	check(seal.opened and seal._mech_piece() == "mec_selo_aberto" and seal.label == "Examinar o selo desfeito", "O selo se desfaz na mesma hora")
	game.hud.show_overlay("")
	await _shot(game, seal, "desfeito")
	print("CATACOMB SEAL checks=%d failures=%s" % [checks, failures])
	quit(0 if failures.is_empty() else 1)

func _shot(game: Node2D, seal: PortInteractable, title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/selo_catacumbas"))
	game.player.reset_at(seal.position + Vector2(-34, 16))
	game.player.get_node("IsometricCamera").reset_smoothing()
	game.nearest = seal
	seal.highlighted = true
	for frame in range(20): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/selo_catacumbas/%s.png" % title)
