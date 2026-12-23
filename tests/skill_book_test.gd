extends SceneTree
## Regras de aprender da tela própria da Árvore das Emanações (scripts/ui/emanations_screen.gd):
## segurar 1,5 s, compra única, cancelar não cobra, bloqueio fora da torre. (Antes testava a página
## do caderno, skill_book_page.gd, retirada em 15/12/2026.)
const Screen = preload("res://scripts/ui/emanations_screen.gd")
const Catalog = preload("res://scripts/progression/skill_catalog.gd")
var checks := 0
var failures: Array[String] = []

class HudState extends Control:
	var _selected_skill := "vontade"
	var _tree_return := "tower"
	var closed := 0
	func show_overlay(_mode: String) -> void: closed += 1
	func _back() -> void: closed += 1

class GameData extends Node2D:
	var store := DemoSaveStore.new("user://qa/skill_book_no_file.json")
	var player: SenuPlayer
	var buy_calls := 0
	var at_tower := true
	func _ready() -> void:
		player = SenuPlayer.new()
		add_child(player)
		player.set_physics_process(false)
	func can_learn_skills() -> bool: return at_tower
	func buy_skill(id: String) -> bool:
		if not at_tower or not store.purchase(id): return false
		buy_calls += 1
		return true

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var game := GameData.new()
	root.add_child(game)
	var hud := HudState.new()
	root.add_child(hud)
	game.store.data["fragments"] = 20
	var page := Screen.new()
	hud.add_child(page)
	page.configure(hud, game)
	await process_frame
	_check(page.nodes.size() == Catalog.ORDER.size(), "All real skill nodes are available for selection")
	page.nodes["intelecto"].pressed.emit()
	_check(page.selected_id == "intelecto" and hud._selected_skill == "intelecto", "A node click selects it and remembers the selection")
	_check(game.store.data["skills"].is_empty() and game.buy_calls == 0, "Selecting a node never learns it")
	page.select_skill("vontade")
	page.hold_button.pressed.emit()
	_check(game.buy_calls == 0, "A normal button pressed signal cannot bypass the hold")
	page.begin_hold()
	page.advance_hold(.75)
	_check(page.holding and is_equal_approx(page.hold_progress, .5) and game.buy_calls == 0, "Half a hold only fills half of the confirmation")
	page.cancel_hold()
	page.advance_hold(3)
	_check(page.hold_progress == 0 and game.store.data["fragments"] == 20, "Releasing cancels all progress and spends nothing")
	page.begin_hold()
	page.advance_hold(1.49)
	_check(game.buy_calls == 0, "A hold shorter than 1.5 seconds cannot complete")
	page.advance_hold(.02)
	_check(game.buy_calls == 1 and "vontade" in game.store.data["skills"] and game.store.data["fragments"] == 19, "A continuous complete hold learns and charges the actual catalog cost once")
	page.advance_hold(5)
	page.begin_hold()
	page.advance_hold(5)
	_check(game.buy_calls == 1 and not page.holding and page.hold_button.text == "Aprendida", "An already learned node cannot buy again or repeat while held")
	page.select_skill("lamina_ascendente")
	page.begin_hold()
	page.advance_hold(3)
	_check(not page.holding and game.buy_calls == 1 and page.hold_button.disabled, "Missing prerequisites block the hold and preserve the balance")
	page.select_skill("materia")
	page.begin_hold()
	page.advance_hold(.5)
	page.select_skill("intelecto")
	_check(not page.holding and page.hold_progress == 0 and game.buy_calls == 1, "Changing a node cancels the unfinished confirmation")
	page.select_skill("materia")
	page.begin_hold()
	page.advance_hold(.5)
	game.store.data["fragments"] = 0
	page.advance_hold(2)
	_check(game.buy_calls == 1 and not "materia" in game.store.data["skills"], "The balance is checked again during the hold, before committing")
	game.store.data["fragments"] = 19
	page.select_skill("intelecto")
	page.select_skill("materia")
	page.begin_hold()
	page.advance_hold(.5)
	game.at_tower = false
	page.advance_hold(2)
	_check(game.buy_calls == 1 and not "materia" in game.store.data["skills"], "Leaving the tower during the hold cancels without learning")
	_check(not page.hold_button.visible and page.blocker() == Screen.LEARN_AT_TOWER, "Outside a tower there is no learn button, only the notice")
	page.begin_hold()
	page.advance_hold(3)
	_check(not page.holding and game.buy_calls == 1, "Outside a tower a hold never starts")
	game.at_tower = true
	page.select_skill("intelecto")
	page.select_skill("materia")
	page.begin_hold()
	page.advance_hold(.7)
	hud.remove_child(page)
	page.advance_hold(3)
	_check(not page.holding and game.buy_calls == 1, "Leaving the screen cancels without learning off screen")
	page.free()
	# Fase 5: medalhões só nas sefirot; caminhos são losangos e folhas, contas.
	for id in Catalog.ORDER.filter(func(n): return Catalog.NODES[n]["kind"] == "sefira"):
		for state in ["aprendida", "disponivel", "bloqueada"]:
			var medal := Screen.medal_texture(str(Catalog.NODES[id]["branch_id"]), state)
			_check(medal != null and medal.get_width() == 40 and medal.get_height() == 40, "%s has a 40 px %s medallion" % [id, state])
	_check(Screen.node_state(true, false) == "aprendida" and Screen.node_state(false, true) == "disponivel" and Screen.node_state(false, false) == "bloqueada", "Node state names match the medallion files")
	hud.free()
	game.free()
	await process_frame
	print("SKILL BOOK checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)
