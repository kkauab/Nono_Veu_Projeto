extends SceneTree
## Fase 6, entrega 2: os três enigmas do Sheut no mundo real (catacombs_puzzles.gd,
## docs/CATACUMBAS.md). Joga cada enigma com as ações do teclado (Input), confere falha e
## acerto, migração dos saves, sombra da morte, atalho pela sombra e o grafo de alcance sobre
## o chão de verdade para cada combinação de IDs, partindo de cada torre.
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const Puzzles = preload("res://scripts/world/catacombs_puzzles.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")

const REACH := 43.0
## Medidas do grafo de alcance (tiles): passo da malha, raio do corpo, folgas de tempo.
const GRID := .5
const BODY_RADIUS := 5.0
## Caminho máximo da sombra (12 tiles de coleira; a 3 tiles/s cabe em 5 s) e do corpo em 12 s.
const SHADOW_PATH := 12.0
const BODY_PATH := 20.0
const IDS := [Plan.ID_SHEUT, Plan.ID_SHADOW_GRATE, Plan.ID_DROWNED, Plan.ID_VOICES, Plan.ID_SHORTCUT, Plan.ID_TUMB_FREE]

var checks := 0
var failures: Array[String] = []
var world: Node2D
var sheut: Node
var session_dir := ""
var said: Array = []


func _init() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _finish(status: String) -> void:
	_keys_up()
	for failure in failures: print("FAIL ", failure)
	print("CATACOMBS_PUZZLES_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(230.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE catacombs puzzles test needs the real world; append -- --qa")
		quit(1)
		return
	session_dir = "user://qa/catacombs_puzzles_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	_test_migration_rules()
	_test_shade_rules()
	_test_quest()
	_test_vague_hint()
	_test_titles()
	world = await _open(_fresh_save("mundo", {}))
	await _test_graph()
	await _test_pedestal()
	await _test_camara()
	await _test_stairs_refuse()
	await _test_drowned()
	await _test_voices()
	await _test_shortcut_by_shadow()
	await _test_disk_and_reload()
	await _test_reloaded_shades()
	_finish("ok")


# ---------------------------------------------------------------- ajudas

func _fresh_save(label: String, extra: Dictionary) -> String:
	var record := SaveStore.fresh_data()
	record["flags"]["boss"] = true
	record["flags"]["complete"] = true
	record["checkpoint"] = "well_rest"
	for key in extra: record[key] = extra[key]
	var path := session_dir + "/%s.json" % label
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	return path


func _open(path: String) -> Node2D:
	if is_instance_valid(world):
		world.queue_free()
		await process_frame
		await process_frame
	var scene = MainScene.instantiate()
	scene.qa_save_path = path
	root.add_child(scene)
	await process_frame
	await physics_frame
	scene.hud.show_overlay("")
	paused = false
	scene.store.path = path
	# Os inimigos param: os enigmas são jogados sem luta (a regra dos olhos é do sheut_test).
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.state = VeilEnemy.State.WAIT
	sheut = Sheut.of(scene)
	said.clear()
	scene.player.combat_feedback.connect(func(text: String, _color: Color): said.append(text))
	return scene


func _at(tile: Vector2) -> Vector2:
	return Layout.iso(Plan.at(tile))


func _local(point: Vector2) -> Vector2:
	return Layout.unproject(point) - Vector2(Plan.ORIGIN)


func _place(tile: Vector2) -> void:
	world.player.reset_at(_at(tile))
	world.player.controls_enabled = true
	world.player.get_node("IsometricCamera").reset_smoothing()
	await _frames(3)


func _parts() -> Dictionary:
	return Puzzles.parts(world)


func _has(id: String) -> bool:
	return id in world.store.data["collected"]


func _steer(direction: Vector2) -> void:
	_keys_up()
	if direction.length() < .001: return
	var screen := Vector2((direction.x - direction.y) * 32.0, (direction.x + direction.y) * 16.0)
	var input := Vector2(screen.x, screen.y / Sheut.ISO_Y).normalized()
	if input.x > 0.0: Input.action_press("move_right", input.x)
	if input.x < 0.0: Input.action_press("move_left", -input.x)
	if input.y > 0.0: Input.action_press("move_down", input.y)
	if input.y < 0.0: Input.action_press("move_up", -input.y)


func _keys_up() -> void:
	for action in ["move_right", "move_left", "move_down", "move_up", "interact", Sheut.ACTION]:
		if InputMap.has_action(action): Input.action_release(action)


func _tap(action: String) -> void:
	await physics_frame
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


## Esc pelo caminho do teclado (o HUD fecha o diálogo no _unhandled_input).
func _esc() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "pause_game"
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


func _frames(count: int) -> void:
	for index in range(count): await physics_frame


## Corpo ou sombra andam pelos pontos com as setas. false se não chegou.
func _walk(points: Array, shadow := false, limit := 6.0) -> bool:
	for target: Vector2 in points:
		var left := limit
		while true:
			var who: Node2D = sheut.shadow if shadow else world.player
			if not is_instance_valid(who):
				_keys_up()
				return false
			var gap: Vector2 = target - _local(who.global_position)
			if gap.length() < .18: break
			if left <= 0.0:
				_keys_up()
				return false
			_steer(gap)
			await physics_frame
			left -= 1.0 / Engine.physics_ticks_per_second
	_keys_up()
	return true


func _wait_idle(limit: float) -> void:
	var left := limit
	while sheut.state != Sheut.State.IDLE and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second


func _wait_cooldown() -> void:
	var left := 4.0
	while (sheut.cooldown > 0.0 or sheut.state == Sheut.State.SHADOW) and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second


# ---------------------------------------------------------------- 9, 11: regras puras

