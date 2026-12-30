extends SceneTree
## Executado com --main-pack no PCK exportado; sempre com progresso de QA.
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		push_error(description)

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		push_error("Este ensaio exige -- --qa e nunca usa progresso real.")
		quit(1)
		return
	print("EXPORT_PACK_SMOKE_START")
	_check(FileAccess.file_exists("res://project.binary") and not FileAccess.file_exists("res://project.godot"), "Pacote exportado ativo, sem projeto-fonte")
	var source_list := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--export-manifest="):
			source_list = argument.trim_prefix("--export-manifest=")
	var sources = JSON.parse_string(FileAccess.get_file_as_string(source_list))
	if not sources is Dictionary:
		_check(false, "Manifesto da copia de exportacao legivel")
		quit(1)
		return
	for relative in sources:
		var path: String = "res://" + str(relative)
		# Estudos 3D (assets/models) so servem as cenas de art/, fora do pacote.
		if path.begins_with("res://scenes/art/") or path.begins_with("res://scripts/art/") or path.begins_with("res://assets/models/"):
			continue
		if path.ends_with(".json"):
			_check(FileAccess.file_exists(path), "JSON empacotado: " + path)
			if FileAccess.file_exists(path):
				_check(JSON.parse_string(FileAccess.get_file_as_string(path)) != null, "JSON valido: " + path)
		elif path.get_extension() in ["png", "svg", "webp", "wav", "ogg", "ttf", "tres", "tscn", "gdshader"]:
			_check(ResourceLoader.exists(path), "Recurso exportado: " + path)
		elif path.ends_with(".gd"):
			# Acusa script do jogo que dependa de algo excluido do pacote.
			var script := load(path) as GDScript
			_check(script != null and script.can_instantiate(), "Script exportado: " + path)
	_check(not FileAccess.file_exists("res://.env.local"), "Segredos locais ausentes")
	_check(not FileAccess.file_exists("res://tools/distribution/build_windows.py"), "Ferramentas de producao ausentes")
	var scene = load("res://scenes/boot/main.tscn")
	_check(scene != null, "Cena de entrada empacotada")
	if scene == null:
		quit(1)
		return
	var world = scene.instantiate()
	world.qa_save_path = "user://qa/export_%d_%d/progress.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	_check(world.qa_mode and world.store.path.begins_with("user://qa/"), "Mundo usa somente slot de QA")
	_check(world.player != null and world.hud != null and world.actors != null, "Mundo, Senu e HUD carregaram")
	_check(get_nodes_in_group("enemies").size() > 30, "Inimigos carregaram no pacote")
	var view = load("res://scripts/actors/senu_supplied_view.gd").new()
	var pose: Dictionary = view.sample(world.player)
	_check(not pose.is_empty() and pose.get("texture") != null, "Atlas ativo de Senu carregou do pacote")
	world.hud.show_overlay("intro")
	await process_frame
	await process_frame
	await _capture("menu")
	world.hud.show_overlay("")
	await process_frame
	await process_frame
	await _capture("cais")
	world.collect_loot("coin", 7)
	world._flush_loot_save()
	_check(not FileAccess.file_exists(world.store.path), "Coleta nao cria autosave")
	var tower = null
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "hub" and item.get_parent() == world.actors:
			tower = item
	_check(tower != null, "Torre inicial disponivel")
	if tower != null:
		world.player.position = tower.position
		_check(world.activate(tower), "Torre salva no runtime exportado")
		var saved = JSON.parse_string(FileAccess.get_file_as_string(world.store.path))
		_check(saved is Dictionary and int(saved.get("coins", -1)) == 7, "Save de QA preserva os obolos")
		var anchored := FileAccess.get_file_as_string(world.store.path)
		world.collect_loot("coin", 3)
		world._flush_loot_save()
		_check(FileAccess.get_file_as_string(world.store.path) == anchored, "Novas coletas preservam o ultimo save da torre")
	world.queue_free()
	await process_frame
	await process_frame
	print("EXPORT_SMOKE_%s checks=%d failures=%d" % ["OK" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var destination := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-output="):
			destination = argument.trim_prefix("--capture-output=")
	if destination.is_empty():
		return
	var image := root.get_texture().get_image()
	_check(image.save_png(destination.path_join(label + ".png")) == OK, "Captura do runtime: " + label)
