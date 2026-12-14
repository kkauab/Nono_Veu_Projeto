extends SceneTree
## Captura em jogo das poses extras dos moradores (pescar, alaúde, rezar, pegar carga, carregar andando)
## e de um lojista no interior, para comparar arte antiga × 3D+2D. Slot de QA (user://qa/), nunca o progresso real.
##   godot --path . -s res://tests/moradores_poses_preview.gd -- --qa                       -> qa/moradores_poses/depois
##   godot --path . -s res://tests/moradores_poses_preview.gd -- --qa --moradores-antigos   -> qa/moradores_poses/antes
const Main = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Catalog = preload("res://scripts/world/house_catalog.gd")
## (morador, ação a mostrar)
const SCENES := [["pescador_cais", "fish"], ["mendigo_alaude", "play"], ["peregrina_santuario", "pray"],
	["carregador_mercado", "pick"], ["carregador_mercado", "carry"]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var out := "res://qa/moradores_poses/" + ("antes" if "--moradores-antigos" in args else "depois")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(out)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(out).path_join(file))
	Engine.max_fps = 30
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	var session_dir := "user://qa/moradores_poses_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world.store.path = session_dir + "/world.json"
	world.hud.show_overlay("")
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.visible = false
	var player = world.player
	player.controls_enabled = false
	var camera: Camera2D = player.get_node("IsometricCamera")
	var by_id := {}
	for person in get_nodes_in_group("townsfolk"):
		by_id[person.item_id] = person
	var shot := 0
	for scene in SCENES:
		var person = by_id.get(scene[0])
		if person == null:
			push_warning("sem morador " + scene[0])
			continue
		var want: String = scene[1]
		for i in person.stops.size():
			var act: String = person.stops[i]["act"]
			if act == want or (want == "carry" and act == "drop") or (want == "pick" and act == "pick"):
				person._stop = i
				break
		person.position = person.stops[person._stop]["at"]
		if want == "carry":
			# Sai da bancada com a carga e anda até o próximo ponto.
			person.carrying = true
			person._acting = false
			person.position = person.stops[(person._stop + 1) % person.stops.size()]["at"]
			person._walking = true
		else:
			person._begin_act()
			person.stops[person._stop]["time"] = 99.0
			person.carrying = false
		player.position = person.position + Vector2(-60, 30)
		camera.reset_smoothing()
		camera.force_update_scroll()
		for frame in range(48):
			await process_frame
			await RenderingServer.frame_post_draw
			if frame % 2 == 0:
				_save(out, shot, root.get_visible_rect().size * .5 + Vector2(60, -10))
				shot += 1
	# Lojista no interior: Tarek na Casa da Guarda.
	var house: Dictionary = Catalog.HOUSES["casa_guarda"]
	player.position = Layout.iso(house["outside"])
	await physics_frame
	await physics_frame
	for fixture in get_nodes_in_group("interactables"):
		if fixture.get("item_id") == "porta_casa_guarda":
			world.activate(fixture)
			break
	await create_timer(.8).timeout
	for frame in range(48):
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % 2 == 0:
			_save(out, shot, root.get_visible_rect().size * .5)
			shot += 1
	print("MORADORES_POSES %s quadros=%d" % [out, shot])
	world.queue_free()
	await process_frame
	quit()


## Recorte 320×200 (em pixels de tela) em torno do morador.
func _save(out: String, shot: int, center: Vector2) -> void:
	var img := root.get_texture().get_image()
	var scale := float(img.get_width()) / root.get_visible_rect().size.x
	var c := center * scale
	var w := int(320 * scale)
	var h := int(200 * scale)
	var rect := Rect2i(clampi(int(c.x) - w / 2, 0, img.get_width() - w), clampi(int(c.y) - h * 2 / 3, 0, img.get_height() - h), w, h)
	img.get_region(rect).save_png(out + "/f_%03d.png" % shot)