func _test_migration_rules() -> void:
	var old_with := {"collected": ["cata_atalho", "nous_cata_vozes"], "checkpoint": "well_rest"}
	Puzzles.migrate(old_with)
	_check(Plan.ID_E2 in old_with["collected"] and Plan.ID_TUMB_FREE in old_with["collected"], "Save antigo com o atalho: a Tumba fica aberta")
	_check(Plan.tomb_open(old_with["collected"]), "Save antigo com o atalho: lacre aberto")
	var old_tower := {"collected": [], "checkpoint": "lament_rest"}
	Puzzles.migrate(old_tower)
	_check(Plan.ID_TUMB_FREE in old_tower["collected"], "Save antigo parado na Torre do Lamento: a Tumba fica aberta")
	var old_without := {"collected": ["nous_cata_banquete"], "checkpoint": "well_rest"}
	Puzzles.migrate(old_without)
	_check(Plan.ID_E2 in old_without["collected"] and not Plan.ID_TUMB_FREE in old_without["collected"], "Save antigo sem o atalho: o lacre vale")
	var fresh := {"collected": [Plan.ID_E2, "cata_atalho"], "checkpoint": "lament_rest"}
	Puzzles.migrate(fresh)
	_check(not Plan.ID_TUMB_FREE in fresh["collected"] and not Plan.tomb_open(fresh["collected"]), "Save novo com o atalho e cata_e2: a Tumba continua lacrada")
	var twice := {"collected": ["cata_atalho"], "checkpoint": "well_rest"}
	Puzzles.migrate(twice)
	Puzzles.migrate(twice)
	_check(twice["collected"].count(Plan.ID_E2) == 1 and twice["collected"].count(Plan.ID_TUMB_FREE) == 1, "Migrar duas vezes não duplica IDs")
	var known := {}
	for id in [Plan.ID_SHEUT, Plan.ID_SHADOW_GRATE, Plan.ID_DROWNED, Plan.ID_OFFERING, Plan.ID_VOICES, Plan.ID_TUMB_FREE, Plan.ID_E2]:
		_check(not known.has(id) and not id in [Plan.ID_SHORTCUT, Plan.ID_VEIL, "cata_grade", "cata_shadow", "cata_voices"], "ID novo e único: %s" % id)
		known[id] = true


func _test_shade_rules() -> void:
	var none: Array = []
	_check(Puzzles.where_shade_waits(none, Vector2(17, 19)) == Plan.PUZZLE["drowned_ashore"], "Sombra na ilha, sem a pedra: vai para a água rasa")
	_check(Puzzles.where_shade_waits(none, Vector2(17, 20)) == Plan.PUZZLE["drowned_ashore"], "Sombra no degrau, sem a pedra: vai para a água rasa")
	_check(Puzzles.where_shade_waits([Plan.ID_DROWNED], Vector2(17, 19)) == Vector2.INF, "Com a pedra erguida, a sombra fica na ilha")
	_check(Puzzles.where_shade_waits(none, Vector2(43, 15.4)) == Plan.PUZZLE["niche_ashore"], "Sombra no nicho fechado: sai para o salão")
	_check(Puzzles.where_shade_waits([Plan.ID_VOICES], Vector2(43, 15.4)) == Vector2.INF, "Nicho aberto: a sombra fica")
	_check(Puzzles.where_shade_waits(none, Vector2(4, 40)) == Plan.PUZZLE["tomb_ashore"], "Sombra na Tumba lacrada: espera diante do lacre")
	_check(Puzzles.where_shade_waits(none, Vector2(4, 32)) == Plan.PUZZLE["tomb_ashore"], "Sombra atrás do lacre, na passagem: volta para a Capela")
	_check(Puzzles.where_shade_waits([Plan.ID_TUMB_FREE], Vector2(4, 40)) == Vector2.INF, "Tumba aberta pela migração: a sombra fica")
	_check(Puzzles.where_shade_waits(none, Vector2(20.4, 22.4)) == Vector2.INF, "Em chão aberto, a sombra fica")
	for spot in ["drowned_ashore", "niche_ashore", "tomb_ashore"]:
		var tile := Vector2i((Plan.PUZZLE[spot] as Vector2).round()) + Plan.ORIGIN
		_check(Plan.walkable(Plan.tiles().get(tile, {"kind": ""})), "O lugar de espera %s é chão" % spot)


func _test_quest() -> void:
	var start := Plan.quest([])
	_check(start["steps"].size() == 4 and not start["steps"][0][1], "A missão tem quatro etapas, a primeira é a sombra")
	_check(Plan.objective(["cata_atalho"]).contains("lacrada"), "Com o atalho e sem as vozes, o objetivo aponta o lacre")
	_check(Plan.objective(["cata_atalho", Plan.ID_VOICES]).contains("Siga as vozes"), "Com o lacre rompido, siga até a Tumba")
	var done := Plan.quest([Plan.ID_SHEUT, "cata_atalho", Plan.ID_VOICES])
	_check(done["steps"][0][1] and done["steps"][1][1] and done["steps"][2][1] and not done["steps"][3][1], "As etapas marcam a sombra, o atalho e o lacre")
	var migrated := Plan.quest(["cata_atalho", Plan.ID_TUMB_FREE])
	_check(migrated["steps"][2][1], "Save migrado: o lacre aparece rompido")


## A dica das Duas Vozes lembra que as bocas falam juntas, sem entregar o par. A grade fica igual.
func _test_vague_hint() -> void:
	var hint: String = Plan.PUZZLE_TEXTS["voices_hint"]
	_check(not hint.is_empty() and hint.contains("foi") and hint.contains("seria"), "A dica nomeia as duas bocas: %s" % hint)
	var told := []
	for word in ["fica", "vai", "quem", "sombra", "corpo", "Senu", "pé", "placa", "V)"]:
		if word in hint: told.append(word)
	_check(told.is_empty(), "A dica não diz quem fica e quem vai (%s)" % [told])
	_check(Plan.PUZZLE_TEXTS["shadow_grate_sheut"][1].ends_with("a sombra de Senu cabe entre as barras (V)."), "O texto da grade da Câmara continua o mesmo")


