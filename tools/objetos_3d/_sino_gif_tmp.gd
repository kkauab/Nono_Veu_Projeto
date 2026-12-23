extends SceneTree
## Temporário: quadros do Senu tocando o sino da Lua (para montar o GIF).
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	world.store.data["flags"]["bells_clue"] = true
	var bells := {}
	for object in world.actors.get_children():
		if object is PortInteractable and object.kind == "bell":
			bells[object.item_id] = object
	var moon: PortInteractable = bells["bell_moon"]
	var star: PortInteractable = bells["bell_star"]
	world.player.position = moon.position + Vector2(-20, 12)
	world.player.controls_enabled = false
	var zoom := 1.6
	var view := Vector2i(400, 250)
	var sub := SubViewport.new()
	sub.size = Vector2i(Vector2(view) * zoom)
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)
	var center: Vector2 = (moon.position + star.position) * .5 + Vector2(0, -24)
	for i in 30:
		sub.canvas_transform = Transform2D(0, Vector2(zoom, zoom), 0, Vector2(view) * zoom * .5 - center.round() * zoom)
		await process_frame
	var n := 0
	for i in 110:
		if i == 6:
			world.activate(moon)
		if i == 52:
			world.player.position = star.position + Vector2(-20, 12)
			await physics_frame
			world.activate(star)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/gif_sinos_tmp/q%03d.png" % n))
		n += 1
	print("QUADROS ", n, " notas=", world.store.data["puzzles"]["bells"])
	quit()
