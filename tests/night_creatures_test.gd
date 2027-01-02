extends SceneTree
## Vulto Sem Rosto e Chacal de Cinza (docs/DIA_E_NOITE.md): onde e quando surgem, como lutam,
## o que deixam e o que não vai para o save. Rodar com --headless e "--fixed-fps 60 ... -- --qa [--sem-criaturas]".
const Layout = preload("res://scripts/world/port_layout.gd")
const Creatures = preload("res://scripts/world/night_creatures.gd")
const Creature = preload("res://scripts/actors/night_enemy.gd")
const View = preload("res://scripts/actors/enemy_3d2d_view.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")

class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass
	func _play_opening() -> void: pass

var checks := 0
var failures: Array[String] = []
var world: Node
var clock: Node
var night: Node


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		print("FALHA: ", text)


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	world = ProbeWorld.new()
	world.qa_save_path = "user://qa/night_creatures_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	clock = world.day_night
	night = clock.get_node_or_null("NightCreatures")
	if not Creatures.on():
		_check(night == null, "--sem-criaturas não cria ninguém")
		_finish()
		return
	clock.day = 3
	_art()
	_places()
	await _vulto()
	await _pack()
	await _renewal()
	_finish()


func _finish() -> void:
	print("night_creatures checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _hour(hour: float) -> void:
	clock.hour = hour
	clock.announce(true)
	night.refresh()


func _steps(count: int) -> void:
	for step in range(count):
		await physics_frame


func _stand(tile: Vector2) -> void:
	world.player.position = Layout.iso(tile)
	world.player.health = world.player.max_health
	await _steps(2)


func _art() -> void:
	for kind in View.NIGHT_KINDS:
		var sheet = View.sheet(kind)
		_check(sheet != null and ResourceLoader.exists(View.NIGHT_DIR + kind + "_brilho.png"), "%s tem folha e brilho" % kind)
		for clip in ["idle", "walk", "attack", "attack_b", "hurt", "stagger", "death"]:
			for direction in range(8):
				_check(sheet.has_clip(clip) and sheet.clips[clip]["direcoes"][str(direction)].size() == sheet.clips[clip]["ticks"].size(), "%s %s em 8 direções" % [kind, clip])
	_check(is_equal_approx(Inscriptions.multiplier("sekhmet", "vulto"), 1.5) and is_equal_approx(Inscriptions.multiplier("hapi", "chacal"), 1.5) and is_equal_approx(Inscriptions.multiplier("thoth", "vulto"), 1.0), "O fogo fere mais o Vulto e a água, o Chacal")
	_check(Inscriptions.describe("hapi").contains("À noite, chacais de cinza também."), "A descrição do glifo conta a fraqueza")


func _places() -> void:
	VeilEnemy._ensure_navigation(world.player)
	var tiles := {}
	for spot in Creatures.VULTO_SPOTS:
		tiles[spot] = Creatures.VULTO_SPOTS[spot]
		_check(not night.lit(Layout.iso(Creatures.VULTO_SPOTS[spot])), "%s fica no escuro" % spot)
	for den in Creatures.PACKS:
		for index in range(3):
			tiles["%s%d" % [den, index]] = Creatures.PACKS[den] + Creatures.PACK_PLACES[index]
	for name in tiles:
		var at := Layout.iso(tiles[name])
		_check(VeilEnemy._tile_ids.has(Vector2i(tiles[name])), "%s é chão livre" % name)
		var tower := INF
		for id in world.checkpoints:
			tower = minf(tower, at.distance_to(Layout.iso(world.checkpoints[id])))
		_check(tower > 260.0, "%s fica longe das torres (%d)" % [name, tower])
	var one := Creatures.draw_spots(3)
	_check(one.size() == Creatures.VULTOS_A_NIGHT and one == Creatures.draw_spots(3) and one != Creatures.draw_spots(4), "Os cantos mudam de uma noite para outra")
	_check(night.lit(night.light.lamps[0]["at"]) or night.light.lamps[0]["house"] != "", "Ao pé da luminária é claro")


func _vulto() -> void:
	var spot: String = Creatures.draw_spots(3)[0]
	var tile: Vector2 = Creatures.VULTO_SPOTS[spot]
	await _stand(tile + Vector2(2, 0))
	_hour(15.0)
	_check(night.alive.is_empty(), "De dia ninguém surge")
	var enemies := get_nodes_in_group("enemies").size()
	_hour(20.2)
	_check(night.alive.keys() == ["vulto:" + spot], "Às 20h o Vulto sobe do chão perto de Senu %s" % str(night.alive.keys()))
	var vulto: VeilEnemy = night.alive["vulto:" + spot]
	vulto.receive_hit(50, world.player.global_position)
	_check(vulto.health == vulto.max_health and get_nodes_in_group("enemies").size() == enemies, "Enquanto é fumaça não apanha")
	await _steps(60)
	_check(vulto.settled() and vulto.is_in_group("enemies") and vulto.state != VeilEnemy.State.WAIT, "Depois de surgir vai atrás de Senu")
	var health: int = world.player.health
	for step in range(300):
		await physics_frame
		if world.player.health < health: break
	_check(world.player.health < health, "A foice acerta quem fica parado")
	# Luz: mais lento e mais frágil.
	vulto.health = vulto.max_health
	vulto.lit_at = func(_at): return true
	await _steps(16)
	_check(vulto.lit and vulto.move_speed < vulto._base_speed * .7, "Na luz fica lento")
	vulto.health = vulto.max_health
	vulto.receive_hit(20, world.player.global_position)
	_check(vulto.max_health - vulto.health == 30, "Na luz sofre mais")
	var ids: int = world.store.data["defeated"].size()
	var xp: int = world.store.data["xp"]
	vulto.receive_hit(500, world.player.global_position)
	await _steps(4)
	_check(night.slain.has("vulto:" + spot) and world.store.data["defeated"].size() == ids, "Vencido só nesta noite, fora do save")
	for step in range(400):
		await physics_frame
		world.player.health = world.player.max_health
		if int(world.store.data["xp"]) > xp or world.store.data["xp"] != xp: break
	_check(world.store.data["xp"] != xp, "Deixa memória e moedas")
	await _steps(40)
	night.refresh()
	_check(night.alive.is_empty(), "Não volta na mesma noite")
	clock.day = 4
	_hour(3.0)
	_check(night._night == 3 and night.slain.has("vulto:" + spot), "Às 3h ainda é a mesma noite")
	_hour(6.1)
	_hour(20.5)
	_check(night._night == 4 and night.slain.is_empty(), "Na noite seguinte tudo recomeça")
	night.dismiss()
	await _steps(80)


func _pack() -> void:
	clock.day = 5
	var den: Vector2 = Creatures.PACKS["sal"]
	await _stand(den + Vector2(2, 0))
	_hour(20.5)
	_check(not night.alive.keys().any(func(key): return key.begins_with("chacal")), "Antes das 21h não há chacal")
	_hour(21.5)
	_check(not night.alive.keys().any(func(key): return key.begins_with("chacal")), "Matilha não brota na frente de Senu")
	# Parado longe, em chão firme.
	world.player.set_physics_process(false)
	world.player.position = Layout.iso(den) + Vector2(560, 0)
	await _steps(2)
	night.refresh()
	var pack: Array = night.alive.keys().filter(func(key): return key.begins_with("chacal:sal")).map(func(key): return night.alive[key])
	_check(pack.size() == 3, "Três chacais na Estrada do Sal (%d)" % pack.size())
	if pack.size() != 3: return
	await _steps(70)
	var from: Array = pack.map(func(one): return one.global_position)
	await _steps(420)
	_check(pack.all(func(one): return is_instance_valid(one)), "A matilha continua lá")
	if not pack.all(func(one): return is_instance_valid(one)):
		print(world.player.position, Layout.iso(den), world.respawning)
		return
	_check(range(3).any(func(index): return pack[index].global_position.distance_to(from[index]) > 6.0), "Sem Senu por perto, rondam")
	world.player.set_physics_process(true)
	# Só a matilha nesta conta.
	for other in get_nodes_in_group("enemies"):
		if other not in pack: other.queue_free()
	world.player.global_position = Layout.iso(den + Vector2(-2, 0))
	var together := 0
	var biters := {}
	var bites := 0
	var near := 0
	var last: int = world.player.max_health
	world.player.health = last
	for step in range(60 * 14):
		await physics_frame
		var attacking := pack.filter(func(one): return one.state in [VeilEnemy.State.WINDUP, VeilEnemy.State.STRIKE])
		together = maxi(together, attacking.size())
		for one in attacking: biters[one] = true
		if world.player.health < last: bites += 1
		world.player.health = world.player.max_health
		last = world.player.health
		for one in pack:
			near += int(one.global_position.distance_to(world.player.global_position) < 220.0)
	_check(together == 1, "Um chacal morde por vez (%d)" % together)
	_check(biters.size() >= 2, "Eles se revezam (%d)" % biters.size())
	_check(bites >= 4 and bites <= 16, "Ritmo de mordidas em 14 s: %d" % bites)
	_check(near > 60 * 14 * 2, "Os outros ficam em volta")
	pack[0].receive_hit(500, world.player.global_position)
	pack[1].receive_hit(500, world.player.global_position)
	for step in range(200):
		await physics_frame
		world.player.health = world.player.max_health
	_check(pack[2].state != VeilEnemy.State.WAIT and pack[2].my_turn(), "O último continua a luta sozinho")
	_hour(6.2)
	_check(not pack[2].is_in_group("enemies"), "De manhã deixa de lutar")
	await _steps(80)
	night.refresh()
	_check(night.alive.is_empty() and get_nodes_in_group("night_glow").is_empty(), "Às 6h não sobra ninguém")


func _renewal() -> void:
	clock.day = 6
	world.player.position = Layout.iso(Creatures.PACKS["caravanas"]) + Vector2(560, 0)
	await _steps(2)
	_hour(22.0)
	_check(night.alive.size() >= 3, "A matilha das Caravanas está de pé")
	var before: String = JSON.stringify(world.store.data)
	world._renew_enemies()
	await _steps(3)
	# Só ficam as duas marcas da veste Noite do Chacal (senu_skins.gd); nenhuma criatura nem quem caiu nesta noite.
	var bare := before.replace("noite_vulto", "").replace("noite_chacal", "")
	_check(JSON.stringify(world.store.data) == before and not bare.contains("noite_"), "Nada das criaturas entra no save")
	world.respawning = true
	night.refresh()
	await _steps(80)
	night.refresh()
	_check(night.alive.is_empty(), "Quando Senu cai, elas se vão")
	world.respawning = false
