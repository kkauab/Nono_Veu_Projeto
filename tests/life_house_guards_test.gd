extends SceneTree
## Casa da Vida, entrega 3: a Estátua do vigia e o Guardião dos selos no mundo real
## (docs/CASA_DA_VIDA.md, seção 4). Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const View = preload("res://scripts/actors/enemy_3d2d_view.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Tempo = preload("res://scripts/actors/enemy_tempo.gd")
const Watcher = preload("res://scripts/actors/life_house_watcher.gd")
const Sealer = preload("res://scripts/actors/life_house_sealer.gd")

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
	print("LIFE_HOUSE_GUARDS_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(240.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE life_house_guards_test needs the real world; append -- --qa")
		quit(1)
		return
	_sheets()
	var folder := "user://qa/life_house_guards_test_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _reopen(folder + "/mundo.json")
	await _places()
	await _watcher_walks_behind()
	await _watcher_beam()
	await _watcher_held()
	await _watcher_hit()
	await _sealer_seal()
	await _sealer_interrupted()
	await _sealer_friendly_fire()
	await _sealer_keeps_away()
	await _leave_and_tower()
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


func _seals() -> Array:
	return get_nodes_in_group("ground_seals").filter(func(one): return not one.is_queued_for_deletion())


func _metric(vector: Vector2) -> Vector2:
	return Vector2(vector.x, vector.y / .7)


## Os dois na mesma sala, a essa distância, com a linha livre: Senu à direita do Escriba.
func _face_off(distance: float) -> void:
	for one in get_nodes_in_group("ground_seals"):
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

func _sheets() -> void:
	for kind in ["vigia", "selos"]:
		var sheet = View.sheet(kind)
		_check(sheet != null, "A folha %s existe" % kind)
		if sheet == null:
			continue
		for clip in ["idle", "walk", "attack", "hurt", "stagger", "death"] + (["recuar"] if kind == "selos" else []):
			_check(sheet.has_clip(clip) and range(8).all(func(way): return sheet.cel(clip, way, 0)[0].size.y > 12), "%s: clipe %s em 8 direções" % [kind, clip])
		var tempo: Dictionary = Tempo.of(kind)
		_check(absf(sheet.event_time("attack", "contato") - tempo["windup"]) < .05, "%s: o golpe sai no fim do aviso" % kind)
		_check(absf(sheet.duration("attack") - tempo["windup"] - tempo["strike"] - tempo["recover"]) < .09, "%s: o clipe dura o golpe inteiro (%.2f)" % [kind, sheet.duration("attack")])
		_check(sheet.data["passada"] > 15.0, "%s: passada medida no Blender" % kind)
	_check(is_equal_approx(Tempo.of("vigia")["windup"], Watcher.STARE + Watcher.LOCK) and is_equal_approx(Tempo.of("vigia")["recover"], Watcher.OPENING), "vigia: tabela e código com os mesmos tempos")
	_check(is_equal_approx(Tempo.of("selos")["windup"], Sealer.WARNING) and is_equal_approx(Tempo.of("selos")["strike"], Sealer.LOWER) and is_equal_approx(Tempo.of("selos")["recover"], Sealer.OPENING), "selos: tabela e código com os mesmos tempos")
	for row in [["vigia", "apep", "sekhmet"], ["selos", "sekhmet", "thoth"]]:
		_check(is_equal_approx(Inscriptions.multiplier(row[1], row[0]), 1.5) and is_equal_approx(Inscriptions.multiplier(row[2], row[0]), .65), "%s: fraqueza e resistência" % row[0])
		_check(Economy.reward_for("x", row[0], false)["xp"] > 13, "%s: recompensa própria" % row[0])


func _pick(id: String) -> Node2D:
	return _house().filter(func(enemy): return enemy.enemy_id == id)[0]


