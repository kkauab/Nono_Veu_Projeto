extends SceneTree
## Dia e noite: relógio, luz, luminárias, portas, bancas, espera na torre e save.
## Só usa slots em user://qa/. Uso: -- --qa
const SaveStore = preload("res://scripts/save/save_store.gd")
const DayNight = preload("res://scripts/world/day_night.gd")
const NightLight = preload("res://scripts/world/night_light.gd")
const StreetLamps = preload("res://scripts/world/street_lamps.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")
const LifeCatalog = preload("res://scripts/world/port_life_catalog.gd")
const ClockBadge = preload("res://scripts/ui/clock_badge.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
var checks := 0
var failures: Array[String] = []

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
		push_error("Use -- --qa; this test never reads the real progress file")
		quit(1)
		return
	_record()
	var slot := "user://qa/day_night_%d/progress.json" % Time.get_ticks_usec()
	var world := await _open(slot)
	if "--sem-dia-noite" in OS.get_cmdline_user_args():
		_check(world.day_night == null and get_nodes_in_group("street_lamps").is_empty() and world.world_stage.get_node_or_null("NightLight") == null, "Desligado, não há relógio, postes nem luz da noite")
		world.hud.queue_redraw()
		await process_frame
		_check(not world.tower_wait("amanhecer"), "Desligado, a torre não espera")
	else:
		_time(world)
		_badge()
		_light(world)
		_lamps(world)
		await _doors(world)
		await _stalls(world)
		await _tower(world, slot)
	print("DAY NIGHT checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _open(slot: String) -> Node:
	var world := ProbeWorld.new()
	world.qa_save_path = slot
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	return world

func _record() -> void:
	var store := SaveStore.new("user://qa/day_night_fields.json")
	var record := SaveStore.fresh_data()
	_check(not record.has("clock") and store._valid(record), "Save sem relógio continua válido")
	record["clock"] = {"day": 3, "hour": 21.5}
	_check(store._valid(JSON.parse_string(JSON.stringify(record))), "Save com relógio é válido")
	record["clock"] = {"day": 3, "hour": 21.5, "waits": [2, 1798500000.0]}
	_check(store._valid(JSON.parse_string(JSON.stringify(record))), "Save com esperas contadas é válido")
	for bad in [{"day": 1, "hour": 2, "waits": 1}, {"day": 1, "hour": 2, "waits": [3, 0]}, {"day": 1, "hour": 2, "waits": [1]}, {"day": 1, "hour": 2, "waits": [1, "x"]}, 3, {}, {"day": 0, "hour": 2}, {"day": 1.5, "hour": 2}, {"day": 1, "hour": 24}, {"day": 1, "hour": -1}, {"day": "1", "hour": 2}]:
		record["clock"] = bad
		_check(not store._valid(JSON.parse_string(JSON.stringify(record))), "Relógio inválido é recusado: %s" % [bad])

func _time(world: Node) -> void:
	var clock: Node = world.day_night
	_check(not clock.running and clock.hour == DayNight.QA_HOUR and clock.tint() == Color.WHITE and clock.darkness() == 0.0, "Nos testes o relógio nasce parado, de dia e com luz neutra")
	var fresh := DayNight.new()
	fresh.game = world
	fresh.read(SaveStore.fresh_data())
	_check(fresh.day == 1 and fresh.hour == 8.0, "Jornada nova começa no dia 1, às 8h")
	fresh.free()
	clock.day = 1
	clock.hour = 6.0
	clock.advance(14 * 60.0)
	_check(is_equal_approx(clock.hour, 20.0) and clock.night(), "O dia dura 14 minutos")
	for step in range(300): clock.advance(1.0)
	_check(absf(clock.hour - 6.0) < .05 and clock.day == 2, "A noite dura 5 minutos e a meia-noite vira o dia (dia %d, %.2fh)" % [clock.day, clock.hour])
	clock.hour = 10.0
	clock.running = true
	paused = true
	_check(not clock.can_process(), "Com o jogo pausado o relógio não anda")
	paused = false
	world.gatekeeper_encounter.gate_locked = true
	_check(clock.held(), "Durante a luta com o Porteiro a hora não anda")
	world.gatekeeper_encounter.gate_locked = false
	_check(not clock.held(), "Fora dela, anda")
	clock.running = false

## Onde está o ouro do sol ou a prata da lua num quadro: média em x e y, ou INF se não aparece.
func _sky_body(sheet: Image, hour: float, moon: bool) -> Vector2:
	var face := sheet.get_region(ClockBadge.region(ClockBadge.frame(hour)))
	var sum := Vector2.ZERO
	var count := 0
	for y in range(64):
		for x in range(64):
			var from_middle := Vector2(x - 31.5, y - 31.5).length()
			if from_middle < 13.0 or from_middle > 25.0 or y > 40: continue
			var color := face.get_pixel(x, y)
			if (color.r > .8 and color.g > .85 and color.b > .9) if moon else (color.r > .8 and color.g > .6 and color.b < .45):
				sum += Vector2(x - 31.5, y - 31.5)
				count += 1
	return sum / count if count > 3 else Vector2.INF

func _badge() -> void:
	var sheet := (load(ClockBadge.SHEET) as Texture2D).get_image()
	_check(sheet.get_size() == Vector2i(ClockBadge.COLUMNS, ClockBadge.FRAMES / ClockBadge.COLUMNS) * ClockBadge.SIDE, "A folha do relógio tem um quadro a cada 15 minutos")
	_check(ClockBadge.frame(0.0) == 0 and ClockBadge.frame(23.99) == ClockBadge.FRAMES - 1, "O relógio cobre as 24 horas")
	var last := INF
	for hour in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0]:
		var sun := _sky_body(sheet, hour, false)
		_check(sun.x < last, "O sol anda da direita (leste) para a esquerda (oeste) às %dh" % hour)
		_check(_sky_body(sheet, hour, true) == Vector2.INF, "Sem lua no céu às %dh" % hour)
		last = sun.x
	_check(_sky_body(sheet, 8.0, false).x > 0.0 and _sky_body(sheet, 18.0, false).x < 0.0, "O sol nasce à direita e se põe à esquerda")
	last = INF
	for hour in [22.0, 0.0, 2.0, 4.0]:
		var moon := _sky_body(sheet, hour, true)
		_check(moon.x < last and moon != Vector2.INF, "A lua faz o mesmo caminho às %dh" % hour)
		last = moon.x
	_check(_sky_body(sheet, 20.5, true).x > 0.0, "A lua nasce do lado contrário ao poente")

func _light(world: Node) -> void:
	var clock: Node = world.day_night
	var light: Node2D = world.world_stage.get_node("NightLight")
	clock.hour = 23.0
	light._process(.1)
	_check(light.visible and clock.tint().b > clock.tint().r * 2.0, "À noite o mundo fica azul-escuro")
	_check(clock.darkness() == 1.0, "À noite as luminárias valem por inteiro")
	world.inside_house = "casa_guarda"
	light._process(.1)
	_check(not light.visible, "Dentro de casa a noite não escurece a sala")
	world.inside_house = ""
	clock.hour = 12.0
	light._process(.1)
	_check(not light.visible, "Ao meio-dia a luz da noite some")
	var last := 2.0
	for step in range(170, 240):
		clock.hour = step / 10.0
		_check(clock.tint().get_luminance() <= last + .0001, "Do fim da tarde à noite só escurece (%.1fh)" % clock.hour)
		last = clock.tint().get_luminance()
	clock.hour = 10.0

func _lamps(world: Node) -> void:
	var posts := get_nodes_in_group("street_lamps")
	_check(posts.size() == StreetLamps.POSTS.size() and posts.size() > 60, "Todos os postes entram no mapa (%d)" % posts.size())
	var floor_tiles := Layout.tile_catalog()
	for post in posts:
		var tile := Layout.unproject(post.position)
		_check(floor_tiles.has(Vector2i((tile + Vector2(.5, .5)).floor())), "Poste sobre o chão em %s" % tile)
		for item in get_nodes_in_group("interactables"):
			if item.kind != "townsfolk" and item.get_parent() == world.actors and item.position.distance_to(post.position) < 30.0:
				_check(false, "Poste em cima de %s em %s" % [item.item_id, tile])
	var light: Node2D = world.world_stage.get_node("NightLight")
	# Em nenhum ponto do Porto há mais luzes na tela do que o shader aceita.
	var most := 0
	for tile: Vector2i in floor_tiles:
		if posmod(tile.x, 3) != 0 or posmod(tile.y, 3) != 0: continue
		var center := Layout.iso(Vector2(tile))
		var seen := 0
		for lamp in light.lamps:
			var gap: Vector2 = (lamp["at"] - center).abs()
			if gap.x < NightLight.VIEW.x * .5 + lamp["radius"] and gap.y < NightLight.VIEW.y * .5 + lamp["radius"]: seen += 1
		most = maxi(most, seen)
	_check(most <= NightLight.MAX_LAMPS, "No máximo %d luzes por tela (limite %d)" % [most, NightLight.MAX_LAMPS])
	for id in LifeCatalog.TOWNSFOLK.map(func(folk): return folk["id"]):
		for person in get_nodes_in_group("townsfolk"):
			if person.item_id == id: _check(not person.stops.is_empty(), "%s mantém a rota" % id)

func _door(id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "porta_" + id: return item
	return null

func _set_hour(world: Node, hour: float) -> void:
	world.day_night.hour = hour
	world.day_night.announce(true)

func _doors(world: Node) -> void:
	_set_hour(world, 23.0)
	for id in HouseCatalog.HOUSES:
		var door := _door(id)
		world.player.position = Layout.iso(HouseCatalog.HOUSES[id]["outside"])
		if id == "casa_guarda":
			_check(not door.shut and door.label.begins_with("Entrar"), "A Casa da Guarda fica aberta à noite")
			continue
		_check(door.shut and "abre às" in door.label, "%s tranca à noite: %s" % [id, door.label])
		_check(world.activate(door) and world.inside_house == "" and not world.house_busy, "%s: bater não abre a porta" % id)
		_check(world.hud.overlay == "dialog", "%s: alguém responde de dentro" % id)
		var first: Dictionary = world.day_night.knock(id)
		_check(first["text"] != world.day_night.knock(id)["text"] and "abre às" in first["text"], "%s: as respostas variam e dizem a hora" % id)
		world.hud.show_overlay("")
		await process_frame
	_set_hour(world, 10.0)
	for id in HouseCatalog.HOUSES:
		_check(not _door(id).shut and _door(id).label.begins_with("Entrar"), "%s abre de dia" % id)
	# Quem está dentro na hora de fechar sai normalmente.
	world.player.position = Layout.iso(HouseCatalog.HOUSES["emporio_merit"]["outside"])
	world.activate(_door("emporio_merit"))
	for frame in range(60): await process_frame
	await create_timer(.4).timeout
	_check(world.inside_house == "emporio_merit", "De dia Senu entra no Empório")
	_set_hour(world, 23.0)
	world.player.position = Layout.iso(HouseCatalog.HOUSES["emporio_merit"]["exit"])
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "saida_emporio_merit":
			_check(world.activate(item), "A saída funciona depois de a loja fechar")
	await create_timer(.8).timeout
	_check(world.inside_house == "", "Senu volta para a rua à noite")

func _stalls(world: Node) -> void:
	_set_hour(world, 10.0)
	await create_timer(1.4).timeout
	var vendors := get_nodes_in_group("townsfolk").filter(func(person): return person.kind == "vendor")
	var trade: Node = world.day_night.get_node("NightTrade")
	_check(trade._stalls.size() >= LifeCatalog.VENDORS.size(), "%d barracas de rua têm desenho de fechada" % trade._stalls.size())
	_check(vendors.size() == LifeCatalog.VENDORS.size() and vendors.all(func(person): return not person.away and person._body.collision_layer == 4), "De dia todos os vendedores estão nas bancadas")
	_set_hour(world, 23.0)
	await create_timer(1.4).timeout
	_check(vendors.all(func(person): return person.away and person.self_modulate.a < .01 and person._body.collision_layer == 0), "À noite os vendedores se recolhem e não bloqueiam a passagem")
	_check(trade._stalls.all(func(stall): return trade._art_of(stall)["texture"].resource_path.contains("noite_v1")), "À noite as barracas ficam de pano baixado")
	var coins: int = 50
	world.store.data["coins"] = coins
	world.player.health = 10
	world.player.position = vendors[0].position + Vector2(10, 10)
	_check(not world.activate(vendors[0]) and world.store.data["coins"] == coins and world.player.health == 10, "Barraca fechada não vende")
	_check("fechada" in vendors[0].label, "O letreiro avisa que está fechada")
	# Freguês diante da barraca fechada segue de mãos vazias.
	for person in get_nodes_in_group("townsfolk"):
		for index in range(person.stops.size()):
			if person.stops[index]["act"] == "buy" and person.stops[index].get("vendor") != null:
				person._stop = index
				person._acting = true
				person._clock = 999.0
				person.carrying = false
				person._act(.1)
				_check(not person.carrying, "%s não compra de barraca fechada" % person.item_id)
				break
	_set_hour(world, 10.0)
	await create_timer(1.4).timeout
	_check(vendors.all(func(person): return not person.away and person.self_modulate.a > .99), "De manhã os vendedores voltam")
	_check(world.activate(vendors[0]) and world.store.data["coins"] < coins, "De manhã a barraca vende de novo")

func _tower(world: Node, slot: String) -> void:
	var clock: Node = world.day_night
	clock.running = true
	clock.day = 4
	_set_hour(world, 23.25)
	var shrine: PortInteractable = get_nodes_in_group("interactables").filter(func(item): return item.kind == "shrine" and item.item_id == "hub")[0]
	world.player.position = shrine.position + Vector2(20, 20)
	_check(not world.tower_wait("amanhecer") and clock.hour > 23.0, "Fora da torre não dá para esperar")
	_check(world.activate(shrine), "Senu medita na torre")
	await process_frame
	_check(int(world.store.data["clock"]["day"]) == 4 and absf(world.store.data["clock"]["hour"] - 23.25) < .1, "Meditar grava o dia e a hora")
	var panel: Control = world.hud.find_child("TowerPanel", true, false)
	panel.selected = panel._menu_index("esperar")
	panel.choose()
	_check(panel.mode == "esperar" and panel.rows().size() == 3, "Esperar abre amanhecer, anoitecer e voltar")
	panel.selected = 0
	panel.choose()
	await _wait_scene(world, panel, false)
	_check(clock.day == 5 and clock.hour == 7.0 and not clock.stalls_closed() and not clock.closed("emporio_merit"), "Esperar o amanhecer leva às 7h do dia seguinte, com tudo o que abre cedo aberto")
	panel.selected = panel._menu_index("esperar")
	panel.choose()
	panel.selected = 1
	panel.choose()
	await _wait_scene(world, panel, true)
	_check(clock.day == 5 and clock.hour == 21.0 and clock.night(), "Esperar o anoitecer fica no mesmo dia")
	_wait_limit(world, panel)
	for index in range(7):
		var rect: Rect2 = panel.row_rect(index, 7)
		if index > 0: _check(rect.position.y >= panel.row_rect(index - 1, 7).end.y, "Linhas do menu não se cobrem")
	world.hud.show_overlay("")
	await process_frame
	_check(not world.has_unsaved_progress(), "Ao levantar, a hora nova está gravada")
	clock.advance(30.0)
	_check(not world.has_unsaved_progress(), "O relógio correndo não conta como progresso por gravar")
	paused = false
	world.queue_free()
	await process_frame
	await process_frame
	var again := await _open(slot)
	again.day_night.read(again.store.data)
	_check(again.day_night.waits_left() == 0 and again.day_night.wait_minutes() > 50, "Fechar e abrir o jogo não devolve as esperas")
	_check(again.day_night.day == 5 and again.day_night.hour == 21.0, "Reabrir a jornada volta à hora da torre (dia %d, %sh)" % [again.day_night.day, again.day_night.hour])

## A animação corre as horas à vista, sempre para a frente, e termina na hora pedida.
func _wait_scene(world: Node, panel: Control, skip: bool) -> void:
	var clock: Node = world.day_night
	var scene: Control = panel.waiting
	_check(scene != null and world.hud.overlay == "tower", "Esperar abre a animação do tempo passando")
	panel.back()
	panel.choose()
	_check(panel.waiting == scene and world.hud.overlay == "tower", "Durante a animação o menu não responde")
	var start: float = clock.day * 24.0 + clock.hour
	var last := start
	var forward := true
	var seen := {}
	var began := Time.get_ticks_msec()
	if skip: scene.hurry()
	while is_instance_valid(scene) and not scene.done and Time.get_ticks_msec() - began < 15000:
		await process_frame
		if not is_instance_valid(scene) or scene.done: break
		var total: float = clock.day * 24.0 + clock.hour
		if total < last - .001: forward = false
		last = total
		seen[int(clock.hour)] = true
	var took := (Time.get_ticks_msec() - began) / 1000.0
	_check(panel.waiting == null, "A animação termina e o menu volta")
	_check(forward and last > start + 7.0, "As horas só andam para a frente (%.1f horas)" % (last - start))
	_check(took < 3.0 if skip else (took > 3.0 and took < 9.0), "Dura %.1f s%s" % [took, " adiantada" if skip else ""])
	if not skip: _check(seen.size() >= 5, "O céu passa pelas horas do caminho (%d)" % seen.size())

func _wait_limit(world: Node, panel: Control) -> void:
	var clock: Node = world.day_night
	_check(clock.waits_left() == 0 and clock.wait_minutes() == 60, "Depois de duas esperas a pedra descansa por 1 hora (%d min)" % clock.wait_minutes())
	panel.selected = panel._menu_index("esperar")
	_check("60 min" in panel.description(), "O menu diz quanto falta: %s" % panel.description())
	panel.choose()
	_check(panel.rows()[0][2] == "em 60 min" and not panel.rows()[0][3], "As duas horas aparecem travadas")
	panel.choose()
	_check(panel.waiting == null and clock.hour == 21.0 and not world.tower_wait("amanhecer") and clock.hour == 21.0, "A terceira espera não acontece")
	panel.back()
	var kept: float = clock.waited_at
	clock.waited_at = kept - 3540.0
	_check(clock.waits_left() == 0 and clock.wait_minutes() == 1, "Aos 59 minutos ainda não pode")
	clock.waited_at = kept - 3601.0
	_check(clock.waits_left() == 2, "Passada 1 hora, as duas esperas voltam")
	clock.waits = 1
	clock.waited_at = kept
	_check(clock.waits_left() == 1, "Quem esperou uma vez ainda tem outra")
	clock.waited_at = kept + 9000.0
	_check(clock.waits_left() == 2, "Relógio do computador atrasado não prende ninguém")
	clock.waits = 2
	clock.waited_at = kept