# ---------------------------------------------------------------- 10: grafo de alcance no chão real

var _body := {}
var _links := {}
var _comp := {}
var _shadow := {}
var _shadow_links := {}
## [nome da peça, componente de um lado, do outro, ponto de um lado, do outro]
var _gates: Array = []


func _key(local: Vector2) -> Vector2i:
	return Vector2i(roundi((local.x + .25) * 2.0), roundi((local.y + .25) * 2.0))


func _point_of(key: Vector2i) -> Vector2:
	return Vector2(key) / 2.0 - Vector2(.25, .25)


## Um círculo sem camada que só pergunta ao motor se passa (o mesmo test_move do corpo de Senu).
func _probe(radius: float, exclude: Array) -> CharacterBody2D:
	var probe := CharacterBody2D.new()
	probe.collision_layer = 0
	probe.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	probe.add_child(shape)
	world.actors.add_child(probe)
	for body in exclude: probe.add_collision_exception_with(body)
	return probe


## Pontos de meio em meio tile onde um corpo de raio `radius` cabe, ligados aos vizinhos quando
## o círculo desliza de um ao outro sem tocar parede, peça, grade ou beira (as do `exclude` não contam).
func _mesh(radius: float, kinds: Array, exclude: Array) -> Array:
	var probe := _probe(radius, exclude)
	await physics_frame
	var points := {}
	var links := {}
	var ground: Node = world.get_meta("catacombs_ground")
	for tile: Vector2i in ground.tiles:
		if not str(ground.tiles[tile]["kind"]) in kinds: continue
		for offset in [Vector2(-.25, -.25), Vector2(.25, -.25), Vector2(-.25, .25), Vector2(.25, .25)]:
			var local: Vector2 = Vector2(tile - Plan.ORIGIN) + offset
			var at := _at(local)
			if probe.test_move(Transform2D(0, at), Vector2(.05, .05)): continue
			points[_key(local)] = at
	for key: Vector2i in points:
		links[key] = []
	for key: Vector2i in points:
		# Oito vizinhos: o caminho mede como se anda, não em escada.
		for step in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var other: Vector2i = key + step
			if not points.has(other): continue
			if not probe.test_move(Transform2D(0, points[key]), points[other] - points[key]):
				var cost := GRID * Vector2(step).length()
				links[key].append([other, cost])
				links[other].append([key, cost])
	probe.queue_free()
	return [points, links]


func _nearest(points: Dictionary, at: Vector2, reach: float) -> Array:
	var found: Array = []
	for key: Vector2i in points:
		var offset: Vector2 = points[key] - at
		if Vector2(offset.x, offset.y / Sheut.ISO_Y).length() <= reach: found.append(key)
	return found


func _comp_of(at: Vector2, reach: float) -> Array:
	var comps: Array = []
	for key in _nearest(_body, at, reach):
		if not _comp[key] in comps: comps.append(_comp[key])
	return comps


## Distâncias (tiles) a partir das sementes, até `limit`.
func _spread(links: Dictionary, seeds: Array, limit: float, extra: Dictionary = {}) -> Dictionary:
	var best := {}
	var queue: Array = []
	for seed in seeds:
		best[seed] = 0.0
		queue.append(seed)
	while not queue.is_empty():
		var key: Vector2i = queue.pop_front()
		var here: float = best[key]
		var nexts: Array = links.get(key, []) + extra.get(key, [])
		for pair in nexts:
			var cost: float = here + pair[1]
			if cost > limit or cost >= best.get(pair[0], INF): continue
			best[pair[0]] = cost
			queue.append(pair[0])
	return best


func _closest(points: Dictionary, at: Vector2, reach: float) -> Variant:
	var best: Variant = null
	var distance := reach
	for key: Vector2i in points:
		var gap: float = (points[key] as Vector2).distance_to(at)
		if gap <= distance:
			distance = gap
			best = key
	return best


func _near(points: Dictionary, at: Vector2, reach: float, iso: bool) -> Array:
	if iso: return _nearest(points, at, reach)
	var found: Array = []
	for key: Vector2i in points:
		if (points[key] as Vector2).distance_to(at) <= reach: found.append(key)
	return found


