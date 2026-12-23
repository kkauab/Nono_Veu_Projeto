extends SceneTree
## Quadros do GIF dos bairros 3D no jogo real: Senu andando pelo Mercado e passando pela forja.
## Uso: godot --path . --script res://tools/objetos_3d/bairros_gif.gd -- --qa ; depois montar com Blender (bairros_gif.py).
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const VIEW := Vector2i(520, 320)
## [início (tile), direção na tela, quadros]
const LEGS := [[Vector2(21.8, 1.29), Vector2(1, .5), 165], [Vector2(61.8, -0.3), Vector2(1, .5), 150]]
const OUT := "res://qa/objetos_3d/gif_bairros/"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.visible = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	var sub := SubViewport.new()
	sub.size = VIEW
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)
	var n := 0
	for leg in LEGS:
		world.player.global_position = Layout.iso(leg[0])
		var dir: Vector2 = leg[1].normalized()
		for i in 6: await process_frame
		var cam: Vector2 = world.player.global_position
		Input.action_press("move_right", dir.x)
		Input.action_press("move_down", dir.y)
		for f in leg[2]:
			cam = cam.lerp(world.player.global_position, .12)
			sub.canvas_transform = Transform2D(0, Vector2.ONE, 0, Vector2(VIEW) * .5 - (cam + Vector2(0, -30)).round())
			await physics_frame
			await process_frame
			if f % 3 == 0:
				await RenderingServer.frame_post_draw
				sub.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "f_%03d.png" % n))
				n += 1
		Input.action_release("move_right")
		Input.action_release("move_down")
	print("GIF_QUADROS ", n)
	quit()
