extends "res://tests/life_house_puzzles_test.gd"
## Casa da Vida, entrega 4: estelas, Ala dos Nomes, Sala do Registro e Nicho no mundo real
## (docs/CASA_DA_VIDA.md, seção 3). O robô é o de life_house_puzzles_test.gd. Uma parte por vez com
## --parte=1 a 16 (cada uma em menos de um minuto); sem o argumento, todas.
##   1: as 125 combinações de placa e sarcófago e os 64 estados do Registro
##   2: o robô lê as estelas do pátio, entra no templo e lê a raspada; um morador no caminho
##   3 e 4: o robô na Ala dos Nomes: pegar, devolver e errar; os três nomes e a placa
##   5 e 6: o robô no Registro: a pista, os outros nomes e o painel; os quatro toques e o rolo
##   7: a porta do Salão espera o Arquivista
##   8 e 9: gravar e recarregar em cada etapa
##   10: saves das entregas 1 e 2 e anteriores à Casa
##   11 e 12: morrer e sair; viajar, com plaquinha na mão e peça andando
##   13: quem está no trilho; o painel com peça a caminho; a sombra
##   14: o Nicho antes e depois do Ren, os textos e o caderno
##   15: o convite da tecla E e a escolha na mesa
##   16: a sombra do Sheut e as portas do Registro e do Salão
## Precisa do mundo: -- --qa (arquivos em user://qa).

const Names = preload("res://scripts/world/life_house_names.gd")
const Notes = preload("res://scripts/ui/senu_notes.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")

var names: Node:
	get: return Names.of(world)
## O robô está no pátio do Arquivo: os tiles são os do Porto.
var yard := false


func _finish(status: String) -> void:
	if _finished:
		return
	_finished = true
	for failure in failures:
		print("FAIL ", failure)
	print("LIFE_HOUSE_NAMES_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(600.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE life house names test needs the real world; append -- --qa")
		quit(1)
		return
	var part := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parte="):
			part = int(arg.trim_prefix("--parte="))
	session_dir = "user://qa/life_house_names_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	var parts := [_part_search, _part_names, _part_table, _part_three_names, _part_clue, _part_registry, _part_hall,
		_part_saves.bind(0, 4), _part_saves.bind(4, 7), _part_old_saves, _part_moments.bind(["sair", "morrer"]), _part_moments.bind(["viajar"]),
		_part_rail, _part_niche, _part_prompts, _part_doors]
	for index in range(parts.size()):
		if part in [0, index + 1]:
			yard = false
			await parts[index].call()
	_finish("ok")


# ---------------------------------------------------------------- apoio

func _at(tile: Vector2) -> Vector2:
	return Layout.iso(tile) if yard else super._at(tile)


func _here() -> Vector2:
	return Layout.unproject(hero.position) if yard else super._here()


func _route(to: Vector2i) -> Array:
	if not yard:
		return super._route(to)
	var start := Vector2i(_here().round())
	var from := {start: start}
	var queue := [start]
	while not queue.is_empty() and not from.has(to):
		var tile: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			var next := tile + step
			if from.has(next) or next.distance_to(start) > 18 or not _free(Vector2(next)) \
					or hero.test_move(Transform2D(0, _at(Vector2(tile))), _at(Vector2(next)) - _at(Vector2(tile))):
				continue
			from[next] = tile
			queue.append(next)
	if not from.has(to):
		return []
	var out := [to]
	while out[0] != start:
		out.push_front(from[out[0]])
	return out


func _has(id: String) -> bool:
	return id in world.store.data["collected"]


## O índice da plaquinha na mesa.
func _plaque(who: String) -> int:
	return Rules.NAMES.find(who)


## Cada plaquinha certa com o seu sarcófago: [índice na mesa, sarcófago].
func _pairs() -> Array:
	return range(3).map(func(coffin): return [_plaque(Rules.COFFINS[coffin]["name"]), coffin])


func _close() -> void:
	world.hud.show_overlay("")
	paused = false
	await _settle(2)


## As placas da Luz e das Estantes, que life_house_puzzles_test.gd já busca andando.
func _two_plates() -> void:
	for id in ["vida_luz_1", "vida_luz_2", "vida_estantes_1"]: world.store.data["flags"][id] = true
	for id in ["vida_placa_luz", "vida_placa_estantes"]: world.store.collect(id, 0)
	LifeHouse.sync_doors(world)


func _open_registry() -> void:
	_two_plates()
	world.store.data["flags"]["vida_nomes"] = true
	world.store.collect("vida_placa_nomes", 0)
	LifeHouse.sync_doors(world)


func _solve_registry() -> void:
	names.state = Rules.REGISTRY["solution"].duplicate()
	for shelf in range(3): names._settle(shelf, names.state[3 + shelf])
	names._touched = true
	names._show_mirrors()
	names._retrace()


## O item que responde agora, sem apertar nada.
func _near() -> String:
	return world.nearest.item_id if world.nearest != null else ""


## Fica num tile junto da peça, olha para ela e aperta E.
func _reach(tile: Vector2, id: String) -> bool:
	for step: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]:
		var spot := Vector2i(tile.round()) + step
		if not Plan.tiles().has(spot + Plan.ORIGIN) or not _free(Vector2(spot)) or _route(spot).is_empty():
			continue
		if not await _walk(spot):
			continue
		await _face(tile)
		if _near() == id:
			return await _touch() == id
	return false


# ---------------------------------------------------------------- 1: buscas

func _part_search() -> void:
	await _reopen(session_dir + "/busca.json")
	_place(Vector2(8, 20))
	await _settle(3)
	# Cada plaquinha em cada encaixe, pelo jogo: 15 toques. As 125 combinações saem deles.
	var fits := []
	for coffin in range(3):
		fits.append([])
		for plaque in range(5):
			names._place_names(false)
			_check(names._pick(plaque), "Pega a plaquinha %d" % plaque)
			names._fit(coffin)
			_check(names.held == -1 and names._on_table(plaque) != names.fitted[coffin], "Placa %d no encaixe %d: fica ou volta à mesa" % [plaque, coffin])
			fits[coffin].append(names.fitted[coffin])
	var wins := []
	for code in range(125):
		var trio := [code % 5, code / 5 % 5, code / 25]
		if fits[0][trio[0]] and fits[1][trio[1]] and fits[2][trio[2]]:
			wins.append(trio)
	print("NOMES combinacoes=125 vencem=%d %s" % [wins.size(), wins])
	_check(wins.size() == 1 and wins[0].map(func(index): return Rules.NAMES[index]) == ["senbi", "iahmes", "neferu"], "Uma só combinação de nomes serve")
	names._place_names(false)
	names._refresh()
	await _search_registry()


func _show_registry(state: Array) -> void:
	names.state = state.duplicate()
	names.slides.clear()
	names.turning = [0.0, 0.0, 0.0]
	names.solved = false
	names._touched = false
	for shelf in range(3): names._settle(shelf, state[3 + shelf])
	names._show_mirrors()
	names._retrace()


