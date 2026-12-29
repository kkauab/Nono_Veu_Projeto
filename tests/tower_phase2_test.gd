extends SceneTree
## Fase 2 da torre: Forja, Banho de Maria, árvore só na torre, menu da torre, ficha de Senu e
## sombra de Senu com a gravação restrita a fragments/coins/shade. Só usa slots em user://qa/.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const Shade = preload("res://scripts/world/death_shade.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
var checks := 0
var failures: Array[String] = []

class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass
	func _restart_for_new_journey() -> void: pass
	func _play_opening() -> void: pass

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		push_error("Use -- --qa; this test never reads the real progress file")
		quit(1)
		return
	_pure_rules()
	_save_fields()
	await _world_flow()
	await _duplication()
	print("TOWER PHASE2 checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- regras puras

func _pure_rules() -> void:
	var data := SaveStore.fresh_data()
	var khopesh: String = WeaponCatalog.IDS[0]
	var base: int = Tower.weapon(khopesh).damage
	data["coins"] = 1000
	_check(Tower.forge_cost(data, khopesh) == 60 and Tower.forge_bonus(data, khopesh) == 0, "Forja começa em +0 custando 60")
	var spent := 0
	for level in range(1, 5):
		spent += Tower.forge_cost(data, khopesh)
		_check(Tower.forge(data, khopesh) and Tower.forge_level(data, khopesh) == level, "Forja sobe para +%d" % level)
		_check(Tower.forge_bonus(data, khopesh) == roundi(base * .1 * level), "+%d soma %d de dano (10%% do base por nível)" % [level, roundi(base * .1 * level)])
	_check(spent == 680 and Economy.coins(data) == 320, "Custos 60/120/200/300 debitados (680)")
	_check(not Tower.forge(data, khopesh) and Economy.coins(data) == 320 and Tower.forge_cost(data, khopesh) == -1, "+4 é o máximo e recusar não debita")
	_check(not Tower.forge(data, WeaponCatalog.IDS[1]) and Tower.forge_blocker(data, WeaponCatalog.IDS[1]) == "Arma ainda não encontrada", "Arma não encontrada não é temperada")
	data["coins"] = 59
	data["forge"] = {}
	_check(not Tower.forge(data, khopesh) and Economy.coins(data) == 59 and Tower.forge_blocker(data, khopesh) == "Faltam 1 óbolos", "Sem óbolos, a forja recusa sem debitar")
	# Banho de Maria.
	data = SaveStore.fresh_data()
	data["skills"] = ["vontade", "materia", "ritmo_lamina"]
	data["fragments"] = 2
	data["coins"] = 1000
	_check(Tower.spent_nous(data) == 4 and Tower.bath_cost(data) == 50, "Banho devolve 4 Nous e custa 50")
	_check(Tower.bath(data) == 4 and data["skills"].is_empty() and data["fragments"] == 6 and data["coins"] == 950 and data["respecs"] == 1, "Banho devolve os Nous, limpa a árvore e cobra")
	_check(Tower.bath(data) == -1 and data["coins"] == 950, "Sem emanações, o banho recusa sem cobrar")
	var costs := []
	for respecs in range(8):
		data["respecs"] = respecs
		costs.append(Tower.bath_cost(data))
	_check(costs == [50, 100, 150, 200, 250, 300, 300, 300], "Custo cresce 50 por banho até 300: %s" % [costs])
	var tie := SaveStore.fresh_data()
	tie["skills"] = ["vontade", "materia"]
	var path_row: Array = Sheet.build(tie)["rows"][0]
	_check(path_row[0] == "Caminho" and path_row[1] == "Vontade · Matéria" and path_row[2] == "Nous por ramo: Vontade 1 · Matéria 1", "Ficha: empate mostra os dois caminhos")
	_check(Sheet.build(SaveStore.fresh_data())["rows"].size() == 1, "Ficha: sem emanações, não há linha de caminho")
	_check(Tower.tower_name("s1") == "Torre do Cais" and Tower.tower_name("isle_rest") == "Torre do Bennu", "Cada torre tem nome")

func _save_fields() -> void:
	var dir := "user://qa/phase2_fields_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var store := SaveStore.new(dir + "/progress.json")
	_check(store.data["forge"] == {} and store.data["respecs"] == 0 and store.data["shade"] == null, "Jornada nova traz forge/respecs/shade vazios")
	var good := SaveStore.fresh_data()
	good["forge"] = {WeaponCatalog.IDS[0]: 2}
	good["respecs"] = 3
	good["shade"] = {"x": 10.5, "y": -4.0, "room": "hub", "fragments": 3, "coins": 40}
	_check(store._valid(JSON.parse_string(JSON.stringify(good))), "Campos novos válidos passam")
	for bad in [{"forge": {WeaponCatalog.IDS[0]: 5}}, {"forge": {"espada_falsa": 1}}, {"respecs": -1}, {"respecs": 1.5},
			{"shade": {"x": 1, "y": 2, "fragments": -1, "coins": 0}}, {"shade": {"x": 1, "fragments": 1, "coins": 0}}, {"shade": "sombra"}]:
		var record := SaveStore.fresh_data()
		record.merge(bad, true)
		_check(not store._valid(JSON.parse_string(JSON.stringify(record))), "Campo inválido é recusado: %s" % JSON.stringify(bad))
	var old := SaveStore.fresh_data()
	for key in ["forge", "respecs", "shade"]: old.erase(key)
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	_check(store.load_progress() and store.data["forge"] == {} and store.data["respecs"] == 0 and store.data["shade"] == null, "Save antigo carrega com os padrões")

# ---------------------------------------------------------------- mundo

func _new_world(path: String = "") -> Node:
	var world := ProbeWorld.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	if path != "": world.qa_save_path = path
	root.add_child(world)
	await process_frame
	_silence(world)
	world.hud.show_overlay("")
	return world

func _world_flow() -> void:
	var world: Node = await _new_world()
	var path := "user://qa/phase2_%d_%d/progress.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	world.store.path = path
	world.store.data["fragments"] = 6
	world.store.data["coins"] = 500
	# Fora da torre: só olhar.
	_check(not world.can_learn_skills() and not world.buy_skill("vontade") and world.store.data["fragments"] == 6, "Fora da torre a árvore não ensina")
	_check(not world.tower_forge(WeaponCatalog.IDS[0]) and world.tower_bath() == -1 and world.store.data["coins"] == 500, "Fora da torre forja e banho recusam")
	world.hud.show_overlay("tree")
	await process_frame
	var screen := _find(world.hud, "EmanationsScreen")
	var hold := _find(world.hud, "HoldToLearn") as Button
	_check(screen != null and hold != null and not hold.visible and screen.blocker() == "Aprenda meditando numa torre", "Tela da árvore fora da torre: sem botão de aprender, com o aviso Aprenda meditando numa torre")
	world.hud.show_overlay("")
	# Meditar: grava, abre o menu e a mão vai ao totem.
	var shrine := _item(world, "s1")
	world.player.position = shrine.position + Vector2(0, 30)
	_check(world.activate(shrine), "Meditar na torre funciona")
	await process_frame
	_check(FileAccess.file_exists(path) and world.hud.overlay == "tower" and world.tower_item == shrine, "A torre grava e abre o menu")
	var panel := _find(world.hud, "TowerPanel")
	_check(panel != null and panel.rows().map(func(r): return r[0]) == ["arvore", "forja", "banho", "inscricao", "viajar", "esperar", "levantar"], "Menu traz Árvore, Forja, Banho de Maria, Inscrição (fase 4), Viajar, Esperar (dia e noite) e Levantar")
	_check(panel != null and panel.title() == "Torre do Cais", "Menu mostra o nome da torre")
	_check(_find(panel, "Opcao_levantar") is Button, "Opções também respondem ao clique")
	_check(shrine.touching and world.player.process_mode == Node.PROCESS_MODE_ALWAYS and not world.player.controls_enabled, "Senu fica com a mão no totem, animado com o mundo pausado")
	var offset: Vector2 = world.player.global_position - shrine.global_position
	var facing: Vector2 = world.player.facing
	_check(offset.x > 0.0 and offset.y > 0.0 and facing.x < 0.0 and facing.y < 0.0 and offset.normalized().dot(Vector2(-facing.x, -facing.y * SenuPlayer.ISO_Y).normalized()) > .99, "Senu para a sudeste da pedra, de frente para ela, com o braço do toque à vista")
	var spots: Array = shrine.stand_points(shrine.global_position + Vector2(-40, -10))
	_check(spots.size() == 8 and spots[0]["facing"].x < 0.0 and spots[1]["facing"].x < 0.0, "Os lugares preferidos mostram o braço; os outros seis ficam de reserva")
	var anchored := FileAccess.get_file_as_string(path)
	panel.move(1)
	_check(panel.selected == 1 and panel.description().begins_with("Têmpera"), "W/S move a seleção e a descrição acompanha")
	panel.selected = 0
	panel.choose()
	await process_frame
	_check(world.hud.overlay == "tree" and _find(world.hud, "EmanationsScreen") != null, "Árvore abre a tela própria das Emanações")
	hold = _find(world.hud, "HoldToLearn") as Button
	_check(hold != null and hold.visible and hold.text == "Segure E para aprender · 1,5 s", "Na torre a árvore ensina")
	_check(world.buy_skill("vontade") and world.buy_skill("materia"), "Aprender meditando na torre")
	world.hud._back()
	await process_frame
	panel = _find(world.hud, "TowerPanel")
	_check(world.hud.overlay == "tower" and panel != null, "Voltar da árvore retorna ao menu da torre")
	panel.selected = 1
	panel.choose()
	_check(panel.mode == "forja" and panel.rows()[0][0] == "arma:" + WeaponCatalog.IDS[0], "Forja abre a confirmação no painel")
	var before_damage: int = world.player.damage_bonus
	panel.selected = 0
	panel.choose()
	_check(Tower.forge_level(world.store.data, WeaponCatalog.IDS[0]) == 1 and world.store.data["coins"] == 440 and world.player.damage_bonus == before_damage + Tower.forge_bonus(world.store.data, WeaponCatalog.IDS[0]), "Confirmar tempera a arma na mão e soma o dano")
	panel.back()
	panel.selected = 2
	panel.choose()
	_check(panel.mode == "banho" and panel.rows()[0][0] == "banhar", "Banho de Maria abre a confirmação")
	panel.selected = 0
	panel.choose()
	_check(world.store.data["skills"].is_empty() and world.store.data["fragments"] == 6 and world.store.data["respecs"] == 1 and world.store.data["coins"] == 390, "Banho devolve os Nous no menu")
	_check(world.buy_skill("vontade"), "Reaprender depois do banho")
	# Ficha de Senu: os valores batem com o jogador e o save.
	await _sheet_checks(world)
	panel = _find(world.hud, "TowerPanel")
	_check(FileAccess.get_file_as_string(path) == anchored, "Mudanças no menu esperam o Levantar")
	panel.back()
	await process_frame
	_check(world.hud.overlay == "" and world.tower_item == null and world.player.controls_enabled and not shrine.touching, "Esc levanta Senu e fecha o menu")
	var stored := SaveStore.new(path)
	_check(stored.load_progress() and "vontade" in stored.data["skills"] and stored.data["respecs"] == 1 and Tower.forge_level(stored.data, WeaponCatalog.IDS[0]) == 1, "Levantar grava de novo o que mudou")
	_check(not world.has_unsaved_progress(), "Depois de levantar, nada fica sem ancorar")
	_check(not world.activate(shrine), "A mesma tecla não reabre o menu no quadro em que ele fechou")
	world._tower_closed_until = 0
	_check(world.activate(shrine) and world.hud.overlay == "tower", "Meditar de novo reabre o menu")
	var unchanged := FileAccess.get_file_as_string(path)
	world.hud.show_overlay("")
	_check(FileAccess.get_file_as_string(path) == unchanged, "Levantar sem mudanças não grava de novo")
	await _shade_checks(world, path)
	world.queue_free()
	await process_frame

func _sheet_checks(world: Node) -> void:
	var sections: Array = Sheet.sections(world.player, world.store.data)
	_check(sections.map(func(s): return s["id"]) == ["corpo", "arma", "build"], "Ficha em três blocos: corpo, arma, build")
	var body := _rows(sections[0])
	var level := Economy.level(world.store.data)
	_check(body["Nível"][1] == str(level), "Ficha: nível do save")
	_check(body["Vida máxima"][1] == str(world.player.max_health) and body["Vida máxima"][2].begins_with("base 100"), "Ficha: vida máxima com a origem")
	_check(not body.has("Proteção"), "Ficha: proteção só aparece com a Pele de alabastro")
	_check(body["Esquiva"][1] == "%s s" % Sheet._num(world.player.dodge_cooldown), "Ficha: recarga da esquiva do jogador")
	_check(not body.has("Bálsamos") or body["Bálsamos"][1] == "%d / %d" % [Shop.charges(world.store.data, "balsamo"), Shop.capacity(world.store.data, "balsamo")], "Ficha: bálsamos da loja")
	var arm := _rows(sections[1])
	var weapon = world.player.equipped_weapon()
	_check(arm["Arma"][1] == weapon.display_name + " +1", "Ficha: arma com a forja (+1)")
	_check(arm["Dano por golpe"][1] == str(weapon.damage + world.player.damage_bonus), "Ficha: dano por golpe do jogador")
	_check(arm["Bônus de dano"][2].contains("forja +%d" % Tower.forge_bonus(world.store.data, weapon.id)) and arm["Bônus de dano"][2].contains("árvore +4"), "Ficha: bônus somados de forja e árvore")
	var build := _rows(sections[2])
	_check(build["Caminho"][1] == "Vontade" and build["Nous"][1] == "1 gastos" and build["Nous"][2] == "%d livres" % world.store.data["fragments"], "Ficha: caminho dominante e Nous")
	for section in sections:
		for row in section["rows"]:
			_check(str(row[1]) != "" and str(row[1]) != "—", "Ficha sem linha vazia: " + str(row[0]))
	world.hud.show_overlay("pause")
	await process_frame
	await process_frame
	# Caderno v2: a ficha é desenhada; "sheet_drawn" guarda cada valor na linha que o desenhou.
	var page := _find(world.hud, "PauseNotebook")
	var drawn: Dictionary = page.get_meta("sheet_drawn", {}) if page != null else {}
	var drawn_body: Dictionary = drawn.get("corpo", {})
	var drawn_weapon: Dictionary = drawn.get("arma", {})
	var drawn_build: Dictionary = drawn.get("build", {})
	_check(page != null and page.page == "pause" and drawn_body.get("Vida máxima", "") == str(world.player.max_health), "Página Senu do caderno mostra a ficha")
	_check(drawn_body.get("Esquiva", "") == body["Esquiva"][1], "Página Senu mostra a esquiva")
	_check(drawn_weapon.get("Arma", "") == weapon.display_name + " +1" and drawn_weapon.get("Dano por golpe", "") == str(weapon.damage + world.player.damage_bonus), "Página Senu mostra a arma na mão e o dano")
	_check(drawn_build.get("Vontade", "") == "1 Nous" and drawn_build.get("Nous", "") == "1 gastos · %d livres" % world.store.data["fragments"], "Página Senu mostra o caminho e os Nous")
	world.hud.show_overlay("tower")

func _shade_checks(world: Node, path: String) -> void:
	var player: SenuPlayer = world.player
	var disk_before: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var spot: Vector2 = player.global_position + Vector2(40, 0)
	player.global_position = spot
	Shade.track(world)
	world.collect_loot("coin", 9)
	world.store.collect("unanchored_test_nous", 1)
	var session_nous := int(world.store.data["fragments"])
	var session_coins := int(world.store.data["coins"])
	await _kill(world)
	var shade: Variant = world.store.data["shade"]
	_check(shade is Dictionary and int(shade["fragments"]) == session_nous and int(shade["coins"]) == session_coins and world.store.data["fragments"] == 0 and world.store.data["coins"] == 0, "Na sessão, Nous e óbolos ficam na sombra")
	_check(shade is Dictionary and Vector2(shade["x"], shade["y"]).distance_to(spot) < 1.0, "A sombra fica no último chão firme")
	var node: Node2D = Shade.node(world)
	_check(node != null and node.is_in_group("death_shade"), "A sombra aparece no chão")
	var expected: Dictionary = disk_before.duplicate(true)
	Shade.apply_death(expected, {"x": shade["x"], "y": shade["y"], "room": shade["room"]})
	var disk_after := FileAccess.get_file_as_string(path)
	_check(disk_after == JSON.stringify(expected, "\t"), "No disco só fragments, coins e shade mudam (bytes conferidos)")
	var parsed: Dictionary = JSON.parse_string(disk_after)
	_check(int(parsed["shade"]["fragments"]) == int(disk_before["fragments"]) and int(parsed["shade"]["coins"]) == int(disk_before["coins"]), "A sombra gravada usa os valores gravados, não os da sessão")
	for key in parsed:
		if key not in ["fragments", "coins", "shade"] and parsed[key] != disk_before[key]: _check(false, "Campo fora da sombra mudou: " + key)
	var kept: Variant = world._last_anchored_data["shade"]
	_check(kept is Dictionary and int(kept["fragments"]) == int(parsed["shade"]["fragments"]) and int(world._last_anchored_data["coins"]) == 0, "O estado ancorado acompanha a gravação da sombra")
	# Coleta.
	player.global_position = node.global_position + Vector2(4, 2)
	Shade.track(world)
	_check(int(world.store.data["fragments"]) == session_nous and int(world.store.data["coins"]) == session_coins and world.store.data["shade"] == null, "Tocar na sombra devolve tudo")
	parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(int(parsed["fragments"]) == int(disk_before["fragments"]) and int(parsed["coins"]) == int(disk_before["coins"]) and parsed["shade"] == null, "A coleta grava a devolução no disco")
	# Segunda morte antes de pegar: a sombra antiga se perde.
	await _kill(world)
	var first: Dictionary = world.store.data["shade"]
	world.store.data["fragments"] = 2
	await _kill(world)
	_check(world.store.data["shade"] is Dictionary and int(world.store.data["shade"]["fragments"]) == 2 and int(world.store.data["shade"]["coins"]) == 0 and first["coins"] > 0, "Morrer de novo apaga a sombra antiga")
	parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(parsed["shade"] == null and int(parsed["fragments"]) == 0 and int(parsed["coins"]) == 0, "No disco a segunda morte também apaga a sombra antiga")
	_check(get_nodes_in_group("death_shade").filter(func(n): return n.get_parent() == world.actors and not n.is_queued_for_deletion() and not n.collected).size() == 1, "Só uma sombra no mundo")

func _kill(world: Node) -> void:
	var player: SenuPlayer = world.player
	var xp := int(world.store.data["xp"])
	player.invulnerability_timer = 0.0
	player.receive_hit(player.max_health + 999, player.global_position + Vector2.LEFT)
	await create_timer(1.7).timeout
	_check(int(world.store.data["xp"]) == xp and not world.respawning, "Morte não tira XP e Senu volta à torre")

## Pegar um Nous, morrer e recarregar: o total não duplica.
func _duplication() -> void:
	var path := "user://qa/phase2_dup_%d_%d/progress.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var world: Node = await _new_world()
	world.store.path = path
	world.store.data["fragments"] = 3
	var shrine := _item(world, "hub")
	world.player.position = shrine.position + Vector2(0, 30)
	world.activate(shrine)
	world.hud.show_overlay("")
	var pickup := _item(world, "nous_cais")
	world.player.position = pickup.position
	_check(world.activate(pickup) and world.store.data["fragments"] == 4, "Pega um Nous (sem gravar)")
	await _kill(world)
	world.queue_free()
	await process_frame
	var reloaded: Node = await _new_world(path)
	var shade: Variant = reloaded.store.data["shade"]
	_check(reloaded.store.loaded_existing and reloaded.store.data["fragments"] == 0 and shade is Dictionary and int(shade["fragments"]) == 3, "Ao recarregar, a sombra guarda só o que estava gravado")
	_check(Shade.node(reloaded) != null, "A sombra gravada volta ao chão ao recarregar")
	reloaded.player.global_position = Shade.node(reloaded).global_position
	Shade.track(reloaded)
	_check(int(reloaded.store.data["fragments"]) == 3 and reloaded.store.data["shade"] == null, "Recuperar dá 3 Nous: nada duplica")
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(int(disk["fragments"]) == 3 and disk["shade"] == null and "nous_cais" not in disk["collected"], "No disco: 3 Nous e o Nous não gravado continua no mundo")
	reloaded.queue_free()
	await process_frame

# ---------------------------------------------------------------- utilidades

func _rows(section: Dictionary) -> Dictionary:
	var out := {}
	for row in section["rows"]: out[row[0]] = row
	return out

func _item(world: Node, id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.get_parent() == world.actors and item.item_id == id: return item
	return null

func _find(node: Node, name: String) -> Node:
	if node == null: return null
	return node.find_child(name, true, false)

func _silence(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D: node.stop()
	for child in node.get_children(): _silence(child)

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)
