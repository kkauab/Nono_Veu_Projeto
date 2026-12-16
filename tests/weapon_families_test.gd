extends SceneTree
## Fase 3 (Gustavo, 15/12/2026): famílias de armas em três estágios. Regras do domínio e da
## elevação, campos opcionais do save, ícones de cada estágio e, no mundo: acertos enchem o
## domínio sem gravar, a Forja da torre eleva a arma, e nome, ícone, dano, técnica e poder
## mudam com o estágio. Só usa slots em user://qa/: rode com -- --qa.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Families = preload("res://scripts/progression/weapon_families.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const Inventory = preload("res://scripts/economy/inventory_catalog.gd")
const InventoryPage = preload("res://scripts/ui/inventory_book_page.gd")
const KHOPESH := "e01_khopesh_discipulo"
const DAGGERS := "l01_adagas_reverso"
const SPEAR := "p01_chave_lanca_porteiro"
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
	_save_fields()
	await _world_flow()
	print("WEAPON FAMILIES checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- regras

func _rules() -> void:
	_check(Families.stage_count(KHOPESH) == 3 and Families.stage_count(DAGGERS) == 3 and Families.stage_count(SPEAR) == 1, "Khopesh e Adagas têm 3 estágios; a Chave-Lança, 1")
	for id in WeaponCatalog.IDS:
		_check(Families.family_name(id) != "", "%s pertence a uma família" % id)
	var data := SaveStore.fresh_data()
	data["weapons"] = [KHOPESH, DAGGERS]
	_check(Families.stage(data, KHOPESH) == 0 and Families.progress(data, KHOPESH) == Vector2i(0, 60), "Começa no estágio I com domínio 0 / 60")
	var became_full := false
	for hit in range(59): became_full = Families.add_mastery(data, KHOPESH) or became_full
	_check(not became_full and not Families.full(data, KHOPESH) and Families.ascend_blocker(data, KHOPESH).begins_with("Domínio 59 / 60"), "Antes de 60 acertos o domínio não está pleno e a elevação recusa")
	_check(Families.add_mastery(data, KHOPESH) and Families.full(data, KHOPESH), "O 60º acerto deixa o domínio pleno (avisa uma vez)")
	_check(not Families.add_mastery(data, KHOPESH, 5) and Families.mastery(data, KHOPESH) == 60, "Domínio pleno não passa do limite enquanto a arma não sobe")
	_check(Families.ascend(data, KHOPESH) and Families.stage(data, KHOPESH) == 1 and Families.progress(data, KHOPESH) == Vector2i(0, 160), "Elevar leva ao estágio II e zera a barra do próximo (0 / 160)")
	_check(Families.display_name(data, WeaponCatalog.KHOPESH) == "Khopesh de Bronze" and Families.damage_bonus(data, KHOPESH) == 3, "Estágio II: Khopesh de Bronze, +3 de dano")
	Families.add_mastery(data, KHOPESH, 500)
	_check(Families.mastery(data, KHOPESH) == 220 and Families.ascend(data, KHOPESH) and Families.stage(data, KHOPESH) == 2, "160 acertos depois, sobe ao III")
	_check(Families.ascend_blocker(data, KHOPESH) == "Estágio máximo" and not Families.ascend(data, KHOPESH) and Families.progress(data, KHOPESH) == Vector2i.ZERO, "Estágio III é o máximo")
	_check(Families.display_name(data, WeaponCatalog.KHOPESH) == "Khopesh Lendário" and Families.damage_bonus(data, KHOPESH) == 6, "Estágio III: Khopesh Lendário, +6 de dano")
	_check(not Families.add_mastery(data, SPEAR, 10) and Families.ascend_blocker(data, SPEAR) != "", "A Chave-Lança não acumula domínio nem sobe")
	var stranger := SaveStore.fresh_data()
	stranger["mastery"] = {DAGGERS: 100}
	_check(Families.ascend_blocker(stranger, DAGGERS) == "Arma ainda não encontrada", "Arma não encontrada não sobe")
	_check(Families.at(KHOPESH, 1, "riposte_window") == 1.0 and Families.at(KHOPESH, 0, "riposte_window") == 0.0 and Families.at(DAGGERS, 2, "echo_damage") == 14.0, "Os valores de cada estágio são lidos por chave")

func _icons() -> void:
	for id in [KHOPESH, DAGGERS, SPEAR]:
		for index in range(Families.stage_count(id)):
			for size in [32, 48, 64]:
				var file := Families.icon_file_at(id, index, size)
				var path := "res://assets/ui/icones_v1/" + file + ".png"
				var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
				_check(texture != null and texture.get_width() == size, "Ícone %s existe em %d px" % [file, size])
	var data := SaveStore.fresh_data()
	data["weapons"] = [KHOPESH, DAGGERS]
	data["weapon_stage"] = {KHOPESH: 2, DAGGERS: 1}
	_check(Families.icon_key(data, KHOPESH) == "khopesh_lendaria" and Families.icon_key(data, DAGGERS) == "adagas_lapis" and Families.icon_key(SaveStore.fresh_data(), KHOPESH) == "khopesh", "Chave do ícone segue o estágio (a do I continua a mesma)")
	for key in ["khopesh_lendaria", "adagas_lapis"]:
		_check(InventoryPage.icon_texture(key) != null and InventoryPage.icon_texture(key, true) != null and InventoryPage.icon_for_side(key, 48).get_width() == 48, "Inventário acha o ícone %s em 32, 48 e 64 px" % key)

# ---------------------------------------------------------------- save

func _save_fields() -> void:
	var dir := "user://qa/families_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var store := SaveStore.new(dir + "/progress.json")
	_check(store.data["mastery"] == {} and store.data["weapon_stage"] == {}, "Jornada nova traz domínio e estágios vazios")
	var good := SaveStore.fresh_data()
	good["weapons"] = [KHOPESH, DAGGERS]
	good["mastery"] = {KHOPESH: 220, DAGGERS: 30}
	good["weapon_stage"] = {KHOPESH: 2}
	_write(store.path, good)
	_check(store.load_progress() and Families.stage(store.data, KHOPESH) == 2 and Families.mastery(store.data, DAGGERS) == 30, "Domínio e estágios gravados voltam")
	for bad in [{"weapon_stage": {KHOPESH: 3}}, {"weapon_stage": {SPEAR: 1}}, {"weapon_stage": {"espada_falsa": 1}}, {"weapon_stage": {KHOPESH: 1.5}},
			{"mastery": {KHOPESH: 221}}, {"mastery": {KHOPESH: -1}}, {"mastery": {SPEAR: 1}}, {"mastery": []}]:
		var value := good.duplicate(true)
		for key in bad: value[key] = bad[key]
		_write(store.path, value)
		var probe := SaveStore.new(store.path)
		_check(not probe.load_progress(), "Save com %s é recusado" % JSON.stringify(bad))
	var old := SaveStore.fresh_data()
	for key in ["mastery", "weapon_stage"]: old.erase(key)
	_write(store.path, old)
	var legacy := SaveStore.new(store.path)
	_check(legacy.load_progress() and legacy.data["mastery"] == {} and legacy.data["weapon_stage"] == {}, "Save anterior à fase 3 carrega com domínio e estágios vazios")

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

func _world_flow() -> void:
	var world: Node = await _new_world()
	var path := "user://qa/families_world_%d_%d/progress.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	world.store.path = path
	var player: SenuPlayer = world.player
	var data: Dictionary = world.store.data
	data["weapons"] = [KHOPESH, DAGGERS]
	player.configure_weapons(data)
	player.equip_weapon(0)
	# Acertos de verdade: o mesmo caminho dos golpes (player._damage_enemy) enche o domínio.
	var enemy: Node2D = null
	for candidate in get_nodes_in_group("enemies"):
		if candidate is Node2D and candidate.has_method("receive_hit") and not bool(candidate.get("is_boss")) and not bool(candidate.get("dead")):
			enemy = candidate
			break
	_check(enemy != null, "Há um inimigo comum para acertar")
	if enemy != null:
		player.global_position = enemy.global_position + Vector2(10, 0)
		await physics_frame
		var landed := 0
		for hit in range(3):
			if player._damage_enemy(enemy, 1, false, player.global_position): landed += 1
		_check(landed > 0 and Families.mastery(data, KHOPESH) == landed, "Cada acerto com o Khopesh soma 1 ao domínio dele (%d acertos)" % landed)
	_check(not FileAccess.file_exists(path), "Acertar não grava nada fora da torre")
	data["mastery"][KHOPESH] = 59
	player.enemy_struck.emit(KHOPESH)
	_check(Families.full(data, KHOPESH), "O sinal do acerto chega ao domínio pelo port_demo")
	_check(not world.tower_ascend(KHOPESH) and Families.stage(data, KHOPESH) == 0, "Fora da torre a arma não sobe")
	# Na torre: a Forja mostra a elevação, que sobe a arma.
	var shrine := _item(world, "s1")
	player.position = shrine.position + Vector2(0, 30)
	_check(world.activate(shrine), "Meditar na torre funciona")
	await process_frame
	var panel := _find(world.hud, "TowerPanel")
	_check(panel != null, "O menu da torre abre")
	if panel != null:
		panel.selected = 1
		panel.choose()
		var ids: Array = panel.rows().map(func(r): return r[0])
		_check(panel.mode == "forja" and ("elevar:" + KHOPESH) in ids and not ("elevar:" + DAGGERS) in ids, "A Forja oferece elevar só a arma com domínio pleno")
		panel.selected = ids.find("elevar:" + KHOPESH)
		_check(panel.description().begins_with("Estágio II · +3 de dano"), "A elevação descreve o que o estágio traz")
		panel.choose()
		_check(Families.stage(data, KHOPESH) == 1 and player.weapon_stage[KHOPESH] == 1, "Escolher Elevar sobe o Khopesh ao estágio II")
		_check(not ("elevar:" + KHOPESH) in panel.rows().map(func(r): return r[0]), "Depois de subir, a elevação sai da lista")
		_check(panel.rows().size() <= 6 and panel.row_rect(5, 6).end.y < 420.0, "Mesmo com 6 linhas a Forja cabe acima da descrição")
	# O estágio muda nome, dano, ícone, ficha e cor dos acertos.
	_check(Families.display_name(data, player.equipped_weapon()) == "Khopesh de Bronze", "O nome da arma vira Khopesh de Bronze")
	var bonus_before: int = player.damage_bonus
	var entry: Dictionary = Inventory._weapon(data, WeaponCatalog.KHOPESH, 0)
	_check(entry["name"] == "Khopesh de Bronze" and entry["icon"] == "khopesh_bronze", "O inventário mostra o nome e o ícone do estágio")
	_check(world.hud._stage_weapon_icon(data, player.equipped_weapon()).resource_path.ends_with("khopesh_bronze_48.png"), "O HUD usa o ícone de 48 px do estágio")
	data["weapon_stage"][KHOPESH] = 0
	world._apply_upgrades(false)
	_check(bonus_before - player.damage_bonus == 3, "O estágio II soma 3 ao dano por golpe")
	data["weapon_stage"][KHOPESH] = 1
	player.configure_weapons(data)
	world._apply_upgrades(false)
	var rows := {}
	for row in Sheet.weapon(player, data)["rows"]: rows[row[0]] = row
	_check(rows.has("Família") and rows["Família"][1] == "Khopesh" and rows["Família"][2] == "estágio II de 3" and rows.has("Domínio") and rows["Domínio"][1] == "0 / 160" and rows.has("Estágio II"), "A ficha mostra família, estágio, domínio e técnica")
	_check(player._fx.stage_accent == Color("7fb4e6"), "Os acertos do estágio II ganham o tom de lápis")
	# Levantar grava o estágio, que volta num store novo.
	world.hud.show_overlay("")
	await process_frame
	var reread := SaveStore.new(path)
	_check(reread.load_progress() and Families.stage(reread.data, KHOPESH) == 1, "Levantar da torre grava o estágio da arma")
	_check(player.controls_enabled, "Senu volta a andar depois de levantar")
	# Técnica do II: a riposta perfeita espera 3,8 s.
	player.health = player.max_health
	player.cancel_actions()
	player.attack_timer = 0.0
	player.invulnerability_timer = 0.0
	player.parry_cooldown_remaining = 0.0
	_check(player.try_parry(), "Senu apara")
	var result: int = player.receive_attack(4, player.global_position + player.facing * 20.0, null, true)
	_check(result in [SenuPlayer.AttackResult.PARRIED, SenuPlayer.AttackResult.PERFECT_PARRY] and is_equal_approx(player._riposte_timer, 3.8), "Estágio II: depois do aparo a riposta espera 3,8 s")
	player._riposte_timer = 0.0
	# Poder do III: Riposta hermética mais funda e mais longa.
	data["weapon_stage"][KHOPESH] = 2
	player.configure_weapons(data)
	world._apply_upgrades(false)
	player.cancel_actions()
	player.attack_timer = 0.0
	player._power_cooldowns.fill(0.0)
	player.power_cooldown_remaining = 0.0
	_check(player.try_power() and player._attack_damage == 46 + player.damage_bonus and is_equal_approx(player._attack_range, 66.0), "Estágio III: Riposta hermética com +10 de dano e +8 px de alcance")
	# Adagas no III: Passo de sombra mais longo.
	data["weapon_stage"][DAGGERS] = 2
	player.configure_weapons(data)
	player.cancel_actions()
	player.attack_timer = 0.0
	player._dodge_timer = 0.0
	player.parry_timer = 0.0
	_check(player.equip_weapon(1), "Troca para as Adagas")
	player._power_cooldowns.fill(0.0)
	player.power_cooldown_remaining = 0.0
	_check(player.try_power() and is_equal_approx(player._dodge_timer, player.dodge_duration * 1.65), "Adagas do Nono Véu: Passo de sombra 1,65× mais longo")
	_check(player._fx.stage_accent == Color("a8fbff"), "Estágio III ganha o tom ciano")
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