func _test_graph() -> void:
	world.store.data["collected"] = [Plan.ID_E2]
	Puzzles.sync(world)
	await _frames(3)
	var started := Time.get_ticks_msec()
	var mesh: Array = await _mesh(BODY_RADIUS, ["floor", "shallow"], [])
	_body = mesh[0]
	_links = mesh[1]
	var count := 0
	for key: Vector2i in _body:
		if _comp.has(key): continue
		for other in _spread(_links, [key], INF): _comp[other] = count
		count += 1
	var ghost: Array = []
	for group in [Sheut.BARS, Sheut.BRINKS]:
		for node in get_nodes_in_group(group):
			for body in [node] + node.get_children():
				if body is CollisionObject2D: ghost.append(body)
	var shade_mesh: Array = await _mesh(Sheut.RADIUS, ["floor", "shallow", "deep", "pit"], ghost)
	_shadow = shade_mesh[0]
	_shadow_links = shade_mesh[1]
	# As peças que separam o chão: um ponto de cada lado.
	var extra := {}
	var sides := {}
	for spec in [["shadow_gate", Plan.PUZZLE["shadow_grate"]], ["niche_gate", Plan.PUZZLE["niche_grate"]], ["tomb_seal", Plan.PUZZLE["tomb_seal"]], ["shortcut", [Plan.GRATE["a"], Plan.GRATE["b"]]]]:
		for u in [.3, .5, .7]:
			var middle: Vector2 = (spec[1][0] as Vector2).lerp(spec[1][1], u)
			sides[spec[0] + str(u)] = [spec[0], middle + Vector2(0, -.5), middle + Vector2(0, .5)]
	sides["step"] = ["step", Vector2(17, 19), Vector2(17, 21.25)]
	for entry in sides.values():
		var a: Variant = _closest(_body, _at(entry[1]), 14.0)
		var b: Variant = _closest(_body, _at(entry[2]), 14.0)
		_check(a != null and b != null, "Há chão dos dois lados de %s" % entry[0])
		if a == null or b == null: continue
		_check(_comp[a] != _comp[b], "Fechada, a peça %s separa o chão (%s | %s)" % [entry[0], _point_of(a), _point_of(b)])
		_gates.append([entry[0], _comp[a], _comp[b]])
		extra[a] = extra.get(a, []) + [[b, .9]]
		extra[b] = extra.get(b, []) + [[a, .9]]
	# O que a sombra abre, de onde o corpo pode soltá-la, e se o corpo chega a tempo.
	var targets := {"shadow_gate": [_at(Plan.PUZZLE["shadow_lever"]), REACH, false],
		"shortcut": [Layout.iso(Plan.marker("lever")), REACH, false],
		"step": [_at(Plan.PUZZLE["drowned_plate"]), Puzzles.PLATE_REACH, true]}
	var shadow_from := {}
	for gate in targets:
		var target: Array = targets[gate]
		var reach_shadow := _spread(_shadow_links, _near(_shadow, target[0], target[1], target[2]), SHADOW_PATH)
		var body_to := _spread(_links, _near(_body, target[0], target[1] if not target[2] else 12.0, target[2]), BODY_PATH, extra)
		var comps := {}
		for key in reach_shadow:
			if _body.has(key) and body_to.get(key, INF) <= BODY_PATH: comps[_comp[key]] = true
		_check(not comps.is_empty(), "A sombra alcança %s de um lugar onde o corpo fica de pé, e o corpo cumpre a tempo" % gate)
		shadow_from[gate] = comps
	# Duas Vozes: o corpo em F, a sombra até S, o corpo de F até S com o nicho aberto.
	var was := _near(_body, _at(Plan.PUZZLE["voice_was"]), Puzzles.VOICE_REACH, true)
	var would_shadow := _spread(_shadow_links, _near(_shadow, _at(Plan.PUZZLE["voice_would"]), Puzzles.VOICE_REACH, true), SHADOW_PATH)
	var would_body := _spread(_links, _near(_body, _at(Plan.PUZZLE["voice_would"]), 12.0, true), BODY_PATH, extra)
	var voices_comps := {}
	for key in was:
		if would_shadow.get(key, INF) <= SHADOW_PATH and would_body.get(key, INF) <= BODY_PATH: voices_comps[_comp[key]] = true
	_check(not voices_comps.is_empty(), "Das Duas Vozes: do F a sombra chega a S e o corpo também, a tempo")
	var goals := {"pedestal": _comp_of(Layout.iso(Plan.marker("shadow")), REACH), "alavanca_camara": _comp_of(_at(Plan.PUZZLE["shadow_lever"]), REACH),
		"alavanca_capela": _comp_of(Layout.iso(Plan.marker("lever")), REACH), "tumba": _comp_of(Layout.iso(Plan.marker("tombs")), REACH),
		"porta_inscricoes": _comp_of(Layout.iso(Plan.marker("scripture")), REACH), "oferenda": _comp_of(_at(Plan.PUZZLE["drowned_plate"]), REACH),
		"placa_s": _comp_of(_at(Plan.PUZZLE["voice_would"]), 12.0)}
	for id in Plan.NOUS: goals[id] = _comp_of(Layout.iso(Plan.marker(id)), REACH)
	for goal in goals: _check(not goals[goal].is_empty(), "%s tem chão por perto" % goal)
	var hand := {"shadow_gate": goals["alavanca_camara"], "shortcut": goals["alavanca_capela"]}
	var starts := {}
	for id in ["well_rest_spawn", "lament_rest_spawn", "arrival"]:
		var key: Variant = _closest(_body, Layout.iso(Plan.marker(id)), 20.0)
		_check(key != null, "A torre %s está no chão" % id)
		if key != null: starts[id] = _comp[key]
	# Sem nada aberto, e sem a sombra, o Poço não chega ao salão nem à Tumba: as peças contam.
	var bare := _closure(starts.get("well_rest_spawn", -1), {}, false, hand, {}, {})
	_check(not goals["placa_s"].any(func(c): return bare.has(c)) and not goals["tumba"].any(func(c): return bare.has(c)), "Sem a sombra, as grades fecham mesmo o caminho")
	var stuck := 0
	var runs := 0
	for mask in range(1 << IDS.size()):
		var have: Array = []
		for index in range(IDS.size()):
			if mask & (1 << index): have.append(IDS[index])
		var open := {"shadow_gate": Plan.ID_SHADOW_GRATE in have, "niche_gate": Plan.ID_VOICES in have, "tomb_seal": Plan.tomb_open(have),
			"shortcut": Plan.ID_SHORTCUT in have, "step": Plan.ID_DROWNED in have}
		for start in starts:
			runs += 1
			var reach := _closure(starts[start], open, Plan.ID_SHEUT in have, hand, shadow_from, voices_comps, goals["pedestal"])
			for goal in goals:
				if not goals[goal].any(func(c): return reach.has(c)):
					stuck += 1
					if stuck <= 6: _check(false, "Preso: de %s com %s não chega a %s" % [start, have, goal])
	_check(stuck == 0 and runs == 64 * starts.size(), "Grafo de alcance: %d combinações de IDs x %d torres, %d metas presas" % [1 << IDS.size(), starts.size(), stuck])
	print("GRAFO pontos=%d sombra=%d componentes=%d %d ms" % [_body.size(), _shadow.size(), count, Time.get_ticks_msec() - started])


