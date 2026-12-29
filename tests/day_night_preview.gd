extends SceneTree
## Fotos do Porto em várias horas (precisa de renderizador gráfico), no save de QA.
## Argumentos depois de "--": --qa --saida=<pasta> --cenas=<nome:x:y:hora[:item a usar],...>
const Layout = preload("res://scripts/world/port_layout.gd")

class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass
	func _play_opening() -> void: pass

func _init() -> void:
	_run.call_deferred()

func _argument(name: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name): return argument.get_slice("=", 1)
	return ""

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var world := ProbeWorld.new()
	world.qa_save_path = "user://qa/day_night_preview_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	world.player.invulnerability_timer = 9999.0
	for scene in _argument("cenas").split(",", false):
		var part := scene.split(":")
		world.day_night.hour = float(part[3])
		world.day_night.announce(true)
		world.day_night.day = 3
		if world.hud.overlay != "": world.hud.show_overlay("")
		world.player.position = Layout.iso(Vector2(float(part[1]), float(part[2])))
		world.player.get_node("IsometricCamera").reset_smoothing()
		if part.size() > 4:
			for item in get_nodes_in_group("interactables"):
				if item.item_id == part[4]:
					world.player.position = item.position + Vector2(-4, 22)
					# A luz acerta a hora antes de o jogo pausar.
					for step in range(3): await process_frame
					world.activate(item)
		# Sem desenhar enquanto espera; volta para os últimos quadros. Vale com --fixed-fps
		# e só enquanto o jogo não usar partículas de GPU.
		RenderingServer.render_loop_enabled = false
		for step in range(40): await process_frame
		RenderingServer.render_loop_enabled = true
		for step in range(5): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_argument("saida"), part[0]])
	quit()
