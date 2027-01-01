extends SceneTree
## Grava quadros do Escriba sem rosto em luta com Senu, no jogo de verdade (tmp/escriba_*.png).
## Precisa de janela: --fixed-fps 30 --script tests/life_house_scribe_capture.gd -- --qa [--cena=aparo|recuo]

const MainScene = preload("res://scenes/boot/main.tscn")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const FRAMES := 190
const AREA := Vector2i(460, 300)

var world: Node2D
var hero: Node2D
var foe: Node2D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		quit(1)
		return
	var scene := "aparo"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
	DirAccess.make_dir_recursive_absolute("user://qa")
	world = MainScene.instantiate()
	world.qa_save_path = "user://qa/escriba_captura_%d.json" % OS.get_process_id()
	root.add_child(world)
	current_scene = world
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	hero = world.player
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	foe = get_nodes_in_group("life_house_enemies").filter(func(enemy): return enemy.enemy_id == "vida_escriba_01")[0]
	var apart := Vector2(150, 0) if scene == "aparo" else Vector2(-46, -14)
	for tile in [Vector2(8, 7), Vector2(7, 6), Vector2(9, 8), Vector2(10, 7), Vector2(6, 8), Vector2(11, 6), Vector2(8, 4), Vector2(12, 9)]:
		var here := Layout.iso(Plan.at(tile))
		if foe.clear_line(here, here + apart) and foe.clear_line(here, here + Vector2(0, 30)) and foe.clear_line(here + apart, here + apart * (1.4 if scene == "aparo" else 4.0)):
			hero.reset_at(here)
			foe.global_position = here + apart
			break
	world.current_room = "archive"
	hero.controls_enabled = true
	hero.get_node("IsometricCamera").reset_smoothing()
	world.hud.visible = false
	for index in 40:
		await process_frame
	foe.set_physics_process(true)
	var folder := ProjectSettings.globalize_path("res://tmp/escriba_" + scene)
	DirAccess.make_dir_recursive_absolute(folder)
	for index in FRAMES:
		_play(scene)
		await process_frame
		if index % 2:
			continue
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.save_png("%s/%03d.png" % [folder, index / 2])
	print("CAPTURA_OK ", scene, " ", root.size, " estado ", foe.state, " vida ", foe.health, " senu ", hero.health)
	quit()


func _play(scene: String) -> void:
	var away: Vector2 = foe.global_position - hero.global_position
	var way := Vector2(away.x, away.y / .7)
	if way.length() > 1.0 and hero.attack_timer <= 0.0:
		hero.facing = way.normalized()
	for ink in get_nodes_in_group("ink_signs"):
		var gap: Vector2 = ink.global_position - hero.global_position
		if not ink.returned and not ink.dead and Vector2(gap.x, gap.y / .7).length() < 26.0 and hero.parry_cooldown_remaining <= 0.0:
			hero.facing = Vector2(gap.x, gap.y / .7).normalized()
			if scene == "aparo" and ink.shape >= 1:
				hero.try_parry()