## Componentes alcançados, abrindo peças até não mudar mais nada.
func _closure(start: int, open_from_ids: Dictionary, sheut_held: bool, hand: Dictionary, shadow_from: Dictionary, voices_comps: Dictionary, pedestal: Array = []) -> Dictionary:
	var open := open_from_ids.duplicate()
	var held := sheut_held
	var reach := {}
	var changed := true
	while changed:
		changed = false
		reach = {start: true}
		var grew := true
		while grew:
			grew = false
			for gate in _gates:
				if not open.get(gate[0], false): continue
				if reach.has(gate[1]) != reach.has(gate[2]):
					reach[gate[1]] = true
					reach[gate[2]] = true
					grew = true
		if not held and pedestal.any(func(c): return reach.has(c)):
			held = true
			changed = true
		for gate in hand:
			if not open.get(gate, false) and hand[gate].any(func(c): return reach.has(c)):
				open[gate] = true
				changed = true
		if held:
			for gate in shadow_from:
				if not open.get(gate, false) and shadow_from[gate].keys().any(func(c): return reach.has(c)):
					open[gate] = true
					changed = true
			if not open.get("niche_gate", false) and voices_comps.keys().any(func(c): return reach.has(c)):
				open["niche_gate"] = true
				open["tomb_seal"] = true
				changed = true
	return reach


# ---------------------------------------------------------------- (a) o pedestal e a Câmara

func _test_pedestal() -> void:
	world.store.data["collected"] = [Plan.ID_E2]
	world.store.data["souls"] = []
	Puzzles.sync(world)
	await _place(Vector2(39, 8.35))
	await _tap("interact")
	await _frames(3)
	_check(world.hud.overlay == "dialog" and world.hud.dialog_body.contains("pedestal"), "E no pedestal: o texto de sempre")
	_check(not Souls.has(world.store.data, Sheut.ID), "Enquanto o texto está aberto, a alma ainda não entrou")
	await _esc()
	_check(world.hud.overlay == "", "Esc fecha o texto")
	await create_timer(.8).timeout
	_check(not world.player.controls_enabled and world.player.gesture == "meditar", "No rito, Senu se ajoelha e não anda")
	var figure := false
	for node in world.actors.get_children():
		if node is Sheut.ShadowBody: figure = true
	_check(figure, "A sombra se solta do corpo durante o rito")
	await create_timer(2.2).timeout
	_check(Souls.has(world.store.data, Sheut.ID) and _has(Plan.ID_SHEUT), "Depois do rito: souls tem sheut e cata_sheut entra em collected")
	_check(world.player.controls_enabled and world.player.gesture == "", "Os controles voltam depois do rito")
	_check(not world.has_meta("sheut_rite"), "O rito termina e não fica pendurado")
	await _tap("interact")
	await _frames(3)
	_check(world.hud.dialog_body.contains("tem dono"), "Com a alma, o pedestal conta outra coisa")
	await _esc()
	_check(not world.has_meta("sheut_rite") and world.player.controls_enabled, "Ler de novo não repete o rito")


## O título só muda dentro da sala; o corredor guarda o da sala de onde Senu vem.
func _test_titles() -> void:
	var sombra := "Câmara da Sombra"
	_check(Plan.area_name(Plan.at(Vector2(39, 13)), "", sombra) == sombra, "No corredor da Câmara o título ainda é o da Câmara")
	_check(Plan.area_name(Plan.at(Vector2(39, 18)), "", sombra) == "Salão das Duas Vozes", "Dentro do Salão, o título é o do Salão")
	_check(Plan.area_name(Plan.at(Vector2(4, 30)), "", "Capela do Lamento") == "Capela do Lamento", "Diante do lacre ainda é a Capela")
	_check(Plan.area_name(Plan.at(Vector2(4, 35)), "", "Capela do Lamento") == "Tumba das Irmãs", "Dentro da Tumba, a Tumba")
	_check(Plan.room_at(Plan.at(Vector2(4, 30))) == "cata_tumba", "A sala do corredor, para o som e o mapa, não mudou")


