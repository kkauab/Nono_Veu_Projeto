extends SceneTree
## Captura do Senu no Porto para o GIF antes × depois (Senu 3D+2D na campanha). Slot de QA, nunca o progresso real.
##   godot --path . -s res://tests/senu_3d2d_preview.gd -- --qa                 -> qa/senu_campanha/depois
##   godot --path . -s res://tests/senu_3d2d_preview.gd -- --qa --senu-antigo   -> qa/senu_campanha/antes
## Roteiro fixo (30 qps): anda, combo da Khopesh, pesado, esquiva, aparo, adagas (combo + Passo de Sombra),
## Chave-Lança (leve + pesado), pegar e meditar.
const Main = preload("res://scenes/boot/main.tscn")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")

const SCRIPT := {
	0: "walk_right", 26: "stop", 32: "attack", 44: "attack", 56: "attack", 76: "heavy", 108: "dodge_left", 124: "parry",
	146: "w1", 150: "attack", 160: "attack", 180: "power", 206: "w2", 210: "attack", 240: "heavy", 280: "pick", 302: "meditate",
}
const FRAMES := 340


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var out := "res://qa/senu_campanha/" + ("depois" if Arte3D2D.on("senu") else "antes")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(out)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(out).path_join(file))
	Engine.max_fps = 30
	Engine.physics_ticks_per_second = 30
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var anchor: VeilEnemy
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		if enemy.enemy_id == "marinheiro_01":
			anchor = enemy
	if anchor == null:
		push_error("captura esperava marinheiro_01")
		quit(1)
		return
	anchor.visible = false
	var player = world.player
	for i in player.weapon_unlocked.size():
		player.weapon_unlocked[i] = true
	var camera: Camera2D = player.get_node("IsometricCamera")
	player.position = anchor.position + Vector2(-30, 0)
	player.facing = Vector2.RIGHT
	player.health = 100000
	camera.reset_smoothing()
	camera.force_update_scroll()
	var dummies: Array[VeilEnemy] = []
	for spot in [Vector2(40, 0), Vector2(44, 22)]:
		var e := VeilEnemy.new()
		e.archetype = "guard"
		e.enemy_id = "senu_alvo_%d" % dummies.size()
		e.position = anchor.position + spot
		e.target = player
		anchor.get_parent().add_child(e)
		e.set_physics_process(false)
		dummies.append(e)
	await process_frame
	for frame in range(FRAMES):
		player.health = 100000
		for e in dummies:
			e.health = e.max_health
		if SCRIPT.has(frame):
			_act(player, SCRIPT[frame])
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/f_%03d.png" % frame)
	Input.action_release("move_right")
	print("SENU_PREVIEW %s quadros=%d" % [out, FRAMES])
	world.queue_free()
	await process_frame
	quit()


func _act(player, action: String) -> void:
	player.attack_timer = minf(player.attack_timer, 0.0) if action in ["w1", "w2"] else player.attack_timer
	match action:
		"walk_right":
			Input.action_press("move_right")
		"stop":
			Input.action_release("move_right")
		"attack":
			player.facing = Vector2.RIGHT
			player.try_attack()
		"heavy":
			player.facing = Vector2.RIGHT
			player.try_attack(true)
		"dodge_left":
			player.facing = Vector2.LEFT
			player.dodge_cooldown_remaining = 0.0
			player.try_dodge()
		"parry":
			player.facing = Vector2.RIGHT
			player.try_parry()
		"power":
			player.facing = Vector2.RIGHT
			player.try_power()
		"w1":
			player.equip_weapon(1)
		"w2":
			player.equip_weapon(2)
		"pick":
			player.play_gesture("pegar", .62)
		"meditate":
			player.play_gesture("meditar", 1.6)
