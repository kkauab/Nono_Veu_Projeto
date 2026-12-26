extends SceneTree
## Fase 4 (Gustavo, 15/12/2026): inscrições e tipos de dano. Regras dos glifos (aprender, gravar,
## fraquezas e resistências), campos do save, página de glifos da forja de Nakht, inventário e, no
## mundo: dano por tipo de inimigo, queimadura, lentidão, vida devolvida, desequilíbrio, a estela
## de Thoth e o menu Inscrição da torre. Só usa slots em user://qa/: rode com -- --qa.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const Inventory = preload("res://scripts/economy/inventory_catalog.gd")
const InventoryPage = preload("res://scripts/ui/inventory_book_page.gd")
const KHOPESH := "e01_khopesh_discipulo"
const DAGGERS := "l01_adagas_reverso"
const SPEAR := "p01_chave_lanca_porteiro"
## enemy.gd: enum State { WAIT, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }.
const STAGGER := 5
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
	_rules()
	_icons()
	_shop_and_inventory()
	_save_fields()
	await _world_flow()
	print("WEAPON INSCRIPTIONS checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- regras

func _rules() -> void:
	_check(Inscriptions.ORDER.size() == 4 and Inscriptions.GLYPHS.size() == 4, "Quatro glifos: Sekhmet, Hapi, Thoth e Apep")
	for glyph in Inscriptions.ORDER:
		var weak := 0
		var strong := 0
		for kind in ["guard", "runner", "lancer", "keeper"]:
			if Inscriptions.AFFINITY[kind]["weak"] == glyph: weak += 1
			if Inscriptions.AFFINITY[kind]["resist"] == glyph: strong += 1
		_check(weak == 1 and strong == 1, "%s é a fraqueza de um tipo comum e a resistência de outro" % glyph)
	_check(is_equal_approx(Inscriptions.multiplier("sekhmet", "keeper"), 1.5) and is_equal_approx(Inscriptions.multiplier("sekhmet", "runner"), .65) and is_equal_approx(Inscriptions.multiplier("sekhmet", "guard"), 1.0), "Fogo: guardiões fracos, errantes resistem, guardas neutros")
	_check(is_equal_approx(Inscriptions.multiplier("thoth", "boss"), 1.5) and is_equal_approx(Inscriptions.multiplier("", "keeper"), 1.0) and is_equal_approx(Inscriptions.multiplier("hapi", "crocodilo"), 1.0), "O Porteiro é fraco à mente; sem glifo ou sem tipo conhecido, dano comum")
	_check(Inscriptions.describe("sekhmet").contains("Fracos: guardiões · resistem: errantes"), "A descrição do glifo diz quem é fraco e quem resiste")
	var data := SaveStore.fresh_data()
	data["coins"] = 200
	_check(Inscriptions.known_list(data).is_empty(), "Jornada nova não conhece glifo nenhum")
	_check(Inscriptions.inscribe_blocker(data, KHOPESH, "sekhmet").begins_with("Glifo ainda não aprendido · Nakht ensina"), "Glifo não aprendido diz onde aprender")
	_check(Shop.purchase(data, "glifo_sekhmet") and Inscriptions.known(data, "sekhmet") and Economy.coins(data) == 110, "Comprar o glifo do Nakht ensina o fogo de Sekhmet (90 óbolos)")
	data["flags"]["glyph_thoth"] = true
	data["flags"]["boss"] = true
	_check(Inscriptions.known_list(data) == ["sekhmet", "thoth", "apep"], "A estela ensina Thoth e a vitória sobre o Porteiro ensina Apep")
	_check(Inscriptions.inscribe_blocker(data, DAGGERS, "sekhmet") == "Arma ainda não encontrada", "Só se grava em arma encontrada")
	_check(Inscriptions.inscribe(data, KHOPESH, "sekhmet") and Inscriptions.inscription(data, KHOPESH) == "sekhmet" and Economy.coins(data) == 30, "Gravar custa 80 óbolos")
	_check(Inscriptions.inscribe_blocker(data, KHOPESH, "sekhmet") == "Este glifo já está gravado", "O mesmo glifo não se grava duas vezes")
	_check(Inscriptions.inscribe_blocker(data, KHOPESH, "thoth") == "Faltam 50 óbolos" and not Inscriptions.inscribe(data, KHOPESH, "thoth"), "Trocar também custa; sem óbolos, recusa")
	data["coins"] = 80
	_check(Inscriptions.inscribe(data, KHOPESH, "thoth") and Inscriptions.inscription(data, KHOPESH) == "thoth" and Inscriptions.all(data) == {KHOPESH: "thoth"}, "Trocar o glifo substitui o anterior")

func _icons() -> void:
	for glyph in Inscriptions.ORDER:
		for size in [16, 32]:
			var path := "res://assets/ui/icones_v1/" + Inscriptions.icon_file(glyph, size) + ".png"
			var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
			_check(texture != null and texture.get_width() == size, "Ícone do glifo %s em %d px" % [glyph, size])
		_check(InventoryPage.icon_texture("glifo_" + glyph) != null, "O inventário acha o ícone do glifo %s" % glyph)
	_check(ResourceLoader.exists("res://assets/ui/icones_v1/torre/torre_inscricao.png"), "Ícone da opção Inscrição da torre")

func _shop_and_inventory() -> void:
	_check(Shop.SHOPS["nakht"] == ["pedra_amolar", "tempera_khopesh", "tempera_adagas"] and Shop.SHOPS["nakht_glifos"] == ["glifo_sekhmet", "glifo_hapi"], "Forja de Nakht: têmperas na primeira página, glifos na segunda")
	_check(Shop.PAGES["nakht"][0] == "nakht_glifos" and Shop.PAGES["nakht_glifos"][0] == "nakht" and Shop.PAGE_OWNER["nakht_glifos"] == "nakht", "As páginas se ligam e a dos glifos continua sendo do Nakht")
	var data := SaveStore.fresh_data()
	data["coins"] = 200
	Shop.purchase(data, "glifo_hapi")
	data["inscriptions"] = {KHOPESH: "hapi"}
	var entries := Inventory.entries(data)
	var glyph_entry := {}
	var upgrade_listed := false
	for entry in entries:
		if entry["id"] == "glifo_hapi": glyph_entry = entry
		if entry["id"] == "glifo_hapi" and entry["kind"] == "upgrade": upgrade_listed = true
	_check(not glyph_entry.is_empty() and glyph_entry["name"] == "Glifo · Água de Hapi" and glyph_entry["kind"] == "glyph" and glyph_entry["stats"][0] == "Gravado em: Khopesh do Discípulo", "O inventário mostra o glifo aprendido e em que arma está")
	_check(not upgrade_listed, "A compra do glifo não aparece duas vezes")
	var weapon: Dictionary = Inventory._weapon(data, WeaponCatalog.KHOPESH, 0)
	_check("Inscrição: Água de Hapi" in weapon["stats"], "A arma no inventário mostra a inscrição")

# ---------------------------------------------------------------- save

func _save_fields() -> void:
	var dir := "user://qa/inscriptions_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var store := SaveStore.new(dir + "/progress.json")
	_check(store.data["inscriptions"] == {}, "Jornada nova traz inscrições vazias")
	var good := SaveStore.fresh_data()
	good["weapons"] = [KHOPESH, DAGGERS]
	good["inscriptions"] = {KHOPESH: "sekhmet", DAGGERS: "apep"}
	good["flags"]["glyph_thoth"] = true
	_write(store.path, good)
	_check(store.load_progress() and Inscriptions.inscription(store.data, DAGGERS) == "apep" and store.data["flags"]["glyph_thoth"] == true, "Inscrições e a estela lida voltam do save")
	for bad in [{"inscriptions": {KHOPESH: "ra"}}, {"inscriptions": {"espada_falsa": "hapi"}}, {"inscriptions": {KHOPESH: 1}}, {"inscriptions": []}]:
		var value := good.duplicate(true)
		for key in bad: value[key] = bad[key]
		_write(store.path, value)
		_check(not SaveStore.new(store.path).load_progress(), "Save com %s é recusado" % JSON.stringify(bad))
	var flagged := good.duplicate(true)
	flagged["flags"]["glyph_thoth"] = 1
	_write(store.path, flagged)
	_check(not SaveStore.new(store.path).load_progress(), "A flag da estela precisa ser verdadeiro ou falso")
	var old := SaveStore.fresh_data()
	old.erase("inscriptions")
	old["flags"].erase("glyph_thoth")
	_write(store.path, old)
	var legacy := SaveStore.new(store.path)
	_check(legacy.load_progress() and legacy.data["inscriptions"] == {} and legacy.data["flags"]["glyph_thoth"] == false, "Save anterior à fase 4 carrega sem inscrições e sem a estela")

func _write(path: String, value: Dictionary) -> void:
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()

# ---------------------------------------------------------------- mundo

func _new_world() -> Node:
	var world := ProbeWorld.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	_silence(world)
	world.hud.show_overlay("")
	return world

## Um inimigo comum do Porto. Os Apagados da Galeria têm corpo de guardião, mas são imunes até ouvirem o Ren.
func _enemy(archetype: String) -> Node2D:
	for candidate in get_nodes_in_group("enemies"):
		if candidate is Node2D and str(candidate.get("archetype")) == archetype and not bool(candidate.get("is_boss")) and not bool(candidate.get("dead")) and not candidate.is_in_group("erased_enemies"):
			return candidate
	return null

## Um golpe pelo caminho real do Senu (player._damage_enemy); devolve a vida perdida.
func _strike(player: SenuPlayer, enemy: Node2D, amount: int, stagger: bool = false) -> int:
	var before: int = enemy.health
	player._damage_enemy(enemy, amount, stagger, enemy.global_position + Vector2(2, 0))
	return before - enemy.health

func _world_flow() -> void:
	var world: Node = await _new_world()
	var path := "user://qa/inscriptions_world_%d_%d/progress.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	world.store.path = path
	var player: SenuPlayer = world.player
	var data: Dictionary = world.store.data
	data["weapons"] = [KHOPESH, DAGGERS]
	player.configure_weapons(data)
	player.equip_weapon(0)
	var keeper := _enemy("keeper")
	var runner := _enemy("runner")
	var lancer := _enemy("lancer")
	var guard := _enemy("guard")
	_check(keeper != null and runner != null and lancer != null and guard != null, "Há guardião, errante, lanceiro e guarda no Porto")
	if keeper == null or runner == null or lancer == null or guard == null: return
	_check(_strike(player, keeper, 20) == 20, "Sem glifo, o dano é comum")
	# Fogo de Sekhmet: guardião fraco, errante resiste, e a queimadura.
	data["inscriptions"] = {KHOPESH: "sekhmet"}
	player.configure_weapons(data)
	var notes: Array = []
	player.combat_feedback.connect(func(text: String, _color: Color): notes.append(text))
	_check(_strike(player, keeper, 20) == 30, "Fogo no guardião: 20 viram 30")
	_check(_strike(player, runner, 20) == 13, "Fogo no errante: 20 viram 13")
	_check(notes.has("Fraqueza · fogo") and notes.has("Resiste · fogo"), "Senu avisa a fraqueza e a resistência")
	_strike(player, keeper, 20)
	_check(notes.count("Fraqueza · fogo") == 1, "O aviso vem só na primeira vez")
	var status: Node = keeper.get_node_or_null("GlyphStatus")
	_check(status != null and status.burn_left == 3 and status.burn_damage == 4, "O fogo deixa o guardião queimando (3 tiques de 4)")
	var before_burn: int = keeper.health
	for tick in range(3): status._physics_process(.5)
	_check(before_burn - keeper.health == 12 and status.is_queued_for_deletion(), "A queimadura tira 12 em 1,5 s e se apaga")
	_check(player._fx.glyph_accent == Inscriptions.color("sekhmet"), "Os acertos ganham a cor do fogo")
	# Água de Hapi: lentidão que passa.
	data["inscriptions"] = {KHOPESH: "hapi"}
	player.configure_weapons(data)
	var speed: float = runner.move_speed
	_check(_strike(player, runner, 10) == 15, "Água no errante: 10 viram 15")
	var wet: Node = runner.get_node_or_null("GlyphStatus")
	_check(wet != null and wet.slowed() and is_equal_approx(runner.move_speed, speed * .6), "A água desacelera o errante para 60%")
	_strike(player, runner, 10)
	_check(is_equal_approx(runner.move_speed, speed * .6), "Um acerto novo renova a lentidão sem somar")
	wet._physics_process(1.6)
	_check(is_equal_approx(runner.move_speed, speed), "A lentidão passa e a velocidade volta")
	# Mente de Thoth: o terceiro acerto desequilibra.
	data["inscriptions"] = {KHOPESH: "thoth"}
	player.configure_weapons(data)
	_check(_strike(player, lancer, 10) == 15, "Mente no lanceiro: 10 viram 15")
	_check(int(lancer.get("state")) != STAGGER, "O primeiro acerto ainda não desequilibra")
	_strike(player, lancer, 2)
	_strike(player, lancer, 2)
	_check(int(lancer.get("state")) == STAGGER, "O terceiro acerto de mente desequilibra o lanceiro")
	# Sombra de Apep: vida de volta.
	data["inscriptions"] = {KHOPESH: "apep"}
	player.configure_weapons(data)
	player.health = 50
	_check(_strike(player, guard, 40) == 60 and player.health == 54, "Sombra no guarda: 40 viram 60 e Senu recupera 4 de vida")
	player.health = player.max_health
	_strike(player, guard, 10)
	_check(player.health == player.max_health, "A sombra não passa da vida máxima")
	data["inscriptions"] = {}
	player.configure_weapons(data)
	# A estela de Thoth ensina sem gravar no disco.
	var stele := _item(world, "glifo_thoth")
	_check(stele != null and stele.kind == "glyph", "A estela de Thoth está no Arquivo")
	if stele != null:
		player.position = stele.position + Vector2(0, 20)
		world.activate(stele)
		_check(data["flags"]["glyph_thoth"] == true and world.hud.overlay == "dialog" and Inscriptions.known(data, "thoth"), "Ler a estela ensina o glifo de Thoth")
		world.hud.show_overlay("")
	_check(not FileAccess.file_exists(path), "Aprender fora da torre não grava")
	# Forja de Nakht: a página dos glifos.
	data["coins"] = 400
	world.hud.show_shop("Forja de Nakht", "nakht", "O forno não apaga.")
	await process_frame
	var page := _button(world.hud, "Glifos de inscrição ▸")
	_check(page != null, "A forja de Nakht tem o botão da página de glifos")
	if page != null:
		page.pressed.emit()
		await process_frame
		_check(world.hud.shop_id == "nakht_glifos" and _button(world.hud, "◂ Têmperas") != null, "A página dos glifos abre e tem o botão de volta")
	_check(world.buy_item("glifo_sekhmet") and Inscriptions.known(data, "sekhmet") and Economy.coins(data) == 310, "Nakht ensina o fogo por 90 óbolos")
	world.hud.show_overlay("")
	await process_frame
	# Menu Inscrição da torre.
	_check(not world.tower_inscribe(KHOPESH, "sekhmet"), "Fora da torre não se grava")
	var shrine := _item(world, "s1")
	player.position = shrine.position + Vector2(0, 30)
	_check(world.activate(shrine), "Meditar na torre funciona")
	await process_frame
	var panel := _find(world.hud, "TowerPanel")
	_check(panel != null and panel.rows()[3][0] == "inscricao", "A torre tem a opção Inscrição")
	if panel != null:
		panel.selected = 3
		panel.choose()
		var weapons: Array = panel.rows().map(func(r): return r[0])
		_check(panel.mode == "inscricao" and weapons == ["inscrever:" + KHOPESH, "inscrever:" + DAGGERS, "voltar"] and panel.rows()[0][2] == "sem glifo", "Inscrição lista as armas encontradas e o glifo de cada uma")
		panel.selected = 0
		panel.choose()
		var glyph_rows := {}
		for row in panel.rows(): glyph_rows[row[0]] = row
		_check(panel.mode == "glifos" and glyph_rows["glifo:sekhmet"][3] and glyph_rows["glifo:thoth"][3] and not glyph_rows["glifo:hapi"][3] and glyph_rows["glifo:hapi"][2] == "não aprendido", "Os glifos aprendidos se gravam; os outros aparecem velados")
		panel.selected = Inscriptions.ORDER.find("hapi")
		_check(panel.description().begins_with("Ainda não aprendido. Nakht ensina"), "O glifo velado diz onde aprender")
		panel.selected = 0
		panel.choose()
		_check(Inscriptions.inscription(data, KHOPESH) == "sekhmet" and Economy.coins(data) == 230 and player.weapon_glyph.get(KHOPESH) == "sekhmet", "Gravar o fogo no Khopesh na torre (80 óbolos)")
		_check(panel.rows()[0][2] == "gravado" and not panel.rows()[0][3], "O glifo gravado aparece como gravado")
		panel.back()
		_check(panel.mode == "inscricao" and panel.selected == 0 and panel.rows()[0][2] == "Fogo de Sekhmet", "Voltar leva à lista de armas, com a arma marcada")
		panel.back()
		_check(panel.mode == "menu" and panel.selected == 3, "Voltar de novo leva ao menu, com Inscrição marcada")
	var rows := {}
	for row in Sheet.weapon(player, data)["rows"]: rows[row[0]] = row
	_check(rows.has("Inscrição") and rows["Inscrição"][1] == "Fogo de Sekhmet" and rows["Inscrição"][2] == "fracos: guardiões · resistem: errantes, o Porteiro", "A ficha mostra a inscrição e o tipo de dano %s" % str(rows.get("Inscrição", rows.keys())))
	_check(world.hud._glyph_icon("sekhmet") != null, "O HUD tem o selo do glifo")
	world.hud.show_overlay("")
	await process_frame
	var reread := SaveStore.new(path)
	_check(reread.load_progress() and Inscriptions.inscription(reread.data, KHOPESH) == "sekhmet" and reread.data["flags"]["glyph_thoth"] == true and Shop.owned(reread.data, "glifo_sekhmet") == 1, "Levantar grava a inscrição, a estela lida e o glifo comprado")
	world.queue_free()
	await process_frame

# ---------------------------------------------------------------- utilidades

func _item(world: Node, id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.get_parent() == world.actors and item.item_id == id: return item
	return null

func _find(node: Node, name: String) -> Node:
	if node == null: return null
	return node.find_child(name, true, false)

## Botão pelo texto (o Godot renomeia um botão recriado no mesmo quadro).
func _button(node: Node, text: String) -> Button:
	for child in node.find_children("*", "Button", true, false):
		if (child as Button).text == text and not child.is_queued_for_deletion(): return child
	return null

func _silence(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D: node.stop()
	for child in node.get_children(): _silence(child)

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)
	else:
		print("PASS ", message)