func _search_registry() -> void:
	_open_registry()
	_place(Vector2(22, 0))
	await _settle(4)
	names.set_physics_process(false)
	var next_of := {}
	var wins := {}
	var called := {}
	var by_key := {}
	for state in Rules.registry_states():
		by_key[str(state)] = state
	_check(by_key.size() == 64, "São 64 estados")
	for key in by_key:
		var state: Array = by_key[key]
		_show_registry(state)
		await _settle(2)
		for step in names.light["path"]:
			_check(Plan.tiles().get(step["tile"] + Plan.ORIGIN, "") == "vida_registro", "%s: a luz não sai da sala (%s)" % [key, step["tile"]])
		var lit: String = names.light["name"]
		if lit != "":
			called[lit] = called.get(lit, 0) + 1
		if lit == "khaemu":
			wins[key] = true
		next_of[key] = []
		for index in range(6):
			var after := state.duplicate()
			after[index] = ("b" if state[index] == "a" else "a") if index < 3 else Rules.registry_other(index - 3, state[index])
			next_of[key].append(str(after))
		_check_reach(key, state)
	var depth := {str(Rules.REGISTRY["start"]): 0}
	var queue := depth.keys()
	while not queue.is_empty():
		var key: String = queue.pop_front()
		if wins.has(key):
			continue
		for there in next_of[key]:
			if not depth.has(there):
				depth[there] = depth[key] + 1
				queue.append(there)
	var stuck := _stuck(next_of, wins)
	print("REGISTRO estados=64 vencem=%d minimo=%s presos=%d nomes=%s" % [wins.size(), wins.keys().map(func(key): return depth.get(key)), stuck.size(), called])
	_check(wins.size() == 1 and wins.has(str(Rules.REGISTRY["solution"])), "Um só estado acende Khaemu: %s" % [wins.keys()])
	_check(depth.get(str(Rules.REGISTRY["solution"]), 0) == 4, "O mínimo são quatro toques")
	_check(stuck.is_empty(), "Nenhum estado prende")
	_check(called.has("neferu") and called.has("senbi") and called.has("iahmes"), "Os outros três nomes também respondem: %s" % [called])
	_show_registry(Rules.REGISTRY["start"])
	names.set_physics_process(true)


## Com os corpos do jogo: do chão da sala se chega a tudo, e de cada estante há um lado livre que
## não é o lugar para onde ela vai.
func _check_reach(key: String, state: Array) -> void:
	var seen := {Vector2i(20, 5): true}
	var queue := [Vector2i(20, 5)]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			var next := tile + step
			if seen.has(next) or Plan.tiles().get(next + Plan.ORIGIN, "") != "vida_registro" or not _free(Vector2(next)) \
					or hero.test_move(Transform2D(0, _at(Vector2(tile))), _at(Vector2(next)) - _at(Vector2(tile))):
				continue
			seen[next] = true
			queue.append(next)
	for tile: Vector2i in Plan.tiles():
		if Plan.tiles()[tile] == "vida_registro" and not seen.has(tile - Plan.ORIGIN):
			_check(not _free(Vector2(tile - Plan.ORIGIN)), "%s: Senu ficaria preso em %s" % [key, tile - Plan.ORIGIN])
	for spot in Rules.REGISTRY["mirrors"] + [Rules.PANEL]:
		_check(STEPS.any(func(step): return seen.has(spot + step)), "%s: chega a %s" % [key, spot])
	for shelf in range(3):
		var goal := Rules.registry_cell(shelf, Rules.registry_other(shelf, state[3 + shelf]))
		_check(STEPS.any(func(step): return seen.has(Rules.registry_cell(shelf, state[3 + shelf]) + step) and Rules.registry_cell(shelf, state[3 + shelf]) + step != goal), "%s: empurra a estante %d" % [key, shelf])


# ---------------------------------------------------------------- 2: estelas e nomes

func _part_names() -> void:
	await _reopen(session_dir + "/nomes.json")
	yard = true
	hero.reset_at(_at(Plan.TEMPLE["outside"]))
	hero.controls_enabled = true
	await _settle(3)
	# Cada ponto de leitura longe do resto: ali o E só lê a estela.
	for index in range(5):
		var stela: Array = Plan.STELAE[index]
		for item in get_nodes_in_group("interactables"):
			if item.item_id != stela[0]:
				_check(item.position.distance_to(Layout.iso(stela[1])) > 43.0, "%s não disputa o E com %s" % [stela[2], item.item_id])
	for stop in [[0, Vector2i(1, -32)], [1, Vector2i(3, -32)], [2, Vector2i(2, -24)], [3, Vector2i(1, -24)]]:
		await _read(stop[0], stop[1])
	await _test_stela_first()
	var card := Notes.written(Notes.ENTRIES.filter(func(entry): return entry["id"] == "estelas")[0], world.store.data)
	_check(card["text"].size() == 5, "O caderno guarda as quatro estelas lidas: %s" % [card["text"]])
	_check(await _walk(Vector2i(5, -31), 40.0), "Volta à porta do templo")
	for index in range(8):
		if _near() != "vida_templo": await _face(Plan.TEMPLE["door"])
	_check(await _touch() == "vida_templo", "E entra")
	await _wait_until(func(): return LifeHouse.inside(world) and not world.house_busy, 4.0)
	yard = false
	await _settle(6)
	_check(LifeHouse.inside(world), "Está na Casa")
	await _read(4, Vector2i(9, 0))


## Um morador parado em cima do lugar de leitura não toma o E da estela; longe dela, é a vez dele.
func _test_stela_first() -> void:
	var stela: Array = Plan.STELAE[1]
	_check(await _walk(Vector2i(3, -32), 40.0), "Volta à %s" % stela[2])
	var someone := PortInteractable.new()
	someone.item_id = "morador_de_teste"
	someone.kind = "townsfolk"
	someone.label = "Falar"
	world.actors.add_child(someone)
	for spot in [Layout.iso(stela[1]), hero.position, (Layout.iso(stela[1]) + hero.position) * .5]:
		someone.position = spot
		await _settle(3)
		_check(_near() == stela[0], "Com alguém em %s, o E ainda lê a pedra (%s)" % [spot.round(), _near()])
	_check(await _walk(Vector2i(4, -30), 20.0), "Afasta-se")
	someone.position = hero.position + Vector2(12, 0)
	await _settle(3)
	_check(_near() == "morador_de_teste", "Longe da pedra, quem está perto responde (%s)" % _near())
	someone.queue_free()
	await _settle(2)


func _read(index: int, spot: Vector2i) -> void:
	var stela: Array = Plan.STELAE[index]
	world.store.data["flags"]["nota_estelas"] = true
	_check(await _walk(spot, 40.0), "Chega à %s" % stela[2])
	_check(await _touch() == stela[0], "O E lê a %s (%s)" % [stela[2], _near()])
	_check(world.hud.dialog_title == stela[2] and world.hud.dialog_body == stela[3], "E aparece o texto dela")
	_check(world.store.data["flags"].get(stela[0], false) and not world.store.data["flags"].get("nota_estelas", false), "Vai para o caderno, como folha nova")
	await _close()