func _test_camara() -> void:
	var gate: PortGate = _parts()["shadow_gate"]
	var lever = _parts()["shadow_lever"]
	_check(not gate.opened and lever.active and gate.is_in_group(Sheut.BARS), "Câmara: grade fechada, no grupo sheut_bars; alavanca erguida")
	var reading = _parts()["shadow_read"]
	await _place(Plan.PUZZLE["shadow_read"] + Vector2(0, -.15))
	_check(world.nearest == reading, "Do lado norte, a grade se lê")
	await _tap("interact")
	await _frames(2)
	_check(world.hud.dialog_body.contains("sombra"), "Com a alma, a leitura lembra que a sombra cabe entre as barras")
	await _esc()
	_check(world.player.global_position.distance_to(lever.position) > 44.0, "Do norte o braço não alcança a alavanca (%.0f px)" % world.player.global_position.distance_to(lever.position))
	var start: Vector2 = world.player.global_position
	var health: int = world.player.health
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	_check(Sheut.capturing(world), "V solta a sombra diante da grade")
	var reached := await _walk([Plan.PUZZLE["shadow_lever"] + Vector2(0, -.55)], true, 3.0)
	_check(reached and world.nearest == lever, "A sombra passa a grade e o aviso segue até a alavanca")
	await _tap("interact")
	_check(Sheut.promising(world) and gate.opened and not _has(Plan.ID_SHADOW_GRATE), "A sombra puxa: a grade abre e nada é gravado")
	# A alavanca está longe, na tela, do pilar da grade do nicho (onde parecia enfeite).
	_check(absf(lever.position.x - _at(Plan.PUZZLE["niche_grate"][0]).x) > 24.0, "A alavanca não fica em cima do pilar da outra grade")
	# Falha: o tempo acaba com o corpo parado.
	sheut.promise_left = minf(sheut.promise_left, .4)  # o relógio de 12 s é do sheut_test
	await _wait_idle(13.0)
	await _frames(3)
	_check(world.player.global_position.distance_to(start) <= 1.0, "Falhar devolve o corpo ao ponto de partida (%.1f px)" % world.player.global_position.distance_to(start))
	_check(not gate.opened and lever.active and not lever.promised and not _has(Plan.ID_SHADOW_GRATE), "Falhar fecha a grade e não grava")
	_check(world.player.health == health, "Falhar não tira vida")
	# Acerto: a sombra puxa e o corpo cumpre.
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	await _walk([Plan.PUZZLE["shadow_lever"] + Vector2(0, -.55)], true, 3.0)
	await _tap("interact")
	_check(Sheut.promising(world), "Segunda promessa aberta")
	var walked := await _walk([Plan.PUZZLE["shadow_lever"] + Vector2(0, -.6)])
	_check(walked and world.nearest == lever, "O corpo atravessa a grade aberta até a alavanca")
	await _tap("interact")
	await _frames(3)
	_check(not Sheut.promising(world) and "PROMESSA CUMPRIDA" in said, "O corpo puxa: promessa cumprida")
	_check(_has(Plan.ID_SHADOW_GRATE) and gate.opened and not lever.active and not _parts()["shadow_read"].active, "Cumprida: cata_grade_sombra gravado e a grade fica aberta")
	await _wait_cooldown()


func _test_stairs_refuse() -> void:
	# Uma promessa aberta (alavanca do atalho, a sombra pela Rotunda) e a escada recusa.
	world.store.data["collected"].erase(Plan.ID_SHORTCUT)
	Puzzles.sync(world)
	await _place(Vector2(4, 16.9))
	await _tap(Sheut.ACTION)
	await _walk([Vector2(6.3, 18.6)], true, 3.0)
	await _tap("interact")
	_check(Sheut.promising(world), "Promessa aberta no atalho")
	var at: Vector2 = world.player.global_position
	_check(not Catacombs.travel(world, Plan.THRESHOLD["outside"]), "A escada recusa com promessa aberta")
	await _frames(2)
	_check(world.player.global_position == at and not world.house_busy, "Senu não sobe")
	sheut.promise_left = minf(sheut.promise_left, .4)  # o relógio de 12 s é do sheut_test
	await _wait_idle(13.0)
	await _frames(3)
	_check(not world.get_meta("catacombs_gate").opened and not _has(Plan.ID_SHORTCUT), "A promessa desfeita fecha o atalho")
	await _wait_cooldown()


# ---------------------------------------------------------------- (b) o Nível Alagado

func _test_drowned() -> void:
	var step = _parts()["drowned_step"]
	var plate = _parts()["drowned_plate"]
	var offering = _parts()["offering"]
	_check(not step.up and step.edges().size() == 2 and step.edges().all(func(e): return not e.disabled), "Alagado: a pedra afundada; as duas beiras do degrau seguram o corpo")
	_check(not offering.active and not offering.visible, "A oferenda não aparece antes")
	await _place(Vector2(17, 21.35))
	var shore: Vector2 = world.player.global_position
	_check(world.player.test_move(Transform2D(0, shore), _at(Vector2(17, 19)) - shore), "Antes, a ilha é inalcançável a pé")
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	var crossed := await _walk([Vector2(17, 20.2)], true, 2.0)
	_check(crossed, "A sombra anda sobre a água funda")
	await _walk([Vector2(17, 19.0)], true, 2.0)
	_check(Sheut.promising(world) and step.up and not _has(Plan.ID_DROWNED), "A sombra pisa a placa: a pedra sobe, nada gravado")
	await _frames(3)
	_check(step.edges().all(func(e): return e.disabled), "Com a pedra erguida, a beira do degrau se abre")
	# Falha: o tempo acaba e a pedra afunda depois do corpo voltar.
	sheut.promise_left = minf(sheut.promise_left, .4)  # o relógio de 12 s é do sheut_test
	await _wait_idle(13.0)
	await _frames(3)
	_check(world.player.global_position.distance_to(shore) <= 1.0 and not step.up, "Falhar: o corpo volta à água rasa e a pedra afunda")
	await _frames(2)
	_check(step.edges().all(func(e): return not e.disabled), "A beira volta a segurar o corpo")
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	await _walk([Vector2(17, 20.2), Vector2(17, 19.0)], true, 3.0)
	_check(Sheut.promising(world), "Segunda promessa na placa")
	await _frames(3)
	var walked := await _walk([Vector2(17, 20.0), Vector2(17, 19.05)])
	await _frames(3)
	_check(walked and _has(Plan.ID_DROWNED) and not Sheut.promising(world), "O corpo atravessa a pedra e pisa a placa: cumprida")
	_check(plate.solved and offering.active and offering.visible, "A laje afunda e mostra a oferenda")
	var coins: int = int(world.store.data["coins"])
	var xp: int = int(world.store.data["xp"])
	_check(world.nearest == offering, "A oferenda está ao alcance na ilha")
	await _tap("interact")
	await _frames(2)
	_check(world.hud.dialog_body.contains("nome raspado"), "A oferenda conta a sua história")
	await _esc()
	await create_timer(2.2).timeout
	_check(int(world.store.data["coins"]) == coins + Puzzles.OFFERING_COINS and int(world.store.data["xp"]) == xp + Puzzles.OFFERING_XP, "A oferenda paga 40 óbolos e 30 de experiência (%d, %d)" % [int(world.store.data["coins"]) - coins, int(world.store.data["xp"]) - xp])
	_check(_has(Plan.ID_OFFERING) and not offering.active, "E paga uma vez só")
	_check(not world.activate(offering), "Apertar de novo não paga")
	await _place(Vector2(17, 21.35))
	_check(not world.player.test_move(Transform2D(0, world.player.global_position), _at(Vector2(17, 19.2)) - world.player.global_position), "Depois, a pedra fica: a ilha se alcança a pé")
	await _wait_cooldown()


