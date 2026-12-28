extends SceneTree

const Hud = preload("res://scripts/ui/game_hud_v6.gd")
const Notebook = preload("res://scripts/ui/pause_notebook.gd")
const ShopPanel = preload("res://scripts/ui/shop_panel.gd")
const ShopCatalog = preload("res://scripts/economy/shop_catalog.gd")
const Skills = preload("res://scripts/progression/skill_catalog.gd")
var checks := 0
var failures: Array[String] = []

class Demo extends Node2D:
	var store := DemoSaveStore.new("user://qa/hud_v6_progress.json")
	var player: SenuPlayer
	var current_room := "hub"
	var nearest: Node2D
	var boss: Node2D
	var respawning := false
	var qa_mode := true
	var started := 0
	var restarted := 0
	var exited := 0
	var saves := 0
	func _ready() -> void:
		player = SenuPlayer.new()
		add_child(player)
		player.set_physics_process(false)
		player.weapon_unlocked[1] = true
		store.data["weapons"].append(DemoSaveStore.WEAPONS[1])
	func objective() -> String: return "Encontre os três selos."
	func seals_found() -> int: return 2
	func start_journey() -> void: started += 1
	func begin_new_journey() -> void: restarted += 1
	func save_and_quit() -> void: exited += 1
	func _save() -> bool:
		saves += 1
		return true
	func buy_skill(id: String) -> bool:
		if id in store.data["skills"]: return false
		store.data["skills"].append(id)
		return true

func _initialize() -> void: call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func find_button(hud: Control, caption: String) -> Button:
	for child in hud.find_children("*", "Button", true, false):
		if child.text == caption or child.tooltip_text == caption: return child
	return null

func labels_fit(hud: Control) -> bool:
	for child in hud.get_children():
		if child is Label:
			var label: Label = child
			for line in label.text.split("\n"):
				if label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1:
					return false
	return true