func _part_table() -> void:
	await _reopen(session_dir + "/mesa.json")
	_place(Vector2(8, 11))
	await _settle(4)
	# As cinco, uma depois da outra, só andando de lado diante da mesa.
	for index in [0, 1, 2, 3, 4, 2]:
		_check(await _take(index) and names.held == index, "Ao longo da mesa, pega a plaquinha %d" % index)
		_check(await _touch() == "vida_mesa_0" and names.held == -1, "E a devolve")
	# Pega e devolve.
	var loom := _plaque("taheret")
	_check(await _take(loom), "Pega a plaquinha de Taheret")
	_check(names.held == loom and names.plaques[loom].position.distance_to(hero.position) < 3.0, "Ela vai com Senu")
	_check(not names._pick(1) and names.held == loom, "Uma por vez")
	await _settle(2)
	_check(_near() == "vida_mesa_0" and await _touch() == "vida_mesa_0" and names.held == -1, "O mesmo E devolve à mesa")
	# Um encaixe vazio e os pertences não entregam a resposta.
	_check(await _reach(Rules.COFFINS[0]["socket"], "vida_encaixe_0") and world.hud.message == Names.EMPTY_SOCKET, "O encaixe vazio se explica")
	for index in range(3):
		_check(await _reach(Rules.COFFINS[index]["at"], "vida_pertences_%d" % index), "Olha os pertences %d" % index)
		_check(world.hud.dialog_body == Names.THINGS[index], "E lê a frase deles")
		await _close()
	# O erro: a placa volta, soa o cálamo e um Escriba acorda.
	var tide := _plaque("khaemu")
	_check(await _take(tide) and names.held == tide, "Pega a de Khaemu")
	_check(await _reach(Rules.COFFINS[0]["socket"], "vida_encaixe_0"), "E a leva ao remador")
	_check(names.held == -1 and names._on_table(tide) and not names.fitted[0] and world.hud.message == Names.WRONG_NAME, "Errada, volta à mesa com a fala do desenho")
	_check(names._reed.playing, "O cálamo risca")
	await create_timer(.8).timeout
	_check(not names._reed.playing, "E se cala")
	var woken := get_nodes_in_group("enemies").filter(func(enemy): return enemy.enemy_id == Plan.WOKEN)
	_check(woken.size() == 1, "Um Escriba acorda junto à mesa")
	# A luta com ele está em life_house_scribe_test.gd.
	for enemy in woken: enemy.queue_free()
	# Sair da ala com uma na mão.
	_check(await _take(0) and await _walk(Vector2i(9, 10)) and names.held == -1 and names._on_table(0), "Fora da ala, a plaquinha volta à mesa")


func _part_three_names() -> void:
	await _reopen(session_dir + "/tres.json")
	_place(Vector2(8, 11))
	await _settle(4)
	for step in _pairs():
		_check(puzzles.stands["vida_placa_nomes"].bars == 1.0 and not puzzles.plates["vida_placa_nomes"].active, "A grade ainda guarda a placa")
		_check(await _take(step[0]), "Pega %s" % Rules.NAMES[step[0]])
		_check(await _reach(Rules.COFFINS[step[1]]["socket"], "vida_encaixe_%d" % step[1]) and names.fitted[step[1]], "E ela fica no encaixe")
		_check(not names._fit(step[1]) and names.fitted[step[1]], "O que está certo não sai mais")
	_check(names.named and world.store.data["flags"].get("vida_nomes", false), "Os três nomes resolvem a ala")
	_check(await _wait_until(func(): return puzzles.stands["vida_placa_nomes"].bars <= 0.0, 2.0), "A grade desce")
	_check(await _reach(Vector2(Rules.PLATE_NAMES), "vida_placa_nomes") and _has("vida_placa_nomes"), "Senu pega a Placa dos Nomes")
	_check(world.hud.dialog_title == "Placa dos Nomes", "E lê o verso")
	await _close()
	_check(names.plaque_items.all(func(item): return not item.active) and names.sockets.all(func(item): return not item.active), "Resolvida, a ala descansa")
	_check(world.objective() == "Encontre as placas do Registro nas alas da Luz e das Estantes.", "O objetivo segue: " + world.objective())


## Diante da mesa, anda de lado até a plaquinha certa se acender, e aperta E.
func _take(index: int) -> bool:
	var want := "vida_nome_%d" % index
	if absf(hero.position.distance_to(_at(names._seat(index)))) > 50.0 and not await _walk(Vector2i(8, 23)):
		return false
	for tick in range(160):
		if _near() == want:
			return await _touch() == want
		# De lado até ela; se ainda está fora do alcance, um passo para a mesa.
		var aside: float = names._seat(index).x - puzzles.local_tile(hero.position).x
		var way := ["move_right", "move_up"] if absf(aside) < .12 else (["move_right", "move_down"] if aside > 0.0 else ["move_left", "move_up"])
		for action in way: _press(action, true)
		await _settle(1)
		_halt()
		await _settle(1)
	return false


# ---------------------------------------------------------------- 3: registro

func _part_clue() -> void:
	await _reopen(session_dir + "/pista.json")
	_open_registry()
	_place(Vector2(15, 5))
	await _settle(4)
	var camera := hero.get_node("IsometricCamera") as Camera2D
	var rest := camera.offset
	_check(names._clue.unread and not names._clue.calling and names._clue.glow == 0.0 and is_instance_valid(names._clue.stone) and is_instance_valid(names._clue.spot), "A estela da pista tem a sua marca")
	_check(await _walk(Vector2i(21, 5)), "A porta do Registro está aberta, sem ler estela nenhuma")
	_check(await _wait_until(func(): return names._clue.glow > .5 and camera.offset.x > rest.x + 40.0, 2.0), "Quem entra vê a estela: a câmera se inclina e a pedra clareia (%.2f, %s)" % [names._clue.glow, camera.offset])
	_check(await _wait_until(func(): return names._clue.glow == 0.0 and camera.offset == rest, 5.0), "E tudo volta ao lugar")
	_check(world.objective() == "A porta do Registro se abriu. Encontre o nome que falta.", world.objective())
	_check(await _reach(Vector2(26.4, .9), "vida_ler_registro") and "media a água" in world.hud.dialog_body, "A pista está gravada na sala")
	_check(not names._clue.unread, "Lida, a marca some")
	await _close()
	_check(await _reach(Rules.SCROLL, "vida_registro") and world.hud.dialog_body == Names.SCROLL_SHUT[1] and not _has("vida_registro"), "O rolo fechado não se lê")
	await _close()
	# Acende os outros nomes e devolve tudo pelo painel.
	var heard := {}
	for step in [["espelho", 0], ["espelho", 1], ["estante", 0], ["espelho", 2], ["espelho", 0]]:
		await _work(step[0], step[1])
		if names.lit_name != "":
			heard[names.lit_name] = world.hud.message
			_check(names.marks[names.lit_name].picture == "marco_%s_aceso" % names.lit_name, "O marco se acende")
			_check(names._clue.calling, "E a pista chama de novo")
	_check(not heard.is_empty() and heard.keys().all(func(who): return heard[who] == Names.WRONG_LIGHT % Names.CALLED[who]), "Cada nome responde: %s" % [heard])
	_check(await _wait_until(func(): return names._clue.glow > .6, 4.0) and names._clue.stone.self_modulate.r > 1.2, "A pedra clareia depois do nome errado")
	_check(await _reach(Vector2(26.4, .9), "vida_ler_registro") and not names._clue.calling, "Reler a pista a acalma")
	await _close()
	_check(await _wait_until(func(): return names._clue.glow == 0.0, 2.0) and names._clue.stone.self_modulate == Color.WHITE, "E o brilho se apaga")
	_check(await _reach(Vector2(Rules.PANEL), "vida_painel_0"), "O painel responde")
	_check(await _wait_until(func(): return names.state == Rules.REGISTRY["start"] and names.slides.is_empty(), 3.0), "E devolve a sala ao começo: %s" % [names.state])
	await _settle(3)
	_check(not names.panel_item.active, "No começo, o painel não tem o que fazer")
	await _settle(60)
	_check(not names._clue.calling and names.spoken == "", "Devolvida, a sala não responde a um nome que ninguém tocou")