# ---------------------------------------------------------------- (c) as Duas Vozes

func _test_voices() -> void:
	var gate: PortGate = _parts()["niche_gate"]
	var seal: PortGate = _parts()["tomb_seal"]
	var floor_art = _parts()["voices_floor"]
	_check(not gate.opened and gate.is_in_group(Sheut.BARS) and not seal.opened, "Vozes: nicho fechado e Tumba lacrada")
	world.remove_meta("voices_tries")
	var was_plate = _parts()["voice_was"]
	_check(was_plate.reach() >= 20.0 and _parts()["voice_would"].reach() == was_plate.reach(), "F e S são lajes irmãs, do mesmo tamanho")
	_check(floor_art.groove_was.size() > 40 and floor_art.groove_would.size() > 150, "Cada placa tem o seu sulco até o desenho")
	# Pisar F sem querer: do meio da porta norte, só a seta para a esquerda leva à porta oeste por cima de F.
	await _place(Vector2(39.0, 17.0))
	var stepped := false
	_steer(Vector2(-1, 1))
	for frame in range(240):
		await physics_frame
		if was_plate.lit: stepped = true
		if _local(world.player.global_position).x < 34.0: break
	_keys_up()
	_check(stepped, "Indo da porta norte à oeste em linha reta, o corpo pisa F sem querer")
	_check(_local(world.player.global_position).x < 34.5, "E chega à porta oeste (%s)" % _local(world.player.global_position))
	# Só a sombra em S: nada prometido. O cenário fala antes do texto; o texto só na terceira.
	for attempt in range(3):
		await _place(Vector2(41.0, 18.4))
		await _wait_cooldown()
		world.hud.message = ""
		await _tap(Sheut.ACTION)
		await _walk([Vector2(42.4, 17.2), Vector2(43, 15.6)], true, 3.0)
		await _frames(2)
		_check(not Sheut.promising(world) and not gate.opened, "Tentativa %d: S sem peso em F não promete nada" % (attempt + 1))
		_check(_parts()["voice_would"].lit and not was_plate.lit, "Só a metade do que seria acende")
		_check(was_plate.calling(), "Tentativa %d: F chama (a metade sem peso pisca)" % (attempt + 1))
		var whisper: Variant = world.get_meta("voices_whisper", null)
		_check(is_instance_valid(whisper) and whisper.position.distance_to(_at(Plan.PUZZLE["voices_head_a"])) < 1.0, "Tentativa %d: a cabeça A sussurra" % (attempt + 1))
		await create_timer(2.8).timeout
		var hint: String = Plan.PUZZLE_TEXTS["voices_hint"]
		if attempt < 2:
			_check(world.hud.message != hint, "Tentativa %d: ainda sem texto de dica" % (attempt + 1))
		else:
			_check(world.hud.message == hint, "Na terceira, a frase vem")
		await _tap(Sheut.ACTION)
	_check(int(world.get_meta("voices_tries", 0)) == 3, "As três tentativas contam")
	var hint_text: String = Plan.PUZZLE_TEXTS["voices_hint"]
	_check(not "pes" in hint_text and not "corpo" in hint_text and not "placa" in hint_text, "A dica não diz a solução")
	await _wait_cooldown()
	_check(not was_plate.calling(), "Sem a sombra em S, F para de chamar")
	# Certo: o corpo em F, a sombra em S.
	await _place(Vector2(37, 21.5))
	await _walk([Plan.PUZZLE["voice_was"]])
	await _frames(2)
	var start: Vector2 = world.player.global_position
	_check(_parts()["voice_was"].lit and not floor_art.open, "O corpo em F acende a metade do que foi")
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	await _walk([Vector2(40.0, 20.5), Vector2(41.6, 17.8), Vector2(43, 15.6)], true, 4.0)
	await _frames(2)
	_check(world.hud.message == "As duas bocas falam juntas.", "O acerto não soa como recusa: %s" % world.hud.message)
	_check(Sheut.promising(world) and gate.opened and floor_art.open and not _has(Plan.ID_VOICES), "Corpo em F e sombra em S: o desenho abre, o nicho também, nada gravado")
	# Falha: o corpo vai a outro lugar.
	await _walk([Vector2(36.5, 21)])
	sheut.promise_left = minf(sheut.promise_left, .4)  # o relógio de 12 s é do sheut_test
	await _wait_idle(13.0)
	await _frames(3)
	_check(world.player.global_position.distance_to(start) <= 1.0 and not gate.opened and not floor_art.open, "Falhar devolve o corpo a F e fecha o nicho")
	_check(not seal.opened, "O lacre continua")
	await _wait_cooldown()
	await _tap(Sheut.ACTION)
	await _walk([Vector2(40.0, 20.5), Vector2(41.6, 17.8), Vector2(43, 15.6)], true, 4.0)
	await _frames(2)
	_check(Sheut.promising(world), "Nova promessa nas vozes")
	var walked := await _walk([Vector2(40.0, 20.5), Vector2(41.6, 17.8), Vector2(43, 15.6)])
	await _frames(3)
	_check(walked and _has(Plan.ID_VOICES) and not Sheut.promising(world), "O corpo entra no nicho e pisa S: cumprida")
	_check(gate.opened and seal.opened and not _parts()["tomb_read"].active, "O nicho fica aberto e o lacre da Tumba se rompe")
	await _frames(2)
	await _place(Plan.PUZZLE["tomb_ashore"])
	var crossed := await _walk([Vector2(4, 31.5), Vector2(4, 35)])
	_check(crossed, "Senu passa o lacre e entra na Tumba")
	await _wait_cooldown()


