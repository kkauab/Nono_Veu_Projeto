extends "res://tests/sisters_test.gd"
## O caminho inteiro das Irmãs, só com as teclas: da Capela à Tumba, a luta de verdade, o último
## choro, a Capela repintada, a música, o diário, a torre e a volta do save. Senu não leva dano aqui;
## quem mede os golpes é sisters_test.gd. Mesmo uso dele: -- --qa [--parte=luta,entrada,queda,depois].
## A luta inteira corre num processo; `depois` parte de um save com a vitória.

const Life = preload("res://scripts/world/catacombs_life.gd")
const Journal = preload("res://scripts/ui/quest_journal_book.gd")
const ROAD := [Plan.ID_E2, Plan.ID_SHEUT, Plan.ID_SHORTCUT, Plan.ID_VOICES]

var life: Node
var held := {}


func _init() -> void:
	groups = ["luta", "entrada,queda", "depois"]


func _data() -> void:
	pass


## Um save de quem abriu a Tumba pelas Duas Vozes, com o que `more` acrescentar.
func _begin(label: String, more := {}) -> void:
	extra_save = {"checkpoint": "lament_rest", "xp": 800, "collected": ROAD}
	extra_save.merge(more, true)
	await _open(label, [])
	life = Life.of(world)


# ---------------------------------------------------------------- teclas

func _key(action: String, down: bool) -> void:
	if held.get(action, false) == down:
		return
	held[action] = down
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)


func _head(way: Vector2) -> void:
	var to := way.normalized()
	_key("move_right", to.x > .38)
	_key("move_left", to.x < -.38)
	_key("move_down", to.y > .38)
	_key("move_up", to.y < -.38)


## Anda com as teclas até um ponto das Catacumbas; diz se chegou.
func _walk(local: Vector2, limit := 12.0) -> bool:
	var goal: Vector2 = Layout.iso(Plan.at(local))
	var spent := 0.0
	while hero.global_position.distance_to(goal) > 12.0 and spent < limit:
		_head(goal - hero.global_position)
		await physics_frame
		spent += TICK
		if fight.state == Encounter.State.INTRO:
			break
	_head(Vector2.ZERO)
	return hero.global_position.distance_to(goal) <= 12.0


func _within(done: Callable, limit: float) -> bool:
	await _until(done, limit)
	return done.call()


func _quest() -> Dictionary:
	for entry in Journal.entries_for(world.store.data):
		if entry["id"] == "main_catacombs":
			return entry
	return {}


func _music() -> String:
	return world.get_node("VeilPlaceMusic").theme_here()


# ---------------------------------------------------------------- o caminho

func _entrada() -> void:
	await _begin("entrada")
	hero.reset_at(Layout.iso(Plan.at(Vector2(4, 26.5))))
	hero.controls_enabled = true
	_check(not life.ground.repainted and not _quest()["done"], "antes: Capela como sempre, missão aberta")
	# O Nous sem a vitória não fecha a missão.
	world.store.data["collected"].append(Encounter.NOUS)
	_check(not _quest()["done"] and not Encounter.won(world), "o Nous sozinho não fecha a missão")
	world.store.data["collected"].erase(Encounter.NOUS)
	await _walk(Vector2(4, 38), 16.0)
	_check(fight.state == Encounter.State.INTRO, "andando da Capela, a luta começa (%s)" % fight.local_of(hero.global_position))
	_check(await _within(func(): return fight.state == Encounter.State.FIGHT, 14.0), "a entrada acaba na luta")
	_check(_music() == "", "silêncio na luta")


