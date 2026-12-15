extends SceneTree
## Same real reward/weapon, starter Senu, and an isolated QA journey.
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var game=load("res://scenes/boot/main.tscn").instantiate();root.add_child(game);current_scene=game
	await process_frame
	preload("res://tests/gatekeeper_test_tools.gd").defeat(game)
	game.hud.show_overlay("");game.hud.message_time=0
	game.player.reset_at(PortLayout.iso(Vector2(-5,23)));game.player.equip_weapon(2)
	game.player.get_node("IsometricCamera").reset_smoothing()
	game.store.data["checkpoint"]="s1"
	for i in range(3):
		game._spawn_enemy("qa_spear_%d"%i,Vector2(-8+i,21),false,"keeper" if i==0 else "guard")
	DisplayServer.window_set_title("O Nono Véu — Chave-Lança · teste com progresso separado")