func _test_shortcut_by_shadow() -> void:
	world.store.data["collected"].erase(Plan.ID_SHORTCUT)
	Puzzles.sync(world)
	await _place(Vector2(4, 16.9))
	await _tap(Sheut.ACTION)
	await _walk([Vector2(6.3, 18.6)], true, 3.0)
	await _tap("interact")
	var gate: PortGate = world.get_meta("catacombs_gate")
	_check(Sheut.promising(world) and gate.opened and gate.is_in_group(Sheut.BARS), "A sombra vinda da Rotunda passa a grade e puxa o atalho")
	var walked := await _walk([Vector2(4, 17.9), Vector2(6.2, 18.6)])
	await _tap("interact")
	await _frames(3)
	_check(walked and _has(Plan.ID_SHORTCUT) and not Sheut.promising(world) and gate.opened, "O corpo puxa a mesma alavanca: atalho aberto para sempre")
	await _wait_cooldown()


# ---------------------------------------------------------------- 12: disco só na torre, e de volta

func _disk() -> Dictionary:
	var store := SaveStore.new(world.store.path)
	return store.data if store.load_progress() else {}


func _test_disk_and_reload() -> void:
	var before := _disk()
	_check(not before.is_empty() and not Plan.ID_VOICES in before["collected"] and not Plan.ID_DROWNED in before["collected"], "Antes da torre, nada dos enigmas está no disco")
	await _place(Plan.MARKERS["well_rest_spawn"])
	world._tower_closed_until = 0
	var tower: Node = null
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "well_rest": tower = item
	_check(world.activate(tower), "Senu medita na Torre do Poço")
	await _frames(4)
	world.hud.show_overlay("")
	paused = false
	world.tower_overlay_closed()
	var after := _disk()
	for id in [Plan.ID_SHEUT, Plan.ID_SHADOW_GRATE, Plan.ID_DROWNED, Plan.ID_OFFERING, Plan.ID_VOICES, Plan.ID_SHORTCUT, Plan.ID_E2]:
		_check(id in after.get("collected", []), "Na torre, %s vai ao disco" % id)
	_check(after.get("souls", []) == ["sheut"] and int(after.get("version", 0)) == 1, "souls = [sheut] e versão 1 no disco")
	_check(not Plan.ID_TUMB_FREE in after.get("collected", []), "Um jogo novo não ganha a Tumba de graça")
	world = await _open(world.store.path)
	await _frames(3)
	var p := _parts()
	_check(p["shadow_gate"].opened and not p["shadow_lever"].active, "Recarregado: a grade da Câmara continua aberta")
	_check(p["drowned_step"].up and p["drowned_plate"].solved and not p["offering"].active, "Recarregado: a pedra continua erguida e a oferenda, recolhida")
	await _frames(2)
	_check(p["drowned_step"].edges().all(func(e): return e.disabled), "Recarregado: a beira do degrau continua aberta")
	_check(p["niche_gate"].opened and p["tomb_seal"].opened and p["voices_floor"].solved, "Recarregado: nicho aberto e lacre rompido")
	var voices: Node = null
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "cata_voices": voices = item
	await _place(Plan.MARKERS["voices"] + Vector2(.6, .6))
	_check(world.activate(voices) and world.hud.dialog_body.contains("Duas irmãs"), "As duas bocas contam a história depois")
	await _esc()


func _test_reloaded_shades() -> void:
	# Ao carregar: a sombra gravada na ilha, sem a pedra erguida, espera na água rasa.
	var spot := _at(Vector2(17, 19))
	var shade := {"x": snappedf(spot.x, .01), "y": snappedf(spot.y, .01), "room": "a02", "fragments": 5, "coins": 20}
	world = await _open(_fresh_save("sombra_ilha", {"shade": shade, "collected": [Plan.ID_E2]}))
	await _frames(3)
	var node: Node2D = DeathShade.node(world)
	_check(node != null and _local(node.position).distance_to(Plan.PUZZLE["drowned_ashore"]) < .05, "Recarregado: a sombra da ilha espera na água rasa")
	var kept: Dictionary = world.store.data["shade"]
	_check(Vector2(kept["x"], kept["y"]).distance_to(spot) < 1.0, "Só a figura muda de lugar: o registro continua igual")
	if node == null: return
	# O mesmo caminho (Catacombs._free_shade, chamado ao montar) para o nicho e a Tumba.
	for case in [[Vector2(43, 15.4), "niche_ashore", []], [Vector2(3.5, 40), "tomb_ashore", []], [Vector2(4, 32), "tomb_ashore", []],
			[Vector2(3.5, 40), "", [Plan.ID_TUMB_FREE]], [Vector2(43, 15.4), "", [Plan.ID_VOICES]], [Vector2(17, 19), "", [Plan.ID_DROWNED]]]:
		world.store.data["collected"] = [Plan.ID_E2] + case[2]
		node.position = _at(case[0])
		Catacombs._free_shade(world)
		var expected: Vector2 = case[0] if case[1] == "" else Plan.PUZZLE[case[1]]
		_check(_local(node.position).distance_to(expected) < .05, "Sombra em %s com %s: fica em %s" % [case[0], case[2], expected])
		_check(not world.player.test_move(Transform2D(0, node.position), Vector2(.1, .1)), "Em chão livre (%s)" % [expected])