func _part_registry() -> void:
	await _reopen(session_dir + "/registro.json")
	_open_registry()
	_place(Vector2(21, 5))
	await _settle(4)
	# Os quatro toques.
	for step in [["estante", 1], ["espelho", 0], ["estante", 2], ["espelho", 2]]:
		_check(not names.solved, "Ainda não")
		await _work(step[0], step[1])
	_check(not names._clue.calling, "Achado o nome, a pista descansa")
	_check(names.solved and world.store.data["flags"].get("vida_khaemu", false) and world.hud.message == Names.RIGHT_LIGHT, "Khaemu responde em quatro toques")
	_check(world.objective() == "O registro se abriu. Leia o que está escrito nele.", world.objective())
	await _wait_until(func(): return names.scroll.picture == "registro_aberto", 2.0)
	_check(names.scroll.picture == "registro_aberto" and not names._turn(0) and not names._push(0) and not names._start_over(), "O rolo se abre e as peças descansam")
	_check(await _reach(Rules.SCROLL, "vida_registro") and _has("vida_registro") and world.hud.dialog_body == Names.SCROLL_OPEN[1], "Senu lê o registro")
	await _close()
	_check(await _reach(Rules.SCROLL, "vida_registro") and world.store.data["collected"].count("vida_registro") == 1, "Reler não grava duas vezes")
	await _close()


## Um toque numa peça do Registro, andando até ela, e a espera até a luz parar.
func _work(kind: String, index: int) -> void:
	var item: Node = names.glass_items[index] if kind == "espelho" else names.shelf_items[index]
	var tile: Vector2 = Layout.unproject(item.position) - Vector2(Plan.ORIGIN)
	var before: Array = names.state.duplicate()
	var done := false
	for step: Vector2i in [Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP]:
		var spot := Vector2i(tile.round()) + step
		if kind == "estante" and spot == Rules.registry_cell(index, Rules.registry_other(index, names.state[3 + index])):
			continue
		if not _free(Vector2(spot)) or _route(spot).is_empty() or not await _walk(spot):
			continue
		await _face(tile)
		if _near() != "vida_%s_%d" % [kind, index]:
			continue
		if kind == "estante":
			var goal := Rules.registry_other(index, names.state[3 + index])
			_check(names._sheet.aim.get("to", 0) == goal and names._sheet.aim["line"] == Rules.REGISTRY["shelves"][index]["line"], "Diante da estante %d vê-se onde ela vai parar" % index)
		await _touch()
		done = true
		break
	await _wait_until(func(): return names.slides.is_empty() and names.turning == [0.0, 0.0, 0.0] and names.light["lit"] >= names.light["path"].size() and names.lit_name == names.light["name"], 3.0)
	await _settle(2)
	_check(done and names.state != before, "%s %d responde ao E" % [kind, index])


## O Salão antes de o Arquivista existir: a porta só se abre para quem está lá.
func _without_archivist() -> void:
	for enemy in get_nodes_in_group("life_house_enemies"):
		if enemy.enemy_id == "vida_arquivista": enemy.queue_free()
	await process_frame
	await process_frame
	LifeHouse.sync_doors(world)


func _part_hall() -> void:
	await _reopen(session_dir + "/salao.json")
	await _without_archivist()
	_open_registry()
	for id in ["vida_khaemu", "vida_nomes"]: world.store.data["flags"][id] = true
	world.store.collect("vida_registro", 0)
	LifeHouse.sync_doors(world)
	_place(Vector2(28, 1))
	await _settle(4)
	var door: Dictionary = world.get_meta("life_house_doors")["salao"]
	_check(not door["door"].opened and not Plan.door_open("salao", world.store.data), "Sem o Arquivista, a porta do Salão continua fechada")
	_check(world.objective() == "O nome voltou ao Registro. A porta do Salão ainda não responde.", world.objective())
	_check(await _walk(Vector2i(33, 5)), "Vai até ela")
	_check(not _free(Vector2(34, 5)) or _route(Vector2i(36, 5)).is_empty(), "E não se passa")
	for index in range(8):
		if _near() != door["item"].item_id: await _face(Vector2(34, 5))
	_check(await _touch() == door["item"].item_id, "O E responde na porta (%s)" % _near())
	_check(world.hud.dialog_body == Plan.door("salao")["quiet_text"][1], "E ela diz que o nome voltou")
	await _close()
	world.store.data["checkpoint"] = "vida_rest"
	_check(world.store.save_progress(), "Gravado assim")
	var path: String = world.store.path
	# A entrega 5 põe o Arquivista no mundo: a porta se abre sozinha, agora ou num save de hoje.
	for turn in range(2):
		if turn == 1:
			await _reopen(path)
			_check(_open_door("salao"), "Reaberto num save de hoje: o Arquivista já está lá, e a porta se abre")
			await _without_archivist()
			_check(names.solved and names.scroll.picture == "registro_aberto" and not _open_door("salao"), "Reaberto: resolvido, e a porta ainda espera")
		_place(Vector2(28, 1))
		var someone := PortInteractable.new()
		someone.item_id = "vida_arquivista"
		someone.active = false
		someone.position = _at(Vector2(44, 5))
		world.actors.add_child(someone)
		_check(await _wait_until(func(): return _open_door("salao"), 2.0), "Com ele no mundo, abre sozinha (%d)" % turn)
		_check("A porta do Salão se abriu" in world.objective(), "E o objetivo acompanha: " + world.objective())
		_check(not _route(Vector2i(36, 5)).is_empty(), "E se passa por ela")
		someone.queue_free()
		await _settle(3)
	LifeHouse.sync_doors(world)
	_check(not _open_door("salao"), "Sem ele, fecha")
	world.store.data["defeated"].append("vida_arquivista")
	LifeHouse.sync_doors(world)
	_check(_open_door("salao"), "Vencido, fica aberta")


# ---------------------------------------------------------------- 4: saves

