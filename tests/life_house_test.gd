extends SceneTree
## Casa da Vida, entrega 1, no mundo real (docs/CASA_DA_VIDA.md): planta contra o desenho, portas,
## apoio das peças, torre, viagem, noite, sombra da morte, Sheut, Ren e save.
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const LifeHouse = preload("res://scripts/world/life_house.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const CataPlan = preload("res://scripts/world/catacombs_layout.gd")
const Gallery = preload("res://scripts/world/names_gallery.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const Travel = preload("res://scripts/world/tower_travel.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")

const REACH := 43.0
const STEPS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## Salas e passagens como estão na tabela do desenho: x, y, largura, altura.
const DESIGN := {
	"vida_entrada": Rect2i(-1, 4, 3, 3), "vida_colunas": Rect2i(2, -1, 15, 13), "vida_luz": Rect2i(-3, -19, 11, 15),
	"vida_estantes": Rect2i(10, -19, 11, 15), "vida_nomes": Rect2i(3, 15, 13, 11), "vida_nicho": Rect2i(19, 17, 5, 6),
	"vida_registro": Rect2i(20, 0, 12, 10), "vida_salao": Rect2i(35, -2, 17, 15), "vida_camara": Rect2i(55, 1, 9, 9),
}
const DESIGN_WAYS := {
	"vida_luz": Rect2i(3, -4, 3, 3), "vida_estantes": Rect2i(12, -4, 3, 3), "vida_nomes": Rect2i(8, 12, 3, 3),
	"vida_nicho": Rect2i(16, 19, 3, 3), "vida_registro": Rect2i(17, 4, 3, 3), "vida_salao": Rect2i(32, 4, 3, 3),
	"vida_camara": Rect2i(52, 4, 3, 3),
}
## Lugares que o desenho reserva para as próximas entregas: feixes, espelhos, placas, enigma e luta.
const RESERVED := [
	Vector2(-2, -6), Vector2(2, -6), Vector2(6, -6), Vector2(6, -8), Vector2(-2, -8), Vector2(2, -8), Vector2(-2, -13),
	Vector2(2, -13), Vector2(2, -17), Vector2(4, -17), Vector2(6, -17), Vector2(6, -12), Vector2(4, -12), Vector2(17, -19),
	Vector2(18, -7), Vector2(15, -9), Vector2(11, -9), Vector2(13, -13), Vector2(17, -13), Vector2(21, 8),
	Vector2(22, 2), Vector2(29, 7), Vector2(38, 0), Vector2(48, 0), Vector2(43, 11), Vector2(43, 5), Vector2(59, 4),
	Vector2(62, 1), Vector2(59, 1), Vector2(57, 7),
]
var checks := 0
var failures: Array[String] = []
var world: Node2D
var session_dir := ""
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
	print("LIFE_HOUSE_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(200.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE life house test needs the real world; append -- --qa")
		quit(1)
		return
	session_dir = "user://qa/life_house_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	_test_plan()
	world = await _open(session_dir + "/world.json")
	_calm()
	_test_support()
	_test_walls()
	await _test_gate()
	await _test_travel()
	await _test_shelter()
	await _test_places()
	await _test_closed()
	_test_quiet()
	await _test_sockets()
	await _test_life()
	await _test_night()
	await _test_death()
	await _test_sheut()
	await _test_ren()
	await _test_open()
	await _test_save()
	await _test_towers()
	await _test_shades()
	await _test_old_save()
	_finish("ok")


func _open(path: String) -> Node2D:
	var scene = MainScene.instantiate()
	scene.qa_save_path = path
	root.add_child(scene)
	await process_frame
	await physics_frame
	scene.hud.show_overlay("")
	paused = false
	return scene


func _reopen(path: String) -> void:
	world.queue_free()
	await process_frame
	await process_frame
	world = await _open(path)
	_calm()
	await _settle()


func _calm() -> void:
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)


func _item(id: String) -> Node:
	for item in get_nodes_in_group("interactables"):
		if item.item_id == id and not item.is_queued_for_deletion():
			return item
	return null


func _at(tile: Vector2) -> Vector2:
	return Layout.iso(Plan.at(tile))


func _place(tile: Vector2) -> void:
	world.player.reset_at(_at(tile))
	world.player.controls_enabled = true


func _settle(frames := 4) -> void:
	for index in range(frames):
		await physics_frame


func _free(point: Vector2) -> bool:
	return not world.player.test_move(Transform2D(0, point), Vector2(.1, .1))


func _door(id: String) -> Node:
	return world.get_meta("life_house_doors")[id]["door"]


## Grava a condição de uma porta e chama o caminho único, como a entrega 2 fará.
## Alguém que as próximas entregas ainda vão pôr no mundo.
func _stand_in(id: String) -> Node:
	var someone := PortInteractable.new()
	someone.item_id = id
	someone.active = false
	someone.position = _at(Vector2(44, 5))
	world.actors.add_child(someone)
	return someone


func _solve(id: String, value := true) -> void:
	var needs: Dictionary = Plan.door(id)["needs"]
	for wanted in needs.get("world", []):
		if value and _item(wanted) == null: _stand_in(wanted)
	for flag in needs.get("flags", []):
		if value: world.store.data["flags"][flag] = true
		else: world.store.data["flags"].erase(flag)
	for list in ["collected", "defeated"]:
		for wanted in needs.get(list, []):
			world.store.data[list].erase(wanted)
			if value: world.store.data[list].append(wanted)
	LifeHouse.sync_doors(world)


## Todo tile a que o corpo de Senu chega de verdade, passo a passo, desde a entrada.
func _walked() -> Dictionary:
	var start := Vector2i(Plan.marker("arrival").round())
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		var from := Layout.iso(Vector2(tile))
		for step: Vector2i in STEPS:
			var next := tile + step
			if seen.has(next) or not Plan.BOUNDS.has_point(Vector2(next)):
				continue
			if not world.player.test_move(Transform2D(0, from), Layout.iso(Vector2(next)) - from):
				seen[next] = true
				queue.append(next)
	return seen


# ---------------------------------------------------------------- partes

func _test_plan() -> void:
	_check(Plan.ORIGIN == Vector2i(760, 0) and Plan.BOUNDS == Rect2(725, -35, 110, 75), "Origem e limites do desenho")
	_check(Plan.ROOMS.size() == 9 and Plan.PASSAGES.size() == 7, "Nove salas e sete passagens")
	for entry in Plan.ROOMS:
		_check(DESIGN.get(entry["id"]) == entry["rect"], "Medida do desenho: " + entry["id"])
	for way in Plan.PASSAGES:
		_check(DESIGN_WAYS.get(way["room"]) == way["rect"], "Passagem do desenho: " + way["room"])
	var areas: Array = Plan.ROOMS + Plan.PASSAGES
	var total := 0
	for index in range(areas.size()):
		var rect: Rect2i = areas[index]["rect"]
		total += rect.get_area()
		_check(Plan.BOUNDS.encloses(Rect2(Plan.at(rect.position), rect.size)), "Dentro dos limites: %s" % rect)
		for other in range(index + 1, areas.size()):
			_check(not rect.intersects(areas[other]["rect"]), "Sem sobreposição: %s e %s" % [rect, areas[other]["rect"]])
	_check(total == 1226 and Plan.tiles().size() + Plan.inner_walls().size() == total, "1226 tiles, como no desenho (%d)" % total)
	_check(not Plan.BOUNDS.intersects(CataPlan.BOUNDS), "Longe das Catacumbas")
	# Portas: com o save vazio só as três alas; cada condição abre uma, na ordem.
	var data := {"flags": {}, "collected": [], "defeated": []}
	var reached := Plan.reach(data)
	for id in ["vida_entrada", "vida_colunas", "vida_luz", "vida_estantes", "vida_nomes"]:
		_check(reached.keys().any(func(tile): return Plan.tiles()[tile] == id), "Aberta desde o começo: " + id)
	for entry in Plan.DOORS:
		_check(not Plan.door_open(entry["id"], data), "Começa fechada: " + entry["id"])
		for rect: Rect2i in entry["beyond"]:
			_check(not reached.keys().any(func(tile): return rect.has_point(tile - Plan.ORIGIN)), "Fechada de verdade: " + entry["id"])
	for entry in Plan.DOORS:
		for flag in entry["needs"].get("flags", []): data["flags"][flag] = true
		data["collected"].append_array(entry["needs"].get("collected", []))
		data["defeated"].append_array(entry["needs"].get("defeated", []))
		if entry["needs"].has("world"):
			_check(not Plan.door_open(entry["id"], data), "Não se abre para uma sala vazia: " + entry["id"])
			var before := Plan.present
			Plan.present = entry["needs"]["world"]
			_check(Plan.door_open(entry["id"], data), "Com alguém lá dentro, abre: " + entry["id"])
			Plan.present = before
			data["defeated"].append_array(entry["needs"]["world"])
		_check(Plan.door_open(entry["id"], data), "A condição abre: " + entry["id"])
	_check(Plan.reach(data).size() == Plan.tiles().size(), "Com as portas abertas se chega a todo o chão")
	for id in ["salao", "camara", "registro"]:
		_check(not Plan.door_open(id, {"flags": {}, "collected": ["vida_placa_luz", "vida_placa_nomes"], "defeated": []}), "Duas placas não bastam: " + id)
	_check(Plan.ENEMY_PLACES.all(func(place): return Plan.tiles().has(Vector2i(Plan.at(place["tile"]).round()))), "Os lugares da entrega 3 estão no chão")


func _pieces() -> Array:
	return world.actors.get_children().filter(func(node): return node.has_meta("life_house"))


func _test_support() -> void:
	var ground := Plan.tiles()
	var pieces := _pieces()
	_check(pieces.size() == Plan.PROPS.size(), "Toda peça do plano existe (%d de %d)" % [pieces.size(), Plan.PROPS.size()])
	for piece in pieces:
		var image: Image = piece.art["image"]
		var used := image.get_used_rect()
		var pivot := Vector2(piece.art["pivot"])
		var outside := 0
		for x in range(used.position.x, used.end.x):
			for y in range(used.end.y - 1, used.position.y - 1, -1):
				if image.get_pixel(x, y).a < .5:
					continue
				var foot := Vector2(x, y) - pivot
				if foot.y >= -absf(foot.x) * .5 - 6:
					if piece.mirror:
						foot.x = -foot.x
					if not ground.has(Vector2i(Layout.unproject(piece.position + piece._shift + foot).round())):
						outside += 1
				break
		var label := "%s em %s" % [piece.art["name"], piece.get_meta("life_house")]
		_check(outside <= 3, "%s inteira no piso (%d colunas fora)" % [label, outside])
		if piece._foot.size() == 4:
			var low := -INF
			for corner in piece._foot:
				low = maxf(low, corner.y)
			var gap: float = low + 2.0 - (piece._shift.y + used.end.y - pivot.y)
			_check(absf(gap) < 3.0, "%s encosta na sombra (%.1f px)" % [label, gap])
		if not piece.solid:
			continue
		var tile := Vector2i((piece.get_meta("life_house") as Vector2).round())
		for way in Plan.PASSAGES:
			_check(not (way["rect"] as Rect2i).has_point(tile), label + " fora das passagens")
	for spot in RESERVED:
		_check(not pieces.any(func(piece): return piece.solid and (piece.get_meta("life_house") as Vector2).distance_to(spot) < .6), "Lugar livre para as próximas entregas: %s" % spot)


## Nenhuma parede alta cobre chão nem mureta: Senu fica sempre à vista.
func _test_walls() -> void:
	var ground: Node = world.get_meta("life_house_ground")
	var covered := 0
	var full := 0
	var crooked := 0
	var backs := {}
	for chunk in ground.get_children():
		if not "walls" in chunk:
			continue
		for wall in chunk.walls:
			var heights: Array = wall["heights"]
			backs["%s %s" % [Vector2i(wall["tile"]), wall["left"]]] = heights.max()
			for column in range(heights.size()):
				if heights[column] == ground.WALL: full += 1
				elif not is_zero_approx(fmod(heights[column], ground.COURSE)): crooked += 1
				var foot: Vector2 = chunk.position + (wall["a"] as Vector2).lerp(wall["b"], (column + .5) / heights.size())
				for rise in range(10, int(heights[column]), 3):
					if ground._filled.has(Vector2i(Layout.unproject(foot - Vector2(0, rise)).round())): covered += 1
	_check(full > 300, "As paredes do fundo sobem inteiras (%d colunas)" % full)
	_check(covered == 0, "Nenhuma parede alta cobre chão (%d pontos)" % covered)
	_check(crooked == 0, "Nos vãos a parede desce em fiadas inteiras, como nas Catacumbas (%d colunas fora)" % crooked)
	# Onde a mureta encosta no fundo da sala há parede atrás dela, sem buraco.
	var tiles := Plan.tiles()
	var low := Plan.inner_walls()
	var joints := 0
	for tile: Vector2i in low:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
			if tiles.has(tile + step + Plan.ORIGIN) or low.has(tile + step):
				continue
			joints += 1
			var key := "%s %s" % [tile, step.x != 0]
			_check(backs.get(key, 0.0) == ground.WALL, "Parede inteira atrás da mureta em " + key)
	_check(joints >= 4, "Muretas encostadas no fundo conferidas (%d)" % joints)


func _test_travel() -> void:
	var door := _item("vida_templo")
	var leave := _item("vida_saida")
	_check(door != null and leave != null and door.active, "A porta existe nos dois lados, aberta desde o começo")
	_check(Layout.room_at(door.position) == "archive", "A porta do templo fica no Arquivo")
	var outside := Layout.iso(Plan.TEMPLE["outside"])
	_check(_free(outside) and _free(door.position), "Entrada e volta em chão livre")
	world.player.reset_at(outside)
	world.player.controls_enabled = true
	await _settle(3)
	_check(world.nearest == door, "Diante da porta aparece o aviso de entrar")
	# Da rua até a porta se anda sem esbarrar.
	for step in range(1, 6):
		var from: Vector2 = Layout.iso(Plan.TEMPLE["outside"] + Vector2(0, step * .3))
		_check(not world.player.test_move(Transform2D(0, from), Layout.iso(Plan.TEMPLE["outside"] + Vector2(0, step * .3 - .3)) - from), "Caminho livre até a porta (%d)" % step)
	# O guarda perseguia Senu e parou diante da porta; outro, ferido, longe, não é tocado.
	var guard: Node2D
	for enemy in get_nodes_in_group("enemies"):
		if enemy.enemy_id == "guardiao_arquivo_01": guard = enemy
	_check(guard != null, "O guarda do Arquivo continua lá")
	var post: Vector2 = guard._spawn_position
	guard.global_position = outside + Vector2(24, 10)
	guard.state = guard.State.CHASE
	guard.health -= 3
	var wounded: int = guard.health
	_check(world.activate(door), "Senu entra na Casa da Vida")
	_check(not world.activate(door), "Não se entra duas vezes")
	await create_timer(.9).timeout
	await _settle()
	_check(LifeHouse.inside(world) and world.player.controls_enabled and not world.house_busy, "Chega com o controle de volta")
	_check(world.player.position.distance_to(_at(Plan.MARKERS["arrival"])) < 2.0 and _free(world.player.position), "No vão da entrada, em chão livre")
	_check(world.current_room == "archive", "O distrito continua sendo o Arquivo")
	_check(Layout.room_at(world.map_position()) == "archive", "No mapa, Senu fica na porta do templo")
	_check(world.hud.call("_area_name") == "Casa da Vida", "O HUD diz: " + str(world.hud.call("_area_name")))
	_check(world.objective() == LifeHouse.objective(world) and world.objective() == "Encontre as placas do Registro nas alas da Luz, das Estantes e dos Nomes.", "O objetivo pede as três placas: " + world.objective())
	_check(get_nodes_in_group("enemies").filter(func(enemy): return Plan.has_point(Layout.unproject(enemy.global_position))).all(func(enemy): return Plan.ENEMY_PLACES.any(func(place): return place["id"] == enemy.enemy_id) and enemy.state == enemy.State.WAIT), "Os inimigos da Casa esperam nos seus lugares")
	_place(Plan.MARKERS["exit"] + Vector2(.5, 0))
	await _settle()
	_check(world.nearest == leave, "Na entrada aparece o aviso de voltar")
	_check(world.activate(leave), "Senu volta ao Arquivo")
	await create_timer(.9).timeout
	await _settle()
	_check(not LifeHouse.inside(world) and world.player.position.distance_to(outside) < 2.0 and world.current_room == "archive", "Sai diante da porta do templo")
	_check(guard.global_position.distance_to(post) < 1.0 and guard.state == guard.State.WAIT and guard.health == wounded, "O guarda voltou ao posto sem se curar")
	var gap := guard.global_position - outside
	_check(Vector2(gap.x, gap.y / .7).length() > 155.0, "O posto do guarda não vê a porta (%.0f px)" % Vector2(gap.x, gap.y / .7).length())
	for enemy in get_nodes_in_group("enemies"):
		var away: Vector2 = enemy._spawn_position - outside
		if Vector2(away.x, away.y / .7).length() < 155.0: _check(false, "Inimigo perto da porta: " + enemy.enemy_id)
	# Com o guarda acordado, Senu parado à porta não é visto.
	guard.reset_enemy()
	guard.set_physics_process(true)
	world.player.health = world.player.max_health
	await create_timer(3.0).timeout
	_check(guard.state != guard.State.CHASE and world.player.health == world.player.max_health, "Três segundos parado à porta, sem ataque")
	guard.set_physics_process(false)


func _test_places() -> void:
	var ambient := world.get_node("VeilAmbient")
	for entry in Plan.ROOMS:
		var spot := Vector2(entry["rect"].get_center())
		_place(spot)
		_check(world.hud.call("_area_name") == entry["name"], "Nome no HUD: " + entry["name"])
		_check(ambient.location() == entry["sound"], "Som de " + entry["name"])
	var profiles: Dictionary = load("res://scripts/audio/ambient_profiles.gd").PROFILES
	_check(profiles.has("scribes") and profiles.has("names"), "Perfis de som novos")
	for id in Plan.READINGS:
		if id == "nicho": continue
		_place(Plan.READINGS[id][0] + Vector2(.8, .8))
		_check(world.activate(_item("vida_ler_" + id)) and world.hud.overlay != "", "Lê-se: " + id)
		await process_frame
		world.hud.show_overlay("")
		paused = false


## Portas fechadas: fala, corpo e o que fica alcançável.
func _test_closed() -> void:
	await _settle()
	for entry in Plan.DOORS:
		var id: String = entry["id"]
		var item: Node = world.get_meta("life_house_doors")[id]["item"]
		if id == "estantes":
			# Tapada pela primeira estante: quem a quer abrir empurra, e o aviso é esse.
			_check(not item.active and not _door(id).opened, "Fechada e tapada: " + id)
			_check(world.player.test_move(Transform2D(0, _at(entry["front"])), _across(entry)), "O corpo não passa: " + id)
			continue
		_check(item.active and not _door(id).opened, "Fechada no jogo: " + id)
		_place(entry["front"])
		await _settle(2)
		_check(world.nearest == item, "Aviso diante da porta: " + id)
		_check(world.activate(item) and world.hud.overlay != "", "A porta fechada tem fala: " + id)
		world.hud.show_overlay("")
		paused = false
		_check(world.player.test_move(Transform2D(0, _at(entry["front"])), _across(entry)), "O corpo não passa: " + id)
	_check(not world.get_meta("life_house_ground").get_node("Sala_vida_nicho").visible, "O Nicho não aparece antes do Ren")
	var allowed := Plan.reach(world.store.data)
	var walked := _walked()
	_check(walked.keys().all(func(tile): return allowed.has(tile)), "Nada além das portas fechadas é alcançável")
	_check(walked.size() > allowed.size() * .9, "As três alas são percorríveis (%d de %d tiles)" % [walked.size(), allowed.size()])


func _across(entry: Dictionary) -> Vector2:
	var step := Vector2(1.4, 0) if entry["a"].x == entry["b"].x else Vector2(0, -1.4)
	return _at(entry["front"] + step) - _at(entry["front"])


func _test_night() -> void:
	var clock: Node = world.day_night
	var before: float = clock.hour
	var light: Node2D = world.world_stage.get_node("NightLight")
	clock.hour = 23.0
	world.player.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	world.player.controls_enabled = true
	light._process(.1)
	_check(light.visible, "Lá fora é noite")
	_check(world.activate(_item("vida_templo")), "A porta abre também de noite")
	await create_timer(.9).timeout
	light._process(.1)
	_check(LifeHouse.inside(world) and not light.visible, "A luz da noite não entra")
	var ground: Node = world.get_meta("life_house_ground")
	ground.set_darkness(clock.darkness())
	var night: Color = ground._shafts.modulate
	ground.set_darkness(0.0)
	ground.set_sky(clock.tint())
	var dusk: Color = ground._sky.modulate
	ground.set_sky(Color.WHITE)
	_check(dusk.get_luminance() < ground._sky.modulate.get_luminance() * .7 and dusk.b > dusk.r, "O vão da saída mostra a noite lá fora")
	_check(ground._sky.modulate.r > ground._sky.modulate.b, "E o pátio claro de dia")
	_check(night.b > night.r and ground._shafts.modulate.r > night.r * 2.0, "Nas janelas, luar de noite e sol de dia")
	clock.hour = before


func _kill() -> Vector2:
	var fell: Vector2 = world.player.position
	world.player.invulnerability_timer = 0.0
	world.player.receive_hit(9999, fell + Vector2(12, 0))
	_check(world.player.dead, "O golpe derruba Senu")
	await create_timer(2.0).timeout
	await _settle()
	return fell


func _purse() -> void:
	world.store.data["fragments"] = 3
	world.store.data["coins"] = 20


func _shade_at(point: Vector2) -> bool:
	var shade: Variant = world.store.data["shade"]
	return shade is Dictionary and Vector2(shade["x"], shade["y"]).distance_to(point) < 30.0


func _take_shade() -> void:
	var node := DeathShade.node(world)
	_check(node != null and _free(node.position), "A sombra está em chão livre")
	world.player.position = node.position
	await _settle(6)
	_check(int(world.store.data["fragments"]) == 3 and int(world.store.data["coins"]) == 20, "Tocar a sombra devolve tudo")


func _test_death() -> void:
	# Antes de meditar: renasce fora, a sombra fica dentro.
	_purse()
	world.store.data["checkpoint"] = "hub"
	_place(Vector2(12, 20))
	await _settle()
	var fell := await _kill()
	_check(not LifeHouse.inside(world) and _shade_at(fell), "Sem meditar, Senu renasce fora e a sombra espera na Ala dos Nomes")
	await _take_shade()
	# Depois de meditar: renasce na torre daqui.
	_place(Plan.MARKERS["vida_rest_spawn"])
	world._tower_closed_until = 0
	world.player.health = 5
	_check(world.activate(_item("vida_rest")), "Senu medita na Torre dos Escribas")
	await _settle()
	_check(world.player.health == world.player.max_health and world.store.data["checkpoint"] == "vida_rest", "A torre cura e guarda o lugar")
	_check(world.hud.call("_anchored_place") == "Sala das Colunas", "O HUD diz onde a jornada foi guardada")
	world.hud.show_overlay("")
	paused = false
	world.tower_overlay_closed()
	_purse()
	_place(Vector2(6, -14))
	await _settle()
	fell = await _kill()
	_check(LifeHouse.inside(world) and world.player.position.distance_to(_at(Plan.MARKERS["vida_rest_spawn"])) < 20.0, "Depois de meditar, renasce na torre da Casa")
	_check(_shade_at(fell) and world.current_room == "archive", "E a sombra fica na sala onde caiu")
	await _take_shade()
	# Cair lá fora com a torre daqui: a sombra fica na rua.
	_purse()
	world.player.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	await _settle()
	fell = await _kill()
	_check(LifeHouse.inside(world) and _shade_at(fell) and Layout.room_at(fell) == "archive", "Caindo no Arquivo, renasce na Casa e a sombra fica na rua")
	await _take_shade()


## A sombra solta pelas teclas, até parar ou acabar o tempo; devolve o tile local onde ela chegou.
func _send_shadow(from: Vector2, direction: Vector2, seconds: float) -> Vector2:
	_place(from)
	await _settle(6)
	var sheut: Node = Sheut.of(world)
	sheut.cooldown = 0.0
	_check(Sheut.release(world) and sheut.shadow != null, "A sombra se solta em %s" % from)
	if sheut.shadow == null:
		return from
	var screen := Vector2((direction.x - direction.y) * 32.0, (direction.x + direction.y) * 16.0)
	var input := Vector2(screen.x, screen.y / Sheut.ISO_Y).normalized()
	for pair in [["move_right", input.x], ["move_left", -input.x], ["move_down", input.y], ["move_up", -input.y]]:
		if pair[1] > 0.0: Input.action_press(pair[0], pair[1])
	var last := from
	for index in range(int(seconds * 60)):
		await physics_frame
		if not is_instance_valid(sheut.shadow): break
		last = Layout.unproject(sheut.shadow.global_position) - Vector2(Plan.ORIGIN)
	for action in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(action)
	sheut._end_shadow("teste", 0.0)
	await _settle(30)
	return last


func _test_sheut() -> void:
	for soul in ["ren", "sheut"]: Souls.grant(world.store.data, soul)
	var stop := await _send_shadow(Vector2(18, 5), Vector2.RIGHT, 1.4)
	_check(stop.x < 19.6 and stop.x > 18.4, "O Sheut não atravessa a porta fechada do Registro (%s)" % stop)
	stop = await _send_shadow(Vector2(14, 20), Vector2.RIGHT, 1.4)
	_check(stop.x < 15.6, "Nem a parede do Nicho (%s)" % stop)
	stop = await _send_shadow(Vector2(2, -8.6), Vector2.UP, 1.2)
	_check(stop.y > -9.6, "Nem a porta da Ala da Luz (%s)" % stop)
	stop = await _send_shadow(Vector2(4, -8.6), Vector2.UP, 1.2)
	_check(stop.y > -9.6, "Nem a mureta (%s)" % stop)
	stop = await _send_shadow(Vector2(15.5, 5), Vector2.LEFT, 1.0)
	_check(stop.x < 13.5 and Plan.tiles().has(Vector2i(Plan.at(stop).round())), "Em chão aberto ela anda (%s)" % stop)
	_solve("registro")
	await _settle()
	stop = await _send_shadow(Vector2(18, 5), Vector2.RIGHT, 1.2)
	_check(stop.x > 20.0, "Com a porta aberta ela passa (%s)" % stop)
	_solve("registro", false)
	await _settle()


func _test_ren() -> void:
	var item: Node = world.get_meta("life_house_doors")["nicho"]["item"]
	var data: Dictionary = world.store.data
	data["souls"].erase("ren")
	_place(Vector2(14.4, 20))
	_check(not Gallery.speak(world) and not _door("nicho").opened, "Sem o Ren, nada acontece")
	data["souls"].append("ren")
	_place(Vector2(6, 21))
	Gallery.speak(world)
	_check(not _door("nicho").opened, "Dito de longe, o nome não chega à parede")
	_place(Vector2(14.4, 20))
	_check(Gallery.speak(world), "Senu diz o nome diante da parede")
	await _settle()
	_check(data["flags"].get("vida_ren", false) and _door("nicho").opened and not item.active, "A parede do Nicho se abre e fica no save")
	_check(world.get_meta("life_house_ground").get_node("Sala_vida_nicho").visible and _item("vida_ler_nicho").active, "O Nicho aparece")
	_check(not world.player.test_move(Transform2D(0, _at(Vector2(15, 20))), _across(Plan.door("nicho"))), "E se entra nele")
	# O Ren daqui não abre a laje das Catacumbas, e o de lá não apaga a parede daqui.
	_check(_item(CataPlan.ID_VEIL) != null and CataPlan.ID_VEIL not in data["collected"], "A laje das Catacumbas continua fechada")
	_check(Catacombs.open_veil(world), "O Ren abre a laje de lá")
	await _settle()
	_check(is_instance_valid(item) and not item.is_queued_for_deletion() and _item(CataPlan.ID_VEIL) == null, "Sem apagar a parede da Casa da Vida")


func _test_open() -> void:
	for entry in Plan.DOORS:
		if entry["id"] == "nicho":
			continue
		_solve(entry["id"])
		await _settle(2)
		_check(_door(entry["id"]).opened and not world.get_meta("life_house_doors")[entry["id"]]["item"].active, "A condição do save abre: " + entry["id"])
		_check(not world.player.test_move(Transform2D(0, _at(entry["front"])), _across(entry)), "O corpo passa: " + entry["id"])
	# Quem está no posto não é parede.
	for enemy in get_nodes_in_group("life_house_enemies"): enemy.collision_layer = 0
	await _settle(2)
	var walked := _walked()
	_check(walked.keys().all(func(tile): return Plan.tiles().has(tile)), "Ninguém sai do chão")
	# Os três espelhos do Salão (archivist_encounter.gd) ocupam um tile cada.
	_check(walked.size() + 3 > Plan.tiles().size() * .9, "A Casa inteira se percorre (%d de %d tiles)" % [walked.size(), Plan.tiles().size()])
	var stops := {"torre": Plan.MARKERS["vida_rest"], "saída": Plan.MARKERS["exit"]}
	for id in Plan.READINGS: stops[id] = Plan.READINGS[id][0]
	for place in Plan.ENEMY_PLACES: stops[place["id"]] = place["tile"]
	for index in range(RESERVED.size()): stops["reserva %s" % RESERVED[index]] = RESERVED[index]
	for id in stops:
		_check(walked.keys().any(func(tile): return Layout.iso(Vector2(tile)).distance_to(_at(stops[id])) <= REACH), "Ao alcance: %s" % id)
	_solve("camara", false)
	await _settle()
	_check(not _door("camara").opened and world.player.test_move(Transform2D(0, _at(Vector2(54, 5))), Vector2(45, 22)), "Sem a condição, a porta volta a fechar")


func _test_save() -> void:
	# Porta aberta e não gravada: só a torre escreve.
	var path: String = world.store.path
	var disk := SaveStore.new(path)
	_check(disk.load_progress() and disk.data["checkpoint"] == "vida_rest" and not Plan.door_open("registro", disk.data), "O disco só tem o que a torre gravou")
	_place(Vector2(25, 5))
	world.activate(_item("vida_saida"))
	await create_timer(.9).timeout
	disk = SaveStore.new(path)
	disk.load_progress()
	_check(not Plan.door_open("registro", disk.data), "Sair e entrar não grava")
	_place(Plan.MARKERS["vida_rest_spawn"])
	world._tower_closed_until = 0
	_check(world.activate(_item("vida_rest")), "Senu medita de novo")
	await _settle()
	world.hud.show_overlay("")
	paused = false
	world.tower_overlay_closed()
	await _reopen(path)
	_check(LifeHouse.inside(world) and world.current_room == "archive", "Reaberto, Senu desperta na Casa da Vida")
	_check(world.player.position.distance_to(_at(Plan.MARKERS["vida_rest_spawn"])) < 20.0 and _free(world.player.position), "Ao lado da torre")
	_check(world.hud.call("_area_name") == "Sala das Colunas", "Na Sala das Colunas")
	_check(["luz", "estantes", "nicho", "registro", "salao"].all(func(id): return _door(id).opened) and not _door("camara").opened, "As portas voltam como foram gravadas")
	_check(int(world.store.data["version"]) == 1, "O save continua na versão 1")


func _go(id: String) -> void:
	world._tower_closed_until = 0
	_check(world.activate(_item(world.store.data["checkpoint"])), "Medita antes de ir a " + id)
	await create_timer(.2).timeout
	_check(world.tower_travel(id), "Parte para " + id)
	await create_timer(.3).timeout
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	root.push_input(press)
	var end := Time.get_ticks_msec() + 9000
	while world.house_busy and Time.get_ticks_msec() < end: await process_frame
	await _settle()
	_check(world.store.data["checkpoint"] == id and world.player.controls_enabled and world.player.position.distance_to(_item(id).position) < 70.0, "Chegou a " + id)


func _test_towers() -> void:
	_check("vida_rest" in SaveStore.CHECKPOINTS and world.checkpoints.has("vida_rest"), "Torre válida no save")
	_check(Tower.tower_name("vida_rest") == "Torre dos Escribas", "Torre com nome")
	_check(Travel.place_name("vida_rest") == "Casa da Vida, Sala das Colunas" and Travel.room_of("vida_rest") == "archive", "O menu diz onde ela fica")
	for id in ["hub", "well_rest"]:
		if id not in world.store.data["towers"]: world.store.data["towers"].append(id)
	world.store.data["flags"]["complete"] = true
	await _go("hub")
	_check(not LifeHouse.inside(world) and world.current_room == "hub", "Da Casa para o santuário")
	await _go("vida_rest")
	_check(LifeHouse.inside(world) and world.current_room == "archive" and _free(world.player.position), "Do santuário para a Casa")
	await _go("well_rest")
	_check(Catacombs.inside(world) and world.current_room == "a02" and world.hud.call("_area_name") == "Rotunda do Poço", "E as Catacumbas continuam com o seu nome e distrito")
	_check(world.get_node("VeilAmbient").location() == "vault", "E o seu som")
	_check(world.boat_dock == "sabu", "O barco continua no píer")


## Um registro escrito à mão, aberto como jornada.
func _write(name: String, change: Callable) -> String:
	var record := SaveStore.fresh_data()
	change.call(record)
	var path := session_dir + "/" + name
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	return path


func _test_shades() -> void:
	# Morreu no Salão com as portas abertas só na memória e fechou o jogo: a sombra não fica trancada.
	for case in [[[], Vector2(18, 5)], [Plan.door("registro")["needs"]["collected"], Vector2(33, 5)]]:
		var fell := _at(Vector2(43, 5))
		await _reopen(_write("sombra_%d.json" % case[0].size(), func(record):
			record["collected"].append_array(case[0])
			record["shade"] = {"x": snappedf(fell.x, .01), "y": snappedf(fell.y, .01), "room": "archive", "fragments": 3, "coins": 20}))
		var shade := DeathShade.node(world)
		_check(shade != null and shade.position.distance_to(_at(case[1])) < 1.0, "A sombra espera diante da porta fechada em %s" % case[1])
		_check(_shade_at(fell), "Só a figura muda de lugar: o registro continua igual")
		await _take_shade()


func _test_old_save() -> void:
	await _reopen(_write("antigo.json", func(record):
		for key in ["souls", "forge", "respecs", "shade", "mastery", "weapon_stage", "inscriptions", "towers"]: record.erase(key)
		record["checkpoint"] = "market_rest"))
	_check(world.store.data["checkpoint"] == "market_rest" and not LifeHouse.inside(world), "Um save de antes da Casa abre no mesmo lugar")
	_check(Plan.DOORS.all(func(entry): return not _door(entry["id"]).opened) and _item("vida_templo").active, "Com as portas fechadas e o templo aberto")
	_check("vida_rest" not in Travel.destinations(world), "A torre nova só vira destino depois de meditar nela")


# ---------------------------------------------------------------- consertos da entrega 1

## O que chama para a porta do templo: braseiros e vão acesos, sem tomar caminho nem pistas.
func _test_gate() -> void:
	var pieces := get_nodes_in_group("life_house_gate")
	var solids := pieces.filter(func(node): return node.has_method("blocks_ground_point"))
	_check(solids.size() == 4 and pieces.size() > 4, "Dois braseiros, dois estandartes e o vão aceso (%d)" % pieces.size())
	var lamps: Array = world.world_stage.get_node("NightLight").lamps
	var near := lamps.filter(func(lamp): return lamp["at"].distance_to(Layout.iso(Plan.TEMPLE["outside"])) < 190.0)
	_check(near.size() >= 3, "À noite a porta tem três luzes (%d)" % near.size())
	# Passo a passo, da porta até a inscrição da ordem, os dois pontos das estelas e o guarda.
	var start := Vector2(5, -31)
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var tile: Vector2 = queue.pop_back()
		for step: Vector2i in STEPS:
			var next := tile + Vector2(step) * .5
			if seen.has(next) or not Rect2(-1, -34, 13, 8).has_point(next):
				continue
			if not world.player.test_move(Transform2D(0, Layout.iso(tile)), Layout.iso(next) - Layout.iso(tile)):
				seen[next] = true
				queue.append(next)
	for goal in [Vector2(.6, -32.3), Vector2(2.4, -32.3), Vector2(5, -28), Vector2(4, -29), Vector2(8, -33), Vector2(9, -33), Vector2(10, -31)]:
		_check(seen.keys().any(func(tile): return Layout.iso(tile).distance_to(Layout.iso(goal)) <= REACH), "Da porta se chega a %s" % goal)


## Na travessia nada fere Senu; clareada a tela, volta tudo ao que era.
func _test_shelter() -> void:
	var hero: Node = world.player
	hero.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	hero.controls_enabled = true
	await _settle()
	hero.health = hero.max_health
	hero.invulnerability_timer = 0.0
	_check(world.activate(_item("vida_templo")), "Entra com um golpe a caminho")
	for moment in ["escurecendo", "clareando"]:
		await create_timer(.12 if moment == "escurecendo" else .33).timeout
		_check(world.house_busy, "Ainda na travessia, " + moment)
		hero.receive_hit(10, hero.position + Vector2(12, 0))
		_check(hero.health == hero.max_health, "Nada o fere, " + moment)
	while world.house_busy: await process_frame
	_check(hero.invulnerability_timer <= 0.0, "Clareada a tela, a proteção acaba")
	hero.receive_hit(10, hero.position + Vector2(12, 0))
	_check(hero.health < hero.max_health, "E um golpe volta a ferir")
	# A invulnerabilidade que ele já trazia continua a contar, sem ganhar nada.
	_place(Plan.MARKERS["exit"] + Vector2(.5, 0))
	await _settle()
	hero.health = hero.max_health
	hero.invulnerability_timer = 2.0
	_check(world.activate(_item("vida_saida")), "Sai com invulnerabilidade de antes")
	while world.house_busy: await process_frame
	_check(hero.invulnerability_timer > 1.0 and hero.invulnerability_timer < 1.7, "Sobra só o resto da que ele tinha (%.2f s)" % hero.invulnerability_timer)
	hero.invulnerability_timer = 0.0



## O objetivo acompanha cada passo; só o Arquivista ainda pode não estar no mundo.
func _test_quiet() -> void:
	_check(LifeHouse.awake(world), "As placas estão no mundo")
	_place(Plan.READINGS["nomes"][0] + Vector2(.8, .8))
	world.activate(_item("vida_ler_nomes"))
	_check(world.hud.dialog_body == Plan.READINGS["nomes"][3], "O bilhete na Ala dos Nomes se foi")
	world.hud.show_overlay("")
	paused = false
	var state := {"flags": {}, "collected": [], "defeated": []}
	var said := []
	for id in ["vida_placa_luz", "vida_placa_nomes", "vida_placa_estantes", "vida_registro"]:
		said.append(Plan.objective(state, true))
		state["collected"].append(id)
	said.append(Plan.objective(state, true))
	said.append(Plan.objective(state, false))
	state["defeated"].append("vida_arquivista")
	said.append(Plan.objective(state, true))
	_check(said[1] == "Encontre as placas do Registro nas alas das Estantes e dos Nomes." and said[2] == "Encontre a placa do Registro na Ala das Estantes.", "O objetivo conta as placas: %s" % [said])
	for index in range(said.size()):
		_check(said.find(said[index]) == index, "Cada passo tem o seu objetivo: " + said[index])
	# As falas não contradizem o desenho nem dizem mais do que devem.
	var texts := said.duplicate()
	for entry in Plan.DOORS:
		texts.append(entry["text"][1])
		if entry.has("quiet_text"): texts.append(entry["quiet_text"][1])
	for id in Plan.READINGS:
		if id != "nicho": texts.append(Plan.READINGS[id][3])
	for text: String in texts:
		for word in ["Iri", "construção", "em breve", "entrega", "por dentro"]:
			_check(not word in text, "Fala sem “%s”: %s" % [word, text])


## As oito combinações de placas nos três encaixes da porta do Registro.
func _test_sockets() -> void:
	var door := _door("registro")
	var list: Array = world.store.data["collected"]
	var ids := Plan.PLATES.map(func(plate): return plate[0])
	_check(ids == ["vida_placa_luz", "vida_placa_estantes", "vida_placa_nomes"], "Sol, rolo e nome, nesta ordem")
	var art: Image = LifeHouse.Paint.atlas().get_image()
	var shapes := []
	for cell: Rect2i in [LifeHouse.Paint.door_cell("registro"), LifeHouse.Paint.filled_cell()]:
		for socket in range(3):
			shapes.append(art.get_region(Rect2i(cell.position + Vector2i(16 + socket * 24, 12), Vector2i(16, 18))).get_data())
	for index in range(shapes.size()):
		_check(shapes.find(shapes[index]) == index, "Desenho próprio do encaixe %d %s" % [index % 3, "cheio" if index > 2 else "vazio"])
	for combo in range(8):
		var wanted := [false, false, false]
		for index in range(3):
			list.erase(ids[index])
			wanted[index] = bool(combo >> index & 1)
			if wanted[index]: list.append(ids[index])
		LifeHouse.sync_doors(world)
		_check(door.sockets == wanted, "Encaixes de %s" % [wanted])
		_check(door.opened == (combo == 7), "Só as três placas abrem o Registro (%d)" % combo)
		var text := Plan.sockets_text(world.store.data)
		for index in range(3):
			_check(combo == 0 or (Plan.PLATES[index][1] in text) == (not wanted[index]), "A fala nomeia o que falta: " + text)
	for id in ids: list.erase(id)
	LifeHouse.sync_doors(world)
	_check(door.sockets == [false, false, false] and not door.opened and "vazios" in Plan.sockets_text(world.store.data), "De volta aos três vazios")
	await _settle()


## Os quatro sinais de vida: só com Senu na Casa, sem corpo, e fora dos lugares dos enigmas.
func _test_life() -> void:
	var life: Node = world.world_stage.get_node("LifeHouseLife")
	var ibis: Node2D = life.ibis
	_check(life.find_children("*", "CollisionObject2D", true, false).is_empty() and ibis.find_children("*", "CollisionObject2D", true, false).is_empty(), "Nenhum sinal tem corpo")
	_check(["enemies", "interactables", "world_obstacles"].all(func(group): return not ibis.is_in_group(group)), "O íbis não é inimigo, prêmio nem obstáculo")
	for sheet in life.SHEETS:
		_check(RESERVED.all(func(spot): return spot.distance_to(sheet) > 1.0), "Folha longe dos enigmas: %s" % sheet)
	for window in Plan.WINDOWS:
		_check(window.y not in [-6, -8, -13, -17] and window.x not in [2, 6], "Claridade fora das linhas do feixe: %s" % window)
	_place(Vector2(5, 3))
	await _settle(4)
	_check(life.visible and ibis.visible and ibis.spots.size() > 100, "Acordados na Casa (%d pontos livres)" % ibis.spots.size())
	var ground := Plan.tiles()
	_check(ibis.spots.all(func(spot): return ground.get(Vector2i(Layout.unproject(spot).round())) == "vida_colunas"), "O íbis só pisa na Sala das Colunas")
	ibis.state = "idle"
	ibis.position = _at(ibis.HOME)
	_place(ibis.HOME + Vector2(-.6, .4))
	var before := ibis.position.distance_to(world.player.position)
	await create_timer(1.6).timeout
	var after := ibis.position.distance_to(world.player.position)
	_check(after > before + 25.0, "O íbis se afasta de Senu (%.0f para %.0f px)" % [before, after])
	_check(ground.get(Vector2i(Layout.unproject(ibis.position).round())) == "vida_colunas", "Sem sair da sala")
	# A folha se mexe com o passo e fica perto do lugar.
	var sheet: Dictionary = life.sheets[0]
	world.player.position = sheet["at"] + Vector2(6, 0)
	world.player.velocity = Vector2(80, 0)
	life._update_sheets(.016)
	_check(sheet["lift"] > 0.0, "A folha se levanta quando Senu passa")
	world.player.velocity = Vector2.ZERO
	for index in range(90): life._update_sheets(.016)
	_check(sheet["lift"] == 0.0 and sheet["at"].distance_to(sheet["home"]) <= life.SHEET_ROAM + .1, "E pousa perto de onde estava")
	# O cálamo: soa de longe, cala de perto.
	_place(Vector2(9, 14))
	await _settle()
	life._hush = 1.0
	life._wait = 0.0
	life._update_reed(.016)
	_check(life.reed.playing and life.reed.volume_db < -10.0, "Ao longe, um cálamo risca baixo")
	_place(life.DESK + Vector2(1, 0))
	for index in range(30): life._update_reed(.016)
	_check(not life.reed.playing, "E se cala quando Senu chega")
	life._wait = 0.0
	life._update_reed(.016)
	_check(not life.reed.playing, "De perto, não recomeça")
	world.player.reset_at(Layout.iso(Plan.TEMPLE["outside"]))
	await process_frame
	await process_frame
	_check(not life.visible and not ibis.visible and not life.reed.playing, "Fora da Casa, tudo dorme")
	_place(Vector2(5, 3))
	await _settle()