func _places() -> void:
	for row in [["vida_vigia_01", 180], ["vida_vigia_02", 180], ["vida_selos_01", 160]]:
		var found := _house().filter(func(enemy): return enemy.enemy_id == row[0])
		_check(found.size() == 1, "%s está no mundo" % row[0])
		if found.is_empty():
			continue
		_check(found[0].health == row[1] and not found[0].test_move(found[0].global_transform, Vector2(.1, .1)), "%s: %d de vida, em chão livre" % row)
	await _settle()


# ---------------------------------------------------------------- Estátua do vigia

func _watcher_walks_behind() -> void:
	foe = _pick("vida_vigia_01")
	await _face_off(140.0)
	hero.facing = Vector2.RIGHT
	foe.set_physics_process(true)
	var start := _metric(foe.global_position - hero.global_position).length()
	_check(await _until(func(): return _metric(foe.global_position - hero.global_position).length() < start - 30.0, 3.0), "De costas para ela, aproxima-se")
	hero.facing = Vector2.LEFT
	await _settle(2)
	var at: Vector2 = foe.global_position
	_check(await _until(func(): return foe.state == foe.State.WINDUP, 1.0), "Encarada, os olhos se acendem")
	await _settle(30)
	_check(foe.global_position.distance_to(at) < 2.0, "E ela não sai do lugar")
	hero.facing = Vector2.RIGHT
	_check(await _until(func(): return foe.state == foe.State.CHASE, .6), "Senu dá as costas antes da trava: volta a andar")


func _watcher_beam() -> void:
	await _face_off(120.0)
	foe.set_physics_process(true)
	await _until(func(): return foe.state == foe.State.WINDUP, 1.0)
	var start := Engine.get_physics_frames()
	var life: int = hero.health
	var struck := await _until(func(): return hero.health < life, 2.5)
	var took := (Engine.get_physics_frames() - start) / 60.0
	_check(struck and absf(took - 1.75) < .08, "O raio sai 1,75 s depois de encarada (%.2f)" % took)
	_check(life - hero.health == 20, "E tira 20 (%d)" % (life - hero.health))
	await _settle(8)
	_check(life - hero.health == 20, "Uma vez só")
	_check(await _until(func(): return foe.state == foe.State.RECOVER, .5) and is_equal_approx(foe._recovery_length, 1.1), "Depois fica aberta 1,10 s")
	# Um passo para o lado depois que a mira trava: o raio passa.
	await _face_off(120.0)
	foe.set_physics_process(true)
	await _until(func(): return foe.state == foe.State.WINDUP and foe.state_timer < .28, 3.0)
	hero.global_position += Vector2(0, 16)
	life = hero.health
	await _until(func(): return foe.state == foe.State.RECOVER, 1.5)
	_check(hero.health == life, "Travada a mira, um passo para o lado basta")


func _watcher_held() -> void:
	# Uma peça sólida entra entre os dois depois que a mira trava.
	await _face_off(130.0)
	foe.set_physics_process(true)
	await _until(func(): return foe.state == foe.State.WINDUP and foe.state_timer < .5, 3.0)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 14.0
	wall.add_child(shape)
	wall.position = foe.position.lerp(hero.position, .5)
	world.actors.add_child(wall)
	var life: int = hero.health
	_check(await _until(func(): return foe.state == foe.State.STAGGER, 1.5), "A coluna segura o raio e a estátua fica aberta")
	_check(hero.health == life and is_equal_approx(foe._stagger_length, 2.0), "Senu sai ileso, e a abertura é de 2,0 s")
	wall.queue_free()


func _watcher_hit() -> void:
	await _face_off(60.0)
	var had: int = foe.health
	foe.receive_hit(30, hero.global_position)
	_check(had - foe.health == 30 and foe._knockback.length() < 20.0, "Ferida, quase não sai do lugar")
	foe.receive_hit(999, hero.global_position)
	_check("vida_vigia_01" in world.store.data["defeated"] and foe.state_timer > .8, "Vencida, desmorona")
	foe.set_physics_process(true)
	_check(await _until(func(): return not is_instance_valid(foe), 1.5), "E some")


# ---------------------------------------------------------------- Guardião dos selos

