extends SceneTree
## A vida de cada morador: horários, noite na rua até 0h, volta para casa, sono e manhã seguinte.
## Uso: -- --qa  (com --sem-rotina confere só a volta ao de antes)
const DayNight = preload("res://scripts/world/day_night.gd")
const Routine = preload("res://scripts/world/port_routine.gd")
const Catalog = preload("res://scripts/world/port_routine_catalog.gd")
const LifeCatalog = preload("res://scripts/world/port_life_catalog.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const STEP := .1
var checks := 0
var failures: Array[String] = []
var world: Node
var clock: Node
var routine: Node

class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass
	func _play_opening() -> void: pass

func _init() -> void: _run.call_deferred()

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
	world.qa_save_path = "user://qa/port_routine_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	clock = world.day_night
	routine = clock.get_node_or_null("PortRoutine")
	if "--sem-rotina" in OS.get_cmdline_user_args():
		_check(routine == null, "Desligada, ninguém tem rotina")
	else:
		_plans()
		_places()
		await _whole_day()
		await _jumps()
		await _meeting()
		_in_the_way()
	print("PORT ROUTINE checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _tile(person: Node2D) -> String:
	var tile := Layout.unproject(person.position)
	return "(%.1f, %.1f)" % [tile.x, tile.y]

func _plans() -> void:
	for folk in LifeCatalog.TOWNSFOLK:
		_check(Catalog.PEOPLE.has(folk["id"]), "%s tem o seu dia" % folk["id"])
	for id in Catalog.PEOPLE:
		_check(LifeCatalog.TOWNSFOLK.any(func(folk): return folk["id"] == id), "%s existe no Porto" % id)
	for vendor in LifeCatalog.VENDORS:
		_check(Catalog.AFTER_WORK.values().any(func(plan): return plan.get("post", "") == vendor["id"]), "%s tem vida fora da bancada" % vendor["id"])
	var plans := Catalog.PEOPLE.merged(Catalog.AFTER_WORK)
	var days := {}
	for id in plans:
		var plan: Dictionary = plans[id]
		_check(plan["home"] is Vector2 or Catalog.HOMES.has(plan["home"]) or HouseCatalog.HOUSES.has(plan["home"]), "%s tem onde dormir" % id)
		_check(plan["bed"] >= 0.0 and plan["bed"] < 1.0, "%s só vai embora depois da meia-noite, e antes da 1h" % id)
		_check(plan["eve"] >= 17.0 and plan["eve"] <= 20.5 and not plan["night"].is_empty(), "%s passa a noite na rua" % id)
		for hour in [21.0, 22.0, 23.0, 23.9]:
			_check(Routine.block_at(plan, hour) == "night", "%s está na rua às %.1fh" % [id, hour])
		_check(Routine.block_at(plan, 2.0) in ["bed", "shut"], "%s já se recolheu às 2h" % id)
		days[[plan["bed"], plan.get("wake", 0), plan["eve"], plan["night"]]] = true
	_check(days.size() == plans.size(), "Não há dois dias iguais entre os %d moradores" % plans.size())
	_check(routine.folk.values().all(func(entry): return entry["block"] in ["work", "shut"]), "Às 10h todos trabalham como sempre")

## Paradas em chão livre, fora da boca das passagens, sem duas pessoas no mesmo ponto.
func _places() -> void:
	var taken := {}
	for id in routine.folk:
		var entry: Dictionary = routine.folk[id]
		for block in ["lunch", "night", "bed"]:
			if block == "lunch" and not entry["plan"].has("lunch"): continue
			var asked: Array = entry["plan"]["lunch"][1] if block == "lunch" else (entry["plan"]["night"] if block == "night" else [])
			var stops: Array = routine._stops(id, entry, block)
			for index in range(stops.size()):
				var at: Vector2 = stops[index]["at"]
				var tile := Layout.unproject(at)
				_check(routine.nav.clear(at) or stops[index]["act"] == "buy", "%s/%s para em chão livre (%.1f, %.1f)" % [id, block, tile.x, tile.y])
				if index < asked.size() and stops[index]["act"] != "buy":
					_check(tile.distance_to(asked[index][0]) < 1.6, "%s/%s fica onde foi pedido: %s virou (%.1f, %.1f)" % [id, block, asked[index][0], tile.x, tile.y])
				var from: Vector2 = stops[index - 1]["at"]
				for point in stops[index]["path"]:
					_check(routine.nav.segment_clear(from, point) or stops[index]["act"] == "buy" or stops[index - 1]["act"] == "buy", "%s/%s anda por chão livre até (%.1f, %.1f)" % [id, block, tile.x, tile.y])
					from = point
				for post in get_nodes_in_group("street_lamps"):
					_check(at.distance_to(post.position) > 15.0 or stops[index]["act"] == "buy", "%s/%s não fica atrás de um poste em (%.1f, %.1f)" % [id, block, tile.x, tile.y])
				if block == "night":
					for other in taken:
						if taken[other] != id: _check(at.distance_to(other) > 19.0, "%s e %s não param em cima um do outro em (%.1f, %.1f)" % [id, taken[other], tile.x, tile.y])
					taken[at] = id

func _people() -> Array:
	return get_nodes_in_group("townsfolk").filter(func(person): return person.kind == "townsfolk" and not person.is_queued_for_deletion())

func _in_street() -> Array:
	return _people().filter(func(person): return not person.indoors and not person.sleeping())

## Um dia inteiro visto de perto: Senu não conta como longe, e todos andam de verdade.
func _whole_day() -> void:
	for person in _people(): person.set_physics_process(false)
	world.player.position = Vector2(-90000, -90000)
	# "Longe" deixa de valer: cada mudança tem de ser feita a pé.
	routine.watch_all = true
	var steps := 0
	var worst := 0.0
	var seen_midnight := false
	var late: Array[String] = []
	var before := {}
	var street := {}
	clock.hour = 10.0
	clock.day = 1
	routine._last = 10.0
	while clock.day < 2 or clock.hour < 10.0:
		clock.advance(STEP)
		if steps % 3 == 0: routine.refresh()
		for ship in get_nodes_in_group("trade_ships"): ship.advance(STEP)
		for person in _people():
			var last: Vector2 = before.get(person, person.position)
			person.advance(STEP)
			worst = maxf(worst, person.position.distance_to(last)) if before.has(person) else worst
			before[person] = person.position
		var now := int(clock.hour * 2.0)
		if not street.has(now): street[now] = _in_street().size()
		steps += 1
		if not seen_midnight and clock.hour >= 23.9:
			seen_midnight = true
			var out := _in_street()
			_check(out.size() == routine.folk.size(), "Às 23h54 os %d moradores estão na rua (%d)" % [routine.folk.size(), out.size()])
		if absf(clock.hour - 2.6) < .01:
			late.assign(_in_street().map(func(person): return "%s %s" % [person.item_id, _tile(person)]))
	_check(worst < 12.0, "Ninguém salta de lugar à vista de Senu (maior passo %.1f px)" % worst)
	_check(late.is_empty(), "Às 2h36 todos já dormem: %s" % [late])
	_check(routine.folk.values().all(func(entry): return entry["block"] in ["work", "shut"]), "De manhã todos voltam ao trabalho")
	await create_timer(1.6).timeout
	_check(_people().size() == LifeCatalog.TOWNSFOLK.size() and _people().all(func(person): return not person.indoors and person.active and person._body.collision_layer == 4), "Às 10h do dia seguinte a rua está como antes: %s" % [_people().filter(func(person): return person.indoors or not person.active or person._body.collision_layer != 4).map(func(person): return person.item_id)])
	print("NA RUA (meia hora: pessoas): ", street)
	routine.watch_all = false

func _set_hour(hour: float) -> void:
	clock.hour = hour
	clock.announce(true)
	routine.refresh()

## A torre e o save saltam a hora: cada um já aparece no lugar.
func _jumps() -> void:
	_restore()
	_set_hour(10.0)
	_set_hour(21.0)
	_check(_in_street().size() == routine.folk.size() and _people().all(func(person): return not person.travelling()), "Esperar o anoitecer encontra a rua cheia (%d)" % _in_street().size())
	_set_hour(3.0)
	var asleep := _people().filter(func(person): return person.sleeping())
	_check(_in_street().is_empty(), "Às 3h a rua está vazia (%d)" % _in_street().size())
	_check(asleep.size() == 4, "Só quem não tem casa dorme na rua (%d)" % asleep.size())
	var beggar: Node2D = _people().filter(func(person): return person.item_id == "mendigo_alaude")[0]
	_check(not beggar.is_playing() and beggar._oud_player.stream_paused, "O alaúde cala enquanto o mendigo dorme")
	world.player.position = beggar.position + Vector2(16, 6)
	_check(world.activate(beggar) and world.hud.overlay != "dialog", "Quem dorme não conversa")
	var home: Node2D = _people().filter(func(person): return person.indoors)[0]
	world.player.position = home.position
	_check(not home.active and not world.activate(home) and home._body.collision_layer == 0, "Quem está em casa não fala nem bloqueia")
	_set_hour(7.0)
	_set_hour(10.0)
	_check(_people().size() == LifeCatalog.TOWNSFOLK.size() and _people().all(func(person): return not person.indoors and person.visible and person.self_modulate.a == 1.0), "De manhã todos estão de volta")
	_check(not beggar._oud_player.stream_paused, "O alaúde volta a tocar")
	await process_frame

func _restore() -> void:
	for person in _people(): person.set_physics_process(true)

func _meeting() -> void:
	_set_hour(22.0)
	var merit := _people().filter(func(person): return person.item_id == "noite_merit")
	_check(merit.size() == 1 and merit[0].art_3d2d_name() == "merit", "Merit sai à rua depois de fechar a loja, com a própria aparência")
	world.player.position = merit[0].position + Vector2(18, 4)
	_check(world.activate(merit[0]) and world.hud.overlay == "dialog", "Dá para falar com Merit na rua")
	world.hud.show_overlay("")
	_check("Ninguém" in clock.knock("emporio_merit")["text"] or "Nenhum" in clock.knock("emporio_merit")["text"], "Bater no Empório com Merit na rua: ninguém responde")
	_set_hour(3.0)
	_check("abre às 7h" in clock.knock("emporio_merit")["text"] and routine.out_of("emporio_merit") == "", "Às 3h Merit já está em casa")
	await process_frame
	_check(not _people().any(func(person): return person.item_id in ["noite_merit", "noite_nakht", "noite_adiam"]), "Quem trabalha em loja some da rua com o corpo e tudo")
	# As falas mudam com a hora e voltam de manhã.
	var sample: Dictionary = routine.folk["velho_mercado"]
	_set_hour(22.0)
	_check(sample["person"].lines == Catalog.PEOPLE["velho_mercado"]["lines"], "À noite a conversa é outra")
	_set_hour(10.0)
	_check(sample["person"].lines == LifeCatalog.TOWNSFOLK.filter(func(folk): return folk["id"] == "velho_mercado")[0]["lines"], "De dia, a de sempre")

## Senu parado em qualquer ponto do caminho de casa não segura ninguém.
func _in_the_way() -> void:
	var worst := ""
	var most := 0.0
	for id in routine.folk:
		var entry: Dictionary = routine.folk[id]
		var person: Node2D = entry["person"]
		if person == null or id == "mendigo_alaude": continue
		person.set_physics_process(false)
		var bed: Array = routine._stops(id, entry, "bed")
		var from: Vector2 = routine._stops(id, entry, "night")[0]["at"]
		var path: PackedVector2Array = routine.nav.route(from, bed[0]["at"])
		var points := PackedVector2Array([from]) + path
		var length := 0.0
		for index in range(points.size() - 1):
			var leg := points[index + 1] - points[index]
			length += Vector2(leg.x, leg.y / .7).length()
		for part in [.15, .5]:
			# Um pouco fora da linha é o pior caso: ele desvia e esbarra de novo.
			var spot := points[0].lerp(points[1], part)
			if spot.distance_to(from) < 30.0 or spot.distance_to(bed[0]["at"]) < 30.0: continue
			person._hero = world.player
			world.player.position = spot + Vector2(3, 5)
			world.player.velocity = Vector2.ZERO
			person.position = from
			person.change_route(bed, path)
			var took := 0.0
			while person.travelling() and took < 200.0:
				person.advance(.05)
				took += .05
			var extra: float = took - length / person.speed
			if extra > most:
				most = extra
				worst = "%s, Senu em %s" % [id, Layout.unproject(spot)]
	_check(most < 9.0, "Senu no caminho atrasa no máximo %.1f s (%s)" % [most, worst])
	print("ATRASO MAIOR: %.1f s, %s" % [most, worst])