func _run() -> void:
	root.content_scale_size = Vector2i(960, 540)
	root.size = Vector2i(960, 540)
	var demo := Demo.new()
	root.add_child(demo)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hud := Hud.new()
	hud.game = demo
	layer.add_child(hud)
	await process_frame
	hud.show_overlay("intro")
	check(paused and find_button(hud, "Nova jornada") != null, "Main menu pauses the world and exposes a native new-journey button")
	check(find_button(hud, "Retomar jornada") == null, "Without saved progress there is nothing to continue")
	find_button(hud, "Nova jornada").pressed.emit()
	check(demo.started == 1, "First journey invokes the actual start callback")
	demo.store.loaded_existing = true
	hud.show_overlay("intro")
	find_button(hud, "Nova jornada").pressed.emit()
	check(hud.overlay == "new_journey", "Existing progress requires the in-game new-journey confirmation")
	find_button(hud, "Começar de novo").pressed.emit()
	check(demo.restarted == 1, "New-journey confirmation invokes its callback")
	hud.show_overlay("pause")
	check(hud.get_node_or_null("PauseNotebook") != null, "Pause opens the character page of the notebook")
	find_button(hud, "Ajustes").pressed.emit()
	hud.find_child("NotebookControls", true, false).pressed.emit()
	check(hud.overlay == "controls" and paused, "Controls opens while gameplay remains paused")
	hud._back()
	check(hud.overlay == "settings", "Controls returns to its settings page")
	hud.show_overlay("pause")
	find_button(hud, "Esc · Continuar jornada").pressed.emit()
	check(hud.overlay == "" and not paused, "Continue unpauses gameplay")
	hud.show_overlay("pause")
	find_button(hud, "Inventário").pressed.emit()
	check(hud.overlay == "inventory", "Inventory is reachable through its real native button")
	hud.find_child("InventorySlot_" + DemoSaveStore.WEAPONS[1], true, false).pressed.emit()
	find_button(hud, "Equipar").pressed.emit()
	check(demo.player.weapon_index == 1 and demo.store.data["equipped"] == DemoSaveStore.WEAPONS[1], "Inventory equips the discovered alternate and updates save data")
	check(demo.saves == 1, "Equipping updates the session without requiring a disk save")
	check(labels_fit(hud), "Inventory descriptions fit their own cards without crossing adjacent content")
	hud.show_overlay("tree")
	var tree: Control = hud.find_child("EmanationsScreen", true, false)
	var fits := tree != null
	for id in Skills.ORDER:
		if tree == null: break
		tree.select_skill(id)
		fits = fits and tree.detail_fits() and tree.stats_fit()
	check(fits, "Skill descriptions and attribute rows remain inside their panels")
	for room in PortLayout.ROOMS: demo.store.data["visited"].append(room["id"])
	hud.show_overlay("map")
	var scroll: ScrollContainer = hud.find_child("NotebookRooms", true, false)
	check(scroll != null and scroll.get_child(0).get_child_count() == PortLayout.ROOMS.size(), "The notebook map lists every revealed room")
	hud.show_overlay("settings")
	var before: bool = hud._limit_fps
	var limit_button: Button
	var old_hints := false
	for button in hud.find_children("*", "Button", true, false):
		if button.name == "NotebookFrameLimit": limit_button = button
		if button.text.begins_with("Lembrete"): old_hints = true
	limit_button.pressed.emit()
	check(hud._limit_fps != before and FileAccess.file_exists("user://qa/ui_preferences.cfg"), "Frame preference still works and writes only the QA preference file")
	check(not old_hints and hud.HUD_STYLE_VERSION == 8, "Minimal HUD permanently removes the persistent movement command strip")
	hud.show_dialog("Prova", "Uma inscrição permanece legível.")
	check(hud.overlay == "dialog" and paused, "World dialogue API remains compatible")
	var dialog_scroll := false
	for child in hud.get_children():
		if child is ScrollContainer: dialog_scroll = true
	check(dialog_scroll, "World inscriptions can scroll without covering the back button")
	find_button(hud, "Voltar · Esc").pressed.emit()
	check(hud.overlay == "" and not paused, "Closing a world dialogue resumes gameplay")
	# Ícones v1 no HUD, na loja e nas fitas do caderno (15/12/2026).
	for icon in Hud.HUD_ICONS:
		check(hud._hud_icons.get(icon) is Texture2D, "HUD loads the v1 pixel icon " + icon)
	for category in ["espada", "leve", "pesada"]:
		var weapon_icon: Texture2D = hud._weapon_icons.get(category)
		check(weapon_icon != null and weapon_icon.resource_path.begins_with(Hud.ICONS_V1) and weapon_icon.get_width() == 48, "Weapon slot uses the centred 48 px v1 icon for " + category)
	check(Hud.pixel_scale(4.0 / 3.0, Vector2(64, 64), 48) == 1.0 and Hud.pixel_scale(8.0 / 3.0, Vector2(64, 64), 48) == 2.0 and Hud.pixel_scale(1.0, Vector2(62, 62), 46) == 1.0, "HUD icons scale by whole pixels only")
	for shop in ShopCatalog.SHOPS.values():
		for id in shop:
			var item_icon: Texture2D = ShopPanel.item_icon(id)
			check(item_icon != null and item_icon.resource_path.begins_with(Hud.ICONS_V1), "Shop row shows the v1 icon for " + id)
	hud.show_overlay("pause")
	# Desde o caderno v2 (16/12/2026) a fita é um botão vazio; o ícone é desenhado pelo caderno.
	var book: Control = hud.get_node("PauseNotebook")
	for tab in Notebook.TABS:
		var tab_button: Button = hud.find_child("NotebookTab_" + str(tab[0]), true, false)
		var tab_icon: Texture2D = book._tab_icons.get(tab[0])
		check(tab_button != null and tab_button.tooltip_text == tab[1] and tab_icon != null and tab_icon.resource_path == Notebook.TAB_ICON_PATH % Notebook.TAB_ICONS[tab[0]], "Notebook ribbon uses its pixel icon: " + str(tab[0]))
	var ribbon_icon: Texture2D = load(Notebook.TAB_ICON_PATH % "senu")
	check(Notebook.tab_icon_width(ribbon_icon, 4.0 / 3.0) == 24 and Notebook.tab_icon_width(ribbon_icon, 8.0 / 3.0) == 48, "Ribbon icons keep whole-pixel widths")
	hud._back()
	print("HUD V6 CHECKS: ", checks, " passed=", checks - failures.size(), " failures=", failures)
	demo.queue_free()
	layer.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
