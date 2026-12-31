extends SceneTree
## Atalho para jogar só o chefe: Senu junto da torre da Capela do Lamento, com os três enigmas
## resolvidos, a Tumba aberta e o que ela junta até ali (nível 8, Khopesh II +2, 3 bálsamos com a
## mirra). As Irmãs nunca vistas, para a entrada vir inteira. Progresso separado (user://qa).
const SaveStore = preload("res://scripts/save/save_store.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const SAVE := "user://qa/irmas_jogavel.json"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://qa"))
	var record := SaveStore.fresh_data()
	for flag in ["opening_seen", "seal_bells", "seal_water", "seal_stars", "boss", "complete", Sheut.FIRST_FLAG]:
		record["flags"][flag] = true
	record["weapons"] = SaveStore.WEAPONS.duplicate()
	record["souls"] = ["ren", Sheut.ID]
	record["collected"] = [Plan.ID_E2, Plan.ID_SHORTCUT, Plan.ID_SHEUT, Plan.ID_SHADOW_GRATE, Plan.ID_DROWNED, Plan.ID_OFFERING, Plan.ID_VOICES]
	record["checkpoint"] = "lament_rest"
	record["xp"] = 787
	record["weapon_stage"] = {SaveStore.WEAPONS[0]: 1}
	record["forge"] = {SaveStore.WEAPONS[0]: 2}
	record["purchases"] = {"jarro_balsamo": 3, "mirra": 1}
	# Sobra dos 402 óbolos depois dos jarros, da mirra e das duas têmperas.
	record["coins"] = 67
	preload("res://scripts/economy/shop_catalog.gd").refill(record)
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	var game = load("res://scenes/boot/main.tscn").instantiate()
	game.qa_save_path = SAVE
	root.add_child(game)
	current_scene = game
	await process_frame
	game.hud.show_overlay("")
	paused = false
	game.player.reset_at(Layout.iso(Plan.marker("lament_rest_spawn")))
	game.current_room = "a02"
	game.player.get_node("IsometricCamera").reset_smoothing()
	DisplayServer.window_set_title("O Nono Véu — Irmãs do Eco · teste com progresso separado")
	print("IRMAS_JOGAVEL carregado=%s armas=%d chao=%s" % [game.store.loaded_existing, game.player.weapons.size(), Plan.room_at(Layout.unproject(game.player.position))])