func _sealer_seal() -> void:
	foe = _pick("vida_selos_01")
	await _face_off(130.0)
	foe.set_physics_process(true)
	_check(await _until(func(): return _seals().size() == 1, 2.5), "Levanta um selo")
	if _seals().is_empty():
		return
	var seal: Node2D = _seals()[0]
	var start := Engine.get_physics_frames()
	_check(seal.global_position.distance_to(hero.global_position) < 3.0, "Debaixo dos pés de Senu")
	var life: int = hero.health
	await _until(func(): return hero.health < life, 1.5)
	_check(absf((Engine.get_physics_frames() - start) / 60.0 - .8) < .06 and life - hero.health == 18, "Estoura em 0,80 s e tira 18 (%d)" % (life - hero.health))
	_check(await _until(func(): return foe.state == foe.State.RECOVER, 1.0) and is_equal_approx(foe._recovery_length, .9), "Fica aberto por 0,90 s")
	hero.invulnerability_timer = 9.0
	await _until(func(): return _seals().is_empty(), 1.0)
	await _until(func(): return _seals().size() == 1, 4.0)
	var every := (Engine.get_physics_frames() - start) / 60.0
	_check(every > 3.1 and every < 3.6, "O seguinte vem depois de 3,2 s (%.2f)" % every)
	# Sair do círculo basta.
	await _face_off(130.0)
	foe.set_physics_process(true)
	await _until(func(): return _seals().size() == 1, 2.5)
	hero.global_position += Vector2(0, 30)
	life = hero.health
	await _until(func(): return _seals().is_empty(), 2.0)
	_check(hero.health == life, "Quem sai do círculo não é ferido")


func _sealer_interrupted() -> void:
	await _face_off(130.0)
	foe.set_physics_process(true)
	await _until(func(): return foe.state == foe.State.WINDUP, 2.5)
	await _settle(10)
	var life: int = hero.health
	foe.receive_hit(10, hero.global_position, true)
	_check(await _until(func(): return _seals().is_empty(), .6) and hero.health == life, "Atordoado de mão erguida, o selo se apaga")


func _sealer_friendly_fire() -> void:
	await _face_off(130.0)
	var other := _pick("vida_vigia_02")
	other.set_physics_process(false)
	var home := other.global_position
	other.global_position = hero.global_position + Vector2(8, 0)
	foe.set_physics_process(true)
	var had: int = other.health
	await _until(func(): return other.health < had, 3.0)
	_check(had - other.health == 18 and other.state == other.State.STAGGER, "O selo fere e atordoa outro guarda que esteja em cima (%d)" % (had - other.health))
	other.global_position = home


func _sealer_keeps_away() -> void:
	await _face_off(50.0)
	foe.set_physics_process(true)
	foe.state = foe.State.CHASE
	foe._wait = 3.0
	_check(await _until(func(): return foe._backwards, 1.0), "De perto, recua atrás do escudo")
	_check(foe._visual_facing.dot(_metric(hero.global_position - foe.global_position).normalized()) > .9, "Sem dar as costas")


func _leave_and_tower() -> void:
	var health: int = foe.health
	LifeHouse.arrive(world, Plan.TEMPLE["outside"])
	await process_frame
	_check(foe.global_position == foe._spawn_position and foe.health == health and _seals().is_empty(), "Senu saiu: volta ao posto, e nenhum selo fica")
	foe.receive_hit(999, hero.global_position)
	_check("vida_selos_01" in world.store.data["defeated"], "O Guardião cai")
	foe.set_physics_process(true)
	await _until(func(): return not is_instance_valid(foe), 1.5)
	world._save_enemy_cycle()
	world._renew_enemies()
	await _settle()
	var ids := _house().map(func(enemy): return enemy.enemy_id)
	_check(["vida_vigia_01", "vida_vigia_02", "vida_selos_01"].all(func(id): return ids.count(id) == 1), "A torre traz de volta cada um, uma vez: %s" % [ids])
