extends SceneTree
## Tela própria da Árvore das Emanações (scripts/ui/emanations_screen.gd, 15/12/2026):
## os valores antes ▸ depois batem com Senu depois de aprender; fora da torre a tela só mostra;
## navegação por setas e a volta ao menu do totem. Usa só o save de --qa em user://qa/.
const Main = preload("res://scenes/boot/main.tscn")
const Catalog = preload("res://scripts/progression/skill_catalog.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const Screen = preload("res://scripts/ui/emanations_screen.gd")
var checks := 0
var failures: Array[String] = []
var world

func _init() -> void: _run.call_deferred()

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		push_error("Use -- --qa")
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	world = Main.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	world.store.path = "user://qa/emanations_screen_%d/progress.json" % OS.get_process_id()
	world.store.data["skills"] = []
	world.store.data["fragments"] = 30
	world._apply_upgrades(true)
	var hud: Control = world.hud
	var shrine = get_nodes_in_group("interactables").filter(func(n): return n.kind == "shrine")[0]

	# --- Só leitura fora da torre: T abre, sem botão de aprender, Esc fecha.
	world.tower_item = null
	hud.show_overlay("")
	await _key(KEY_T)
	var screen = hud.find_child("EmanationsScreen", true, false)
	_check(hud.overlay == "tree" and screen != null and paused, "T abre a tela da árvore e pausa o mundo")
	_check(screen != null and not screen.can_learn_here() and not screen.hold_button.visible and screen.blocker() == Screen.LEARN_AT_TOWER, "Fora da torre: sem botão de aprender, aviso no lugar")
	screen.select_skill("vontade")
	await _key(KEY_E, true)
	await create_timer(1.7).timeout
	await _key(KEY_E, false)
	_check(world.store.data["skills"].is_empty() and int(world.store.data["fragments"]) == 30, "Fora da torre segurar E não ensina nem cobra")
	var read_only_rows: Array = screen.stat_rows()
	_check(read_only_rows.any(func(r): return r["changed"]), "Só olhando, a tela ainda mostra o que o nó mudaria")
	await _key(KEY_ESCAPE)
	_check(hud.overlay == "" and not paused, "Fora da torre, Esc fecha a tela e volta ao jogo")
	await _key(KEY_T)
	await _key(KEY_T)
	_check(hud.overlay == "", "T de novo também fecha a tela")
	_check(hud.find_child("PauseNotebook", true, false) == null or not hud.find_child("PauseNotebook", true, false).has_node("NotebookTab_tree"), "O caderno não tem mais a aba Emanações")

	# --- Na torre: o menu do totem abre a árvore com o aprender ligado; Esc volta ao totem.
	world.tower_item = shrine
	hud.show_overlay("tower")
	await process_frame
	var panel = hud.find_child("TowerPanel", true, false)
	panel.selected = 0
	panel.choose()
	await process_frame
	screen = hud.find_child("EmanationsScreen", true, false)
	_check(hud.overlay == "tree" and screen != null and screen.can_learn_here() and screen.hold_button.visible, "Pelo totem a árvore abre com o aprender ligado")
	_check(screen.hold_button.text == "Segure E para aprender · 1,5 s" or screen.hold_button.disabled, "O botão diz como aprender")

	# --- Antes ▸ depois bate com Senu depois de aprender (nós de efeitos diferentes).
	for id in ["vontade", "materia", "intelecto", "passo_etereo", "pele_alabastro", "ritmo_lamina"]:
		screen.select_skill(id)
		await process_frame
		_check(screen.state(id) == "disponivel", "%s está disponível para o teste" % id)
		var stats: Array = screen.stat_rows()
		var nous: Array = screen.nous_rows()
		var free_before := int(world.store.data["fragments"])
		_check(nous[0]["before"] == str(free_before) and nous[0]["after"] == str(free_before - int(Catalog.NODES[id]["cost"])) and nous[0]["changed"], "%s: Nous livres antes ▸ depois" % id)
		_check(nous[2]["after"] == "%d/%d" % [world.store.data["skills"].size() + 1, Catalog.ORDER.size()], "%s: Emanações x/total depois" % id)
		screen.begin_hold()
		screen.advance_hold(Screen.HOLD_SECONDS)
		await process_frame
		_check(id in world.store.data["skills"] and world.store.data["skills"].count(id) == 1, "%s: aprender segurando 1,5 s compra uma vez" % id)
		_check(int(world.store.data["fragments"]) == free_before - int(Catalog.NODES[id]["cost"]), "%s: cobra o custo exato" % id)
		var real := _player_values()
		var any_changed := false
		for row in stats:
			if real.has(row["label"]):
				_check(row["after"] == real[row["label"]], "%s: %s depois (%s) bate com Senu (%s)" % [id, row["label"], row["after"], real[row["label"]]])
			if row["changed"]:
				any_changed = true
				_check(row["before"] != row["after"], "%s: %s com seta muda de valor" % [id, row["label"]])
			else:
				_check(row["before"] == row["after"], "%s: %s sem seta fica igual" % [id, row["label"]])
		_check(any_changed, "%s: algum atributo muda" % id)
		var after_learning: Array = screen.stat_rows()
		_check(after_learning.all(func(r): return not r["changed"]), "%s: aprendido, nada mais tem seta" % id)
		screen.begin_hold()
		screen.advance_hold(5)
		_check(world.store.data["skills"].count(id) == 1, "%s: segurar de novo não compra duas vezes" % id)
	var cost_free := int(world.store.data["fragments"])
	screen.select_skill("lamina_ascendente")
	screen.begin_hold()
	screen.advance_hold(.6)
	screen.cancel_hold()
	screen.advance_hold(2)
	_check(int(world.store.data["fragments"]) == cost_free and not "lamina_ascendente" in world.store.data["skills"], "Cancelar o hold não cobra")

	# --- Navegação: setas entre os nós e todos alcançáveis.
	screen.select_skill("pedra_limiar")
	for step: Array in [[KEY_UP, Vector2.UP], [KEY_UP, Vector2.UP], [KEY_LEFT, Vector2.LEFT], [KEY_DOWN, Vector2.DOWN], [KEY_RIGHT, Vector2.RIGHT]]:
		var from: String = screen.selected_id
		var expected: String = Screen.neighbor(from, step[1])
		await _key(step[0])
		_check(expected != "" and screen.selected_id == expected, "Seta %s: %s → %s (%s)" % [step[1], from, expected, screen.selected_id])
	screen.select_skill("pedra_limiar")
	await _key(KEY_UP)
	_check(screen.selected_id == "raiz_da_lua", "Seta para cima: Pedra do Limiar → Raiz da Lua")
	var reached := {"vontade": true}
	var frontier := ["vontade"]
	while not frontier.is_empty():
		var from: String = frontier.pop_back()
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var next := Screen.neighbor(from, direction)
			if next != "" and not reached.has(next):
				reached[next] = true
				frontier.append(next)
	_check(reached.size() == Catalog.ORDER.size(), "As setas alcançam todos os nós (%d)" % reached.size())
	var target: Button = screen.nodes["olho_escriba"]
	await _mouse(target.get_global_rect().get_center(), true)
	await _mouse(target.get_global_rect().get_center(), false)
	_check(screen.selected_id == "olho_escriba", "O mouse escolhe um nó")
	for id in Catalog.ORDER:
		screen.select_skill(id)
		_check(screen.detail_fits() and screen.stats_fit(), "%s: textos cabem nos painéis" % id)
	await _key(KEY_ESCAPE)
	_check(hud.overlay == "tower" and hud.find_child("TowerPanel", true, false) != null and paused, "Esc volta ao menu do totem")
	_finish()

## Atributos reais de Senu (como a tela formata) depois de aprender.
func _player_values() -> Dictionary:
	var player = world.player
	var definition = player.equipped_weapon()
	var effects := Catalog.effects(world.store.data["skills"])
	return {
		"Vida máxima": str(player.max_health),
		"Dano por golpe": str(definition.damage + player.damage_bonus),
		"Proteção": "%d%%" % roundi(float(effects["damage_reduction"]) * 100.0),
		"Recarga da esquiva": "%s s" % Sheet._num(player.dodge_cooldown),
		"Proteção na esquiva": "%s s" % Sheet._num(player.dodge_invulnerability),
		"Recarga do poder": "%s s" % Sheet._num(definition.power_cooldown * float(player.power_cooldown_scale)),
	}

func _mouse(at: Vector2, pressed: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await process_frame

func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame
	if pressed and code not in [KEY_E]:
		var release := InputEventKey.new()
		release.keycode = code
		release.physical_keycode = code
		release.pressed = false
		Input.parse_input_event(release)
		await process_frame

func _finish() -> void:
	paused = false
	if is_instance_valid(world): world.queue_free()
	await process_frame
	print("EMANATIONS SCREEN checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)