func _part_saves(first: int, last: int) -> void:
	# Cada etapa gravada pela torre, com o resto pela metade: [flags, coletados].
	var plates := ["vida_placa_luz", "vida_placa_estantes", "vida_placa_nomes"]
	var stages := [[[], []], [["vida_nomes"], []], [["vida_nomes"], ["vida_placa_nomes"]], [["vida_nomes"], plates],
		[["vida_nomes", "vida_khaemu"], plates], [["vida_nomes", "vida_khaemu"], plates + ["vida_registro"]], [[], plates + ["vida_registro"]]]
	for index in range(first, last):
		var path := "%s/etapa_%d.json" % [session_dir, index]
		await _reopen(path)
		for id in stages[index][0]: world.store.data["flags"][id] = true
		for id in stages[index][1]: world.store.collect(id, 0)
		_place(Vector2(8, 20))
		await _settle(3)
		LifeHouse.sync_doors(world)
		_mess_up()
		_place(Plan.MARKERS["vida_rest_spawn"])
		world.store.data["checkpoint"] = "vida_rest"
		_check(world.store.save_progress(), "Etapa %d gravada" % index)
		await _reopen(path)
		_check(LifeHouse.inside(world) and int(world.store.data["version"]) == 1, "Etapa %d: volta na torre, save versão 1" % index)
		_check_rooms("Etapa %d" % index, index >= 1, index >= 4)


## Saves das entregas 1 e 2 e o de antes da Casa: nada destas salas existe neles.
func _part_old_saves() -> void:
	var old := {"antes": [[], [], "hub"], "entrega 1": [[], [], "vida_rest"], "entrega 2": [["vida_luz_1", "vida_luz_2", "vida_estantes_1"], ["vida_placa_luz", "vida_placa_estantes"], "vida_rest"]}
	for id in old:
		var path := "%s/%s.json" % [session_dir, id.replace(" ", "_")]
		await _reopen(path)
		for flag in old[id][0]: world.store.data["flags"][flag] = true
		for one in old[id][1]: world.store.collect(one, 0)
		world.store.data["checkpoint"] = old[id][2]
		if old[id][2] == "vida_rest" and not "vida_rest" in world.store.data["towers"]: world.store.data["towers"].append("vida_rest")
		_check(world.store.save_progress(), "Save %s gravado" % id)
		await _reopen(path)
		_check(world.store.last_error == "" and LifeHouse.inside(world) == (id != "antes"), "Save %s abre: %s" % [id, world.store.last_error])
		_check_rooms("Save " + id, false, false)
		_check(not _open_door("registro") and not _open_door("salao"), "Save %s: portas fechadas" % id)
		_check("Ala dos Nomes" in LifeHouse.objective(world) or "e dos Nomes" in LifeHouse.objective(world), "Save %s: o objetivo pede a placa dos Nomes" % id)


## Uma plaquinha na mão, um nome já no encaixe e o Registro mexido.
func _mess_up() -> void:
	hero = world.player
	if not names.named:
		var loom := _plaque("taheret")
		names._pick(_plaque("senbi"))
		names._fit(0)
		names._pick(loom)
		_check(names.held == loom and names.fitted[0], "Uma encaixada e outra na mão")
	if not names.solved:
		names._turn(1)
		_check(names._push(1), "Uma estante a caminho")


func _check_rooms(title: String, names_done: bool, registry_done: bool) -> void:
	_check(names.named == names_done and names.fitted == [names_done, names_done, names_done] and names.held == -1, "%s: Ala dos Nomes %s" % [title, "resolvida" if names_done else "no começo"])
	for index in range(5):
		_check(names._on_table(index) == (not names_done or Rules.NAMES[index] in ["taheret", "khaemu"]), "%s: a plaquinha %d no lugar" % [title, index])
	var stand: Node = puzzles.stands["vida_placa_nomes"]
	_check((stand.bars <= 0.0) == names_done and puzzles.plates["vida_placa_nomes"].active == (names_done and not _has("vida_placa_nomes")), "%s: a placa e a grade" % title)
	_check(names.solved == registry_done and names.state == Rules.REGISTRY["solution" if registry_done else "start"] and names.slides.is_empty() and names.turning == [0.0, 0.0, 0.0], "%s: Registro %s %s" % [title, "resolvido" if registry_done else "no começo", names.state])
	_check(names.scroll.picture == ("registro_aberto" if registry_done else "registro_fechado") and (names.lit_name == "khaemu") == registry_done, "%s: o rolo e a luz" % title)
	for shelf in range(3):
		var tile: Vector2 = Layout.unproject(names.shelves[shelf].position) - Vector2(Plan.ORIGIN)
		_check(tile.distance_to(Vector2(Rules.registry_cell(shelf, names.state[3 + shelf]))) < .05, "%s: a estante %d está onde a regra diz" % [title, shelf])


# ---------------------------------------------------------------- 5: instantes ruins

func _part_moments(ways: Array) -> void:
	for how in ways:
		await _reopen("%s/instante_%s.json" % [session_dir, how])
		_open_registry()
		world.store.data["flags"].erase("vida_nomes")
		world.store.data["collected"].erase("vida_placa_nomes")
		_place(Vector2(8, 20))
		await _settle(4)
		LifeHouse.sync_doors(world)
		_mess_up()
		await _settle(5)
		await _go_away(how)
		_check_rooms("%s com a plaquinha na mão" % how, false, false)
		_check(not world.store.data["flags"].get("vida_nomes", false), "%s: nada foi gravado" % how)
		# Três certos e, logo em seguida, ir embora: fica.
		_place(Vector2(8, 20))
		await _settle(4)
		for step in _pairs():
			names._pick(step[0])
			names._fit(step[1])
		await _go_away(how)
		_check_rooms("%s com a ala recém-resolvida" % how, true, false)
		_check(not names._pick(0) and not names._give_back() and not names._fit(0), "%s: resolvida, não se mexe mais" % how)
		_check(world.store.collect("vida_placa_nomes", 0) and not world.store.collect("vida_placa_nomes", 0), "%s: a placa se pega uma vez só" % how)
		LifeHouse.sync_doors(world)
		# A luz a caminho de Khaemu ainda não resolveu nada; chegando, resolve.
		_place(Vector2(23, 8))
		await _settle(4)
		_solve_registry()
		await _wait_until(func(): return names.solved, 3.0)
		_check(names.solved, "%s: Khaemu responde" % how)
		await _go_away(how)
		_check_rooms("%s com o Registro recém-resolvido" % how, true, true)


func _part_rail() -> void:
	await _test_rail()
	await _test_panel()
	await _test_registry_shade()


## Quem está no trilho não é esmagado: a estante não sai, ou volta.
func _test_rail() -> void:
	await _reopen(session_dir + "/trilho.json")
	_open_registry()
	for shelf in range(3):
		var from: int = names.state[3 + shelf]
		var goal := Vector2(Rules.registry_cell(shelf, Rules.registry_other(shelf, from)))
		_place(goal)
		await _settle(4)
		_check(not names._push(shelf) and names.slides.is_empty(), "Com Senu no trilho, a estante %d não sai" % shelf)
		_place(Vector2(23, 8))
		await _settle(4)
		_check(names._push(shelf), "Livre, a estante %d sai" % shelf)
		await _settle(3)
		_place(goal)
		var clear := true
		for tick in range(90):
			await physics_frame
			clear = clear and not _crushed()
		_check(clear and names.slides.is_empty() and names.state[3 + shelf] == from, "Se ele entra no meio, a estante %d volta sem tocá-lo" % shelf)
	# Duas teclas no mesmo instante não contam duas vezes.
	_place(Vector2(23, 8))
	await _settle(4)
	_check(names._turn(0) and not names._turn(0) and names._push(0) and not names._push(0), "Uma peça que já anda não aceita outro toque")
	await _settle(60)
	_check(names.state[0] == "b" and names.state[3] == 28, "E chega ao lugar: %s" % [names.state])


