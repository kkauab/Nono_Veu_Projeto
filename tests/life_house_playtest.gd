extends SceneTree
## Atalho para jogar a Casa da Vida: Senu no pátio do Arquivo, à vista do templo, com o Ren e as três
## armas, num progresso separado (user://qa). Se cair, renasce na Torre dos Escribas.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const COURT := Vector2(8.6, -26.4)
const SAVE := "user://qa/casa_da_vida_jogavel.json"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://qa"))
	var record := SaveStore.fresh_data()
	for flag in ["opening_seen"]:
		record["flags"][flag] = true
	record["weapons"] = SaveStore.WEAPONS.duplicate()
	record["souls"] = ["ren"]
	record["checkpoint"] = "vida_rest"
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
	game.player.reset_at(Layout.iso(COURT))
	game.current_room = "archive"
	game.player.get_node("IsometricCamera").reset_smoothing()
	DisplayServer.window_set_title("O Nono Véu — Casa da Vida · teste com progresso separado")
	print("CASA_DA_VIDA_JOGAVEL carregado=%s armas=%d chao=%s" % [game.store.loaded_existing, game.player.weapons.size(), Layout.room_at(game.player.position)])
