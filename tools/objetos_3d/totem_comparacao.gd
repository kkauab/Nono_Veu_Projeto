extends SceneTree
## Totem das torres: o aprovado (totem.png) e o texturizado (totem_v3) no chão do Mercado, com o Senu
## em pé ao lado, lado a lado em escala 3x nítida. Uso: godot --path . --script res://tools/objetos_3d/totem_comparacao.gd -- --qa
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const TowerTotem = preload("res://scripts/world/tower_totem.gd")
const VIEW := Vector2i(200, 170)
const Z := 3

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.visible = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	var totem: Vector2 = Layout.iso(Layout.MARKERS["market_rest"])
	world.player.global_position = totem + Vector2(-34, 14)
	world.player.controls_enabled = false
	TowerTotem.available()
	var approved: Texture2D = TowerTotem._base
	var textured := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(TowerTotem.TEXTURED)))
	var sub := SubViewport.new()
	sub.size = VIEW * Z
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)
	var shots: Array[Image] = []
	for base in [approved, textured]:
		TowerTotem._base = base
		for node in world.actors.get_children(): if node is CanvasItem: node.queue_redraw()
		for i in 12:
			sub.canvas_transform = Transform2D(0, Vector2(Z, Z), 0, Vector2(VIEW * Z) * .5 - (totem + Vector2(-10, -50)).round() * Z)
			await process_frame
		await RenderingServer.frame_post_draw
		shots.append(sub.get_texture().get_image())
	TowerTotem._base = approved
	var w := VIEW.x * Z
	var h := VIEW.y * Z
	var out := Image.create(w * 2 + 12, h + 40, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.06, 0.09, 0.1))
	for k in 2:
		shots[k].convert(Image.FORMAT_RGBA8)
		out.blit_rect(shots[k], Rect2i(0, 0, w, h), Vector2i(k * (w + 12), 40))
	out.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/totem_comparacao_r1.png"))
	print("TOTEM_COMPARACAO ok")
	quit()
