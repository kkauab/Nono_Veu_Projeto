extends SceneTree
## Viagem entre torres: só torres meditadas, gravação ao chegar, barco, Catacumbas e saves antigos.
## Só usa slots em user://qa/. Com --capture-travel (janela), salva quadros em qa/teleporte_totens/.
const SaveStore = preload("res://scripts/save/save_store.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const Travel = preload("res://scripts/world/tower_travel.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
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
	_fields()
	await _world()
	print("TOWER TRAVEL checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _fields() -> void:
	var store := SaveStore.new("user://qa/travel_%d/progress.json" % Time.get_ticks_usec())
	_check(store.data["towers"] == [], "Jornada nova não conhece torre nenhuma")
	for bad in [["torre_falsa"], ["hub", "hub"], [3], "hub"]:
		var record := SaveStore.fresh_data()
		record["towers"] = bad
		_check(not store._valid(JSON.parse_string(JSON.stringify(record))), "Lista inválida é recusada: %s" % [bad])
	var old := SaveStore.fresh_data()
	old.erase("towers")
	old["checkpoint"] = "caravan_rest"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(store.path.get_base_dir()))
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	_check(store.load_progress() and store.data["towers"] == ["caravan_rest"], "Save antigo carrega e conhece a última torre")
	for id in SaveStore.CHECKPOINTS:
		_check(id in Travel.ORDER and Tower.tower_name(id) != "Torre" and Travel.place_name(id) != "", "Torre com nome, lugar e ordem: %s em %s" % [id, Travel.place_name(id)])

func _item(world: Node, id: String) -> PortInteractable:
	for item in get_nodes_in_group("interactables"):
		if item.kind == "shrine" and item.item_id == id: return item
	return null

func _panel(world: Node) -> Control:
	return world.hud.find_child("TowerPanel", true, false)

func _seconds(amount: float) -> void:
	await create_timer(amount, true).timeout

func _rest(world: Node, id: String) -> bool:
	world.player.position = _item(world, id).position + Vector2(0, 30)
	world._tower_closed_until = 0
	await _seconds(.1)
	var done: bool = world.activate(_item(world, id))
	await _seconds(.1)
	return done

func _go(world: Node, id: String) -> void:
	var panel := _panel(world)
	panel.selected = panel.rows().map(func(row): return row[0]).find("viajar")
	panel.choose()
	await _seconds(.9)
	panel.selected = panel.rows().map(func(row): return row[0]).find("torre:" + id)
	await _seconds(1.2)
	await _shot("menu_" + id)
	panel.choose()

func _until(done: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call() and Time.get_ticks_msec() < end: await process_frame
	return done.call()

## Espaço adianta a travessia: do toque até Senu andar não passa de 3,5 s.
func _skip(world: Node) -> void:
	await _seconds(.2)
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	root.push_input(press)
	await process_frame
	var film: Control = world.find_child("TowerTravelScene", true, false)
	_check(film != null and film.hurried, "Espaço adianta a travessia")
	_check(await _until(func(): return not world.house_busy, 3.5), "Adiantada, a viagem é curta")
	await _seconds(.1)

func _shot(name: String) -> void:
	if "--capture-travel" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/teleporte_totens"))
	root.get_texture().get_image().save_png("res://qa/teleporte_totens/%s.png" % name)

func _world() -> void:
	var world := ProbeWorld.new()
	world.qa_save_path = "user://qa/travel_world_%d/progress.json" % Time.get_ticks_usec()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var player: SenuPlayer = world.player
	for id in ["hub", "p1", "market", "p2", "caravan", "kilns", "salt_road", "beacon", "oracle", "p4", "garden", "cistern", "lower_dock", "isle", "bridge", "p3"]:
		if id not in world.store.data["visited"]: world.store.data["visited"].append(id)
	_check(await _rest(world, "hub"), "Senu medita na Primeira Palavra")
	var panel := _panel(world)
	_check(not panel.rows()[4][3] and panel.rows()[4][0] == "viajar", "Com uma torre só, Viajar aparece apagado")
	panel.selected = 4
	panel.choose()
	_check(panel.mode == "menu" and not world.tower_travel("s1"), "Torre desconhecida não é destino")
	world.hud.show_overlay("")
	_check(not world.tower_travel("hub"), "Longe da torre não há viagem")
	_check(await _rest(world, "oracle_rest"), "Senu medita na Torre do Observatório")
	await _shot("observatorio")
	_check(world.store.data["towers"] == ["hub", "oracle_rest"], "As duas torres ficam conhecidas")
	# Mudança feita na torre e inimigo vencido: a chegada grava e renova.
	world.store.data["coins"] = 77
	world.store.data["defeated"].append("marinheiro_01")
	player.health = 10
	await _go(world, "hub")
	_check(world.house_busy and paused and not player.controls_enabled, "Na partida o mundo segue parado")
	var film: Control = world.find_child("TowerTravelScene", true, false)
	_check(film != null and film.active and film.title == "Torre da Primeira Palavra", "A travessia toca e diz para onde se vai")
	await _seconds(.3)
	await _shot("partida")
	_check(not world.tower_travel("hub"), "Não se parte duas vezes")
	_check(film._theatre.stage().westward == (_item(world, "hub").position.x < _item(world, "oracle_rest").position.x), "Senu anda para o lado certo do mapa")
	await _seconds(2.4)
	await _shot("travessia")
	_check(world.store.data["checkpoint"] == "oracle_rest" and paused and film._phase == "play", "No meio da travessia nada mudou e o mundo segue parado")
	await _until(func(): return film._phase == "out", 4.0)
	await _seconds(.9)
	await _shot("chegada")
	_check(world.tower_item == _item(world, "hub") and not paused and not player.controls_enabled and world.hud.overlay == "", "Senu chega com a mão na pedra, sem menu")
	_check(not world.hud.find_child("InteractionPrompt", true, false).showing(), "Sem convite de meditar enquanto Senu chega")
	_check(not world.activate(_item(world, "hub")), "E não reabre o menu no meio da chegada")
	_check(player.gesture == "tocar_totem", "O gesto do totem toca na chegada")
	await _seconds(1.4)
	_check(world.world_container.material == null and world.find_child("TowerTravelScene", true, false) == null, "O mapa recupera a cor e a cena sai da árvore")
	_check(player.controls_enabled and not world.house_busy and world.tower_item == null and is_equal_approx(player.modulate.a, 1.0), "Depois Senu se levanta e anda")
	_check(player.position.distance_to(_item(world, "hub").position) < 70.0 and world.current_room == "hub", "Senu está na Primeira Palavra")
	_check(player.health == player.max_health and "marinheiro_01" not in world.store.data["defeated"], "Vida restaurada e inimigos renovados")
	var disk := SaveStore.new(world.store.path)
	_check(disk.load_progress() and disk.data["checkpoint"] == "hub" and int(disk.data["coins"]) == 77 and disk.data["towers"] == ["hub", "oracle_rest"], "O arquivo guarda a torre de chegada")
	_check(get_nodes_in_group("death_shade").is_empty(), "A figura de luz some")
	# Todas as torres: chão livre, câmera e setor certos.
	world.store.data["flags"]["boss"] = true
	world.store.data["towers"] = SaveStore.CHECKPOINTS.duplicate()
	for id in ["isle_rest", "vida_rest", "well_rest", "lament_rest", "s1", "cistern_rest", "caravan_rest", "market_rest", "oracle_rest"]:
		world._tower_closed_until = 0
		_check(world.activate(_near(world)), "Medita antes de ir a " + id)
		await _seconds(.1)
		_check(_panel(world) != null and Travel.destinations(world).size() == 9, "Nove destinos")
		await _go(world, id)
		await _skip(world)
		_check(world.store.data["checkpoint"] == id and player.controls_enabled and player.position.distance_to(_item(world, id).position) < 70.0, "Chegou a " + id)
		_check(not player.test_move(player.global_transform, Vector2(.1, .1)), "Chão livre em " + id)
		_check(world.current_room == Travel.room_of(id) and Catacombs.inside(world) == (id in ["well_rest", "lament_rest"]), "Setor certo em " + id)
		_check(world.boat_dock == ("bennu" if id == "isle_rest" else "sabu"), "Barco do lado de " + id)
		await _shot("em_" + id)
	# Gravação recusada: Senu fica onde está.
	world._tower_closed_until = 0
	world.activate(_near(world))
	await _seconds(.1)
	var good: String = world.store.path
	await _go(world, "hub")
	world.store.path = "res://project.godot/impossivel/progress.json"
	await _skip(world)
	_check(world.store.data["checkpoint"] == "oracle_rest" and player.position.distance_to(_item(world, "oracle_rest").position) < 70.0 and player.controls_enabled, "Sem gravar, a viagem não acontece")
	world.store.path = good
	world.queue_free()
	await process_frame

func _near(world: Node) -> PortInteractable:
	return _item(world, world.store.data["checkpoint"])