## O painel devolve tudo, mesmo com peça a caminho ou alguém no trilho.
func _test_panel() -> void:
	var start: Array = Rules.REGISTRY["start"]
	var home := func(): return names.state == start and names._still() and not names._homing
	# Uma fora do lugar e outra a meio do giro.
	names._place_registry(false)
	names._refresh()
	_place(Vector2(23, 8))
	await _settle(4)
	_check(not names._start_over(), "No começo, o painel não faz nada")
	names._turn(0)
	await _settle(30)
	names._turn(1)
	await _settle(3)
	_check(names.panel_item in names._open and names._start_over() and not names._start_over(), "O painel aceita o pedido a meio do giro, uma vez só")
	_check(await _wait_until(home, 3.0), "E os três espelhos voltam: %s" % [names.state])
	# Uma estante ainda a sair.
	names._push(1)
	await _settle(4)
	_check(names._start_over(), "Aceita com a estante a caminho")
	_check(await _wait_until(home, 3.0), "Ela chega e volta: %s" % [names.state])
	# Alguém no trilho: espera, e termina quando ele sai.
	names._push(1)
	await _wait_until(func(): return names._still(), 3.0)
	_place(Vector2(Rules.registry_cell(1, 25)))
	await _settle(4)
	names._turn(2)
	await _settle(30)
	_check(names._start_over(), "Aceita com Senu no trilho")
	await _settle(60)
	_check(names._homing and names.state == ["a", "b", "b", 27, 26, 6] and not _crushed(), "A estante espera por ele: %s" % [names.state])
	_place(Vector2(23, 8))
	_check(await _wait_until(home, 3.0), "Ele sai e ela volta: %s" % [names.state])
	# Outra peça tocada no meio desfaz o pedido, e o painel volta a responder.
	names._push(1)
	await _wait_until(func(): return names._still(), 3.0)
	_place(Vector2(Rules.registry_cell(1, 25)))
	await _settle(4)
	_check(names._start_over() and names._homing and names.use(names.glass_items[0]) and not names._homing, "Tocar noutra peça desfaz o pedido")
	_place(Vector2(23, 8))
	await _settle(60)
	_check(names.state == ["b", "b", "b", 27, 26, 6] and names.panel_item in names._open, "Nada volta sozinho: %s" % [names.state])
	_check(names._start_over() and await _wait_until(home, 3.0), "E o painel ainda devolve tudo")


## A sombra da morte debaixo de uma peça: só a figura muda de lugar.
func _test_registry_shade() -> void:
	var path := session_dir + "/sombra.json"
	await _reopen(path)
	_open_registry()
	var fell := _at(Vector2(25, 5))
	world.store.data["shade"] = {"x": snappedf(fell.x, .01), "y": snappedf(fell.y, .01), "room": "archive", "fragments": 3, "coins": 20}
	world.store.data["checkpoint"] = "vida_rest"
	_check(world.store.save_progress(), "Sombra gravada")
	await _reopen(path)
	var shade := DeathShade.node(world)
	_check(shade != null, "A sombra espera na sala")
	if shade == null:
		return
	var tile := Vector2i((Layout.unproject(shade.position) - Vector2(Plan.ORIGIN)).round())
	_check(not Rules.registry_taken(names.state).has(tile) and _free(Vector2(tile)), "Fora de baixo da estante: %s" % tile)
	_check(absf(world.store.data["shade"]["x"] - fell.x) < .1, "E o registro dela não muda")
	_place(Vector2(21, 5))
	await _settle(3)
	_check(not _route(tile).is_empty(), "Senu chega até ela")


# ---------------------------------------------------------------- 6: nicho, textos, caderno

func _part_niche() -> void:
	var path := session_dir + "/nicho.json"
	await _reopen(path)
	_place(Vector2(14, 20))
	await _settle(4)
	_check(not names.page.visible and not names.page_item.active and not names.chest_item.active, "Antes do Ren, o Nicho não mostra nem oferece nada")
	_check(_route(Vector2i(21, 19)).is_empty(), "E não se entra")
	_flag("vida_ren")
	await _settle(3)
	_check(names.page.visible and names.page_item.active and names.chest_item.active, "Aberto, a página e a caixinha estão lá")
	for item in [names.page_item, names.chest_item]:
		for other in get_nodes_in_group("interactables"):
			if other != item and other.active:
				_check(other.position.distance_to(item.position) > 43.0, "%s não disputa o E com %s" % [item.item_id, other.item_id])
	_check(await _reach(Names.NICHE_PAGE, "vida_nicho_diario") and _has("vida_nicho_diario"), "Senu lê a página de Iri")
	_check(world.hud.dialog_title == Names.PAGE[0] and world.hud.dialog_body == Names.PAGE[1], "Com o texto do desenho")
	await _close()
	_check(not names.page.visible and not names.page_item.active and not names._read_page(), "E a guarda: a folha sai da mesa")
	var coins := int(world.store.data["coins"])
	_check(await _reach(Names.NICHE_CHEST, "vida_nicho_obolos") and _has("vida_nicho_obolos"), "Abre a caixinha")
	_check(int(world.store.data["coins"]) == coins + Names.NICHE_COINS, "E recebe os óbolos")
	_check(not names._open_chest() and int(world.store.data["coins"]) == coins + Names.NICHE_COINS and names.chest.picture == "cofre_nicho_aberto", "Uma vez só")
	_check(await _reach(Plan.READINGS["nicho"][0], "vida_ler_nicho"), "O canto do escriba ainda se lê")
	await _close()
	world.store.data["checkpoint"] = "vida_rest"
	_check(world.store.save_progress(), "Nicho gravado")
	await _reopen(path)
	_check(not names.page.visible and names.chest.picture == "cofre_nicho_aberto" and not names.chest_item.active, "Reaberto, continua vazio")
	_test_book()
	_test_lines()


func _note(id: String) -> Dictionary:
	return Notes.ENTRIES.filter(func(entry): return entry["id"] == id)[0]


