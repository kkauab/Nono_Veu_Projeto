extends SceneTree
## Casa da Vida, entrega 2: enigmas da Ala da Luz e da Ala das Estantes no mundo real
## (docs/CASA_DA_VIDA.md, seção 3). Uma parte por vez com --parte=1 a 11; sem o argumento, todas.
##   1: busca em largura com as peças do jogo (nada prende Senu)
##   2: um robô anda e aperta as teclas de verdade na Ala da Luz, e tenta quebrá-la
##   3 e 8: o mesmo na Ala das Estantes; quem está no trilho e as tentativas de quebrar
##   4 e 5: falas, saves e recarga em cada etapa
##   6: o pano e cada arma, a seta, a alavanca e o caminho que se abre sozinho
##   7, 9, 10 e 11: save anterior à Casa, o Ren e o íbis; morrer em cada etapa; sair e morrer nos
##      instantes ruins; viajar neles
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Puzzles = preload("res://scripts/world/life_house_puzzles.gd")
const Rules = preload("res://scripts/world/life_house_puzzle_rules.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Gallery = preload("res://scripts/world/names_gallery.gd")
const TowerTravel = preload("res://scripts/world/tower_travel.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const STEPS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const TICK := 1.0 / 60.0

var checks := 0
var failures: Array[String] = []
var world: Node2D
var puzzles: Node
var hero: Node2D
var session_dir := ""
var _finished := false


func _init() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _finish(status: String) -> void:
	if _finished:
		return
	_finished = true
	for failure in failures:
		print("FAIL ", failure)
	print("LIFE_HOUSE_PUZZLES_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(600.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE life house puzzles test needs the real world; append -- --qa")
		quit(1)
		return
	var part := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parte="):
			part = int(arg.trim_prefix("--parte="))
	session_dir = "user://qa/life_house_puzzles_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	if part in [0, 1]:
		await _reopen(session_dir + "/world.json")
		await _test_light_search()
		await _test_shelf_search()
	if part in [0, 2]:
		await _reopen(session_dir + "/luz.json")
		await _test_first_light()
		await _test_second_light()
		await _test_break_light()
	if part in [0, 3]:
		await _reopen(session_dir + "/estantes.json")
		await _test_first_shelf()
		await _test_second_shelves()
	if part in [0, 8]:
		await _test_people()
		await _test_break_shelves()
	if part in [0, 4]:
		await _reopen(session_dir + "/falas.json")
		_test_words()
		await _test_reload(0, 3)
	if part in [0, 5]:
		await _test_reload(3, 7)
	if part in [0, 6]:
		await _reopen(session_dir + "/consertos.json")
		_check(not Rules._safe.is_empty(), "A conta de quem ficaria preso já está feita quando o mundo abre")
		_test_furniture()
		await _test_cloth()
		await _test_arrow()
		await _test_open_way()
		await _test_lever()
	if part in [0, 7]:
		await _test_old_save()
		await _test_voice_and_ibis()
	if part in [0, 9]:
		await _test_die_each_stage()
	if part in [0, 10]:
		await _test_bad_moments(["sair", "morrer"])
	if part in [0, 11]:
		await _test_bad_moments(["viajar"])
	_finish("ok")


# ---------------------------------------------------------------- apoio

func _reopen(path: String) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await process_frame
		await process_frame
	world = MainScene.instantiate()
	world.qa_save_path = path
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	puzzles = Puzzles.of(world)
	hero = world.player
	await _settle(4)


func _settle(frames := 4) -> void:
	for index in range(frames):
		await physics_frame


func _at(tile: Vector2) -> Vector2:
	return Layout.iso(Plan.at(tile))


func _here() -> Vector2:
	return Layout.unproject(hero.position) - Vector2(Plan.ORIGIN)


func _place(tile: Vector2) -> void:
	hero.reset_at(_at(tile))
	hero.controls_enabled = true
	hero.heal_full()


func _free(tile: Vector2) -> bool:
	return not hero.test_move(Transform2D(0, _at(tile)), Vector2(.1, .1))


func _open_door(id: String) -> bool:
	return world.get_meta("life_house_doors")[id]["door"].opened


func _flag(id: String, value := true) -> void:
	world.store.data["flags"][id] = value
	LifeHouse.sync_doors(world)


func _wait_until(condition: Callable, seconds: float) -> bool:
	for index in range(int(seconds * 60.0)):
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func _still() -> bool:
	return puzzles.move.is_empty() and puzzles._queue.is_empty()


# ---------------------------------------------------------------- o robô

func _press(action: String, value: bool) -> void:
	if value and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not value and Input.is_action_pressed(action):
		Input.action_release(action)


func _halt() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down", "sprint"]:
		_press(action, false)


## Uma tecla de verdade, como evento.
func _key(action: String) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var down: InputEventKey = event.duplicate()
			down.pressed = true
			Input.parse_input_event(down)
			await _settle(3)
			var up: InputEventKey = event.duplicate()
			up.pressed = false
			Input.parse_input_event(up)
			await physics_frame
			return
	_check(false, "%s tem tecla" % action)


## Os tiles por onde o corpo de Senu passa agora, a partir de onde ele está.
func _route(to: Vector2i) -> Array:
	var start := Vector2i(_here().round())
	var from := {start: start}
	var queue := [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		if tile == to:
			break
		for step: Vector2i in STEPS:
			var next := tile + step
			if from.has(next) or not Plan.tiles().has(next + Plan.ORIGIN) or not _free(Vector2(next)) \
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


## Anda com as teclas até o tile, sem atravessar nada.
func _walk(to: Vector2i, seconds := 20.0) -> bool:
	var route := _route(to)
	if route.is_empty():
		_halt()
		return false
	var left := seconds
	for tile in route:
		while hero.position.distance_to(_at(Vector2(tile))) > 5.0:
			var gap := _at(Vector2(tile)) - hero.position
			_press("move_right", gap.x > 2.5)
			_press("move_left", gap.x < -2.5)
			_press("move_down", gap.y > 2.5)
			_press("move_up", gap.y < -2.5)
			await physics_frame
			left -= TICK
			if left < 0.0:
				_halt()
				return false
	_halt()
	await _settle(2)
	return true


## Um passo curto na direção do tile, só para virar Senu.
func _face(tile: Vector2) -> void:
	var gap := _at(tile) - hero.position
	_press("move_right", gap.x > 4)
	_press("move_left", gap.x < -4)
	_press("move_down", gap.y > 4)
	_press("move_up", gap.y < -4)
	await _settle(3)
	_halt()
	await _settle(2)


## Aperta E e diz em que item Senu tocou.
func _touch() -> String:
	await _settle(2)
	var id: String = world.nearest.item_id if world.nearest != null else ""
	await _key("interact")
	return id


# ---------------------------------------------------------------- busca: luz

func _show_state(puzzle: int, sides: Array, covered: bool) -> void:
	var light: Dictionary = puzzles.lights[puzzle]
	puzzles._place_light(puzzle, false)
	light["sides"] = sides.duplicate()
	for index in range(sides.size()):
		light["covered"][index] = covered and Rules.LIGHTS[puzzle]["mirrors"][index][2]
	puzzles._show_mirrors(puzzle)
	puzzles._retrace(puzzle)


## Todos os estados de cada enigma da luz, a partir do começo, um toque por vez; a vitória é o que
## o jogo dá por vitória. O pano só sai uma vez: por isso a busca separa coberto e descoberto.
func _test_light_search() -> void:
	_place(Vector2(3, -6))
	await _settle(3)
	for puzzle in range(2):
		var data: Dictionary = Rules.LIGHTS[puzzle]
		var start: Array = data["mirrors"].map(func(spec): return spec[1])
		var veil: bool = data["mirrors"].any(func(spec): return spec[2])
		var key := func(sides, covered): return "".join(sides) + ("*" if covered else "")
		var depth := {key.call(start, veil): 0}
		var next_of := {}
		var wins := {}
		var queue := [[start, veil]]
		while not queue.is_empty():
			var node: Array = queue.pop_front()
			var name: String = key.call(node[0], node[1])
			_show_state(puzzle, node[0], node[1])
			var light: Dictionary = puzzles.lights[puzzle]
			next_of[name] = []
			for step in light["path"]:
				var tile: Vector2i = step["tile"]
				_check(Plan.tiles().has(tile + Plan.ORIGIN) and not Plan.inner_walls().has(tile), "%s: a luz só corre no chão aberto (%s)" % [name, tile])
				for index in range(node[0].size()):
					if tile == data["mirrors"][index][0] and step["to"] != Vector2i.ZERO:
						_check(step["to"] != step["from"] and step["to"] != -step["from"], "%s: o espelho quebra a luz em ângulo reto" % name)
			if light["end"] == "olho":
				wins[name] = depth[name]
				continue
			for index in range(node[0].size()):
				var after := [node[0].duplicate(), node[1]]
				if node[1] and data["mirrors"][index][2]:
					after[1] = false
				else:
					after[0][index] = "b" if node[0][index] == "a" else "a"
				var there: String = key.call(after[0], after[1])
				next_of[name].append(there)
				if not depth.has(there):
					depth[there] = depth[name] + 1
					queue.append(after)
		var least: int = wins.values().min()
		var stuck := _stuck(next_of, wins)
		print("LUZ %d estados=%d vencem=%d minimo=%d presos=%d" % [puzzle + 1, depth.size(), wins.size(), least, stuck.size()])
		_check(stuck.is_empty(), "Luz %d: nenhum estado prende: %s" % [puzzle + 1, stuck])
		_check(least == [2, 4][puzzle], "Luz %d: mínimo de toques" % (puzzle + 1))
		_check(depth.size() == [4, 24][puzzle] and wins.size() == 1, "Luz %d: todos os estados visitados, e um só vence" % (puzzle + 1))
		# Girar todos uma vez, sem olhar, não resolve a segunda.
		_show_state(puzzle, start.map(func(side): return "b" if side == "a" else "a"), false)
		_check((puzzles.lights[puzzle]["end"] == "olho") == (puzzle == 0), "Luz %d: girar todos sem olhar" % (puzzle + 1))
		puzzles._place_light(puzzle, false)
	# Cada espelho se alcança a pé, com as mãos no E.
	_flag("vida_luz_1")
	await _settle(4)
	for puzzle in range(2):
		for spec in Rules.LIGHTS[puzzle]["mirrors"]:
			_check(STEPS.any(func(step): return not _route(spec[0] + step).is_empty()), "Senu chega ao espelho %s" % spec[0])


## Os nós de onde não se chega a vitória nenhuma.
func _stuck(next_of: Dictionary, wins: Dictionary) -> Array:
	var good := {}
	for name in wins:
		good[name] = true
	var changed := true
	while changed:
		changed = false
		for name in next_of:
			if not good.has(name) and next_of[name].any(func(there): return good.has(there)):
				good[name] = true
				changed = true
	return next_of.keys().filter(func(name): return not good.has(name))


# ---------------------------------------------------------------- busca: estantes

func _set_shelves(state: Array) -> void:
	puzzles._stop_shelves()
	for shelf in range(state.size()):
		puzzles._place_shelf(shelf, state[shelf])


func _zone_key(state: Array, zone: Dictionary) -> String:
	var tiles := zone.keys()
	tiles.sort()
	return "%s@%s" % [state.slice(1), tiles[0]]


## Cada estado das estantes com cada lugar de Senu, com os corpos do jogo: empurra de verdade e
## confere o destino, o que ficou aberto e que Senu continua solto. Os empurrões vêm da busca nas
## regras; o alcance vem do corpo de Senu.
func _test_shelf_search() -> void:
	_flag("vida_estantes_1")
	await _settle(4)
	var start: Array = Rules.start_state()
	start[0] = Rules.SHELVES[0]["solved"]
	var zone := Rules.region(start, Vector2i(15, -8))
	var first := _zone_key(start, zone)
	var depth := {first: 0}
	var next_of := {}
	var wins := {}
	var levers := 0
	var states := {}
	var queue := [[start, zone]]
	while not queue.is_empty():
		var node: Array = queue.pop_front()
		var name := _zone_key(node[0], node[1])
		states[node[0]] = true
		next_of[name] = []
		_set_shelves(node[0])
		await physics_frame
		await physics_frame
		await _compare_floor(name, node[0], node[1])
		_check(node[1].keys().all(func(tile): return Rules.safe_tiles(node[0]).has(tile)), "%s: dali se volta à entrada" % name)
		if STEPS.any(func(step): return node[1].has(Rules.PLATE_SHELF + step)):
			wins[name] = depth[name]
		for push in Rules.pushes(node[0], node[1]):
			if push["shelf"] == 0:
				continue
			var done: Array = await _push_for_real(name, node[0], push)
			var after := Rules.moved(node[0], push["shelf"], push["at"])
			_check(done == after, "%s: empurrão de %s leva a %s (deu %s)" % [name, push, after, done])
			var there := [after, Rules.region(after, push["from"])]
			_check(not there[1].is_empty(), "%s: Senu continua no chão livre" % name)
			var key := _zone_key(there[0], there[1])
			next_of[name].append(key)
			if not depth.has(key):
				depth[key] = depth[name] + 1
				queue.append(there)
		if STEPS.any(func(step): return node[1].has(Rules.LEVER + step)) and node[0] != start:
			levers += 1
			var now: Array = node[0]
			for step in Rules.way_to(node[0], start):
				now = Rules.moved(now, step[0], step[1])
			_check(now == start, "%s: a alavanca leva ao começo" % name)
			next_of[name].append(first)
	var stuck := _stuck(next_of, wins)
	print("ESTANTES 2 estados=%d nós=%d vencem=%d minimo=%d presos=%d com_alavanca=%d" % [states.size(), depth.size(), wins.size(), wins.values().min(), stuck.size(), levers])
	_check(stuck.is_empty(), "Estantes 2: nenhum estado prende: %s" % [stuck])
	_check(wins.values().min() == 5, "Estantes 2: mínimo de cinco empurrões")
	_check(_stuck(next_of.duplicate(), {first: 0}).is_empty(), "Estantes 2: de todo estado se volta ao começo")
	_set_shelves(start)
	await _settle(2)


## O chão das regras é o chão do corpo de Senu.
func _compare_floor(name: String, state: Array, zone: Dictionary) -> void:
	_place(Vector2(zone.keys()[0]))
	await physics_frame
	var wrong := []
	for tile in Rules.floor_tiles(state):
		if tile == Rules.PLATE_SHELF:
			continue
		for step in [Vector2i.RIGHT, Vector2i.DOWN]:
			var next: Vector2i = tile + step
			if next == Rules.PLATE_SHELF or not Plan.tiles().has(next + Plan.ORIGIN) or Plan.tiles()[next + Plan.ORIGIN] != "vida_estantes" or next == Rules.LEVER:
				continue
			var open: bool = not hero.test_move(Transform2D(0, _at(Vector2(tile))), _at(Vector2(next)) - _at(Vector2(tile)))
			if open and not Rules.floor_tiles(state).has(next):
				wrong.append([tile, next])
	_check(wrong.is_empty(), "%s: Senu não passa por dentro de uma estante: %s" % [name, wrong])


## Senu no tile, o E no item certo, e a estante anda até parar.
func _push_for_real(name: String, state: Array, push: Dictionary) -> Array:
	_set_shelves(state)
	_place(Vector2(push["from"]))
	var shelf: int = push["shelf"]
	var cells: Array = Rules.cells(shelf, state[shelf])
	cells.sort_custom(func(a, b): return a.distance_squared_to(push["from"]) < b.distance_squared_to(push["from"]))
	hero.facing = (_at(Vector2(cells[0])) - hero.position).normalized()
	await physics_frame
	await physics_frame
	var item = puzzles.shelf_items[shelf]
	_check(item.active and hero.position.distance_to(item.position) < 43.0, "%s: %s alcança a estante %d" % [name, push["from"], shelf])
	# No tile do meio Senu escolhe a metade; a busca vê as duas.
	var way := signi(push["at"] - state[shelf])
	if Rules.push(state, shelf, puzzles._away.get(shelf, 0)) != push["at"]:
		puzzles._away[shelf] = way
	if not puzzles._push(shelf):
		return []
	var body_free := true
	for tick in range(400):
		if puzzles.move.is_empty():
			break
		await physics_frame
		body_free = body_free and not _crushed()
	_check(body_free, "%s: a estante %d não toca Senu" % [name, shelf])
	return puzzles.state.duplicate()


# ---------------------------------------------------------------- falas e saves

func _test_words() -> void:
	var fresh := {"flags": {}, "collected": [], "defeated": []}
	var said := [LifeHouse.objective(world)]
	for entry in Plan.DOORS: said.append(entry["text"][1])
	for id in Plan.READINGS: said.append(Plan.READINGS[id][3])
	for text: String in said + [Plan.objective(fresh, true)]:
		for word in ["dormem", "despert"]:
			_check(not word in text, "Fala sem “%s”: %s" % [word, text])
	_check(LifeHouse.awake(world), "Com placas no mundo, a Casa está desperta")
	_check("Luz" in said[0] and "Estantes" in said[0] and "Nomes" in said[0], "O objetivo pede as três placas: " + said[0])


## Cada etapa gravada pela torre e reaberta: o resolvido volta resolvido, o resto no começo.
func _test_reload(first: int, last: int) -> void:
	var stages := [[], ["vida_luz_1"], ["vida_luz_1", "vida_placa_luz"], ["vida_estantes_1"], ["vida_estantes_1", "vida_placa_estantes"],
		["vida_luz_1", "vida_luz_2"], ["vida_luz_1", "vida_placa_luz", "vida_estantes_1", "vida_placa_estantes"]]
	for index in range(first, last):
		var done: Array = stages[index]
		var path := "%s/etapa_%d.json" % [session_dir, index]
		await _reopen(path)
		for id in done:
			if id.begins_with("vida_placa"): world.store.collect(id, 0)
			else: world.store.data["flags"][id] = true
		# Pela metade: um espelho virado e uma estante fora do lugar, que não podem ir para o save.
		_place(Vector2(3, -6))
		await _settle(3)
		LifeHouse.sync_doors(world)
		if not "vida_placa_luz" in done and not "vida_luz_2" in done: puzzles._touch_mirror(1, 0)
		if not "vida_placa_estantes" in done: puzzles._place_shelf(1, -15)
		await _settle(20)
		world.store.data["checkpoint"] = "vida_rest"
		_check(world.store.save_progress(), "Etapa %d gravada" % index)
		await _reopen(path)
		_check(LifeHouse.inside(world) and int(world.store.data["version"]) == 1, "Etapa %d: volta na torre da Casa, save versão 1" % index)
		_check_stage("Etapa %d" % index, done)
		if index == stages.size() - 1:
			_check("Ala dos Nomes" in LifeHouse.objective(world), "Com as duas placas, o objetivo pede a terceira: " + LifeHouse.objective(world))


func _check_stage(name: String, done: Array) -> void:
	for puzzle in range(2):
		# Um save da entrega 2 não tem vida_luz_2: a placa pega vale por ela.
		var solved: bool = "vida_luz_1" in done if puzzle == 0 else ("vida_luz_2" in done or "vida_placa_luz" in done)
		var data: Dictionary = Rules.LIGHTS[puzzle]
		var light: Dictionary = puzzles.lights[puzzle]
		var wanted: Array = data["solution"] if solved else data["mirrors"].map(func(spec): return spec[1])
		_check(light["sides"] == wanted and light["solved"] == solved and (light["end"] == "olho") == solved, "%s: Luz %d no lugar certo" % [name, puzzle + 1])
		_check(light["items"].all(func(item): return item.active != solved), "%s: espelhos da Luz %d" % [name, puzzle + 1])
	_check(_open_door("luz") == ("vida_luz_1" in done) and _open_door("estantes") == ("vida_estantes_1" in done), "%s: portas" % name)
	var wanted_state: Array = Rules.start_state()
	if "vida_estantes_1" in done: wanted_state[0] = Rules.SHELVES[0]["solved"]
	if "vida_placa_estantes" in done: wanted_state = Rules.solved_state()
	_check(puzzles.state == wanted_state, "%s: estantes em %s (esperado %s)" % [name, puzzles.state, wanted_state])
	for id in puzzles.plates:
		_check((puzzles.stands[id].plate == "") == (id in done), "%s: pedestal de %s" % [name, id])
	_check(puzzles.stands["vida_placa_luz"].bars == (0.0 if "vida_luz_2" in done or "vida_placa_luz" in done else 1.0), "%s: grade da placa" % name)
	_check(puzzles.plates["vida_placa_luz"].active == ("vida_luz_2" in done and not "vida_placa_luz" in done), "%s: a placa se pega se o Olho já abriu" % name)
	var sockets: Array = world.get_meta("life_house_doors")["registro"]["door"].sockets
	_check(sockets == ["vida_placa_luz" in done, "vida_placa_estantes" in done, false], "%s: encaixes do Registro" % name)


# ---------------------------------------------------------------- Ala da Luz

func _turn(puzzle: int, index: int, from: Vector2i) -> void:
	_check(await _walk(from), "Senu anda até %s" % from)
	var light: Dictionary = puzzles.lights[puzzle]
	var side: String = light["sides"][index]
	await _settle(3)
	_check(world.nearest == light["items"][index], "Em %s o E é do espelho %d (%s)" % [from, index, world.nearest.item_id if world.nearest else "nada"])
	await _key("interact")
	_check(light["turning"][index] > 0.0, "O espelho começa a girar")
	_check(await _wait_until(func(): return light["turning"][index] == 0.0, 1.0), "E o giro acaba")
	_check(light["sides"][index] != side, "O espelho virou")
	await _wait_until(func(): return light["lit"] >= light["path"].size(), 2.0)


func _test_first_light() -> void:
	_place(Vector2(3, -2))
	await _settle(4)
	var light: Dictionary = puzzles.lights[0]
	_check(light["rays"].size() == light["path"].size() and light["path"].size() > 5, "O raio está aceso desde a entrada")
	_check(light["path"][0]["tile"] == Vector2i(-3, -6), "E começa na fresta")
	var before: Array = light["path"].duplicate(true)
	_place(Vector2(1, -6))
	await _settle(4)
	_check(light["path"] == before and light["rays"].size() == before.size(), "Senu dentro do raio não o corta")
	_check(not _open_door("luz") and world.get_meta("life_house_doors")["luz"]["item"].active, "Porta fechada antes")
	_place(Vector2(3, -5))
	_check(light["items"][0].label == "Girar o espelho", "O E diz a ação")
	await _turn(0, 0, Vector2i(5, -7))
	_check(light["end"] != "olho", "Um espelho só não basta")
	await _turn(0, 1, Vector2i(5, -8))
	_check(light["solved"] and light["end"] == "olho", "Dois giros acendem o Olho")
	_check(not _open_door("luz"), "A porta espera Senu ver o Olho")
	_check(await _wait_until(func(): return _open_door("luz"), 1.5), "E então se abre")
	_check(world.store.data["flags"].get("vida_luz_1", false), "vida_luz_1 nos dados")
	_check(not puzzles._touch_mirror(0, 0), "Resolvido, o espelho não gira mais")
	_check(await _walk(Vector2i(2, -12)), "Senu passa a porta a pé")


func _test_second_light() -> void:
	var light: Dictionary = puzzles.lights[1]
	var plate: Node = puzzles.plates["vida_placa_luz"]
	_check(await _walk(Vector2i(4, -13)), "Senu chega ao pedestal da placa")
	await _settle(3)
	_check(not plate.active and world.nearest != plate, "A grade guarda a placa")
	# O pano: o E só o puxa; o golpe o corta.
	_check(await _walk(Vector2i(2, -16)), "Senu chega ao espelho coberto")
	await _settle(3)
	_check(world.nearest == light["items"][2] and light["items"][2].label == "Puxar o pano", "O E oferece puxar o pano")
	await _key("interact")
	_check(light["covered"][2] and light["tug"][2] > 0.0, "O pano estica")
	_check(world.hud.message != Puzzles.TUG_WORDS, "Na primeira puxada, só o pano responde")
	var far := 0.0
	for tick in range(50):
		await physics_frame
		far = maxf(far, absf(light["glass"][2].pull))
	_check(far >= 8.0 and absf(light["glass"][2].pull) < .5, "Vai com a mão (%.1f px) e volta ao lugar" % far)
	await _key("interact")
	_check(light["pulls"] == 2 and world.hud.message == Puzzles.TUG_WORDS, "Na segunda, a fala diz o que o solta")
	await _settle(45)
	await _face(Vector2(2, -13))
	await _key("attack")
	await _settle(60)
	_check(light["covered"][2], "Golpe para o outro lado não o corta")
	_check(await _walk(Vector2i(2, -16)), "De volta ao pano")
	await _face(Vector2(2, -17))
	await _key("attack")
	_check(await _wait_until(func(): return not light["covered"][2], 1.5), "Um golpe com a tecla corta o pano")
	await _settle(60)
	_check(light["items"][2].label == "Girar o espelho" and light["sides"][2] == "a", "E o espelho aparece já certo")
	await _turn(1, 0, Vector2i(-1, -13))
	await _turn(1, 1, Vector2i(1, -13))
	_check(light["path"].any(func(step): return step["tile"] == Vector2i(6, -17)), "Pelo espelho do pano a luz segue sozinha até o último")
	_check(light["end"] != "olho" and not light["solved"], "Falta o último")
	await _turn(1, 3, Vector2i(5, -17))
	_check(light["solved"] and light["path"][-1]["tile"] == Vector2i(6, -12), "Quatro toques e o Olho acorda")
	_check(await _wait_until(func(): return plate.active, 2.5), "A grade desce")
	_check(await _walk(Vector2i(4, -13)), "Senu volta à placa")
	_check(await _touch() == "vida_placa_luz", "O E pega a placa")
	_check("vida_placa_luz" in world.store.data["collected"] and world.hud.overlay != "", "A placa está com ele, com a sua fala")
	world.hud.show_overlay("")
	paused = false
	var before: Array = world.store.data["collected"].duplicate()
	_check(not puzzles.use(plate) and world.store.data["collected"] == before and not plate.active, "Não se pega duas vezes")
	_check(not "Luz" in LifeHouse.objective(world) and "Estantes" in LifeHouse.objective(world), "O objetivo muda sozinho: " + LifeHouse.objective(world))
	_check(world.get_meta("life_house_doors")["registro"]["door"].sockets == [true, false, false], "O sol se enche na porta do Registro")


## A morte de verdade e a volta à torre.
func _die() -> void:
	hero.invulnerability_timer = 0.0
	hero.receive_hit(9999, hero.position + Vector2(12, 0))
	_check(hero.dead, "O golpe derruba Senu")
	await create_timer(2.0).timeout
	await _settle(6)
	hero.heal_full()


func _test_break_light() -> void:
	await _reopen(session_dir + "/luz_quebra.json")
	var light: Dictionary = puzzles.lights[0]
	_place(Vector2(5, -5))
	await _settle(4)
	# E repetido no meio do giro: um giro só.
	puzzles._touch_mirror(0, 0)
	for index in range(3):
		_check(not puzzles._touch_mirror(0, 0), "No meio do giro o E não soma outro")
		await _settle(2)
	await _settle(40)
	_check(light["sides"][0] == "a", "Um giro só")
	# Morrer no meio do giro.
	puzzles._touch_mirror(0, 0)
	await _settle(5)
	await _die()
	_place(Vector2(3, -2))
	await _settle(6)
	_check(light["sides"] == ["b", "a"] and light["turning"] == [0.0, 0.0] and not light["solved"], "Morrer no meio do giro volta ao começo: %s" % [light["sides"]])
	# Sair no meio.
	puzzles._touch_mirror(0, 0)
	await _settle(30)
	_check(light["sides"][0] == "a", "Virado")
	hero.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	await _settle(6)
	_check(light["sides"] == ["b", "a"] and not puzzles._beam.visible, "Sair volta ao começo e apaga o raio")
	# Resolver a segunda sem a primeira: uma não conta pela outra.
	_place(Vector2(3, -13))
	await _settle(4)
	puzzles.lights[1]["sides"] = ["b", "a", "a", "b"]
	puzzles.lights[1]["covered"] = [false, false, false, false]
	puzzles._show_mirrors(1)
	puzzles._retrace(1)
	_check(await _wait_until(func(): return puzzles.lights[1]["solved"], 3.0), "A segunda se resolve sozinha")
	await _settle(80)
	_check(not world.store.data["flags"].get("vida_luz_1", false) and not _open_door("luz"), "Sem dar a primeira por resolvida")
	_check(puzzles._take("vida_placa_luz"), "A placa se pega")
	world.hud.show_overlay("")
	paused = false
	_place(Vector2(5, -5))
	await _settle(4)
	_check(light["items"][0].active and puzzles._touch_mirror(0, 0), "E a primeira ainda se resolve")


# ---------------------------------------------------------------- Ala das Estantes

## Empurra do tile `from`, com as teclas, e espera a estante parar em `to`.
func _shove(shelf: int, from: Vector2i, to: int) -> void:
	_check(await _walk(from), "Senu anda até %s para empurrar a %d" % [from, shelf])
	var cells: Array = Rules.cells(shelf, puzzles.state[shelf])
	cells.sort_custom(func(a, b): return a.distance_squared_to(from) < b.distance_squared_to(from))
	await _face(Vector2(cells[0]))
	await _settle(3)
	_check(world.nearest == puzzles.shelf_items[shelf], "Em %s o E é da estante %d (%s)" % [from, shelf, world.nearest.item_id if world.nearest else "nada"])
	_check(puzzles.floor_art.aim.get("to", 99) == to, "A seta mostra %d antes do E: %s" % [to, puzzles.floor_art.aim])
	await _key("interact")
	_check(puzzles.move.get("shelf", -1) == shelf, "A estante %d anda" % shelf)
	_check(await _wait_until(_still, 6.0), "E para")
	_check(puzzles.state[shelf] == to, "Em %d (deu %d)" % [to, puzzles.state[shelf]])


func _test_first_shelf() -> void:
	_place(Vector2(13, -2))
	await _settle(4)
	_check(puzzles.state[0] == 14 and not _open_door("estantes"), "A porta das estantes está tapada")
	await _shove(0, Vector2i(16, -8), 11)
	_check(world.store.data["flags"].get("vida_estantes_1", false) and _open_door("estantes"), "Um empurrão abre a porta")
	await _settle(3)
	_check(not puzzles.shelf_items[0].active, "Resolvida, ela não anda mais")
	_check(await _walk(Vector2i(15, -11)), "Senu passa a porta a pé")


## O caminho mais curto, tirado da própria busca; o robô o anda e empurra com as teclas.
func _plan_pushes() -> Array:
	var start: Array = puzzles.state.duplicate()
	var queue := [[start, Rules.region(start, Vector2i(_here().round())), []]]
	var seen := {}
	while not queue.is_empty():
		var node: Array = queue.pop_front()
		if node[1].has(Rules.PLATE_SHELF):
			return node[2]
		var key := _zone_key(node[0], node[1])
		if seen.has(key):
			continue
		seen[key] = true
		for push in Rules.pushes(node[0], node[1]):
			var after := Rules.moved(node[0], push["shelf"], push["at"])
			queue.append([after, Rules.region(after, push["from"]), node[2] + [push]])
	return []


func _test_second_shelves() -> void:
	var steps := _plan_pushes()
	_check(steps.size() == 5, "O robô planeja cinco empurrões: %s" % [steps])
	for step in steps:
		await _shove(step["shelf"], step["from"], step["at"])
	var plate: Node = puzzles.plates["vida_placa_estantes"]
	_check(await _walk(Vector2i(17, -18)), "Senu chega à placa")
	_check(await _touch() == "vida_placa_estantes", "O E pega a placa")
	world.hud.show_overlay("")
	paused = false
	_check("vida_placa_estantes" in world.store.data["collected"] and not puzzles.use(plate), "Uma vez só")
	await _settle(3)
	_check(puzzles.shelf_items.all(func(item): return not item.active) and not puzzles.lever_item.active, "As estantes descansam")
	_check(await _wait_until(func(): return _still() and puzzles.state == Rules.solved_state(), 8.0), "Todas na posição da solução")
	_check(await _walk(Vector2i(13, -2), 30.0), "E Senu volta à Sala das Colunas a pé")
	_check(world.get_meta("life_house_doors")["registro"]["door"].sockets[1], "O rolo se enche na porta do Registro")


func _test_break_shelves() -> void:
	await _reopen(session_dir + "/estantes_quebra.json")
	_flag("vida_estantes_1")
	_place(Vector2(16, -11))
	await _settle(4)
	var home := [11, -16, 12, -12]
	var to: int = Rules.slide(puzzles.state, 2, 1)
	_check(puzzles._start(2, to), "Anda")
	_check(not puzzles._push(2) and not puzzles._push(1) and not puzzles._pull_lever(), "Com uma andando, nada mais anda")
	await _wait_until(_still, 5.0)
	_check(puzzles.lever_item.active, "Com uma fora do lugar, a alavanca serve")
	_check(await _walk(Vector2i(17, -7), 30.0), "Senu chega à alavanca")
	_check(await _touch() == puzzles.lever_item.item_id, "O E é da alavanca")
	_check(await _wait_until(_still, 12.0) and puzzles.state == home, "Tudo de volta: %s" % [puzzles.state])
	_check(not puzzles.lever_item.active, "E ela descansa")
	# Alavanca com Senu no caminho da volta: espera, e serve de novo.
	_place(Vector2(16, -11))
	await _settle(2)
	puzzles._start(2, to)
	await _wait_until(_still, 5.0)
	_place(Vector2(to - 1.0, -13))
	await _settle(3)
	puzzles._pull_lever()
	await _wait_until(_still, 8.0)
	_check(not _crushed() and puzzles.state[2] == to, "Senu no caminho da volta: a estante não vem (%s)" % [puzzles.state])
	_place(Vector2(16, -11))
	await _settle(3)
	puzzles._pull_lever()
	await _wait_until(_still, 8.0)
	_check(puzzles.state == home, "Fora do caminho, a alavanca termina: %s" % [puzzles.state])
	# Morrer e sair com uma estante a meio caminho.
	puzzles._start(2, to)
	await _settle(12)
	await _die()
	_check(puzzles.state == home and _still(), "Morrer com a estante andando volta ao começo")
	_check(_open_door("estantes"), "A primeira continua resolvida")
	_place(Vector2(16, -11))
	await _settle(3)
	puzzles._start(2, to)
	await _settle(12)
	hero.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	await _settle(6)
	_check(puzzles.state == home and _still(), "Sair com a estante andando volta ao começo")


## Um corpo um pouco menor que o de Senu, no lugar dele, toca em alguma coisa: ele foi invadido.
func _crushed(at := Vector2.INF) -> bool:
	var shape := CircleShape2D.new()
	shape.radius = 4.5
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, hero.global_position if at == Vector2.INF else at)
	query.collision_mask = 1
	query.exclude = [hero.get_rid()]
	return not hero.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## Ninguém é esmagado: Senu, a sombra, o íbis, um inimigo que venha a existir.
func _test_people() -> void:
	await _reopen(session_dir + "/estantes_gente.json")
	_flag("vida_estantes_1")
	_place(Vector2(16, -11))
	await _settle(4)
	var home := [11, -16, 12, -12]
	var ibis: Node2D = world.actors.get_node("IbisDaCasa")
	ibis.set_physics_process(false)
	ibis.set_process(false)
	var nest := ibis.position
	var to: int = Rules.slide(puzzles.state, 2, 1)
	_check(to > 12, "A estante deitada tem para onde ir (%d)" % to)
	ibis.position = _at(Vector2(to + 2, -13))
	_check(not puzzles._start(2, to) and puzzles.move.is_empty(), "Íbis no destino: não anda")
	ibis.position = nest
	var foe := Node2D.new()
	foe.add_to_group("enemies")
	foe.position = _at(Vector2(to + 1, -13))
	world.actors.add_child(foe)
	_check(not puzzles._start(2, to), "Inimigo no destino: não anda")
	foe.remove_from_group("enemies")
	foe.queue_free()
	hero.reset_at(_at(Vector2(to + 1.4, -13)))
	_check(not puzzles._start(2, to), "Senu no destino: não anda")
	world.store.data["souls"] = ["ren", "sheut"]
	_place(Vector2(16, -11))
	await _settle(6)
	var sheut: Node = Sheut.of(world)
	sheut.cooldown = 0.0
	_check(Sheut.release(world) and is_instance_valid(sheut.shadow), "A sombra se solta")
	if is_instance_valid(sheut.shadow):
		sheut.shadow.position = _at(Vector2(to + 1, -13))
		_check(not puzzles._start(2, to), "Sombra no destino: não anda")
		sheut._end_shadow("teste", 0.0)
	await _settle(40)
	# Senu entra no vão com a estante a caminho, em vários instantes e distâncias.
	for wait in [0, 8, 20, 35]:
		for ahead in [.35, 1.0, 1.8]:
			_set_shelves(home)
			_place(Vector2(16, -11))
			await _settle(3)
			_check(puzzles._start(2, to), "Sem ninguém, anda")
			await _settle(wait)
			if puzzles.move.is_empty():
				continue
			_place(Vector2(minf(float(puzzles.move["at"]) + 2.5 + ahead, 20.0), -13))
			var clear := true
			for tick in range(240):
				await physics_frame
				clear = clear and not _crushed()
				if puzzles.move.is_empty():
					break
			_check(clear and puzzles.move.is_empty(), "Entrar no vão (%d, %.2f): ninguém esmagado, a estante para" % [wait, ahead])
			_check(puzzles.state[2] in [12, to], "E fica inteira num lugar: %d" % puzzles.state[2])
			_check(Rules.safe_tiles(puzzles.state).has(Vector2i(_here().round())), "Com Senu solto")
	_set_shelves(home)
	await _settle(2)
	_check(_crushed(_at(Vector2(13, -13))) and not _crushed(_at(Vector2(16, -13))), "A conferência enxerga um corpo dentro da estante")
	# Correndo contra a estante que anda.
	_set_shelves(home)
	_place(Vector2(14, -12))
	await _settle(3)
	puzzles._start(2, to)
	_press("move_right", true)
	_press("move_up", true)
	var ok := true
	for tick in range(150):
		await physics_frame
		ok = ok and not _crushed()
		if tick == 60: _press("move_right", false)
	_halt()
	_check(ok, "Encostado na estante que anda, Senu não entra nela")
	await _wait_until(_still, 5.0)
	_check(Rules.safe_tiles(puzzles.state).has(Vector2i(_here().round())), "E continua solto em %s" % _here())


# ---------------------------------------------------------------- consertos

## Na Ala da Luz só as peças do enigma podem parecer mexer com a luz.
func _test_furniture() -> void:
	for entry in Plan.PROPS:
		var spot: Vector2 = entry[1]
		if Plan.room_at(Plan.at(spot)) != "vida_luz":
			continue
		_check(not entry[0] in ["obs_babuino", "obs_esfera"], "Ala da Luz sem %s" % entry[0])
		for data in Rules.LIGHTS:
			for mirror in data["mirrors"]:
				var gap: Vector2 = Vector2(mirror[0]) - spot
				var behind: float = gap.x + gap.y
				_check(entry[0].begins_with("escr_") or behind < 0.0 or behind > 3.0 or absf(gap.x - gap.y) > 1.1, "%s atrás do espelho %s" % [entry[0], mirror[0]])


func _cover() -> void:
	puzzles._place_light(1, false)
	hero.weapon_unlocked = [true, true, true] as Array[bool]
	for index in range(hero._power_cooldowns.size()):
		hero._power_cooldowns[index] = 0.0


func _face_cloth() -> void:
	_place(Vector2(2, -16))
	await _settle(20)
	hero.facing = hero._metric(_at(Vector2(2, -17)) - hero.position).normalized()


## Tudo o que a arma faz de perto corta; magia e o que voa, não.
func _test_cloth() -> void:
	_flag("vida_luz_1")
	var light: Dictionary = puzzles.lights[1]
	for weapon in range(3):
		for act in ["leve", "forte", "poder"]:
			_cover()
			hero.equip_weapon(weapon)
			await _face_cloth()
			_check(light["covered"][2], "Coberto antes do golpe")
			var done: bool = hero.try_power() if act == "poder" else hero.try_attack(act == "forte")
			_check(done and await _wait_until(func(): return not light["covered"][2], 2.0), "%s, %s: corta o pano" % [hero.weapons[weapon].id, act])
			await _settle(40)
	_cover()
	await _face_cloth()
	hero._spawn_mercury(hero.facing, 24, 1)
	await _settle(60)
	_check(light["covered"][2], "O Selo de Mercúrio, que voa, não corta")
	puzzles._on_blow(_at(Vector2(2, -12)), 33.0, TAU, Vector2.RIGHT)
	_check(light["covered"][2], "Golpe longe não corta")
	puzzles._place_light(1, false)


func _legal_states() -> Array:
	var out := []
	Rules.safe_tiles(Rules.start_state())
	for key: Vector3i in Rules._safe:
		if not Rules._safe[key].is_empty():
			out.append([Rules.SHELVES[0]["solved"], key.x, key.y, key.z])
	return out


func _grid() -> Array:
	var out := []
	for x in range(0, 38):
		for y in range(0, 40):
			var spot := Vector2(10.5 + x * .25, -17.5 + y * .25)
			if Plan.room_at(Plan.at(spot)) == "vida_estantes":
				out.append(spot)
	return out


## O que a seta mostra, o E faz: em todo arranjo, numa malha fina, para os quatro lados.
func _test_arrow() -> void:
	_flag("vida_estantes_1")
	await _settle(4)
	var shown := 0
	var silent := 0
	for state in _legal_states():
		_set_shelves(state)
		await _settle(2)
		for spot in _grid():
			if not _free(spot):
				continue
			hero.position = _at(spot)
			for look in [Vector2(1, .5), Vector2(-1, .5), Vector2(1, -.5), Vector2(-1, -.5)]:
				hero.facing = look.normalized()
				for item in puzzles.shelf_items: item.highlighted = true
				puzzles._away.clear()
				puzzles._aim_shelves()
				var aim: Dictionary = puzzles.floor_art.aim.duplicate()
				var shelf := -1
				for index in range(4):
					if puzzles.shelf_items[index].active: shelf = index
				if shelf < 0:
					continue
				var went: bool = puzzles._push(shelf)
				if went != (not aim.is_empty()) or (went and puzzles.move["to"] != aim["to"]):
					_check(false, "%s, Senu em %s: a seta diz %s e a estante %d %s" % [state, spot, aim, shelf, "anda" if went else "não anda"])
				if went: shown += 1
				else: silent += 1
				puzzles.move = {}
				puzzles._rattle = {}
	print("SETA cumpridas=%d sem_seta_e_sem_empurrao=%d" % [shown, silent])
	_check(shown > 300, "A malha testou setas de sobra (%d)" % shown)
	puzzles._drag.stop()
	puzzles.floor_art.point_to({})
	_check(puzzles.floor_art.over.z_index + puzzles.floor_art.z_index > 0, "A marca do destino passa por cima dos móveis")


## Placa pega em cada arranjo que alcança o pedestal, com Senu em cada tile onde ele pode estar:
## nenhum deles segura a estante que abre o caminho.
func _test_open_way() -> void:
	var goal := Rules.solved_state()
	var blocked := 0
	var tried := 0
	for state in _legal_states():
		if not Rules.safe_tiles(state).has(Vector2i(17, -18)) or state.slice(1) == goal.slice(1):
			continue
		tried += 1
		_set_shelves(state)
		var now: Array = state.duplicate()
		for step in Rules.way_to(state, goal):
			var held := 0
			var here := Rules.region(now, Vector2i(17, -18))
			for tile in here:
				hero.position = _at(Vector2(tile))
				if not puzzles.in_way(Rules.SHELVES[step[0]], now[step[0]], step[1]).is_empty(): held += 1
			blocked += held
			_check(here.size() > 10 and held == 0, "%s: a %d anda até %d com Senu em qualquer dos %d tiles (%d seguram)" % [now, step[0], step[1], here.size(), held])
			now = Rules.moved(now, step[0], step[1])
			puzzles._place_shelf(step[0], step[1])
		_check(now.slice(1) == goal.slice(1), "%s: o caminho termina aberto" % [state])
	print("ABRIR arranjos=%d lugares_que_seguram=%d" % [tried, blocked])
	_check(tried > 0, "Há arranjos por abrir")
	# Senu parado no trilho, aonde só se chega aqui pondo-o à mão. Ela espera calada e anda quando ele sai.
	_set_shelves([11, -15, 16, -12])
	_place(Vector2(14.2, -13))
	world.store.collect("vida_placa_estantes", 0)
	LifeHouse.sync_doors(world)
	var noises := 0
	for tick in range(180):
		await physics_frame
		noises += int(not puzzles._rattle.is_empty())
	_check(puzzles.state[2] == 16 and puzzles.move.is_empty() and noises == 0, "Com Senu no trilho a estante espera calada (%d)" % noises)
	_check(await _walk(Vector2i(14, -11)), "Senu sai do trilho a pé")
	_check(await _wait_until(func(): return _still() and puzzles.state == goal, 8.0), "E o caminho se abre: %s" % [puzzles.state])
	_check(await _walk(Vector2i(13, -2), 30.0), "Senu volta à Sala das Colunas")
	world.store.data["collected"].erase("vida_placa_estantes")
	LifeHouse.sync_doors(world)


## A alavanca em cada arranjo: parece usável quando é, e devolve tudo.
func _test_lever() -> void:
	var start: Array = Rules.start_state()
	start[0] = Rules.SHELVES[0]["solved"]
	_place(Vector2(17, -7))
	_set_shelves(start)
	puzzles.refresh()
	await _settle(2)
	_check(not puzzles.lever_item.active and puzzles.lever.picture == "alavanca_b" and puzzles.lever.modulate != Color.WHITE and not puzzles._pull_lever(), "Tudo no lugar: apagada, e não serve")
	var tried := 0
	for state in _legal_states():
		if state == start:
			continue
		tried += 1
		_set_shelves(state)
		puzzles.refresh()
		await _settle(2)
		_check(puzzles.lever_item.active and puzzles.lever.picture == "alavanca_a" and puzzles.lever.modulate == Color.WHITE, "%s: acesa" % [state])
		_check(puzzles._pull_lever(), "%s: puxa" % [state])
		_check(await _wait_until(_still, 20.0) and puzzles.state == start, "%s: volta ao começo (%s)" % [state, puzzles.state])
	print("ALAVANCA arranjos=%d" % tried)


# ---------------------------------------------------------------- instantes ruins

## Um save de antes da Casa, sem nada dela, abre com tudo por fazer.
func _test_old_save() -> void:
	var path := session_dir + "/antigo.json"
	await _reopen(path)
	world.store.data["checkpoint"] = "hub"
	_check(world.store.save_progress(), "Save gravado no santuário")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for id in data["flags"].keys():
		if str(id).begins_with("vida_"): data["flags"].erase(id)
	for list in ["collected", "towers", "visited"]:
		if data.has(list): data[list] = data[list].filter(func(id): return not str(id).begins_with("vida_"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await _reopen(path)
	_check(world.store.last_error == "" and not LifeHouse.inside(world), "Save anterior à Casa abre: %s" % world.store.last_error)
	_check_stage("Save anterior à Casa", [])
	_place(Vector2(3, -6))
	await _settle(6)
	_check(puzzles.lights[0]["rays"].size() > 5, "E a Ala da Luz funciona nele")


func _solve_light(puzzle: int) -> void:
	var light: Dictionary = puzzles.lights[puzzle]
	light["sides"] = Rules.LIGHTS[puzzle]["solution"].duplicate()
	for index in range(light["covered"].size()): light["covered"][index] = false
	puzzles._show_cloths()
	puzzles._show_mirrors(puzzle)
	puzzles._retrace(puzzle)


func _go_away(how: String) -> void:
	match how:
		"sair":
			hero.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
			await _settle(6)
		"morrer":
			await _die()
		"viajar":
			_place(Vector2(9, 6))
			world._tower_closed_until = 0
			_check(world._rest_at_shrine(TowerTravel._tower(world, "vida_rest")), "Medita na torre da Casa")
			if not "hub" in world.store.data["towers"]: world.store.data["towers"].append("hub")
			_check(TowerTravel.travel(world, "hub"), "Parte para o santuário")
			_check(await _travelled() and not LifeHouse.inside(world), "E chega")


func _travelled() -> bool:
	for index in range(1500):
		if not world.house_busy:
			world.hud.show_overlay("")
			paused = false
			await _settle(6)
			return true
		await process_frame
	return false


func _test_bad_moments(ways: Array) -> void:
	for how in ways:
		await _reopen("%s/instante_%s.json" % [session_dir, how])
		# O raio certo, mas o Olho ainda dormindo: volta ao começo. Quem morre cai na ala, e ali o
		# que já estava a caminho termina antes de ele acordar na torre.
		_place(Vector2(3, -5))
		await _settle(4)
		_solve_light(0)
		await _settle(2)
		_check(not puzzles.lights[0]["solved"], "%s: a luz ainda corre" % how)
		await _go_away(how)
		_check_stage("%s antes do Olho" % how, ["vida_luz_1"] if how == "morrer" else [])
		_flag("vida_luz_1", false)
		# No quadro em que o Olho abre: fica resolvido, com a porta ou a grade aberta.
		for puzzle in range(2):
			var spot: Vector2 = [Vector2(3, -5), Vector2(3, -13)][puzzle]
			_place(spot)
			await _settle(4)
			_solve_light(puzzle)
			_check(await _wait_until(func(): return puzzles.lights[puzzle]["solved"], 3.0), "%s: o Olho %d abre" % [how, puzzle + 1])
			await _go_away(how)
			_place(spot)
			await _wait_until(func(): return _open_door("luz") and (puzzle == 0 or puzzles.stands["vida_placa_luz"].bars <= 0.0), 3.0)
			_check_stage("%s com o Olho %d abrindo" % [how, puzzle + 1], [["vida_luz_1"], ["vida_luz_1", "vida_luz_2"]][puzzle])
		# A primeira estante andando ainda não abriu nada.
		_place(Vector2(16, -8))
		await _settle(4)
		_check(puzzles._start(0, 11), "%s: a primeira estante anda" % how)
		await _settle(10)
		await _go_away(how)
		_check_stage("%s com a primeira estante andando" % how, ["vida_luz_1", "vida_luz_2"] + (["vida_estantes_1"] if how == "morrer" else []))
		_flag("vida_estantes_1")
		_place(Vector2(16, -11))
		await _settle(4)
		_check(puzzles._start(2, 16), "%s: a do fundo anda" % how)
		await _settle(12)
		await _go_away(how)
		_check(_still() and puzzles.state == [11, -16, 12, -12], "%s com a do fundo andando: %s" % [how, puzzles.state])
		# Com a placa na mão e o caminho a meio de se abrir: já aberto, na regra e no desenho.
		_place(Vector2(16, -11))
		_set_shelves([11, -16, 16, -12])
		await _settle(2)
		world.store.collect("vida_placa_estantes", 0)
		LifeHouse.sync_doors(world)
		_check(await _wait_until(func(): return not puzzles.move.is_empty(), 1.5), "%s: o caminho começa a se abrir" % how)
		await _settle(6)
		await _go_away(how)
		_check(_still() and puzzles.state == Rules.solved_state(), "%s com o caminho se abrindo: %s" % [how, puzzles.state])
		for shelf in range(4):
			var drawn: Vector2 = puzzles.shelves[shelf].position
			puzzles._place_shelf(shelf, puzzles.state[shelf])
			_check(drawn == puzzles.shelves[shelf].position, "%s: a estante %d desenhada onde está" % [how, shelf])


func _test_die_each_stage() -> void:
	for done in [[], ["vida_luz_1"], ["vida_luz_1", "vida_luz_2"], ["vida_luz_1", "vida_placa_luz"], ["vida_estantes_1"], ["vida_estantes_1", "vida_placa_estantes"]]:
		await _reopen("%s/morte_%d.json" % [session_dir, done.hash()])
		for id in done:
			if id.begins_with("vida_placa"): world.store.collect(id, 0)
			else: world.store.data["flags"][id] = true
		_place(Vector2(3, -6))
		LifeHouse.sync_doors(world)
		await _settle(6)
		await _die()
		_check_stage("Morrer em %s" % [done], done)


## A voz do Ren junto de cada peça não a move, e o íbis não é esmagado nem trava a estante.
func _test_voice_and_ibis() -> void:
	await _reopen(session_dir + "/voz.json")
	world.store.data["souls"] = ["ren"]
	_flag("vida_luz_1")
	_flag("vida_estantes_1")
	for spot in [Vector2(5, -5), Vector2(-1, -13), Vector2(2, -16), Vector2(4, -13), Vector2(17, -7), Vector2(14, -11), Vector2(17, -18)]:
		_place(spot)
		await _settle(4)
		var seen := func(): return [puzzles.state.duplicate(), puzzles.lights[1]["sides"].duplicate(), puzzles.lights[1]["covered"].duplicate(), world.store.data["collected"].duplicate(), puzzles.move.is_empty()]
		var before: Array = seen.call()
		await _key(Gallery.ACTION)
		await _settle(20)
		_check(before == seen.call(), "O Ren em %s não mexe em peça nenhuma" % spot)
	# O íbis entra no trilho com a estante a caminho: ela para antes dele, num lugar inteiro.
	var ibis: Node2D = world.actors.get_node("IbisDaCasa")
	ibis.set_physics_process(false)
	ibis.set_process(false)
	_place(Vector2(16, -11))
	await _settle(4)
	_check(puzzles._start(2, 16), "A estante anda")
	await _settle(15)
	ibis.position = _at(Vector2(18, -13))
	var near := INF
	for tick in range(300):
		await physics_frame
		if puzzles.move.is_empty(): break
		near = minf(near, 18.0 - (float(puzzles.move["at"]) + 2.5))
	_check(near > 0.0 and puzzles.move.is_empty() and puzzles.state[2] in [12, 16], "O íbis no caminho: folga de %.2f tile, a estante em %d" % [near, puzzles.state[2]])
