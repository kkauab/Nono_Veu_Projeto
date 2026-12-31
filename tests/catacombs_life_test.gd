extends SceneTree
## Vida das Catacumbas do Eco (scripts/world/catacombs_life.gd): pegadas que chegam antes, rastro
## dos Nichos, sombra do pedestal, gota ao contrário, passo do poço, silêncio, choro e bichos.
## Segunda rodada (Senu parado): fogo vivo e luz que respira, pinturas que se mexem, o vulto que
## vem antes, névoa do Alagado, estrelas da Tumba, nichos e corrente de ar.
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Life = preload("res://scripts/world/catacombs_life.gd")
const Ground = preload("res://scripts/world/catacombs_ground.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const TICK := 1.0 / 60.0

var checks := 0
var failures: Array[String] = []
var world: Node2D
var life: Node2D
var _holding := false

func _init() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _finish(status: String) -> void:
	for failure in failures: print("FAIL ", failure)
	print("CATACOMBS_LIFE_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)

func _run() -> void:
	create_timer(150.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE catacombs life test needs the real world; append -- --qa")
		quit(1)
		return
	var session := "user://qa/catacombs_life_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session))
	world = MainScene.instantiate()
	world.qa_save_path = session + "/world.json"
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	world.store.path = session + "/world.json"
	for enemy in get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	world.player.controls_enabled = false
	await _frames(3)
	life = world.world_stage.get_node_or_null("CatacombsLife")
	_check(life != null, "a vida das Catacumbas existe")
	if life == null:
		_finish("no_life")
		return
	await _test_outside()
	await _test_prints()
	await _test_tomb()
	_test_guide()
	await _test_guided_walk()
	await _test_shadow()
	await _test_drops()
	await _test_well()
	await _test_music()
	await _test_lament()
	await _test_fauna()
	await _test_fire()
	await _test_paintings()
	await _test_wraith()
	await _test_wraith_veiled()
	await _test_prints_veiled()
	await _test_still_life()
	await _test_pause()
	await _test_outside()
	_finish("ok")

func _frames(count: int) -> void:
	for index in range(count):
		await process_frame
		_dismiss()

## A primeira descida abre uma cena (a sombra do limiar) que pausa o jogo: o teste a fecha.
func _dismiss() -> void:
	if paused and not _holding:
		world.hud.show_overlay("")
		paused = false

func _wait(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame
		_dismiss()

func _place(tile: Vector2) -> void:
	world.player.reset_at(Layout.iso(Plan.at(tile)))
	world.player.controls_enabled = false

## Senu anda em linha reta (tiles locais por segundo). O relógio da vida anda à mão, em passos iguais:
## pelo relógio da máquina, um quadro longo dava um salto de mais de 40 px, que a vida lê como viagem.
func _walk(from: Vector2, speed: Vector2, seconds: float, watch := Callable()) -> void:
	_place(from)
	await _frames(2)
	life.set_process(false)
	var tile := Plan.at(from)
	for tick in roundi(seconds / TICK):
		tile += speed * TICK
		world.player.global_position = Layout.iso(tile)
		life._process(TICK)
		if watch.is_valid():
			watch.call()
	life.set_process(true)
	await _frames(1)

func _test_outside() -> void:
	world.player.reset_at(Layout.iso(Vector2(-20, 25)))
	await _frames(6)
	var clock: float = life._clock
	await _frames(6)
	_check(not life.visible and not life.air.visible, "fora das Catacumbas a vida some")
	_check(life.prints.is_empty() and life.drops.is_empty(), "fora das Catacumbas não sobram pegadas nem gotas")
	_check(not life.lament.playing, "fora das Catacumbas o choro cala")
	_check(is_equal_approx(clock, life._clock), "fora das Catacumbas o relógio da vida para")

func _test_prints() -> void:
	var seen := {"count": 0, "ahead": 0, "bad": 0, "wet": 0}
	var known := {}
	var watch := func() -> void:
		for footprint in life.prints:
			if known.has(footprint["id"]):
				continue
			known[footprint["id"]] = true
			seen["count"] += 1
			var hero: Vector2 = world.player.global_position
			var direction: Vector2 = footprint["dir"]
			if (footprint["at"] - hero).dot(direction) > 20.0:
				seen["ahead"] += 1
			var entry: Dictionary = Plan.tiles().get(Vector2i(Layout.unproject(footprint["at"]).round()), {})
			var kind := str(entry.get("kind", ""))
			if not (kind == "floor" or (kind == "shallow" and footprint["wet"])) or not life.floor_ok(footprint["at"], true):
				seen["bad"] += 1
			if footprint["wet"]:
				seen["wet"] += 1
	# Rotunda, Banquete, Sombra, Vozes, Lamento e o corredor dos Nichos, andando pelo chão livre.
	for path in [[Vector2(1.5, 10.5), Vector2(2.6, 0)], [Vector2(19.5, 9.5), Vector2(2.6, 0)], [Vector2(36.5, 9.0), Vector2(2.4, 0)],
			[Vector2(34.5, 22.5), Vector2(2.6, 0)], [Vector2(0.5, 26.6), Vector2(2.6, 0)], [Vector2(14.6, 25.6), Vector2(0, -2.4)]]:
		await _walk(path[0], path[1], 1.4, watch)
	_check(seen["wet"] >= 1, "no Nível Alagado a pegada é um anel na água rasa (%d)" % seen["wet"])
	_check(seen["count"] >= 10, "pegadas aparecem ao andar em cinco salas (%d)" % seen["count"])
	_check(seen["ahead"] >= seen["count"] * .9, "as pegadas nascem à frente de Senu (%d de %d)" % [seen["ahead"], seen["count"]])
	_check(seen["bad"] == 0, "nenhuma pegada sobre parede, água, vazio ou peça (%d ruins)" % seen["bad"])
	_check(life.prints.size() <= Life.MAX_PRINTS, "poucas pegadas ao mesmo tempo")
	# Parado, a pegada pisada some.
	await _wait(Life.PRINT_LIFE + Life.PRINT_FADE + .3)
	_check(life.prints.is_empty(), "as pegadas somem depois de pisadas ou esquecidas")

func _test_tomb() -> void:
	var count := {"n": 0}
	await _walk(Vector2(-2.5, 41.5), Vector2(2.6, 0), 1.6, func() -> void: count["n"] += life.prints.size())
	_check(count["n"] == 0, "na Tumba não há pegadas no pó, nem as de Senu")

## Em cada bifurcação da Galeria o rastro aponta o corredor que leva ao Nous.
func _test_guide() -> void:
	var field: Dictionary = Life.guide_field()
	var all := Plan.tiles(false)
	var room_tiles := 0
	for tile in all:
		if all[tile]["room"] == "cata_nichos" and Plan.walkable(all[tile]):
			room_tiles += 1
	_check(field.size() == room_tiles, "o rastro alcança todo o chão da Galeria (%d de %d)" % [field.size(), room_tiles])
	var forks := 0
	var right := 0
	var placed := 0
	for tile: Vector2i in field:
		var ways := 0
		for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if field.has(tile + direction):
				ways += 1
		if ways < 3 or field[tile] == 0:
			continue
		forks += 1
		world.player.global_position = Layout.iso(Vector2(tile))
		life._foot = 1
		var spot: Dictionary = life._guided_spot()
		if spot.is_empty():
			continue
		var lead := Vector2i(Layout.unproject(spot["at"]).round())
		if field.get(lead, 9999) < field[tile]:
			right += 1
		if life.floor_ok(spot["at"]):
			placed += 1
		else:
			print("NOTE bifurcação sem chão livre ", tile - Plan.ORIGIN)
	_check(forks >= 8, "a Galeria tem bifurcações para guiar (%d)" % forks)
	_check(right == forks, "em toda bifurcação a pegada vai para o corredor do Nous (%d de %d)" % [right, forks])
	_check(placed == forks, "a pegada guiada cabe no chão livre em toda bifurcação (%d de %d)" % [placed, forks])

func _test_guided_walk() -> void:
	var seen := {"guided": 0, "closer": 0}
	var field: Dictionary = Life.guide_field()
	var known := {}
	var watch := func() -> void:
		for footprint in life.prints:
			if known.has(footprint["id"]) or not footprint.get("guided", false):
				continue
			known[footprint["id"]] = true
			seen["guided"] += 1
			var hero := Vector2i(Layout.unproject(world.player.global_position).round())
			if field.get(Vector2i(Layout.unproject(footprint["at"]).round()), 9999) < field.get(hero, 0):
				seen["closer"] += 1
	# Andando para longe do Nous (para leste), o rastro ainda aponta para oeste.
	await _walk(Vector2(-15.5, -0.5), Vector2(2.4, 0), 1.6, watch)
	_check(seen["guided"] >= 2, "na Galeria as pegadas viram rastro (%d)" % seen["guided"])
	_check(seen["closer"] == seen["guided"], "o rastro aponta para o Nous, não para onde Senu anda (%d de %d)" % [seen["closer"], seen["guided"]])

func _test_shadow() -> void:
	_place(Vector2(37.6, 6.9))
	await _wait(1.2)
	_check(life.shadow_reach > .9, "perto do pedestal a sombra de Senu se estica (%.2f)" % life.shadow_reach)
	var shape: PackedVector2Array = life.long_shadow(0.0)
	_check(shape.size() >= 10, "a sombra esticada tem corpo e cabeça")
	var lamp := Layout.iso(Plan.at(Life.LAMP))
	var hero: Vector2 = world.player.global_position
	var tip := hero
	for point in shape:
		if point.distance_to(hero) > tip.distance_to(hero):
			tip = point
	_check(tip.distance_to(lamp) < hero.distance_to(lamp) * .5, "a sombra aponta para a lâmpada")
	_check(tip.distance_to(lamp) > 4.0, "a sombra para antes da lâmpada")
	var paints: Array = world.actors.get_children().filter(func(node): return node.get("kind") in ["pedestal", "table"] and node.get("life") == life)
	_check(paints.size() == 2, "pedestal pintado e mesa posta (%d)" % paints.size())
	_place(Vector2(42.0, 9.0))
	await _wait(1.0)
	_check(life.shadow_reach < .05, "longe do pedestal a sombra volta ao normal (%.2f)" % life.shadow_reach)

func _test_drops() -> void:
	_place(Vector2(20.6, 23.4))
	await _frames(3)
	life.drops.clear()
	life._drip_wait = 0.0
	await _frames(2)
	_check(life.drops.size() == 1, "no Nível Alagado cai uma gota ao contrário")
	if life.drops.is_empty():
		return
	var drop: Dictionary = life.drops[0]
	_check(Plan.is_shallow(Layout.unproject(drop["at"])), "o anel abre na água rasa")
	_check(drop["age"] < Life.DROP_FALL.x, "primeiro o anel; a gota ainda não caiu")
	await _wait(Life.DROP_END + .1)
	_check(not drop in life.drops, "a gota cai depois do anel e some")

func _test_well() -> void:
	var before: int = life.well_echoes
	_place(Vector2(8.4, 8.6))
	await _wait(1.3)
	_check(life.well_echoes == before + 1, "parado no poço, um passo sobe do fundo antes (%d)" % (life.well_echoes - before))
	var steps: int = life.own_steps
	await _walk(Vector2(8.4, 8.6), Vector2(1.5, 0), .5)
	_check(life.own_steps == steps + 1, "o primeiro passo de Senu vem depois e cumpre o do poço")
	await _walk(Vector2(8.4, 8.6), Vector2.ZERO, 1.3)
	_check(life.well_echoes == before + 2, "cada parada no poço ouve um passo só")

func _test_music() -> void:
	var music: Node = world.get_node_or_null("VeilPlaceMusic")
	if music == null:
		print("NOTE sem VeilPlaceMusic (--musicas-antigas)")
		return
	world.opening_active = false
	for case in [[Vector2(6, 2), "catacumbas_do_eco"], [Vector2(4, 41), ""], [Vector2(39, 8.5), ""], [Vector2(24, 9), "catacumbas_do_eco"]]:
		_place(case[0])
		await _frames(4)
		_check(music.theme_here() == case[1], "música em %s: '%s' (veio '%s')" % [case[0], case[1], music.theme_here()])

func _test_lament() -> void:
	_place(Vector2(4, 20))
	await _frames(4)
	_check(life.lament.playing and life.lament.stream != null, "na Capela se ouve o choro da grade")
	_check(life.lament.bus == "Ambiente", "o choro sai no bus de ambiente")
	var grate := Layout.iso(Plan.at((Plan.GRATE["a"] + Plan.GRATE["b"]) * .5))
	_check(life.lament.global_position.distance_to(grate) < 2.0, "o choro vem da grade")

func _test_fauna() -> void:
	_check(life.scarabs.size() >= 5, "escaravelhos em algumas salas (%d)" % life.scarabs.size())
	_check(life.bats.size() >= 2, "morcegos pendurados (%d)" % life.bats.size())
	var homes_ok := true
	for scarab in life.scarabs:
		homes_ok = homes_ok and life.floor_ok(scarab["home"])
	_check(homes_ok, "os escaravelhos moram no chão livre")
	var scarab: Dictionary = life.scarabs[0]
	world.player.reset_at(scarab["home"] + Vector2(70, 0))
	await _frames(4)
	_check(scarab["state"] != "flee", "escaravelho fica calmo longe de Senu")
	world.player.global_position = scarab["at"] + Vector2(14, 0)
	await _wait(.3)
	_check(scarab["state"] in ["flee", "gone"], "escaravelho foge quando Senu chega (%s)" % scarab["state"])
	var bat: Dictionary = life.bats[0]
	_check(bat["state"] == "hang" or bat["state"] == "gone", "morcego começa pendurado")
	if bat["state"] == "hang":
		world.player.reset_at(bat["wall"] + Vector2(0, 40))
		await _wait(.3)
		_check(bat["state"] == "fly", "morcego foge quando Senu chega")
		await _wait(1.6)
		_check(bat["state"] == "gone", "morcego some no escuro")

func _test_pause() -> void:
	_place(Vector2(6, 2))
	await _frames(4)
	_holding = true
	paused = true
	var clock: float = life._clock
	await create_timer(.4, true).timeout
	_check(is_equal_approx(clock, life._clock), "a vida para com o jogo pausado")
	_holding = false
	paused = false
	await _frames(3)
	_check(life._clock > clock, "e volta quando o jogo volta")

## Cada braseiro e lâmpada tem chama; a chama e a poça de luz do mesmo tile respiram juntas.
func _test_fire() -> void:
	var fires := 0
	var flames := 0
	for node in world.actors.get_children():
		var art: Variant = node.get("art")
		if art is Dictionary and Life.FIRES.has(art.get("name", "")) and Plan.has_point(Layout.unproject(node.global_position)):
			fires += 1
			flames += 1 if node.has_meta("chama") else 0
	_check(fires >= 20 and flames == fires, "chama viva em cada braseiro e lâmpada (%d de %d)" % [flames, fires])
	var ground: Node2D = world.get_meta("catacombs_ground")
	var tile := Vector2(20.5, 1.3)
	var pool: Node2D
	for child in ground.get_children():
		if child is Ground.LightPool and child.position.distance_to(Layout.iso(Plan.at(tile))) < 1.0:
			pool = child
	var flame: Node2D
	for node in world.actors.get_children():
		if node.has_meta("chama") and node.position.distance_to(Layout.iso(Plan.at(tile))) < 1.0:
			flame = node.get_meta("chama")
	_check(pool != null and flame != null, "o braseiro do Banquete tem poça de luz e chama")
	if pool == null or flame == null:
		return
	_check(is_equal_approx(pool.seed, flame.seed), "chama e poça usam o mesmo fôlego")
	_place(Vector2(24, 8.5))
	var tones := []
	for index in range(6):
		await _wait(.35)
		tones.append(pool.modulate.r)
	var low: float = tones.min()
	var high: float = tones.max()
	_check(high - low > .03, "a luz do chão respira (%.2f a %.2f)" % [low, high])
	_check(low >= Ground.LightPool.BREATH.x - .001 and high <= Ground.LightPool.BREATH.y + .001, "sem piscar além do fôlego")
	# Sem saltos: entre dois quadros a luz muda pouco.
	var before: float = pool.modulate.r
	await _frames(1)
	_check(absf(pool.modulate.r - before) < .05, "a luz muda devagar de um quadro para o outro")

## Carpideiras balançam e param com Senu perto; sombras viram a cabeça; Tumba e Nichos vivos.
func _test_paintings() -> void:
	var ground: Node2D = world.get_meta("catacombs_ground")
	var kinds := {}
	var mourner_layer: Node2D
	for chunk in ground.get_children():
		var painted: Node2D = chunk.get_node_or_null("Pintura")
		if painted == null:
			continue
		for figure in painted._figures:
			kinds[figure["kind"]] = kinds.get(figure["kind"], 0) + 1
		if chunk.room_id == "cata_lamento":
			mourner_layer = painted
	for kind in ["mourner", "shadow", "star", "voice"]:
		_check(kinds.get(kind, 0) > 0, "pintura viva: %s (%d)" % [kind, kinds.get(kind, 0)])
	_check(not kinds.has("mourner") or kinds["mourner"] >= 10, "carpideiras por toda a Capela")
	if mourner_layer == null:
		return
	# Uma carpideira da parede do fundo: longe ela se mexe, perto ela para.
	var figure: Dictionary = mourner_layer._figures.filter(func(f): return f["kind"] == "mourner")[0]
	var spot: Vector2 = mourner_layer.global_position + (figure["a"] as Vector2).lerp(figure["b"], .5)
	world.player.reset_at(spot + Vector2(0, 260))
	await _wait(.4)
	var clock: float = figure["clock"]
	await _wait(.5)
	_check(figure["clock"] > clock + .2, "longe de Senu a carpideira balança os braços")
	world.player.reset_at(spot + Vector2(0, 40))
	await _wait(.4)
	clock = figure["clock"]
	await _wait(.5)
	_check(figure["clock"] - clock < .02, "com Senu perto ela para no meio do gesto")
	var niches: Array = world.actors.get_children().filter(func(node): return node.get_node_or_null("Nicho") != null)
	_check(niches.size() >= 4, "nichos do labirinto com pano ou brilho (%d)" % niches.size())

## O vulto: aparece numa sala quieta, nunca na Tumba nem com inimigo acordado, e some sozinho.
func _test_wraith() -> void:
	_place(Vector2(4, 23))
	await _wait(.5)
	life.wraith.stop()
	# O relógio próprio do vulto fica longe, para o teste ver um só.
	life._wraith_wait = 99.0
	var count: int = life.wraiths
	_check(life.summon_wraith(), "na Capela quieta o vulto de Senu atravessa o chão")
	_check(life.wraiths == count + 1 and life.wraith.active, "o vulto está andando")
	var start: Vector2 = life.wraith.position
	await _wait(.6)
	_check(life.wraith.position.distance_to(world.player.global_position) > 20.0, "o vulto vai na frente, não em cima de Senu")
	_check(life.wraith.position != start, "o vulto anda")
	_check(life.floor_ok(life.wraith.position, true), "o vulto pisa chão livre")
	await _wait(4.0)
	_check(not life.wraith.active and not life.wraith.visible, "o vulto some sozinho")
	_place(Vector2(4, 41))
	await _wait(.4)
	_check(not life.summon_wraith(), "na Tumba (sala do Sheut) não há vulto")
	var enemy: Node = get_nodes_in_group("crypt_enemies")[0]
	var old_state: int = enemy.state
	var old_process: int = enemy.process_mode
	world.player.reset_at(enemy.global_position + Vector2(-120, 30))
	await _frames(3)
	enemy.state = 1
	_check(life.enemy_awake() and not life.summon_wraith(), "com inimigo acordado perto não há vulto")
	enemy.state = old_state
	enemy.process_mode = old_process

## Põe o Sheut num estado sem rodar a física dele (sem peça nem sombra de verdade).
func _veil(state: int) -> void:
	var sheut: Node = Sheut.of(world)
	sheut.process_mode = Node.PROCESS_MODE_DISABLED if state != Sheut.State.IDLE else Node.PROCESS_MODE_PAUSABLE
	sheut.state = state

## Item 1: com a sombra solta, na promessa e no rito do pedestal não surge vulto; o que andava some.
func _test_wraith_veiled() -> void:
	_place(Vector2(4, 23))
	await _wait(.5)
	life.wraith.stop()
	life._wraith_wait = 99.0
	_check(life.summon_wraith(), "vulto de controle na Capela")
	await _frames(2)
	_veil(Sheut.State.SHADOW)
	await _frames(2)
	_check(not life.wraith.active and not life.wraith.visible, "V solta a sombra: o vulto que andava some")
	_check(not life.summon_wraith(), "na fase da sombra não surge vulto")
	_veil(Sheut.State.PROMISE)
	_check(not life.summon_wraith(), "na promessa não surge vulto")
	life._wraith_wait = 0.0
	await _frames(3)
	_check(not life.wraith.active, "nem pelo relógio próprio, na promessa")
	_veil(Sheut.State.IDLE)
	var rite := Node.new()
	world.set_meta("sheut_rite", rite)
	_check(not life.summon_wraith(), "no rito do pedestal não surge vulto")
	world.remove_meta("sheut_rite")
	rite.free()
	life.wraith.stop()
	life._wraith_wait = 99.0
	_check(life.summon_wraith(), "sem sombra, promessa nem rito, o vulto volta a poder passar")
	life.wraith.stop()

## Item 2: na fase, na promessa e no rito as pegadas se calam; as que havia apagam.
func _test_prints_veiled() -> void:
	var count := {"n": 0}
	var known := {}
	var watch := func() -> void:
		for footprint in life.prints:
			if footprint["gone"] < 0.0 and not known.has(footprint["id"]):
				known[footprint["id"]] = true
				count["n"] += 1
	await _walk(Vector2(19.5, 9.5), Vector2(2.6, 0), 1.0, watch)
	_check(count["n"] >= 3, "pegadas de controle no Banquete (%d)" % count["n"])
	var alive: int = life.prints.filter(func(f): return f["gone"] < 0.0).size()
	_veil(Sheut.State.PROMISE)
	await _frames(2)
	_check(alive > 0 and life.prints.all(func(f): return f["gone"] >= 0.0), "a promessa começa: as pegadas que havia apagam (%d)" % alive)
	for state in [Sheut.State.PROMISE, Sheut.State.SHADOW]:
		count["n"] = 0
		_veil(state)
		await _walk(Vector2(19.5, 9.5), Vector2(2.6, 0), 1.0, watch)
		_check(count["n"] == 0, "estado %d: andar não deixa pegada (%d)" % [state, count["n"]])
	_veil(Sheut.State.IDLE)
	# No rito do pedestal (a meta existe do texto até a alma entrar).
	world.set_meta("sheut_rite", true)
	count["n"] = 0
	await _walk(Vector2(14.6, 25.6), Vector2(0, -2.4), 1.0, watch)
	_check(count["n"] == 0, "no rito do pedestal não há pegadas (%d)" % count["n"])
	world.remove_meta("sheut_rite")
	count["n"] = 0
	await _walk(Vector2(19.5, 9.5), Vector2(2.6, 0), 1.0, watch)
	_check(count["n"] >= 3, "depois, as pegadas voltam (%d)" % count["n"])

## Névoa da água funda, corrente de ar dos Nichos e a sombra do pedestal feita do quadro real.
func _test_still_life() -> void:
	var water: Node2D = world.get_meta("catacombs_ground").get_node("Water")
	_check(water._deep.size() >= 10, "a névoa tem água funda onde pousar (%d)" % water._deep.size())
	_place(Vector2(-10.5, 8))
	await _wait(2.0)
	_check(life.drafts.size() >= 4, "nos Nichos a corrente de ar arrasta pó (%d)" % life.drafts.size())
	var fine := true
	for wisp in life.drafts:
		fine = fine and life._guide.has(wisp["tile"]) and life._guide.has(wisp["next"])
	_check(fine, "o pó corre só pelos corredores")
	_place(Vector2(24, 8.5))
	await _wait(.3)
	_check(life.drafts.is_empty(), "fora dos Nichos a corrente cessa")
	var sheet_name: String = Life.SenuView.find("espada", Life.TopPaint.SHADOW_CLIP)
	_check(not sheet_name.is_empty(), "a sombra do pedestal sai de um quadro real de Senu")
