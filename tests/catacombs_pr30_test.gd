extends "res://tests/sisters_test.gd"
## As Catacumbas e as Irmãs com as novidades de 28 e 29/12/2026: mira pelo mouse, dia e noite, viagem
## e espera nas torres e a luta nova do Porteiro.
## Mesmo uso de sisters_test.gd: -- --qa [--parte=mira,noite] (ver `groups`).

const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Prefs = preload("res://scripts/core/aim_prefs.gd")
const Aim = preload("res://scripts/actors/player_aim.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const Creature = preload("res://scripts/actors/night_enemy.gd")
const PorterEcho = preload("res://scripts/actors/porteiro_luta/eco.gd")
const WALK := ["move_right", "move_left", "move_down", "move_up", "sprint"]


func _init() -> void:
	groups = ["mira,sombra,antiga", "noite,porteiro", "viagem,guardado"]


func _data() -> void:
	pass


func _keys(actions: Array) -> void:
	for action: String in WALK:
		if action in actions:
			Input.action_press(action)
		else:
			Input.action_release(action)


## O golpe do mouse, como a janela o entrega.
func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = hero.get_viewport().get_canvas_transform() * at
	hero._unhandled_input(event)


## Senu aponta para `off` (px do mundo, a partir dele) por alguns quadros.
func _point(off: Vector2, frames := 6) -> void:
	hero.aim.mouse_used()
	for tick in frames:
		hero.aim.forced = hero.global_position + off
		await physics_frame


## V de verdade, e a direção no chão em que a sombra saiu.
func _shadow_way(off := Vector2.INF) -> Vector2:
	var sheut: Node = Sheut.of(world)
	sheut.cooldown = 0.0
	if off != Vector2.INF:
		hero.aim.forced = hero.global_position + off
	Input.action_press(Sheut.ACTION)
	await physics_frame
	await physics_frame
	Input.action_release(Sheut.ACTION)
	var way: Vector2 = Data.metric(sheut._cast_step).normalized() if sheut.state == Sheut.State.CAST else Vector2.ZERO
	await _until(func(): return sheut.state == Sheut.State.IDLE and hero.controls_enabled, 1.0)
	return way


## A luta aberta, com as duas paradas no lugar.
func _still_fight(label: String) -> void:
	extra_save = {"souls": ["sheut"]}
	await _open(label, [Encounter.SEEN, Plan.ID_SHEUT])
	await _to_fight()
	await _until(_fighting, 8.0)
	Prefs.body = "mira"
	Prefs.mark = "selo"
	Prefs.assist = true
	sister.set_physics_process(false)
	fight.set_physics_process(false)
	hero.invulnerability_timer = 9999.0


func _lever() -> Node2D:
	for item in get_nodes_in_group("interactables"):
		if str(item.get("item_id")) == Plan.ID_SHORTCUT:
			return item
	return null


# ---------------------------------------------------------------- 1: a mira

func _mira() -> void:
	Prefs.set_modern(true)
	await _still_fight("mira")
	_check(_fighting(), "a luta abriu")
	var arena: Vector2 = sister.arena
	sister.global_position = arena + Vector2(0, -400)
	sister.echo.global_position = arena + Vector2(0, -400)
	for body in ["mira", "passo"]:
		Prefs.body = body
		for index in 8:
			var ground := Vector2.from_angle(index * TAU / 8.0)
			var off := Data.ground(ground) * 90.0
			hero.reset_at(arena)
			# Correndo para o lado contrário: é onde o passo e a mira mais se separam.
			_keys(["sprint", "move_right" if ground.x < -.1 else "move_left"])
			await _point(off, 8)
			var way := await _shadow_way(off)
			_check(way.dot(ground) > .97, "corpo segue %s: correndo, V sai para a marca a %d graus (%s)" % [body, index * 45, way])
	Prefs.body = "mira"
	_keys([])
	# Sem mouse, para onde Senu olha.
	hero.reset_at(arena)
	hero.aim.active = false
	hero.aim.forced = arena + Vector2(-90, 0)
	_keys(["move_right"])
	await _wait(.15)
	_keys([])
	var plain := await _shadow_way()
	_check(plain.x > .99, "no teclado, V sai para onde Senu olha (%s)" % plain)
	# A sombra lançada na marca prende a verdadeira; no eco, passa.
	sister.global_position = arena + Vector2(70, 0)
	sister.echo.global_position = arena + Vector2(-70, 0)
	hero.reset_at(arena)
	await _point(Vector2(-70, -30))
	_check(Aim.enemy_at(hero, hero.aim.forced) == null, "a mira não gruda no eco")
	await _shadow_way(Vector2(-70, -30))
	_check(not sister.has_meta(Sheut.MARK), "V no eco não prende ninguém")
	hero.reset_at(arena)
	await _point(Vector2(70, -30))
	_check(Aim.enemy_at(hero, hero.aim.forced) == sister, "a mira acha a verdadeira pelo peito")
	await _shadow_way(Vector2(70, -30))
	_check(sister.has_meta(Sheut.MARK), "V na verdadeira prende a sombra")
	Sheut.of(world).clear_mark()
	await _blows(arena)
	await _outline(arena)
	# O aviso do V e o anel nos pés não se tocam em lugar nenhum.
	var hint: Control = fight._notice
	for index in hint.SPOTS.size():
		var box := Rect2(hint._corner(index), hint._box())
		_check(not box.intersects(Rect2(-18, -12, 36, 24)), "o aviso do V no lugar %d não cobre o anel da mira (%s)" % [index, box])


## O golpe sai para a marca, andando para qualquer lado em volta da verdadeira.
func _blows(arena: Vector2) -> void:
	sister.global_position = arena
	sister.echo.global_position = arena + Vector2(0, -400)
	var clips := {}
	# Ponteiro nos pés, de todos os lados; no peito, de lado e pela frente. Por trás e perto, o peito
	# dela fica acima dos pés de Senu, e a ajuda de player_aim.gd (20 graus) não vira o golpe.
	for spot: Array in [["nos pés", 0.0, 8], ["no peito", -28.0, 5]]:
		var hits := 0
		for index in int(spot[2]):
			var ground := Vector2.from_angle(index * TAU / 8.0)
			for walk in ["move_right", "move_left"]:
				hero.reset_at(arena + Data.ground(ground) * 34.0)
				hero.heal_full()
				sister.health = LIFE
				_keys([walk])
				hero.aim.mouse_used()
				hero.aim.forced = arena + Vector2(0, spot[1])
				await _wait(.08)
				await process_frame
				clips[hero._view_3d2d.current_clip] = true
				_click(hero.aim.forced)
				await _until(func(): return sister.health < LIFE, .5)
				hits += int(sister.health < LIFE)
				_keys([])
				await _until(func(): return hero.attack_timer <= 0.0, 1.0)
		_check(hits == int(spot[2]) * 2, "o clique %s acerta em qualquer passo (%d de %d)" % [spot[0], hits, int(spot[2]) * 2])
	hero.reset_at(arena + Vector2(4, -24))
	var sent := Aim.assisted(hero, arena + Vector2(0, -28), Vector2.RIGHT)
	_say("por trás dela, ponteiro no peito: o golpe sai a %.0f graus do corpo dela" % rad_to_deg(absf(sent.angle_to(Data.metric(arena - hero.global_position)))))
	_check(clips.keys().any(func(clip): return clip.begins_with("passo_costas")), "houve passo de costas (%s)" % [clips.keys()])
	_check(clips.has("passo_direita") or clips.has("passo_esquerda"), "e de lado (%s)" % [clips.keys()])
	sister.health = LIFE


## O contorno de Senu coberto acompanha os passos novos, atrás da verdadeira e do eco.
func _outline(arena: Vector2) -> void:
	for her: Node2D in [sister, sister.echo]:
		var other: Node2D = sister.echo if her == sister else sister
		her.global_position = arena
		other.global_position = arena + Vector2(0, -400)
		for step: Array in [["move_right", Vector2(-90, 0), "passo_costas"], ["move_right", Vector2(0, 90), "passo_"]]:
			hero.reset_at(arena + Vector2(-8, -14))
			_keys([step[0]])
			await _point(step[1], 6)
			await process_frame
			await process_frame
			var view = hero._view_3d2d
			var clip := str(view.current_clip)
			_check(clip.begins_with(step[2]) and view.sheet(view.current_sheet).has_clip(clip), "%s: Senu anda %s atrás dela" % [her.name, clip])
			_check(her.get_node("SenuPorTras").visible, "%s: o contorno aparece em %s" % [her.name, clip])
			_keys([])


## Com a sombra solta, o mouse não mexe no corpo; e a promessa se cumpre com a mira noutro lado.
func _sombra() -> void:
	Prefs.set_modern(true)
	extra_save = {"souls": ["sheut"]}
	await _open("sombra", [Plan.ID_SHEUT])
	var sheut: Node = Sheut.of(world)
	var mark: Node2D = world.actors.get_node("AimMark")
	_place(Vector2(6, 2))
	await _point(Vector2(80, 0))
	await process_frame
	_check(mark.shown() and hero.facing.x > .99, "na Rotunda, a marca aparece e o corpo a segue")
	_check(Sheut.release(world) and sheut.state == Sheut.State.SHADOW, "V solta a sombra (%s)" % sheut.refusal())
	_keys(["move_down"])
	var before := hero.facing
	await _point(Vector2(-80, 0), 12)
	_check(not mark.shown(), "com a sombra solta, a marca se recolhe")
	_check(hero.facing == before and hero.velocity == Vector2.ZERO, "o corpo ajoelhado não vira para o mouse")
	_click(hero.global_position + Vector2(-80, 0))
	await physics_frame
	_check(hero.attack_timer <= 0.0 and hero._buffered == "", "o clique não vira golpe do corpo nem fica guardado")
	_check(sheut.shadow.heading.y > .9, "a sombra anda pelas teclas, não pelo mouse")
	_keys([])
	sheut._end_shadow("tecla", 0.0)
	await _point(Vector2(-80, 0))
	await process_frame
	_check(mark.shown() and hero.facing.x < -.99, "a sombra volta, e a mira com ela")
	# A alavanca do atalho: a promessa e o corpo, com a mira virada para longe da peça.
	var lever := _lever()
	hero.reset_at(lever.global_position + Vector2(0, 14))
	sheut.cooldown = 0.0
	Sheut.release(world)
	await _wait(.1)
	sheut._touch(lever)
	_check(sheut.state == Sheut.State.PROMISE, "a sombra puxa a alavanca")
	await _until(func(): return hero.controls_enabled, 1.0)
	await _point(Vector2(0, 90))
	_check(world.activate(lever), "o corpo puxa de costas para ela")
	await _wait(.1)
	_check(sheut.state == Sheut.State.IDLE and Plan.ID_SHORTCUT in world.store.data["collected"], "e a promessa se cumpre")


func _antiga() -> void:
	Prefs.set_modern(false)
	await _still_fight("antiga")
	var arena: Vector2 = sister.arena
	var mark: Node2D = world.actors.get_node("AimMark")
	sister.global_position = arena + Vector2(0, -34)
	sister.echo.global_position = arena + Vector2(0, -400)
	hero.reset_at(arena)
	_keys(["move_right"])
	await _point(Vector2(-90, 0), 8)
	_check(not mark.shown() and hero.facing.x > .99, "mira antiga: sem marca, o corpo segue o passo")
	var way := await _shadow_way()
	_check(way.x > .99, "mira antiga: V sai para onde Senu olha, como J e K (%s)" % way)
	_keys([])
	hero.reset_at(arena)
	sister.health = LIFE
	hero.aim.forced = sister.global_position
	await physics_frame
	_click(sister.global_position)
	await _until(func(): return sister.health < LIFE, .6)
	_check(sister.health < LIFE, "mira antiga: o clique ainda acerta para o lado do ponteiro")
	Prefs.set_modern(true)


# ---------------------------------------------------------------- 2: a noite

func _hour(hour: float) -> void:
	world.day_night.hour = hour
	world.day_night.announce(true)
	world.day_night.get_node("NightCreatures").refresh()


func _night_folk() -> Array:
	return world.actors.get_children().filter(func(node): return node is Creature)


## O que se vê e se ouve lá embaixo, para comparar uma hora com outra.
func _below() -> Dictionary:
	var light: Node2D = world.world_stage.get_node("NightLight")
	var folk: Array = world.actors.get_children().filter(func(node): return node is Node2D and node != hero and not node is VeilEnemy)
	return {"luz": light.visible, "ceu": light.outdoors(), "sala": world.current_room, "nome": world.hud._area_name(),
		"tinta": [world.world_stage.modulate, world.actors.modulate, hero.modulate, hero.self_modulate],
		"musica": world.get_node("VeilPlaceMusic").theme_here(), "criaturas": _night_folk().size(),
		"gente": folk.filter(func(node): return Plan.has_point(Layout.unproject(node.global_position))).size()}


func _noite() -> void:
	extra_save = {}
	await _open("noite", [])
	var clock: Node = world.day_night
	var light: Node2D = world.world_stage.get_node("NightLight")
	# As tochas e torres de baixo também estão na lista de luzes; sem o retângulo da noite, não fazem nada.
	_check(get_nodes_in_group("street_lamps").all(func(lamp): return not Plan.has_point(Layout.unproject(lamp.position))), "nenhum poste do Porto fica nas Catacumbas")
	for enemy in get_nodes_in_group("crypt_enemies"):
		enemy.set_physics_process(false)
	var ground := Plan.tiles(false)
	for room: Dictionary in Plan.ROOMS:
		if room["id"] == "cata_tumba":
			continue
		var spot := Vector2.INF
		for tile: Vector2i in ground:
			if ground[tile]["room"] == room["id"] and Plan.walkable(ground[tile]):
				spot = Vector2(tile)
				break
		if spot == Vector2.INF:
			continue
		hero.reset_at(Layout.iso(spot))
		_hour(12.0)
		await _wait(.15)
		var noon := _below()
		for hour: float in [6.0, 20.0, 0.0]:
			_hour(hour)
			await _wait(.1)
			var now := _below()
			_check(now == noon and not now["luz"] and not now["ceu"] and now["criaturas"] == 0, "%s às %dh é igual ao meio-dia (%s; %s)" % [room["id"], hour, now, noon])
	clock.running = true
	_place(Vector2(6, 2))
	var was: float = clock.hour
	await _wait(.5)
	_check(clock.hour > was, "debaixo da terra o relógio continua")
	# Só relato: quem avisa é day_night.gd, que hoje cala dentro de casa e não aqui.
	clock.hour = 19.999
	clock.announce(true)
	world.hud.toast("")
	await _wait(.5)
	_say("às 20h, dentro das Catacumbas, o recado na tela é: '%s'" % world.hud.message)
	clock.running = false
	await _escada(clock, light)


## Vulto e Chacal atrás de Senu, e a escada.
func _escada(clock: Node, light: Node2D) -> void:
	var night: Node = clock.get_node("NightCreatures")
	_hour(12.0)
	hero.reset_at(Layout.iso(Plan.THRESHOLD["outside"]))
	await _wait(.1)
	_hour(22.0)
	for old in _night_folk():
		old.free()
	night.alive.clear()
	var hunters: Array = []
	for kind in ["vulto", "chacal"]:
		var one: Node2D = night._spawn(kind + ":teste", kind, Plan.THRESHOLD["outside"] + (Vector2(1.5, -.5) if kind == "vulto" else Vector2(3, 1)))
		if kind == "chacal":
			one.pack = {"members": [one], "turn": null, "since": 0.0, "bit": false}
		hunters.append(one)
	hero.invulnerability_timer = 9999.0
	await _until(func(): return hunters.all(func(one): return one.state != VeilEnemy.State.WAIT), 4.0)
	_check(hunters.all(func(one): return one.state != VeilEnemy.State.WAIT), "na escada, o Vulto e o Chacal acordam (%s)" % [hunters.map(func(one): return one.state)])
	_check(Catacombs.travel(world, Plan.marker("arrival")), "Senu desce")
	await _until(func(): return not world.house_busy, 2.0)
	hero.invulnerability_timer = 0.0
	hero.heal_full()
	var life := hero.health
	await _wait(2.5)
	_check(Catacombs.inside(world) and not light.visible, "a escada leva ao escuro de sempre")
	_check(hunters.all(func(one): return is_instance_valid(one) and one.state == VeilEnemy.State.WAIT and not Plan.has_point(Layout.unproject(one.global_position))), "os dois desistem e ficam lá em cima (%s)" % [hunters])
	_check(hero.health == life and not Sheut.of(world)._watched(), "nem ferem Senu, nem contam como olhos para a sombra")
	_check(Catacombs.travel(world, Plan.THRESHOLD["outside"]), "Senu sobe")
	hero.invulnerability_timer = 9999.0
	await _until(func(): return not world.house_busy, 2.0)
	await _wait(.1)
	_check(light.visible and is_equal_approx(clock.darkness(), 1.0) and light._material.get_shader_parameter("tint") == clock.tint(), "subir às 22h mostra a noite das 22h")
	_hour(8.0)
	await _wait(2.0)
	_check(_night_folk().is_empty(), "de manhã os dois se desfizeram (%d)" % _night_folk().size())


# ---------------------------------------------------------------- 6: o Porteiro

func _porteiro() -> void:
	var his := Data.load_data()
	var hers := Data.load_data(Sister.TABLE)
	_check(his == JSON.parse_string(FileAccess.get_file_as_string(Data.PATH)) and his != hers, "cada chefe com a sua tabela, e a dele intacta")
	for id: String in hers["order"]:
		_check(Data.definition(id).is_empty() or Data.definition(id) != Data.definition(id, Sister.TABLE), id + ": não vaza para o Porteiro")
	for id: String in his["order"]:
		_check(Data.definition(id, Sister.TABLE).is_empty() or Data.definition(id, Sister.TABLE) != Data.definition(id), id + ": não vaza para as Irmãs")
	var echo := PorterEcho.new()
	for group in ["sister_echo", "echo_sisters", "enemies"]:
		_check(not echo.is_in_group(group), "o eco do Porteiro não entra em " + group)
	echo.free()
	for file in DirAccess.get_files_at("res://scripts/actors/porteiro_luta"):
		if file.ends_with(".gd"):
			var code := FileAccess.get_file_as_string("res://scripts/actors/porteiro_luta/" + file)
			_check(not "sister" in code, file + ": não sabe das Irmãs")


# ---------------------------------------------------------------- 3: as torres

func _state() -> Dictionary:
	return {"lacre": Puzzles.parts(world)["tomb_seal"].opened, "oeste": fight.west.opened, "grade": world.get_meta("catacombs_gate").opened,
		"peças": world.store.data["collected"].duplicate(), "marcas": world.store.data["puzzles"].duplicate(true),
		"irmãs": fight.state, "sheut": Sheut.of(world).state}


func _tower(id: String) -> Node2D:
	for item in get_nodes_in_group("interactables"):
		if str(item.get("item_id")) == id and item.kind == "shrine":
			return item
	return null


func _meditate(id: String) -> bool:
	hero.reset_at(_tower(id).global_position + Vector2(0, 30))
	hero.controls_enabled = true
	world._tower_closed_until = 0
	await _wait(.1)
	var done: bool = world.activate(_tower(id))
	await create_timer(.1).timeout
	return done


func _stand_up() -> void:
	world.hud.show_overlay("")
	paused = false
	if is_instance_valid(world.tower_item):
		world.tower_overlay_closed()
	await _wait(.4)


## A viagem inteira, com Espaço para adiantar a travessia.
func _go(id: String) -> bool:
	if not world.tower_travel(id):
		return false
	await create_timer(.6).timeout
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	root.push_input(press)
	var end := Time.get_ticks_msec() + 9000
	while world.house_busy and Time.get_ticks_msec() < end:
		await process_frame
	await _wait(.4)
	return not world.house_busy


func _viagem() -> void:
	extra_save = {"souls": ["sheut"], "towers": ["hub", "well_rest", "lament_rest"], "collected": [Plan.ID_E2, Plan.ID_SHEUT]}
	await _open("viagem", [])
	var before := _state()
	_check(not before["lacre"] and not before["grade"], "a jornada começa com o lacre e a grade fechados")
	var music: Node = world.get_node("VeilPlaceMusic")
	var light: Node2D = world.world_stage.get_node("NightLight")
	_check(await _meditate("hub"), "medita na Primeira Palavra")
	for step: Array in [["lament_rest", "cata_lamento", 22.0], ["well_rest", "cata_rotunda", 22.0], ["hub", "", 22.0], ["lament_rest", "cata_lamento", 10.0], ["hub", "", 10.0]]:
		if not is_instance_valid(world.tower_item):
			await _meditate(world.store.data["checkpoint"])
		_hour(step[2])
		var what := "%s às %dh" % [step[0], step[2]]
		_check(await _go(step[0]), "viaja: " + what)
		var below: bool = step[1] != ""
		_check(Catacombs.inside(world) == below and (world.current_room == "a02") == below, what + ": o setor é o certo (%s)" % world.current_room)
		if below:
			_check(Plan.room_at(Layout.unproject(hero.global_position)) == step[1], what + ": a sala é a certa")
			_check(Plan.room_name(step[1]) in world.hud._area_last, what + ": o título é o da sala (%s)" % world.hud._area_last)
			_check(music.theme_here() == music.ROOM_THEME["a02"], what + ": a música é a das Catacumbas")
			_check(not light.visible, what + ": sem a luz do céu")
		else:
			_check(light.visible == (step[2] > 20.0), what + ": a luz do céu é a da hora")
			_check(music.theme_here() != music.ROOM_THEME["a02"], what + ": a música das Catacumbas ficou lá")
		_check(hero.controls_enabled and is_equal_approx(hero.modulate.a, 1.0), what + ": Senu inteiro e com o controle")
		_check(_state() == before, what + ": lacre, grade, enigmas, Irmãs e sombra como estavam")
	await _espera(before)
	await _recusas()


## Quem renova é a meditação que abre o menu; esperar só muda a hora.
func _espera(before: Dictionary) -> void:
	var id: String = Plan.enemy_ids()[0]
	var alive := func(): return get_nodes_in_group("crypt_enemies").filter(func(enemy): return enemy.enemy_id == id and not enemy.dead).size()
	for enemy in get_nodes_in_group("crypt_enemies"):
		if enemy.enemy_id == id:
			enemy.reset_enemy()
			enemy.receive_hit(9999, enemy.global_position + Vector2(10, 0), false)
	await _wait(1.2)
	_check(alive.call() == 0 and id in world.store.data["defeated"], "um inimigo de baixo vencido")
	await _meditate("lament_rest")
	_check(alive.call() == 1 and not id in world.store.data["defeated"], "meditar já o traz de volta, antes de esperar")
	world.day_night.waits = 0
	for wait in ["anoitecer", "amanhecer"]:
		_check(world.tower_wait(wait), "no Lamento, espera: " + wait)
		_check(alive.call() == 1 and _state() == before, wait + ": a espera não abre nem desfaz nada")
	await _stand_up()
	_check(int(world.day_night.hour) == 7 and hero.controls_enabled and not world.world_stage.get_node("NightLight").visible, "Senu se levanta às 7h, no mesmo escuro")


## Com promessa aberta e na luta: nem torre, nem viagem, nem espera.
func _recusas() -> void:
	var sheut: Node = Sheut.of(world)
	hero.reset_at(_tower("lament_rest").global_position + Vector2(0, 30))
	hero.controls_enabled = true
	for enemy in get_nodes_in_group("crypt_enemies"):
		enemy.reset_enemy()
		enemy.set_physics_process(false)
	sheut.cooldown = 0.0
	_check(Sheut.release(world), "a sombra sai ao pé da torre do Lamento (%s)" % sheut.refusal())
	_check(not world.tower_wait("anoitecer") and not world.tower_travel("hub"), "com a sombra solta, nem espera nem viagem")
	sheut._touch(_lever())
	_check(sheut.state == Sheut.State.PROMISE, "a promessa abre")
	world._tower_closed_until = 0
	_check(not world.activate(_tower("lament_rest")) and not is_instance_valid(world.tower_item), "a torre recusa a promessa aberta")
	_check(not world.tower_travel("hub") and not world.tower_wait("anoitecer") and sheut.state == Sheut.State.PROMISE, "nem viagem nem espera, e a promessa segue")
	sheut.promise_left = .01
	await _until(func(): return sheut.state == Sheut.State.IDLE, 2.0)
	_check(sheut.state == Sheut.State.IDLE and not world.get_meta("catacombs_gate").opened, "desfeita, a grade volta")
	extra_save["collected"] = [Plan.ID_E2, Plan.ID_SHEUT, Plan.ID_TUMB_FREE, Encounter.SEEN]
	await _open("viagem_luta", [])
	await _to_fight()
	_check(_fighting() and not world.tower_travel("hub") and not world.tower_wait("anoitecer"), "na luta das Irmãs não se viaja nem se espera")
	var tomb := func(item): return item.kind == "shrine" and Plan.room_at(Layout.unproject(item.global_position)) == "cata_tumba"
	_check(not get_nodes_in_group("interactables").any(tomb), "e não há torre dentro da Tumba")


# ---------------------------------------------------------------- 4: o save

func _guardado() -> void:
	extra_save = {"souls": ["sheut"], "towers": ["hub", "well_rest"], "collected": [Plan.ID_E2, Plan.ID_SHEUT, Encounter.SEEN]}
	await _open("guardado", [])
	for flag in [Encounter.HINT_FLAG, Sheut.FIRST_FLAG]:
		world.store.data["flags"][flag] = true
	world.day_night.day = 4
	world.day_night.running = true
	_hour(23.0)
	_check(await _meditate("well_rest"), "medita no Poço às 23h")
	await _stand_up()
	var path: String = world.store.path
	var disk := SaveStore.new(path)
	_check(disk.load_progress() and int(disk.data["clock"]["day"]) == 4 and int(disk.data["clock"]["hour"]) == 23, "a torre do Poço grava a noite do dia 4 (%s)" % [disk.data.get("clock")])
	_check(disk.data["checkpoint"] == "well_rest" and disk.data["towers"] == ["hub", "well_rest"] and int(disk.data["version"]) == SaveStore.VERSION, "com as torres conhecidas e a mesma versão")
	for id in [Plan.ID_E2, Plan.ID_SHEUT, Encounter.SEEN]:
		_check(id in disk.data["collected"], id + ": o nosso ID fica")
	for flag in [Encounter.HINT_FLAG, Sheut.FIRST_FLAG]:
		_check(disk.data["flags"].get(flag, false), flag + ": a nossa marca fica")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	await _open("", [], path)
	world.day_night.read(world.store.data)
	_hour(world.day_night.hour)
	await _wait(.2)
	_check(Catacombs.inside(world) and world.day_night.day == 4 and int(world.day_night.hour) == 23, "carregado, Senu está no Poço, na noite do dia 4")
	_check(not world.world_stage.get_node("NightLight").visible and _night_folk().is_empty(), "e a noite não desce com ele")
	for key in ["clock", "towers"]:
		raw.erase(key)
	var old := "%s/antigo.json" % session_dir
	var file := FileAccess.open(old, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	await _open("", [], old)
	world.day_night.read(world.store.data)
	_check(world.store.data["towers"] == ["well_rest"] and world.day_night.day == 1 and is_equal_approx(world.day_night.hour, 8.0), "save antigo: conhece a última torre e começa às 8h do dia 1 (%s, %s)" % [world.store.data["towers"], world.day_night.hour])
	_check(Plan.ID_E2 in world.store.data["collected"] and "sheut" in world.store.data["souls"] and Catacombs.inside(world), "save antigo: o que é das Catacumbas continua")
