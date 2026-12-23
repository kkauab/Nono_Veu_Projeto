extends SceneTree
## Totem texturizado no jogo: apagado, aceso e a energia subindo com o Senu tocando (via _open_tower), 3x.
## Uso: godot --path . --script res://tools/objetos_3d/totem_estados.gd -- --qa [--saida=nome]
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const VIEW := Vector2i(160, 150)
const Z := 3

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "totem_estados_r1"
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("--saida="): out = arg.substr(8)
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.visible = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	var item = null
	for node in world.actors.get_children():
		if node.get("kind") == "shrine" and node.global_position.distance_to(Layout.iso(Layout.MARKERS["market_rest"])) < 4: item = node
	var center: Vector2 = item.global_position + Vector2(0, -45)
	world.player.global_position = item.global_position + Vector2(-60, 30)
	var sub := SubViewport.new()
	sub.size = VIEW * Z
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(sub)
	sub.canvas_transform = Transform2D(0, Vector2(Z, Z), 0, Vector2(VIEW * Z) * .5 - center.round() * Z)
	var shots: Array[Image] = []
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	shots.append(sub.get_texture().get_image())
	world.player.global_position = item.global_position + Vector2(30, 14)
	world._open_tower(item)
	for k in 2:
		for i in (25 if k == 0 else 20): await process_frame
		await RenderingServer.frame_post_draw
		shots.append(sub.get_texture().get_image())
	var w := VIEW.x * Z
	var img := Image.create(w * 3 + 24, VIEW.y * Z, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.09, 0.1))
	for k in 3:
		shots[k].convert(Image.FORMAT_RGBA8)
		img.blit_rect(shots[k], Rect2i(Vector2i.ZERO, VIEW * Z), Vector2i(k * (w + 12), 0))
	img.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/%s.png" % out))
	print("TOTEM_ESTADOS ok touching=", item.get("touching"))
	quit()