func _test_book() -> void:
	var data := {"flags": {}, "collected": [], "defeated": [], "visited": []}
	for id in ["casa_da_vida", "estelas", "pagina_iri"]:
		_check(not Notes.unlocked(_note(id), data), "Trancada no começo: " + id)
	var blanks := Notes.blanks(data)
	for index in range(5):
		data["flags"][Plan.STELAE[index][0]] = true
		var text := "\n".join(Notes.written(_note("estelas"), data)["text"])
		for other in range(5):
			_check((Plan.STELAE[other][3] in text) == (other <= index), "O caderno só guarda o que foi lido (%d, %d)" % [index, other])
		_check(not "Khaemu" in text, "E não entrega o nome que falta")
	data["collected"] = ["vida_nicho_diario"]
	_check(Notes.blanks(data) == blanks, "Folhas soltas não preenchem o capítulo")
	_check(Names.PAGE[1] in "\n".join(Notes.written(_note("pagina_iri"), data)["text"]), "A página de Iri está inteira no caderno")
	data["collected"].append("vida_registro")
	_check(Notes.blanks(data) == blanks - 1, "A Anotação IX é do capítulo")
	_check(_note("casa_da_vida")["title"] == Names.SCROLL_OPEN[0] and not "verdadeiro" in Names.SCROLL_OPEN[0], "O rolo e a Anotação IX têm o mesmo título, que não afirma o que Senu duvida")
	var before := "\n".join(Notes.written(_note("casa_da_vida"), data)["text"])
	data["defeated"] = ["vida_arquivista"]
	var after := "\n".join(Notes.written(_note("casa_da_vida"), data)["text"])
	_check(not "Escreve o que" in before and "Escreve o que eu não pude." in after, "A fala do Arquivista só entra depois dele")


## Ninguém é acusado, e a resposta não sai antes da hora.
func _test_lines() -> void:
	var said: Array = Names.THINGS + [Names.WRONG_NAME, Names.EMPTY_SOCKET, Names.SCROLL_SHUT[1], Names.SCROLL_OPEN[1], Names.PAGE[1]] + Plan.STELAE.map(func(stela): return stela[3])
	for text: String in said:
		for word in ["reescreveu", "culpa", "Khaemu", "em breve", "entrega"]:
			_check(not word in text, "Fala sem “%s”: %s" % [word, text])
	for text: String in Names.THINGS + [Names.EMPTY_SOCKET]:
		for who in Names.CALLED.values() + ["remador", "ferreiro", "padeira", "tecelã"]:
			_check(not who in text, "Os pertences não dizem o nome: " + text)
	# Aspas só no que está escrito ou é dito: isto é narração.
	for text: String in Names.THINGS + [Names.WRONG_NAME, Names.EMPTY_SOCKET, Names.SCROLL_SHUT[1], Names.SCROLL_OPEN[1], Names.WRONG_LIGHT, Names.RIGHT_LIGHT]:
		_check(not "“" in text and not "”" in text, "Narração sem aspas: " + text)
	_check("pátio" in Plan.READINGS["nomes"][3], "A inscrição da ala aponta as estelas")
	# Da mesa só se tira o nome: a ordem, o rótulo e a forma das plaquinhas não dizem de quem é o túmulo.
	var row := Rules.NAMES.filter(func(who): return Rules.COFFINS.any(func(coffin): return coffin["name"] == who))
	var tombs := Rules.COFFINS.map(func(coffin): return coffin["name"])
	for index in range(3):
		_check(row[index] != tombs[index], "Na mesa, %s não está no lugar do seu sarcófago" % row[index])
	var stones := Plan.STELAE.map(func(stela): return Names.CALLED.keys().filter(func(who): return Names.CALLED[who] in stela[2]))
	_check(row != stones.filter(func(who): return not who.is_empty() and who[0] in tombs).map(func(who): return who[0]), "Nem na ordem das estelas")
	for index in range(5):
		_check(names.plaque_items[index].label == "Pegar a plaquinha de " + Names.CALLED[Rules.NAMES[index]], "O convite diz só o nome")
		var art := Names.Kit.art("nome_" + Rules.NAMES[index])
		var first := Names.Kit.art("nome_" + Rules.NAMES[0])
		_check(art["pivot"] == first["pivot"] and art["texture"].get_image().get_used_rect() == first["texture"].get_image().get_used_rect(), "As cinco plaquinhas têm a mesma forma")


# ---------------------------------------------------------------- 15: o convite e a escolha

## Um retângulo do mundo na janela, nas contas do convite (que se mede a partir do canto do HUD).
func _on_screen(area: Rect2, f: float) -> Rect2:
	var spot := func(at: Vector2) -> Vector2: return (world.world_to_ui(at) - world.hud._offset) / world.hud._factor * 2.0 * f
	var from: Vector2 = spot.call(area.position)
	return Rect2(from, spot.call(area.end) - from)


## O convite que está na tela agora não tapa nada do que se precisa ver.
func _check_prompt(where: String) -> void:
	var prompt: Control = world.hud._interaction_prompt
	if world.nearest == null:
		return
	prompt._target = world.nearest
	prompt._caption = world.nearest.label
	var plan: Dictionary = prompt.layout()
	var part: String = world.nearest.get("part") if "part" in world.nearest else "espelho"
	for area: Rect2 in names.uncovered(part):
		_check(not plan["rect"].intersects(_on_screen(area, plan["f"]).grow(-1.0)), "%s: “%s” não tapa %s" % [where, world.nearest.label, area])
	_check(Rect2(0, 0, 1280, 720).encloses(plan["rect"]), "%s: “%s” cabe na tela" % [where, world.nearest.label])


func _stand(tile: Vector2) -> void:
	_place(tile)
	hero.get_node("IsometricCamera").reset_smoothing()
	await _settle(3)
	await process_frame


func _part_prompts() -> void:
	root.size = Vector2i(1280, 720)
	await _reopen(session_dir + "/convite.json")
	await _test_choice()
	# Com cada plaquinha na mão, diante de cada encaixe e de volta à mesa; e os pertences.
	for index in range(5):
		names._pick(index)
		for coffin in range(3):
			await _stand(Rules.COFFINS[coffin]["socket"] + Vector2(-.3, .9))
			_check(_near() == "vida_encaixe_%d" % coffin, "Diante do encaixe %d" % coffin)
			_check_prompt("Na mão %d, encaixe %d" % [index, coffin])
		for side in [23.0, 20.9]:
			await _stand(Vector2(8.5, side))
			_check(_near() == "vida_mesa_0", "De volta à mesa")
			_check_prompt("Na mão %d, mesa %.1f" % [index, side])
		names._give_back()
	for coffin in range(3):
		await _stand(Rules.COFFINS[coffin]["at"] + Vector2(.2, .9))
		_check_prompt("Pertences %d" % coffin)
	await _test_registry_prompts()


## De qualquer lado e olhando para qualquer lado, o E pega a plaquinha mais próxima do corpo; e o
## convite dela não tapa nenhuma das cinco.
func _test_choice() -> void:
	var seen := {}
	var spots := 0
	for side in [20.9, 21.2, 22.8, 23.0, 23.2]:
		for step in range(13):
			var tile := Vector2(7.3 + step * .2, side)
			if not _free(tile):
				continue
			await _stand(tile)
			hero.facing = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN][step % 4]
			await _settle(2)
			if not _near().begins_with("vida_nome_"):
				continue
			spots += 1
			var got := int(_near().trim_prefix("vida_nome_"))
			seen[got] = true
			var gaps := range(5).map(func(index): return hero.position.distance_to(_at(names._seat(index))))
			var body := range(5).map(func(index): return puzzles.local_tile(hero.position).distance_to(names._seat(index)))
			_check(body[got] <= body.min() + .001, "Em %s escolhe a mais próxima: %d %s" % [tile, got, gaps])
			_check_prompt("Mesa %s" % tile)
	print("MESA lugares=%d plaquinhas=%s" % [spots, seen.keys()])
	_check(seen.size() == 5 and spots > 40, "As cinco se alcançam em volta da mesa (%d lugares)" % spots)


