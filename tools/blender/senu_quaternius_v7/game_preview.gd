extends SceneTree

const DEMO = preload("res://scenes/art/senu_quaternius_v7/demo.tscn")
const OUTPUT = "res://qa/senu_quaternius_v7/"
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
	var result := idle.save_png(OUTPUT + "capa_no_jogo_oito_vistas.png")
	if result == OK and not "--idle-only" in OS.get_cmdline_user_args():
		var actions := [["run", .35], ["daggers_light", .075], ["daggers_heavy", .24], ["dodge", .16]]
		var motion := Image.create(640, 320, false, Image.FORMAT_RGBA8)
		for row in range(actions.size()):
			for view in range(8):
				var crop := await _capture(demo, actions[row][0], actions[row][1], view)
				motion.blit_rect(crop, Rect2i(Vector2i.ZERO, CROP.size), Vector2i(view, row) * CROP.size)
		motion.resize(1280, 640, Image.INTERPOLATE_NEAREST)
		result = motion.save_png(OUTPUT + "capa_em_movimento.png")
	print("MANTLE_GAME_CAPTURE ", result)
	demo.queue_free()
	await process_frame
	quit(result)

