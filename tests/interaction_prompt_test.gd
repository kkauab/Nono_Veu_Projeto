extends SceneTree
## Convite de interação (scripts/ui/interaction_prompt.gd) no mapa de verdade. Rode com -- --qa.
## Sem --headless, também grava as imagens em qa/aviso_interacao/.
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
	root.content_scale_size = Vector2i(1280, 720)
	var game: Node2D = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	var hud: Control = game.hud
	hud.show_overlay("")
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"): enemy.set_physics_process(false)
	var prompt: Control = hud._interaction_prompt
	var shots := DisplayServer.get_name() != "headless"
	if shots: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/aviso_interacao"))
	var items: Array = game.actors.get_children().filter(func(node: Node) -> bool: return node is PortInteractable and node.active and str(node.label) != "")
	check(items.size() > 20, "O mapa tem o que examinar")
	game.nearest = null
	await process_frame
	await process_frame
	check(not prompt.showing() and not prompt._drawn, "Longe de tudo não há convite")
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		for frame in range(3): await process_frame
		var bounds := Rect2(Vector2.ZERO, Vector2(resolution))
		for item in items:
			# Cada rótulo do jogo, com o alvo no meio e nos cantos da tela.
			game.nearest = item
			prompt._target = item
			prompt._caption = item.label
			var plan: Dictionary = prompt.layout()
			check(bounds.encloses(plan["rect"]), "%s cabe em %s" % [item.label, resolution])
			check(plan["lines"].size() <= 2, "%s usa no máximo duas linhas" % item.label)
			check(" ".join(plan["lines"]) == " ".join(item.label.split(" ", false)), "%s aparece inteiro" % item.label)
	for overlay in ["pause", ""]:
		hud.show_overlay(overlay)
		await process_frame
		check(prompt.showing() == (overlay == ""), "O convite some com o caderno aberto")
	if shots:
		root.size = Vector2i(1920, 1080)
		var seen := {}
		for item in items:
			if seen.has(item.kind) or not item.is_visible_in_tree(): continue
			seen[item.kind] = true
			if seen.size() > 14: break
			game.player.reset_at(item.position + Vector2(-26, 14))
			game.player.get_node("IsometricCamera").reset_smoothing()
			game.nearest = item
			item.highlighted = true
			for frame in range(14): await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://qa/aviso_interacao/%s.png" % item.kind)
			item.highlighted = false
	print("INTERACTION PROMPT checks=%d failures=%s" % [checks, failures])
	quit(0 if failures.is_empty() else 1)
