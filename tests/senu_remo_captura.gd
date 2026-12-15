extends SceneTree

## Captura em jogo do Senu 3D+2D remando (GIF de QA em qa/senu_campanha/remo/jogo/).
## Mundo real, save próprio em user://qa/; precisa de janela:
##   Godot --path . --script res://tests/senu_remo_captura.gd -- --qa [--remo-antigo]
## Roteiro: embarca no píer de Sabu, parado, rema para baixo, vira para a direita, sobe e vira à esquerda.
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sea = preload("res://scripts/world/sea.gd")

var world: Node2D
var shot := 0
var out_dir := ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE: rode com -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var session_dir := "user://qa/remo_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world.store.path = session_dir + "/world.json"
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	var label := "antigo" if "--remo-antigo" in OS.get_cmdline_user_args() else "novo"
	out_dir = ProjectSettings.globalize_path("res://qa/senu_campanha/remo/jogo_" + label)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var player: Node2D = world.player
	player.position = Layout.iso(Sea.DOCKS["sabu"]["land"])
	player.get_node("IsometricCamera").reset_smoothing()
	await physics_frame
	await physics_frame
	var post: Node = null
	for node in get_nodes_in_group("moor_posts"):
		if node.dock == "sabu":
			post = node
	world.activate(post)
	await create_timer(.7).timeout
	await _film([], 40)
	await _film(["move_down"], 80)
	await _film(["move_down", "move_right"], 50)
	await _film(["move_right"], 50)
	await _film(["move_up"], 70)
	await _film(["move_up", "move_left"], 50)
	await _film([], 50)
	print("REMO_CAPTURA_OK %d quadros em %s" % [shot, out_dir])
	quit(0)


func _film(actions: Array, frames: int) -> void:
	for a in actions:
		Input.action_press(a)
	for i in range(frames):
		await physics_frame
		if i % 2 == 0:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var size := image.get_size()
			var boat: Node2D = world.boat
			var vp := boat.get_viewport()
			var scale := Vector2(size) / vp.get_visible_rect().size
			var screen := (vp.get_canvas_transform() * boat.global_position) * scale
			var half := Vector2i(Vector2(110, 80) * scale.x)
			var rect := Rect2i(Vector2i(screen) - half, half * 2).intersection(Rect2i(Vector2i.ZERO, size))
			var crop := image.get_region(rect)
			if scale.x > 1.01:
				crop.resize(220, 160, Image.INTERPOLATE_NEAREST)
			crop.save_png("%s/q_%04d.png" % [out_dir, shot])
			shot += 1
	for a in actions:
		Input.action_release(a)
