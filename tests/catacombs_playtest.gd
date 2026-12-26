extends SceneTree
## Atalho para jogar as Catacumbas do Eco: Senu no limiar, com o Porteiro vencido, o Ren e as três
## armas, num progresso separado (user://qa). A torre mais próxima, se cair, é a do Poço.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const SAVE := "user://qa/catacumbas_jogavel.json"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://qa"))
	var record := SaveStore.fresh_data()
	for flag in ["opening_seen", "seal_bells", "seal_water", "seal_stars", "boss", "complete"]:
		record["flags"][flag] = true
	record["weapons"] = SaveStore.WEAPONS.duplicate()
	record["souls"] = ["ren"]
	record["checkpoint"] = "well_rest"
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
	game.player.reset_at(Layout.iso(Plan.THRESHOLD["outside"]))
	game.current_room = "a02"
	game.player.get_node("IsometricCamera").reset_smoothing()
	DisplayServer.window_set_title("O Nono Véu — Catacumbas do Eco · teste com progresso separado")
	print("CATACUMBAS_JOGAVEL carregado=%s armas=%d chao=%s" % [game.store.loaded_existing, game.player.weapons.size(), Layout.room_at(game.player.position)])
