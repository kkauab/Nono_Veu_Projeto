extends SceneTree
## Casa da Vida, entrega 3: o Escriba sem rosto no mundo real (docs/CASA_DA_VIDA.md, seção 4).
## Folha e tempos, os três sinais, aparo e volta, coluna, fuga, atordoamento, nome errado, torre e save.
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Names = preload("res://scripts/world/life_house_names.gd")
const Scribe = preload("res://scripts/actors/life_house_scribe.gd")
const InkSign = preload("res://scripts/actors/ink_sign.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Tempo = preload("res://scripts/actors/enemy_tempo.gd")
const View = preload("res://scripts/actors/enemy_3d2d_view.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const Economy = preload("res://scripts/economy/economy.gd")

var checks := 0
var failures: Array[String] = []
var world: Node2D
var hero: Node2D
var foe: Node2D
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
	print("LIFE_HOUSE_SCRIBE_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(240.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE life house scribe test needs the real world; append -- --qa")
		quit(1)
		return
	_sheet()
	_tables()
	var folder := "user://qa/life_house_scribe_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _reopen(folder + "/mundo.json")
	await _sleeps_and_wakes()
	await _three_signs()
	await _parried()
	await _blocked()
	await _keeps_away()
	await _wrong_name()
	await _tower()
	_finish("ok")


func _reopen(path: String) -> void:
	world = MainScene.instantiate()
	world.qa_save_path = path
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	hero = world.player
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	await _settle()


func _settle(frames := 4) -> void:
	for index in frames:
		await physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if condition.call():
			return true
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	return condition.call()


func _house() -> Array:
	return get_nodes_in_group("life_house_enemies").filter(func(enemy): return not enemy.is_queued_for_deletion())


func _signs() -> Array:
	return get_nodes_in_group("ink_signs").filter(func(one): return not one.is_queued_for_deletion() and not one.dead)


func _metric(vector: Vector2) -> Vector2:
	return Vector2(vector.x, vector.y / .7)


## Os dois na mesma sala, a essa distância, com a linha livre: Senu à direita do Escriba.
func _face_off(distance: float) -> void:
	for one in get_nodes_in_group("ink_signs"):
		one.queue_free()
	hero.heal_full()
	hero.invulnerability_timer = 0.0
	foe.set_physics_process(false)
	foe.reset_enemy()
	var at := Vector2.INF
	for tile: Vector2i in Plan.tiles():
		var here := Layout.iso(Vector2(tile))
		var there := here + Vector2(distance, 0)
		if Plan.room_at(Layout.unproject(there)) == Plan.room_at(Vector2(tile)) and foe.clear_line(here, there) \
				and not hero.test_move(Transform2D(0, there), Vector2(.1, .1)) and not hero.test_move(Transform2D(0, here), Vector2(-30, 0)) and not hero.test_move(Transform2D(0, here), Vector2(0, 20)):
			at = here
			break
	_check(at != Vector2.INF, "Há onde enfrentá-lo a %d px" % distance)
	foe.global_position = at
	hero.reset_at(at + Vector2(distance, 0))
	hero.controls_enabled = false
	hero.facing = Vector2.LEFT
	hero.invulnerability_timer = 0.0
	await _settle(2)


# ---------------------------------------------------------------- dados

func _sheet() -> void:
	var sheet = View.sheet("escriba")
	_check(sheet != null, "A folha do Escriba existe")
	if sheet == null:
		return
	for clip in ["idle", "walk", "recuar", "attack", "hurt", "stagger", "death"]:
		_check(sheet.has_clip(clip) and range(8).all(func(way): return sheet.cel(clip, way, 0)[0].size.y > 15), "Clipe %s em 8 direções" % clip)
	var tempo: Dictionary = Tempo.of("escriba")
	_check(absf(sheet.event_time("attack", "contato") - tempo["windup"]) < .03, "A pena risca no fim do aviso de 0,40 s")
	for index in [1, 2]:
		var at: float = sheet.event_time("attack", "contato_%d" % (index + 1)) - sheet.event_time("attack", "contato")
		_check(absf(at - Scribe.GAP * index) < .04, "O sinal %d parte com o gesto (%.2f s)" % [index + 1, at])
	_check(absf(sheet.event_time("attack", "recuperacao") - sheet.event_time("attack", "contato") - tempo["strike"]) < .04, "Os três gestos duram o que dura o golpe")
	_check(is_equal_approx(tempo["strike"], Scribe.GAP * 2 + Scribe.FOLLOW) and is_equal_approx(tempo["recover"], Scribe.OPENING), "Os tempos do código e da tabela são os mesmos")
	_check(sheet.data["passada"] > 20.0, "A passada foi medida no Blender")


func _tables() -> void:
	_check(is_equal_approx(Inscriptions.multiplier("hapi", "escriba"), 1.5) and is_equal_approx(Inscriptions.multiplier("thoth", "escriba"), .65), "Fraco à água, resiste à mente")
	_check(Economy.reward_for("vida_escriba_01", "escriba", false)["xp"] == 13, "Tem recompensa própria")


# ---------------------------------------------------------------- jogo

func _sleeps_and_wakes() -> void:
	var ids := _house().map(func(enemy): return enemy.enemy_id)
	_check("vida_escriba_01" in ids and "vida_escriba_02" in ids, "Os dois Escribas estão nos seus lugares")
	for enemy in _house():
		_check(not enemy.test_move(enemy.global_transform, Vector2(.1, .1)), "%s nasce em chão livre" % enemy.enemy_id)
		_check(enemy.target == hero and (enemy.health == 90 or enemy.archetype != "escriba"), "%s conhece Senu, e o Escriba tem 90 de vida" % enemy.enemy_id)
	foe = _house().filter(func(enemy): return enemy.enemy_id == "vida_escriba_01")[0]
	foe.set_physics_process(true)
	await _settle(30)
	_check(foe.state == foe.State.WAIT, "Longe de Senu, continua escrevendo")
	await _face_off(150.0)
	foe.set_physics_process(true)
	_check(await _until(func(): return foe.state == foe.State.WINDUP, 1.5), "Ao ver Senu, começa a escrever")


func _three_signs() -> void:
	await _face_off(150.0)
	foe.set_physics_process(true)
	await _until(func(): return foe.state == foe.State.WINDUP, 1.5)
	var start := Engine.get_physics_frames()
	var at := []
	var seen := {}
	while at.size() < 3 and Engine.get_physics_frames() - start < 240:
		for one in _signs():
			if not seen.has(one.get_instance_id()):
				seen[one.get_instance_id()] = true
				at.append((Engine.get_physics_frames() - start) / 60.0)
		# Só a contagem interessa: os sinais não chegam a ferir.
		hero.invulnerability_timer = 1.0
		await physics_frame
	_check(at.size() == 3 and absf(at[0] - .4) < .06 and absf(at[1] - at[0] - .7) < .05 and absf(at[2] - at[1] - .7) < .05, "Três sinais: 0,40 s e depois um a cada 0,70 s %s" % [at])
	_check(await _until(func(): return foe.state == foe.State.RECOVER, .5), "Depois do terceiro, baixa a pena")
	_check(is_equal_approx(foe._recovery_length, .9), "E fica aberto por 0,90 s")
	# Um sinal que acerta: 12 de dano, menos o que a árvore tira.
	await _face_off(120.0)
	foe.set_physics_process(true)
	var health: int = hero.health
	_check(await _until(func(): return hero.health < health, 3.0) and health - hero.health == 12, "Um sinal tira 12 (%d)" % (health - hero.health))


func _parried() -> void:
	for precise in [false, true]:
		await _face_off(130.0)
		foe.set_physics_process(true)
		await _until(func(): return not _signs().is_empty(), 2.0)
		if _signs().is_empty():
			_check(false, "O sinal sai")
			return
		var ink: Node2D = _signs()[0]
		var near := 13.5 if precise else 38.0
		await _until(func(): return _metric(ink.global_position - hero.global_position).length() < near, 2.0)
		hero.controls_enabled = true
		hero.facing = Vector2.LEFT
		hero.parry_cooldown_remaining = 0.0
		var life: int = hero.health
		_check(hero.try_parry(), "Senu ergue a guarda")
		_check(await _until(func(): return ink.returned, .5) and hero.health == life, "O aparo vira o sinal")
		_check(ink.damage == (36 if precise else 24), "Dano da volta: %d" % ink.damage)
		var before: int = foe.health
		_check(await _until(func(): return foe.state == foe.State.STAGGER, 2.0), "O sinal acha quem o escreveu")
		_check(before - foe.health == ink.damage, "E o fere (%d)" % (before - foe.health))
		_check(foe._stagger_length == 1.6, "Ele fica aberto por 1,6 s")
		var alive := _signs().filter(func(one): return not one.returned).size()
		await _settle(60)
		_check(foe.state == foe.State.STAGGER and _signs().size() <= alive, "Calado: não escreve enquanto isso")
		hero.controls_enabled = false
	# A Verdade da árvore fere o dono, não a tinta.
	var one := InkSign.new()
	one.writer = foe
	var had: int = foe.health
	one.receive_hit(5, hero.global_position)
	_check(had - foe.health == 5, "O que o aparo devolve chega ao Escriba")
	one.free()


func _blocked() -> void:
	# Um sinal contra a primeira peça sólida alta da Casa: morre nela.
	var column: Node2D
	for prop in get_nodes_in_group("world_obstacles"):
		if Plan.has_point(Layout.unproject(prop.global_position)) and not foe.clear_line(prop.global_position + Vector2(-40, 0), prop.global_position + Vector2(40, 0)):
			column = prop
			break
	_check(column != null, "Há uma coluna")
	hero.reset_at(column.global_position + Vector2(60, 0))
	hero.invulnerability_timer = 0.0
	var life: int = hero.health
	var ink := InkSign.new()
	ink.writer = foe
	ink.target = hero
	ink.direction = Vector2.RIGHT
	ink.position = column.global_position + Vector2(-60, 0)
	world.actors.add_child(ink)
	_check(await _until(func(): return not is_instance_valid(ink), 2.0) and hero.health == life, "A coluna segura o sinal")


func _keeps_away() -> void:
	await _face_off(45.0)
	foe.set_physics_process(true)
	var start := _metric(foe.global_position - hero.global_position).length()
	_check(await _until(func(): return foe._backwards, 1.0), "De perto, recua")
	_check(foe._visual_facing.dot(_metric(hero.global_position - foe.global_position).normalized()) > .9, "Sem dar as costas a Senu")
	_check(await _until(func(): return _metric(foe.global_position - hero.global_position).length() > start + 25.0, 1.5), "E abre distância")
	_check(await _until(func(): return foe.state == foe.State.WINDUP, 3.0), "Depois volta a escrever")
	# Senu sai da Casa: posto, sem curar.
	foe.receive_hit(10, hero.global_position)
	var health: int = foe.health
	LifeHouse.arrive(world, Plan.TEMPLE["outside"])
	_check(foe.global_position == foe._spawn_position and foe.state == foe.State.WAIT and foe.health == health, "Senu saiu: volta ao posto com a vida que tinha")
	_check(_signs().is_empty(), "E nenhum sinal fica no ar")


func _wrong_name() -> void:
	var names: Node = Names.of(world)
	hero.reset_at(Layout.iso(Plan.at(Vector2(8, 11))))
	await _settle()
	names.on_wrong_name("khaemu", 0)
	var woken := _house().filter(func(enemy): return enemy.enemy_id == Plan.WOKEN)
	_check(woken.size() == 1, "O nome errado acorda um Escriba")
	if woken.is_empty():
		return
	_check(Plan.room_at(Layout.unproject(woken[0].position)) == "vida_nomes" and not woken[0].test_move(woken[0].global_transform, Vector2(.1, .1)), "Em pé na Ala dos Nomes, em chão livre")
	names.on_wrong_name("khaemu", 0)
	_check(_house().filter(func(enemy): return enemy.enemy_id == Plan.WOKEN).size() == 1, "Só um de cada vez")
	_check(await _until(func(): return woken[0]._arrival >= 1.0 and woken[0].state != woken[0].State.WAIT, 2.0), "Surge e já procura Senu")
	var at: Vector2 = woken[0].global_position
	await _settle(40)
	_check(woken[0].global_position.distance_to(at) > 10.0 or woken[0].state == woken[0].State.WINDUP, "E anda pela ala até vê-lo")
	woken[0].receive_hit(999, hero.global_position)
	_check(Plan.WOKEN in world.store.data["defeated"], "Vencido, fica registrado")


func _tower() -> void:
	foe.receive_hit(999, foe.global_position + Vector2(5, 0))
	_check("vida_escriba_01" in world.store.data["defeated"], "O Escriba cai")
	await _until(func(): return not is_instance_valid(foe), 1.5)
	_check(world._save_enemy_cycle(), "A torre grava")
	_check(not world.store.data["defeated"].any(func(id): return id in Plan.enemy_ids()), "E esquece os Escribas vencidos")
	world._renew_enemies()
	await _settle()
	var ids := _house().map(func(enemy): return enemy.enemy_id)
	ids.sort()
	_check(ids.filter(func(id): return "escriba" in id) == ["vida_escriba_01", "vida_escriba_02"], "Os dois voltam; o acordado, não: %s" % [ids])
