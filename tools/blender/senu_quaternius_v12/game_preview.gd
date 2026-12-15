extends SceneTree

const BEFORE = preload("res://scenes/art/senu_quaternius_v11/demo.tscn")
const AFTER = preload("res://scenes/art/senu_quaternius_v12/demo.tscn")
const OUTPUT = "res://qa/senu_quaternius_v12/"
const AREA = Rect2i(105, 83, 281, 147)
const MARK = Vector2(227, 194)

func _initialize() -> void:
	_run.call_deferred()

func _capture(demo: Node, action: String, time: float, direction: int) -> Image:
	demo.player.presentation.pose_at(action, time, direction)
	await process_frame
	RenderingServer.force_draw(false)
	return demo.world.get_texture().get_image().get_region(AREA)

func _prepare(scene: PackedScene) -> Node:
	var demo := scene.instantiate()
	root.add_child(demo)
	await process_frame
	demo.player.set_physics_process(false)
	demo.player.position = MARK
	demo.set_mode(1)
	demo.toggle_effects()
	demo.player.equip_weapon(1)
	demo.player.presentation.set_weapon(1)
	return demo

func _run() -> void:
	root.mode = Window.MODE_MINIMIZED
	var before := await _prepare(BEFORE)
	var old := await _capture(before, "idle", 0, 0)
	before.queue_free()
	await process_frame
	var after := await _prepare(AFTER)
	var current := await _capture(after, "idle", 0, 0)
	var pair := Image.create(AREA.size.x, AREA.size.y * 2, false, Image.FORMAT_RGBA8)
	pair.blit_rect(old, Rect2i(Vector2i.ZERO, AREA.size), Vector2i.ZERO)
	pair.blit_rect(current, Rect2i(Vector2i.ZERO, AREA.size), Vector2i(0, AREA.size.y))
	pair.resize(pair.get_width() * 2, pair.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var result := pair.save_png(OUTPUT + "senu_no_cenario_antes_depois.png")
	if result == OK:
		var actions := [["run", .35, 0], ["daggers_heavy", .24, 3], ["dodge", .16, 7]]
		var motion := Image.create(AREA.size.x, AREA.size.y * actions.size(), false, Image.FORMAT_RGBA8)
		for row in range(actions.size()):
			var frame := await _capture(after, actions[row][0], actions[row][1], actions[row][2])
			motion.blit_rect(frame, Rect2i(Vector2i.ZERO, AREA.size), Vector2i(0, row * AREA.size.y))
		result = motion.save_png(OUTPUT + "senu_no_cenario_em_movimento.png")
	print("SCENE_ART_CAPTURE ", result)
	after.queue_free()
	await process_frame
	quit(result)