## A luta inteira, só com as teclas; o limite é folgado e só existe para não travar.
func _luta() -> void:
	# A melhor lâmina: aqui se prova o caminho, não o equilíbrio.
	var blade: String = SaveStore.WEAPONS[0]
	await _begin("luta", {"collected": ROAD + [Encounter.SEEN], "weapon_stage": {blade: 2}, "forge": {blade: 4}})
	hero.reset_at(Layout.iso(Plan.at(Vector2(4.4, 43))))
	hero.controls_enabled = true
	_check(await _within(func(): return fight.state == Encounter.State.FIGHT, 14.0), "a revanche começa")
	var clock := 0.0
	while not fight.state in [Encounter.State.FALL, Encounter.State.DONE] and clock < 170.0:
		hero.invulnerability_timer = 9.0
		var to: Vector2 = fight.sister.global_position - hero.global_position
		if fight.state != Encounter.State.FIGHT:
			_head(Vector2.ZERO)
		elif Data.metric(to).length() > 36.0:
			_head(to)
		elif hero.attack_timer <= 0.0:
			_head(to)
			_key("attack", true)
			await physics_frame
			clock += TICK
			_key("attack", false)
		await physics_frame
		clock += TICK
	_head(Vector2.ZERO)
	_say("luta só com as teclas, sem parar de bater: %.1f s" % clock)
	_check(Encounter.won(world), "vencida com a lâmina de Senu")
	_check(_quest()["done"] and _quest()["steps"][3][1], "a missão fecha com a vitória")
	_check(str(_quest()["objective"]).contains("As vozes se calaram"), "e o objetivo diz que a palavra não está aqui embaixo")


## Logo depois da vitória: as falas, o último choro e a música.
func _queda() -> void:
	await _begin("queda", {"collected": ROAD + [Encounter.SEEN]})
	await _to_fight()
	hero.invulnerability_timer = 99.0
	sister.receive_hit(9999, hero.global_position)
	await _until(func(): return sister.half == 2 and _fighting(), 12.0)
	sister.receive_hit(9999, hero.global_position)
	_check(await _within(func(): return fight.state == Encounter.State.DONE, 20.0), "as falas acabam e os corpos se vão")
	_check(await _within(func(): return life.lament.playing, 2.0), "o último choro se ouve")
	_check(await _within(func(): return not life.lament.playing, 7.0), "e cessa")
	_check(_music() == "catacumbas_do_eco", "a música volta à Tumba (%s)" % _music())


## De um save com a vitória: volta à Capela, medita, grava e recarrega.
func _depois() -> void:
	await _begin("depois", {"collected": ROAD + [Encounter.SEEN, Encounter.NOUS], "defeated": [Encounter.WON]})
	hero.reset_at(Layout.iso(Plan.at(Vector2(4, 36))))
	hero.controls_enabled = true
	_check(await _walk(Vector2(4, 25), 16.0), "a porta deixa voltar andando à Capela (%s)" % fight.local_of(hero.global_position))
	await _wait(.6)
	_check(life.ground.repainted, "a Capela está repintada")
	_check(not life.lament.playing and _music() == "catacumbas_do_eco", "sem choro e com música na Capela")
	await _meditate()
	await _open("", [], world.store.path)
	life = Life.of(world)
	await _again()


func _meditate() -> void:
	var tower: Node
	for item in get_nodes_in_group("interactables"):
		if str(item.get("item_id")) == "lament_rest":
			tower = item
	_check(tower != null, "a Capela tem torre")
	if tower == null:
		return
	hero.reset_at(Layout.iso(Plan.at(Vector2(7.6, 26.3))))
	await _wait(.3)
	_check(world.activate(tower) and world.hud.overlay == "tower", "Senu medita na torre da Capela")
	world.hud.show_overlay("")
	paused = false
	await _wait(.6)
	_check(get_nodes_in_group("echo_sisters").is_empty(), "meditar não as traz de volta")
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(world.store.path))
	_check(disk is Dictionary and Encounter.WON in disk["defeated"] and Encounter.NOUS in disk["collected"] and int(disk["version"]) == 1, "a torre gravou a vitória, na versão 1")


func _again() -> void:
	_check(Encounter.won(world) and fight.state == Encounter.State.DONE, "a vitória volta do disco")
	_check(_quest()["done"] and life.ground.repainted, "missão fechada e Capela repintada ao recarregar")
	hero.reset_at(Layout.iso(Plan.at(Vector2(4, 29))))
	hero.controls_enabled = true
	_check(await _walk(Vector2(4, 40), 16.0), "a Tumba fica aberta (%s)" % fight.local_of(hero.global_position))
	await _wait(1.0)
	_check(get_nodes_in_group("echo_sisters").is_empty() and not Encounter.active(world), "e ninguém sobe do chão")
	_check(_music() == "catacumbas_do_eco" and not life.lament.playing, "com a música da área e sem choro")
