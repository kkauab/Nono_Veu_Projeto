extends SceneTree

const DEMO = preload("res://scenes/art/senu_quaternius_v10/demo.tscn")
const OUTPUT = "res://qa/senu_quaternius_v10/"
const CROP = Rect2i(350, 195, 80, 80)

func _initialize() -> void:
	_run.call_deferred()

func _capture(demo: Node, clip: String, at: float, view: int) -> Image:
	demo.player.presentation.pose_at(clip, at, view)
	await process_frame
	RenderingServer.force_draw(false)
	return demo.world.get_texture().get_image().get_region(CROP)

func _run() -> void:
	root.mode = Window.MODE_MINIMIZED
	var demo = DEMO.instantiate()
	root.add_child(demo)
	await process_frame
	demo.player.set_physics_process(false)
	demo.set_mode(1)
	demo.player.equip_weapon(1)
	demo.player.presentation.set_weapon(1)
	var idle := Image.create(320, 160, false, Image.FORMAT_RGBA8)
	for view in range(8):
		var crop := await _capture(demo, "idle", 0, view)
		idle.blit_rect(crop, Rect2i(Vector2i.ZERO, CROP.size), Vector2i(view % 4, view / 4) * CROP.size)
	idle.resize(960, 480, Image.INTERPOLATE_NEAREST)
	var result := idle.save_png(OUTPUT + "senu_iniciado_oito_vistas.png")
	if result == OK and not "--idle-only" in OS.get_cmdline_user_args():
		var actions := [["run", .35], ["daggers_light", .075], ["daggers_heavy", .24], ["dodge", .16]]
		var motion := Image.create(640, 320, false, Image.FORMAT_RGBA8)
		for row in range(actions.size()):
			for view in range(8):
				var crop := await _capture(demo, actions[row][0], actions[row][1], view)
				motion.blit_rect(crop, Rect2i(Vector2i.ZERO, CROP.size), Vector2i(view, row) * CROP.size)
		motion.resize(1280, 640, Image.INTERPOLATE_NEAREST)
		result = motion.save_png(OUTPUT + "senu_iniciado_em_movimento.png")
	if result == OK:
		result = await _detail_views(demo.player.presentation)
	print("INITIATE_GAME_CAPTURE ", result)
	demo.queue_free()
	await process_frame
	quit(result)


func _detail_views(presentation: Node2D) -> Error:
	var viewport: SubViewport = presentation.viewport
	viewport.size = Vector2i(296, 320)
	var camera := viewport.get_camera_3d()
	camera.size = 2.8
	camera.position = Vector3(0, 2.68, 4.5)
	camera.look_at(Vector3(0, 1.12, 0))
	var sheet := Image.create(888, 320, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("343933"))
	var views := [2, 4, 6]
	for weapon: MeshInstance3D in presentation._weapons:
		weapon.hide()
	for index in range(views.size()):
		presentation.pose_at("idle", 0, views[index])
		await process_frame
		RenderingServer.force_draw(false)
		var pose := viewport.get_texture().get_image()
		sheet.blend_rect(pose, Rect2i(Vector2i.ZERO, viewport.size), Vector2i(index * viewport.size.x, 0))
	var result := sheet.save_png(OUTPUT + "senu_iniciado_detalhe.png")
	if result != OK:
		return result
	viewport.size = Vector2i(320, 320)
	camera.size = 1.04
	camera.position = Vector3(0, 1.60, 4.5)
	camera.look_at(Vector3(0, 1.41, 0))
	presentation.pose_at("idle", 0, 2)
	await process_frame
	RenderingServer.force_draw(false)
	var closeup := Image.create(320, 320, false, Image.FORMAT_RGBA8)
	closeup.fill(Color("343933"))
	closeup.blend_rect(viewport.get_texture().get_image(), Rect2i(Vector2i.ZERO, viewport.size), Vector2i.ZERO)
	return closeup.save_png(OUTPUT + "amuleto_hematita.png")

