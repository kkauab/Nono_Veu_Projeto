extends SceneTree
## Casa da Vida: a luta do Arquivista no mundo real (docs/CASA_DA_VIDA.md, seção 4).
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const View = preload("res://scripts/actors/enemy_3d2d_view.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Archivist = preload("res://scripts/actors/archivist.gd")
const Encounter = preload("res://scripts/world/archivist_encounter.gd")

var fight: Node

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
	print("ARCHIVIST_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(240.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE archivist_test needs the real world; append -- --qa")
		quit(1)
		return
	_sheets()
	var folder := "user://qa/archivist_test_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _reopen(folder + "/mundo.json")
	await _waits()
	await _begins()
	await _dark_and_light()
	await _rain()
	await _shut()
	await _returned()
	await _blank()
	await _escape()
	await _hero_dies()
	await _won(folder + "/mundo.json")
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


## Os dois na poça do espelho 1, separados por `gap`; luta já começada, ele sem agir.
func _stage(gap := Vector2(70, 0)) -> void:
	fight.reset()
	await process_frame
	hero.heal_full()
	foe.set_physics_process(false)
	foe.global_position = Layout.iso(Plan.at(Encounter.POOLS[1]))
	hero.reset_at(foe.global_position + gap)
	hero.controls_enabled = false
	hero.facing = -_metric(gap).normalized()
	hero.invulnerability_timer = 0.0
	foe.fighting = true
	foe.alert = true
	await _settle(2)


## Ele prepara este golpe agora.
func _order(which: int) -> void:
	foe.set_physics_process(true)
	foe.state = foe.State.CHASE
	foe.facing = _metric(hero.global_position - foe.global_position).normalized()
	foe._rains = 1 if which == Archivist.Blow.SHUT else 0
	foe._late = which == Archivist.Blow.BLANK
	foe._choose(_metric(hero.global_position - foe.global_position).length())


func _sheets() -> void:
	var sheet = View.sheet("arquivista")
	_check(sheet != null, "A folha do Arquivista existe")
	if sheet != null:
		for clip in ["idle", "walk", "chuva", "apagar", "pagina", "stagger", "hurt", "death"]:
			_check(sheet.has_clip(clip) and range(8).all(func(way): return sheet.cel(clip, way, 0)[0].size.y > 12), "Clipe %s em 8 direções" % clip)
		for row in Archivist.BLOWS:
			_check(absf(sheet.event_time(row[0], "contato") - row[1]) < .05, "%s: o gesto acaba com o aviso" % row[0])
		var one := Archivist.new()
		one.health = 600
		var poses := []
		for state in range(7):
			for blow in range(3):
				one.state = state
				one.blow = blow
				poses.append(one._cel_now(sheet)[0])
		one.state = one.State.CHASE
		one._animation_moving = true
		poses.append(one._cel_now(sheet)[0])
		one._hurt_visual = .1
		poses.append(one._cel_now(sheet)[0])
		one.free()
		_check(["idle", "walk", "chuva", "apagar", "pagina", "stagger", "hurt", "death"].all(func(clip): return clip in poses) and poses.all(func(clip): return sheet.has_clip(clip)), "Cada estado tem o seu desenho")
	_check(is_equal_approx(Inscriptions.multiplier("sekhmet", "arquivista"), 1.5) and is_equal_approx(Inscriptions.multiplier("thoth", "arquivista"), .65), "Fraco ao fogo, resiste à mente")


func _waits() -> void:
	fight = Encounter.of(world)
	_check(fight != null and is_instance_valid(fight.boss), "Ele está no Salão")
	foe = fight.boss
	_check(foe.health == 600 and not foe.test_move(foe.global_transform, Vector2(.1, .1)), "600 de vida, em chão livre")
	_check(Plan.room_at(Layout.unproject(foe.position)) == "vida_salao", "Dentro do Salão")
	_check(not foe.is_in_group("enemies") and not foe.fighting, "No escuro, fora da mira, parado")
	_check(foe.enemy_id not in Plan.enemy_ids(), "A torre não o traz de volta")
	_check(fight.items.size() == 3 and fight.items.all(func(item): return item.active) and fight.lit == [false, false, false], "Três espelhos cobertos")
	for index in 3:
		_check(Plan.room_at(Layout.unproject(fight._pools[index].position)) == "vida_salao" and not hero.test_move(Transform2D(0, fight._pools[index].position), Vector2(.1, .1)), "Poça %d em chão livre" % index)
		_check([Vector2(0, 30), Vector2(34, 16), Vector2(-34, 16), Vector2(34, -16), Vector2(-34, -16), Vector2(0, -30)].any(func(step): return Plan.room_at(Layout.unproject(fight._glass[index].position + step)) == "vida_salao" and not hero.test_move(Transform2D(0, fight._glass[index].position + step), Vector2(.1, .1))), "Chega-se ao espelho %d" % index)
	foe.set_physics_process(true)
	var life: int = foe.health
	foe.receive_hit(50, hero.global_position)
	_check(foe.health == life, "Antes da luta nada o fere")
	world.store.data["collected"].append_array(["vida_placa_luz", "vida_placa_estantes", "vida_placa_nomes", "vida_registro"])
	LifeHouse.sync_doors(world)
	_check(world.get_meta("life_house_doors")["salao"]["door"].opened and not world.get_meta("life_house_doors")["camara"]["door"].opened, "Com o Registro, o Salão abre; a Câmara espera")


func _begins() -> void:
	hero.reset_at(Layout.iso(Plan.at(Vector2(39, 5))))
	hero.controls_enabled = true
	_check(await _until(func(): return foe.fighting, 1.0), "Senu entra, a luta começa")
	_check("A porta do Salão se abriu" in world.objective(), "O objetivo acompanha" + ": " + world.objective())
	_check("Apaguei a mim primeiro" in world.hud.message, "Com a fala dele")
	_check(Encounter.fighting(world) == foe, "E a barra dele no HUD")
	var at: Vector2 = foe.global_position
	_check(await _until(func(): return foe.state == foe.State.WINDUP, 4.0), "Ele ataca")
	await _until(func(): return foe.global_position.distance_to(at) > 8.0, 6.0)
	_check(foe.global_position.distance_to(at) > 8.0, "E se move")


func _dark_and_light() -> void:
	await _stage()
	foe.set_physics_process(true)
	foe._wait = 9.0
	await _settle(3)
	var life: int = foe.health
	foe.receive_hit(40, hero.global_position)
	_check(foe.health == life and "escuro" in world.hud.message, "No escuro o golpe passa, e o jogo diz por quê")
	var item = fight.items[1]
	_check(item.extra_activate(world) and fight.lit[1] and not item.active, "E descobre o espelho")
	await _settle(3)
	_check(foe.in_light and foe.is_in_group("enemies"), "Na poça de luz ele aparece")
	foe.receive_hit(40, hero.global_position, true)
	_check(life - foe.health == 40 and foe.state != foe.State.STAGGER, "É ferido, e golpe forte não o atordoa")
	fight.cover(fight._glass[1])
	await _settle(3)
	_check(not foe.in_light and not foe.is_in_group("enemies") and item.active, "Coberto o espelho, some de novo")


func _names() -> Array:
	return get_nodes_in_group("ground_seals").filter(func(one): return not one.is_queued_for_deletion())


func _rain() -> void:
	await _stage()
	_order(Archivist.Blow.RAIN)
	_check(_names().size() == 5, "Cinco nomes caem")
	_check(_names().any(func(one): return one.covers(hero.global_position)), "Um deles sobre Senu")
	var life: int = hero.health
	var start := Engine.get_physics_frames()
	await _until(func(): return hero.health < life, 2.0)
	_check(absf((Engine.get_physics_frames() - start) / 60.0 - .9) < .06 and life - hero.health == 18, "Bate em 0,90 s e tira 18 (%d)" % (life - hero.health))
	await _stage()
	_order(Archivist.Blow.RAIN)
	foe._wait = 9.0
	hero.global_position = Layout.iso(Plan.at(Vector2(38, 9)))
	life = hero.health
	await _until(func(): return _names().is_empty(), 3.0)
	_check(hero.health == life, "Quem sai de baixo não é ferido")


func _shut() -> void:
	await _stage(Vector2(-60, 40))
	fight.uncover(1)
	await _settle(2)
	_order(Archivist.Blow.SHUT)
	_check(foe.blow == Archivist.Blow.SHUT, "Com um espelho aceso, tenta apagá-lo")
	var start := Engine.get_physics_frames()
	_check(await _until(func(): return not fight.lit[1], 3.0), "O sinal chega e o espelho se cobre")
	var took := (Engine.get_physics_frames() - start) / 60.0
	_check(absf(took - 2.0) < .12, "0,60 s de gesto e 1,4 s de voo (%.2f)" % took)


func _returned() -> void:
	await _stage(Vector2(40, 0))
	fight.uncover(1)
	await _settle(2)
	_order(Archivist.Blow.SHUT)
	await _until(func(): return not _signs().is_empty(), 1.5)
	_check(not _signs().is_empty(), "O sinal sai")
	if _signs().is_empty():
		return
	var ink: Node2D = _signs()[0]
	# Senu no meio do caminho entre ele e o espelho.
	var life: int = hero.health
	hero.global_position = ink._from.lerp(ink.mirror.global_position, .6) if ink._from != Vector2.INF else foe.global_position.lerp(ink.mirror.global_position, .6)
	hero.facing = _metric(foe.global_position - hero.global_position).normalized()
	hero.controls_enabled = true
	hero.invulnerability_timer = 0.0
	hero.parry_cooldown_remaining = 0.0
	await _until(func(): return _metric(ink.global_position - hero.global_position).length() < 22.0, 2.0)
	hero.try_parry()
	_check(await _until(func(): return ink.returned, .6) and hero.health == life, "Senu apara o sinal")
	fight.cover(fight._glass[1])
	var had: int = foe.health
	_check(await _until(func(): return foe.state == foe.State.STAGGER, 2.0), "Ele volta e o acha no escuro")
	_check(foe.health < had and foe.is_in_group("enemies") and is_equal_approx(foe._stagger_length, 2.0), "Revelado por 2,0 s, e ferido (%d)" % (had - foe.health))
	had = foe.health
	foe.receive_hit(30, hero.global_position)
	_check(had - foe.health == 30 and foe.state == foe.State.STAGGER, "Enquanto isso, o golpe de Senu entra")
	hero.controls_enabled = false
	_check(await _until(func(): return foe.state != foe.State.STAGGER, 2.5), "Depois se recompõe")


func _blank() -> void:
	await _stage()
	fight.uncover(1)
	foe.set_physics_process(true)
	foe._wait = 9.0
	await _settle(3)
	foe.receive_hit(foe.health - 290, hero.global_position)
	_check("Uma página em branco não mente" in world.hud.message and foe._late, "Na metade, a segunda fala")
	_order(Archivist.Blow.BLANK)
	_check(foe.blow == Archivist.Blow.BLANK, "De perto, abre a página em branco")
	hero.invulnerability_timer = 0.0
	var life: int = hero.health
	var start := Engine.get_physics_frames()
	await _until(func(): return hero.health < life, 2.0)
	_check(absf((Engine.get_physics_frames() - start) / 60.0 - 1.1) < .07 and life - hero.health == 28, "1,10 s de aviso e 28 de dano (%d)" % (life - hero.health))
	_check(hero._power_cooldowns.all(func(left): return left > 3.7), "E o Q fica 4 s sem responder")
	await _stage()
	_order(Archivist.Blow.BLANK)
	hero.global_position += Vector2(50, 0)
	life = hero.health
	foe._wait = 9.0
	await _until(func(): return foe.state == foe.State.RECOVER, 2.0)
	_check(hero.health == life, "Fora do círculo, nada")


func _escape() -> void:
	await _stage()
	fight.uncover(0)
	fight.uncover(1)
	foe.set_physics_process(true)
	await _settle(3)
	foe.receive_hit(60, hero.global_position)
	hero.reset_at(Layout.iso(Plan.at(Vector2(28, 5))))
	_check(await _until(func(): return not foe.fighting, 2.5), "Senu sai do Salão: a luta se desfaz")
	await process_frame
	_check(foe.health == 600 and foe.global_position == foe._spawn_position and fight.lit == [false, false, false] and _names().is_empty() and _signs().is_empty(), "Ele inteiro, espelhos cobertos, nada no ar")
	_check(Encounter.fighting(world) == null, "E a barra some")


func _hero_dies() -> void:
	await _stage()
	fight.uncover(2)
	foe.set_physics_process(true)
	foe._wait = 9.0
	hero.controls_enabled = true
	hero.health = 1
	hero.invulnerability_timer = 0.0
	hero.receive_attack(50, foe.global_position, foe, false)
	_check(hero.dead, "Senu cai")
	_check(await _until(func(): return not hero.dead and not world.respawning, 4.0), "E volta")
	_check(not foe.fighting and foe.health == 600 and fight.lit == [false, false, false], "A luta recomeça do início")
	_check(foe.enemy_id not in world.store.data["defeated"] and world.get_meta("life_house_doors")["salao"]["door"].opened, "Com a porta do Salão aberta")


func _won(path: String) -> void:
	await _stage()
	fight.uncover(1)
	foe.set_physics_process(true)
	foe._wait = 9.0
	await _settle(3)
	foe.receive_hit(999, hero.global_position)
	_check(foe.dead and foe.enemy_id in world.store.data["defeated"], "Vencido")
	_check("Khaemu… sim" in world.hud.message, "Ele se lembra do nome")
	_check(world.get_meta("life_house_doors")["camara"]["door"].opened, "A Câmara abre")
	_check(fight.lit == [true, true, true], "Os três espelhos ficam acesos")
	_check(await _until(func(): return not is_instance_valid(foe), 6.0), "Ele se desfaz em tinta")
	_check(world._save_enemy_cycle(), "A torre grava")
	_check("vida_arquivista" in world.store.data["defeated"], "E não o esquece")
	world.queue_free()
	await process_frame
	await process_frame
	await _reopen(path)
	fight = Encounter.of(world)
	_check("vida_arquivista" in world.store.data["defeated"] and not is_instance_valid(fight.boss) and fight.lit == [true, true, true], "Reaberto: ele não volta, e o Salão fica claro")
	_check(world.get_meta("life_house_doors")["camara"]["door"].opened, "Com a Câmara aberta")