func _test_registry_prompts() -> void:
	_open_registry()
	var tried := {}
	for state in [Rules.REGISTRY["start"], Rules.REGISTRY["solution"], ["a", "a", "a", 28, 26, 5], ["b", "a", "b", 28, 25, 5]]:
		_show_registry(state)
		names._refresh()
		var spots := {}
		for tile in Rules.REGISTRY["mirrors"] + range(3).map(func(shelf): return Rules.registry_cell(shelf, state[3 + shelf])) + [Rules.PANEL]:
			for step: Vector2i in STEPS:
				spots[tile + step] = true
		for spot: Vector2i in spots:
			if not Plan.tiles().has(spot + Plan.ORIGIN) or not _free(Vector2(spot)):
				continue
			await _stand(Vector2(spot))
			if world.nearest != null:
				tried[_near()] = true
				_check_prompt("Registro %s em %s" % [state, spot])
	for spot in [Vector2(26.4, 1.6), Rules.SCROLL + Vector2(0, 1)]:
		await _stand(spot)
		tried[_near()] = true
		_check_prompt("Registro em %s" % spot)
	# Com uma estante escolhida, a vizinha que tapa o trilho dela fica transparente.
	_show_registry(Rules.REGISTRY["start"])
	names._refresh()
	await _stand(Vector2(24, 5))
	hero.facing = Vector2(1, .5).normalized()
	await _settle(20)
	_check(_near() == "vida_estante_1" and names.shelves[2].modulate.a < .5 and names.shelves[1].modulate.a == 1.0 and names.shelves[0].modulate.a == 1.0, "Escolhida a segunda estante, a terceira deixa ver o trilho (%s)" % _near())
	_check(names.shelves[2].ways == {-1: 0, 1: 0} and names.shelves[1].ways[1] == 2, "E a seta dela não se confunde com o destino")
	await _stand(Vector2(26, 6))
	hero.facing = Vector2(1, .5).normalized()
	await _settle(20)
	_check(_near() == "vida_estante_2" and names.shelves[2].modulate.a == 1.0, "A própria escolhida fica inteira (%s)" % _near())
	await _stand(Vector2(23, 8))
	await _settle(20)
	_check(names.shelves.all(func(shelf): return shelf.modulate.a == 1.0) and names.shelves[2].ways[-1] == 2, "Longe, tudo volta a ser opaco e com seta")
	print("REGISTRO convites=%s" % [tried.keys()])
	_check(tried.size() == 9 and not tried.has(""), "Todas as peças do Registro deram o seu convite: %s" % [tried.keys()])


# ---------------------------------------------------------------- 16: a sombra e as portas

## Sem as três placas, a sombra (tecla V) não atravessa a porta do Registro nem a abre, e o corpo não
## sai do lugar; sem o nome, o mesmo no Salão.
func _part_doors() -> void:
	await _reopen(session_dir + "/portas.json")
	for soul in ["ren", "sheut"]: Souls.grant(world.store.data, soul)
	_two_plates()
	await create_timer(.5).timeout
	await _try_door("registro", 19.5)
	_open_registry()
	_check(_open_door("registro"), "Com as três placas, abre")
	await _try_door("salao", 34.5)


func _try_door(id: String, line: float) -> void:
	var door: Node = world.get_meta("life_house_doors")[id]["door"]
	var item: Node = world.get_meta("life_house_doors")[id]["item"]
	_check(not door.opened and not door.get_node("Barrier").disabled, "%s fechada" % id)
	_check(not door.is_in_group(Sheut.BARS) and not door.is_in_group(Sheut.BRINKS) and not item.is_in_group(Sheut.TARGETS), "%s não é grade nem alvo da sombra" % id)
	var before := JSON.stringify([world.store.data["flags"], world.store.data["collected"]])
	var sheut: Node = Sheut.of(world)
	var farthest := -INF
	# As três fileiras da passagem, os dois cantos em diagonal e a parede ao lado.
	for run in [[Vector2(-1.3, 4), Vector2(1, 0)], [Vector2(-1.3, 5), Vector2(1, 0)], [Vector2(-1.3, 6), Vector2(1, 0)], [Vector2(-1, 5), Vector2(1, -1)], [Vector2(-1, 5), Vector2(1, 1)], [Vector2(-.7, 5), Vector2(1, -.25)]]:
		var from := Vector2(line + run[0].x, run[0].y)
		_place(from)
		await _settle(4)
		sheut.cooldown = 0.0
		var refused: String = sheut.refusal()
		await _key("soul_shadow")
		# Com o mundo recém-aberto, a tecla pode chegar alguns quadros depois.
		await _wait_until(func(): return is_instance_valid(sheut.shadow), .5)
		_check(is_instance_valid(sheut.shadow) and sheut.state == Sheut.State.SHADOW, "%s: V solta a sombra em %s (%s)" % [id, from, refused])
		if not is_instance_valid(sheut.shadow):
			continue
		var way: Vector2 = run[1]
		var push := Vector2((way.x - way.y) * 32.0, (way.x + way.y) * 16.0 / Sheut.ISO_Y).normalized()
		for pair in [["move_right", push.x], ["move_left", -push.x], ["move_down", push.y], ["move_up", -push.y]]:
			if pair[1] > 0.0: Input.action_press(pair[0], pair[1])
		var moved := 0.0
		for tick in range(66):
			await physics_frame
			if not is_instance_valid(sheut.shadow): break
			var tile: Vector2 = Layout.unproject(sheut.shadow.global_position) - Vector2(Plan.ORIGIN)
			farthest = maxf(farthest, tile.x)
			moved = maxf(moved, tile.distance_to(from))
			if tick == 40: await _key("interact")
		_halt()
		_check(moved > .25, "%s: a sombra andou até a porta (%.2f)" % [id, moved])
		_check(not door.opened and sheut.state != Sheut.State.PROMISE, "%s: nem a sombra nem o E dela a abrem" % id)
		if sheut.state == Sheut.State.SHADOW: await _key("soul_shadow")
		await _settle(24)
		_check(hero.position.distance_to(_at(from)) < 2.0 and not is_instance_valid(sheut.shadow), "%s: a sombra volta e o corpo ficou onde estava" % id)
	print("PORTA %s: a sombra chegou a x=%.2f; a folha está em %.1f" % [id, farthest, line])
	_check(farthest > line - .6 and farthest < line, "%s: a sombra encosta na porta e para" % id)
	_check(JSON.stringify([world.store.data["flags"], world.store.data["collected"]]) == before, "%s: nada mudou no registro" % id)
	_check(_route(Vector2i(int(line + 1.5), 5)).is_empty(), "%s: o corpo também não passa" % id)
