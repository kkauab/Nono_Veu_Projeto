extends SceneTree
## Fase 6, entrega 1: as Catacumbas do Eco no mundo real (docs/CATACUMBAS.md). Escada do limiar,
## nove salas ligadas, duas torres, atalho, laje velada, inimigos, Nous, som, sombra da morte e save.
## Precisa do mundo: -- --qa (arquivos em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const CryptEnemy = preload("res://scripts/actors/crypt_enemy.gd")
const Gallery = preload("res://scripts/world/names_gallery.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Tower = preload("res://scripts/progression/tower_services.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Journal = preload("res://scripts/ui/quest_journal_book.gd")
const Puzzles = preload("res://scripts/world/catacombs_puzzles.gd")

const REACH := 43.0
var checks := 0
var failures: Array[String] = []
var world: Node2D
var session_dir := ""

func _init() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _finish(status: String) -> void:
	for failure in failures: print("FAIL ", failure)
	print("CATACOMBS_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)

func _run() -> void:
	create_timer(200.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE catacombs test needs the real world; append -- --qa")
		quit(1)
		return
	session_dir = "user://qa/catacombs_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	_test_plan()
	world = await _open("")
	world.store.path = session_dir + "/world.json"
	_calm()
	await _test_travel()
	_test_places()
	_test_support()
	await _test_paths()
	await _test_shortcut()
	await _test_nous()
	await _test_towers()
	await _test_enemies()
	await _test_death()
	await _test_veil()
	await _test_save()
	await _test_shades()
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

## Os inimigos param: cada parte do teste acorda só quem precisa.
func _calm(active := false) -> void:
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(active)

func _item(id: String) -> Node:
	for item in get_nodes_in_group("interactables"):
		if item.item_id == id and not item.is_queued_for_deletion(): return item
	return null

func _enemy(id: String) -> Node:
	for enemy in get_nodes_in_group("enemies"):
		if enemy.enemy_id == id and not enemy.is_queued_for_deletion() and not enemy.dead: return enemy
	return null

func _place(tile: Vector2) -> void:
	world.player.reset_at(Layout.iso(Plan.at(tile)))
	world.player.controls_enabled = true

func _settle(frames := 4) -> void:
	for index in range(frames): await physics_frame

# ---------------------------------------------------------------- partes

func _test_plan() -> void:
	_check(Plan.ROOMS.size() == 9, "Nove salas")
	var known := {}
	for tile in Plan.tiles():
		known[Plan.tiles()[tile]["room"]] = true
		if not Plan.has_point(Vector2(tile)): _check(false, "O tile %s sai da área das Catacumbas" % tile)
	_check(known.size() == 9, "Toda sala tem chão")
	_check(Plan.ENEMIES.size() == 11 and Plan.NOUS.size() == 4, "Onze inimigos e quatro Nous no caminho")
	for tile in Plan.tiles():
		if tile.x < Layout.INTERIOR_X: _check(false, "O tile %s cairia na escala do Porto" % tile)
	_check(Layout.room_at(Layout.iso(Vector2(Plan.ORIGIN))) == "p1", "O Porto não conhece este chão: quem responde é o módulo")
	var ids := {}
	for room in Layout.ROOMS: ids[room["id"]] = true
	for room in Plan.ROOMS: _check(not ids.has(room["id"]), "ID de sala novo: " + room["id"])

func _test_travel() -> void:
	var down := _item("cata_descida")
	var up := _item("cata_subida")
	_check(down != null and up != null, "A escada existe nos dois lados")
	_check(Layout.room_at(down.position) == "a02", "A escada fica no limiar de Kauã")
	# Pivô na quina da frente do buraco; o buraco continua no mesmo lugar da tela.
	_check(down.position - Catacombs.DESCENT_FRONT == Layout.iso(Plan.THRESHOLD["descend"]), "O buraco da escada não saiu do lugar")
	_check(Array(down.footprint()).all(func(corner): return corner.y <= 0.0), "A base da escada fica toda atrás do pivô")
	_check(not down.blocks_ground_point(down.position + Vector2(0, 3)), "Nenhuma parede invisível na frente da escada")
	var front: Vector2 = down.position + Vector2(0, 13)
	_check(not world.player.test_move(Transform2D(0, front), Vector2(.1, .1)), "Dá para parar na frente da escada")
	world.store.data["flags"]["complete"] = true
	world.player.reset_at(front)
	await _settle(3)
	_check(world.nearest == down, "Na frente da escada aparece o aviso de descer")
	world.player.reset_at(Layout.iso(Plan.THRESHOLD["outside"]))
	world.player.controls_enabled = true
	await _settle()
	_check(not world.player.test_move(world.player.global_transform, Vector2(.1, .1)), "O ponto de saída está livre")
	_check(world.player.position.distance_to(down.position) > REACH, "Quem acaba de subir não está em cima do aviso de descer")
	world.player.position = front
	_check(world.activate(down), "E desce às Catacumbas")
	await create_timer(.9).timeout
	await _settle()
	_check(Catacombs.inside(world) and world.player.controls_enabled, "Senu chega à Rotunda com o controle de volta")
	_check(world.current_room == "a02", "O distrito continua sendo o limiar")
	_check(world.hud.call("_area_name") == "Rotunda do Poço", "O HUD diz a sala: " + str(world.hud.call("_area_name")))
	_check(Layout.room_at(world.map_position()) == "a02", "No mapa do caderno, Senu fica na escada")
	_check(world.objective().contains("Capela do Lamento"), "O objetivo fala das Catacumbas")
	var ambient := world.get_node("VeilAmbient")
	_check(ambient.location() == "vault", "Som de cripta na Rotunda: " + ambient.location())
	_place(Vector2(20, 22))
	await _settle()
	_check(ambient.location() == "flooded" and world.hud.call("_area_name") == "Nível Alagado", "Água no Nível Alagado")
	_place(Plan.MARKERS["arrival"])
	await _settle()
	# Um perseguidor não espera ao pé da escada: quando Senu sobe, volta ao posto, ferido como estava.
	var hunter := _enemy("conviva_01")
	var post: Vector2 = hunter.global_position
	hunter.position = up.position + Vector2(20, 40)
	hunter.state = hunter.State.CHASE
	hunter.health -= 5
	var wounded: int = hunter.health
	world.player.position = up.position + Vector2(-4, 18)
	_check(world.activate(up), "E sobe de volta")
	await create_timer(.9).timeout
	await _settle()
	_check(not Catacombs.inside(world) and Layout.room_at(world.player.position) == "a02", "Senu volta ao limiar")
	_check(hunter.global_position.distance_to(post) < 1.0 and hunter.state == hunter.State.WAIT and hunter.health == wounded, "O perseguidor volta ao posto sem se curar")
	hunter.reset_enemy()
	_check(world.hud.call("_area_name").contains("limiar"), "O HUD volta ao nome do limiar")

func _test_places() -> void:
	for id in Catacombs.MARKS:
		var item := _item("cata_" + id)
		_check(item != null, "Ponto de leitura " + id)
		world.player.position = item.position + Vector2(6, 10)
		_check(world.activate(item) and world.hud.dialog_body == Plan.TEXTS[id][1], "Texto de " + id)
		world.hud.show_overlay("")
	paused = false

## Nada flutua: a base de cada peça está inteira no piso e encosta na própria sombra.
func _test_support() -> void:
	var ground := Plan.tiles()
	var pieces: Array = world.actors.get_children().filter(func(node): return node is Catacombs.CryptProp and not node.has_meta("life_house"))
	_check(pieces.size() > 50, "Peças no lugar (%d)" % pieces.size())
	for piece in pieces:
		var image: Image = piece.art["image"]
		var used := image.get_used_rect()
		var pivot := Vector2(piece.art["pivot"])
		var outside := 0
		for x in range(used.position.x, used.end.x):
			for y in range(used.end.y - 1, used.position.y - 1, -1):
				if image.get_pixel(x, y).a < .5: continue
				var foot := Vector2(x, y) - pivot
				# Só as colunas que seguem a base; as do corpo, mais altas, não tocam o chão.
				if foot.y >= -absf(foot.x) * .5 - 6:
					if piece.mirror: foot.x = -foot.x
					var tile := Vector2i(Layout.unproject(piece.position + piece._shift + foot).round())
					if not Plan.walkable(ground.get(tile, {"kind": "pit"})): outside += 1
				break
		var where := (Layout.unproject(piece.position) - Vector2(Plan.ORIGIN)).snapped(Vector2(.1, .1))
		# Uma lamparina encosta na parede: até três colunas podem cair na emenda.
		_check(outside <= 3, "%s em %s inteira no piso (%d colunas fora)" % [piece.art["name"], where, outside])
		if piece._foot.size() == 4:
			var low := -INF
			for corner in piece._foot: low = maxf(low, corner.y)
			var gap: float = low + 2.0 - (piece._shift.y + used.end.y - pivot.y)
			_check(absf(gap) < 3.0, "%s em %s encosta na sombra (%.1f px)" % [piece.art["name"], where, gap])
		_check(piece.wet == Plan.is_shallow(Layout.unproject(piece.position)), "A água cobre só a base de quem está nela: " + piece.art["name"])
	# Inimigos: a sola cai na sombra em todas as direções, parados e andando (vale para o Porto também).
	var view := CryptEnemy.View3D2D
	for kind in view.KINDS:
		var sheet = view.sheet(kind)
		for clip in ["idle", "walk"]:
			for side in range(8):
				var soles: Array = []
				for row: Array in sheet.clips[clip]["direcoes"][str(side)]: soles.append(float(row[5]) + float(row[3]))
				soles.sort()
				var above: float = view.SOLE_LIFT - soles[soles.size() / 2]
				_check(above <= 2.0, "%s/%s/%d com os pés no chão (%.0f px acima)" % [kind, clip, side, above])

## Do ponto de chegada, pelo chão real: cada parada fica ao alcance e o corpo passa no caminho.
func _test_paths() -> void:
	# Os enigmas resolvidos (catacombs_puzzles_test prova que se resolvem): só a pedra conta aqui.
	var solved := [Plan.ID_SHADOW_GRATE, Plan.ID_VOICES]
	world.store.data["collected"].append_array(solved)
	Puzzles.sync(world)
	await _settle()
	var stops := {}
	for id in ["well_rest", "lament_rest", "lever", "grate", "well", "banquet", "shadow", "voices", "lament", "tombs", "scripture", "veil"] + Plan.NOUS:
		stops[id] = Plan.MARKERS[id]
	for spawn in Plan.ENEMIES: stops[spawn["id"]] = spawn["tile"]
	CryptEnemy._ensure_grid(world.actors)
	var grid: AStar2D = CryptEnemy._grid
	var start: int = CryptEnemy._grid_point(Layout.iso(Plan.marker("arrival")))
	_check(start >= 0, "A chegada está no chão")
	# A grade do atalho está fechada: os passos que a cruzam saem da conta.
	for x in [3, 4, 5]:
		var above := Vector2i(x, 17) + Plan.ORIGIN
		var below := Vector2i(x, 18) + Plan.ORIGIN
		if CryptEnemy._grid_ids.has(above) and CryptEnemy._grid_ids.has(below):
			grid.disconnect_points(CryptEnemy._grid_ids[above], CryptEnemy._grid_ids[below])
	var blocked := 0
	# Só a pedra conta: os corpos dos inimigos saem da frente.
	for enemy in get_nodes_in_group("crypt_enemies"): enemy.collision_layer = 0
	await _settle(2)
	for id in stops:
		var goal := Layout.iso(Plan.at(stops[id]))
		var best := INF
		var path := PackedVector2Array()
		for tile: Vector2i in CryptEnemy._grid_ids:
			var point := Layout.iso(Vector2(tile))
			var distance := point.distance_to(goal)
			if distance > REACH or distance >= best: continue
			var route := grid.get_point_path(start, CryptEnemy._grid_ids[tile])
			if route.is_empty(): continue
			best = distance
			path = route
		_check(best <= REACH, "Senu alcança %s a pé (%.0f px)" % [id, best])
		for index in range(path.size() - 1):
			if world.player.test_move(Transform2D(0, path[index]), path[index + 1] - path[index]): blocked += 1
	for enemy in get_nodes_in_group("crypt_enemies"): enemy.collision_layer = 4
	_check(blocked == 0, "O corpo de Senu passa em todo o caminho (%d trechos presos)" % blocked)
	var secret: int = CryptEnemy._grid_point(Layout.iso(Plan.marker(Plan.SECRET_NOUS)))
	_check(secret >= 0, "O Nicho Velado está na planta")
	var wall := Layout.iso(Plan.at(Vector2(-13, -1)))
	_check(world.player.test_move(Transform2D(0, wall), Vector2(40, -20)), "Antes do Ren a laje é parede")
	for x in [3, 4, 5]:
		var above := Vector2i(x, 17) + Plan.ORIGIN
		var below := Vector2i(x, 18) + Plan.ORIGIN
		if CryptEnemy._grid_ids.has(above) and CryptEnemy._grid_ids.has(below):
			grid.connect_points(CryptEnemy._grid_ids[above], CryptEnemy._grid_ids[below])
	for id in solved: world.store.data["collected"].erase(id)
	Puzzles.sync(world)
	_test_walls()

## Nenhuma parede alta cobre chão: é o que mantém Senu sempre à vista.
func _test_walls() -> void:
	var ground: Node = get_first_node_in_group("catacombs_ground")
	var covered := 0
	var tall := 0
	for chunk in ground.get_children():
		if not "walls" in chunk: continue
		for wall in chunk.walls:
			if wall["full"]: tall += 1
			var heights: PackedFloat32Array = wall["heights"]
			for column in range(heights.size()):
				if heights[column] <= ground.COURSE: continue
				var foot: Vector2 = chunk.position + (wall["a"] as Vector2).lerp(wall["b"], (column + .5) / heights.size())
				for rise in range(4, int(heights[column]), 4):
					if ground._filled.has(Vector2i(Layout.unproject(foot - Vector2(0, rise)).round())): covered += 1
	_check(tall > 90, "As paredes do fundo sobem inteiras (%d)" % tall)
	_check(covered == 0, "Nenhuma parede alta cobre chão (%d pontos)" % covered)

func _test_shortcut() -> void:
	var gate: Node = world.get_meta("catacombs_gate")
	var lever := _item(Plan.ID_SHORTCUT)
	var grate := _item("cata_grade")
	_check(not gate.opened and lever.active and grate.active, "O atalho começa fechado")
	var north := Layout.iso(Plan.at(Vector2(4, 16.6)))
	var through := Layout.iso(Plan.at(Vector2(4, 18.6))) - north
	_check(world.player.test_move(Transform2D(0, north), through), "A grade fechada barra Senu")
	_place(Vector2(4, 16.4))
	_check(world.player.position.distance_to(lever.position) > 44.0, "A alavanca não se alcança pelo lado da Rotunda")
	_check(world.activate(grate) and world.hud.dialog_body.contains("outro lado"), "A grade explica de que lado abre")
	world.hud.show_overlay("")
	paused = false
	_place(Vector2(4, 17.9))
	_check(world.activate(grate) and world.hud.dialog_body.contains("Deste lado") and not world.hud.dialog_body.contains("tranca está do outro"), "Do lado da Capela o texto mostra a tranca")
	world.hud.show_overlay("")
	paused = false
	_place(Vector2(6.2, 19.7))
	_check(world.activate(lever), "A alavanca funciona do lado da Capela")
	await _settle()
	_check(gate.opened and not lever.active and not grate.active, "O atalho abre e a alavanca descansa")
	_check(not world.player.test_move(Transform2D(0, north), through), "Aberta, a grade deixa passar")
	_check(Plan.ID_SHORTCUT in world.store.data["collected"], "O atalho fica lembrado")
	_check(world.objective().contains("Tumba"), "O objetivo segue para a Tumba")
	# No caderno a descida é outra missão: a do Porto não recebe o objetivo daqui.
	_check(not world.port_objective().contains("Tumba"), "A travessia do Porto guarda o objetivo dela")
	var data: Dictionary = world.store.data.duplicate(true)
	data["flags"]["complete"] = false
	_check(not Journal.entries_for(data).any(func(entry): return entry["id"] == "main_catacombs"), "Antes do limiar o caderno não fala das Catacumbas")
	data["flags"]["complete"] = true
	var quest: Array = Journal.entries_for(data).filter(func(entry): return entry["id"] == "main_catacombs")
	# Etapas: a sombra, o atalho, o lacre, a Tumba (entrega 2).
	_check(quest.size() == 1 and quest[0]["steps"][1][1] and not quest[0]["steps"][3][1], "Depois dele, a missão nova marca o atalho")

func _test_nous() -> void:
	var before := int(world.store.data["fragments"])
	for id in Plan.NOUS:
		var item := _item(id)
		_check(item != null and item.active, "Nous no lugar: " + id)
		world.player.position = item.position + Vector2(4, 6)
		_check(world.activate(item), "Senu recolhe " + id)
	_check(int(world.store.data["fragments"]) == before + 4, "Quatro Nous no caminho")
	_check(_item(Plan.SECRET_NOUS) == null, "O secreto não aparece antes do Ren")

func _test_towers() -> void:
	for id in Catacombs.RESTS:
		_check(id in SaveStore.CHECKPOINTS and world.checkpoints.has(id), "Torre válida no save: " + id)
		_check(Tower.tower_name(id) != "Torre", "Torre com nome: " + Tower.tower_name(id))
		var at := Layout.iso(world.checkpoints[id])
		_check(Plan.has_point(world.checkpoints[id]) and not world.player.test_move(Transform2D(0, at), Vector2(.1, .1)), "Senu renasce em chão livre: " + id)
		_check(at.distance_to(_item(id).position) <= 60.0, "Renasce ao lado da torre " + id)

func _test_enemies() -> void:
	var here := get_nodes_in_group("crypt_enemies")
	_check(here.size() == 11, "Onze inimigos no lugar (%d)" % here.size())
	_check(here.all(func(enemy): return enemy.target == world.player), "Todos conhecem Senu")
	# Atrás da parede ninguém acorda; à vista, persegue e fere.
	var guard := _enemy("conviva_01")
	guard.set_physics_process(true)
	_place(Vector2(22.6, 15.0))
	world.player.position = guard.position + Vector2(0, 118)
	await create_timer(.7).timeout
	_check(guard.state == guard.State.WAIT, "Parede no meio: o guarda não acorda")
	_place(Vector2(24.6, 9.4))
	var health: int = world.player.health
	await create_timer(3.2).timeout
	_check(guard.state != guard.State.WAIT, "À vista, o guarda acorda")
	_check(world.player.health < health, "E alcança Senu (%d de vida)" % world.player.health)
	guard.set_physics_process(false)
	guard.reset_enemy()
	# A fossa barra o passo, não o olhar: do outro lado da água ele acorda e dá a volta.
	var drowned := _enemy("afogado_01")
	_place(Vector2(21.2, 18.6))
	drowned.set_physics_process(true)
	await create_timer(.8).timeout
	_check(drowned.state != drowned.State.WAIT, "O afogado vê Senu por cima da fossa")
	_check(not drowned._sees_target(true), "Mas não anda em linha reta pela água funda")
	await create_timer(4.0).timeout
	_check(drowned.position.distance_to(world.player.position) < 75.0, "E dá a volta até ele (%.0f px)" % drowned.position.distance_to(world.player.position))
	drowned.set_physics_process(false)
	drowned.reset_enemy()
	world.player.heal_full()
	# No labirinto o caminho tem curvas: a grade própria leva até Senu.
	var runner := _enemy("guarda_nichos_02")
	_place(Vector2(-15.5, 12.5))
	runner.state = runner.State.CHASE
	runner.set_physics_process(true)
	var gap: float = runner.position.distance_to(world.player.position)
	await create_timer(1.6).timeout
	_check(runner.position.distance_to(world.player.position) < gap * .6, "O corredor atravessa a Galeria até Senu")
	runner.set_physics_process(false)
	runner.reset_enemy()
	# Vencido, paga uma vez; a torre o traz de volta.
	world.player.heal_full()
	var victim := _enemy("voz_que_seria")
	victim.receive_hit(9999, victim.position + Vector2(10, 0), false)
	_check("voz_que_seria" in world.store.data["defeated"], "Vencido fica registrado")
	await create_timer(.7).timeout
	_check(_enemy("voz_que_seria") == null, "E some do mapa")
	_place(Plan.MARKERS["well_rest_spawn"])
	_check(world.activate(_item("well_rest")), "Senu medita na Torre do Poço")
	await _settle()
	world.hud.show_overlay("")
	paused = false
	world.tower_overlay_closed()
	await _settle()
	_calm()
	_check(world.store.data["checkpoint"] == "well_rest", "A Torre do Poço vira o ponto de volta")
	_check(_enemy("voz_que_seria") != null and "voz_que_seria" not in world.store.data["defeated"], "A torre renova os mortos daqui")
	_check(get_nodes_in_group("crypt_enemies").filter(func(enemy): return not enemy.is_queued_for_deletion()).size() == 11, "Sem inimigo em dobro")
	await _test_keeper()
	await _test_low_sight()
	await _test_echo()
	await _test_echo_over()
	_test_roles()

## O guardião do Banquete serve pelo lado aberto do triclínio: chega a quem entra sem contornar leitos.
func _test_keeper() -> void:
	var keeper := _enemy("conviva_03")
	_place(Vector2(19.4, 6.6))
	world.player.invulnerability_timer = 0.0
	keeper.state = keeper.State.CHASE
	keeper.set_physics_process(true)
	var frames := 0
	while frames < 600 and keeper.state == keeper.State.CHASE:
		world.player.position = Layout.iso(Plan.at(Vector2(19.4, 6.6)))
		await physics_frame
		frames += 1
	print("KEEPER conviva_03 chegou em %.2f s" % (frames / 60.0))
	_check(frames < 300, "O guardião do Banquete chega em menos de 5 s (%.1f s)" % (frames / 60.0))
	keeper.set_physics_process(false)
	keeper.reset_enemy()
	world.player.heal_full()

## O eco vem antes: aparece na preparação, onde o golpe vai cair, e some quando ele sai. Os tempos
## e o dano continuam os de enemy.gd.
func _test_echo() -> void:
	for id in ["conviva_01", "voz_que_seria", "voz_que_foi"]:
		var enemy := _enemy(id)
		_place(Plan.marker("well_rest_spawn"))
		await _settle(2)
		world.player.heal_full()
		world.player.invulnerability_timer = 0.0
		var spot: Vector2 = enemy.global_position + Vector2(18, 10)
		world.player.position = spot
		enemy.state = enemy.State.CHASE
		enemy.set_physics_process(true)
		var windup := 0
		var echo_frames := 0
		var echo_after_strike := 0
		var ahead := true
		var hurt_at := -1
		var strike_at := -1
		var health: int = world.player.health
		var previous: int = enemy.state
		for frame in range(240):
			world.player.position = spot
			world.player.velocity = Vector2.ZERO
			await physics_frame
			if enemy.state == enemy.State.WINDUP and strike_at < 0:
				windup += 1
				if enemy.echo_strength() > 0.0:
					echo_frames += 1
					var reach: Vector2 = enemy._metric(enemy.echo_point() - enemy.global_position)
					# O eco fica na direção do golpe e dentro do alcance dele.
					if reach.length() > enemy._normal_reach + 1.0 or reach.normalized().dot(enemy._attack_direction) < .99: ahead = false
			if enemy.state == enemy.State.STRIKE and previous == enemy.State.WINDUP and strike_at < 0:
				strike_at = frame
				if enemy.echo_strength() > 0.0: echo_after_strike += 1
			if world.player.health < health and hurt_at < 0: hurt_at = frame
			previous = enemy.state
			if strike_at >= 0 and frame > strike_at + 2: break
		enemy.set_physics_process(false)
		var expected := roundi(float(enemy._tempo["windup"]) * 60.0)
		_check(absi(windup - expected) <= 1, "%s: a preparação dura o mesmo com o eco (%d quadros, esperado %d)" % [id, windup, expected])
		_check(echo_frames >= windup - 2 and ahead, "%s: o eco aparece na preparação, à frente, no alcance (%d de %d quadros)" % [id, echo_frames, windup])
		_check(strike_at >= 0 and echo_after_strike == 0 and enemy.echo_point() == Vector2.INF, "%s: o eco some quando o golpe sai" % id)
		_check(hurt_at >= 0 and absi(hurt_at - strike_at) <= 1, "%s: o dano cai no tick do golpe, não no do eco (golpe %d, dano %d)" % [id, strike_at, hurt_at])
		enemy.reset_enemy()
	world.player.heal_full()

## Vaso, jarro, entulho e oferenda barram o passo, não o olhar; pilar cega como parede.
func _test_low_sight() -> void:
	var drowned := _enemy("afogado_02")
	_place(Vector2(20.5, 23.2))
	await _settle(2)
	_check(not drowned._sees_target(true), "O vaso do Alagado continua barrando o passo em linha reta")
	_check(drowned._sees_target(), "Mas o afogado enxerga Senu por cima do vaso")
	drowned.set_physics_process(true)
	await create_timer(.8).timeout
	_check(drowned.state != drowned.State.WAIT, "Atrás do vaso baixo, Senu é visto e o afogado acorda")
	drowned.set_physics_process(false)
	drowned.reset_enemy()
	# O pilar djed de (24,6; 21,6) entre os dois.
	drowned.global_position = Layout.iso(Plan.at(Vector2(24.6, 20.4)))
	_place(Vector2(24.6, 22.8))
	await _settle(2)
	_check(not drowned._sees_target(), "O pilar continua cegando")
	drowned.reset_enemy()
	world.player.heal_full()

## Em cima de Senu, no máximo um contorno: o do golpe mais perto de sair. Longe dele, nenhum.
func _test_echo_over() -> void:
	var hero: Node2D = world.player
	_place(Plan.marker("well_rest_spawn"))
	var pair := [_enemy("conviva_01"), _enemy("voz_que_foi")]
	for index in range(2):
		var enemy: Node2D = pair[index]
		enemy.global_position = hero.global_position + Vector2(-24 + index * 48, 0)
		enemy.state = enemy.State.WINDUP
		enemy._windup_length = .8
		enemy.state_timer = .3 - index * .1
		enemy._echo_at = hero.global_position + Vector2(4 - index * 8, 2)
	await _settle(2)
	var over := hero.get_children().filter(func(child): return child is CryptEnemy.OverSenu)
	_check(over.size() == 1, "Um só desenho de eco em cima de Senu (%d)" % over.size())
	_check(pair.all(func(enemy): return enemy.echo_covers(hero)) and over[0].lead == pair[1], "De dois ecos em cima dele, o contorno é o do golpe mais perto de sair")
	pair[1]._echo_at = hero.global_position + Vector2(60, 0)
	await _settle(2)
	_check(over[0].lead == pair[0], "O eco que cai longe não conta")
	pair[0]._echo_at = hero.global_position + Vector2(-60, 0)
	await _settle(2)
	_check(over[0].lead == null, "Longe de Senu, nada em cima dele")
	for enemy: Node2D in pair:
		enemy._echo_at = Vector2.INF
		enemy.reset_enemy()

## Cada papel com a sua cor; os do Porto continuam sem.
func _test_roles() -> void:
	var tones := {}
	for spawn in Plan.ENEMIES:
		var enemy := _enemy(spawn["id"])
		var role: String = enemy._role()
		_check(role != "" and enemy.modulate == CryptEnemy.ROLES[role], "%s tem a cor do papel %s" % [spawn["id"], role])
		tones[role] = enemy.modulate
	_check(tones.size() == 5 and not tones.values().has(Color.WHITE), "Cinco papéis, cinco cores, nenhuma igual à do Porto")
	for enemy in get_nodes_in_group("enemies"):
		if not enemy.is_in_group("crypt_enemies") and not enemy.is_in_group("erased_enemies"):
			_check(enemy.modulate == Color.WHITE, "Os inimigos do Porto não mudam de cor: " + enemy.enemy_id)
			break

func _test_death() -> void:
	world.store.data["fragments"] = 3
	world.store.data["coins"] = 20
	_place(Vector2(20.4, 22.4))
	await _settle()
	var fell: Vector2 = world.player.position
	# Sem o fôlego de invulnerabilidade que sobra da torre.
	world.player.invulnerability_timer = 0.0
	world.player.receive_hit(9999, fell + Vector2(12, 0))
	_check(world.player.dead, "O golpe derruba Senu")
	await create_timer(2.0).timeout
	await _settle()
	_check(not world.player.dead and Catacombs.inside(world), "A morte devolve Senu à torre das Catacumbas")
	_check(world.player.position.distance_to(Layout.iso(world.checkpoints["well_rest"])) < 20.0, "Na Torre do Poço")
	var shade: Variant = world.store.data["shade"]
	_check(shade is Dictionary and Vector2(shade["x"], shade["y"]).distance_to(fell) < 30.0, "A sombra fica onde ele caiu")
	_check(int(world.store.data["fragments"]) == 0, "Com os Nous")
	world.player.position = Vector2(shade["x"], shade["y"])
	await _settle(6)
	_check(int(world.store.data["fragments"]) == 3 and int(world.store.data["coins"]) >= 20, "Tocar a sombra devolve tudo")
	# Renascer numa torre daqui não mexe em ninguém; renascer no Porto manda os caçadores de volta.
	await _die_near("afogado_02", false)
	world.store.data["checkpoint"] = "hub"
	await _die_near("afogado_02", true)
	world.store.data["checkpoint"] = "well_rest"
	_place(Plan.MARKERS["well_rest_spawn"])
	await _settle()

## Um inimigo acordado, longe do posto e ferido, derruba Senu; `home` diz onde Senu renasce.
func _die_near(id: String, home: bool) -> void:
	var hunter := _enemy(id)
	var post: Vector2 = hunter._spawn_position
	_place(Vector2(20.6, 22.6))
	hunter.position = world.player.position + Vector2(22, 8)
	hunter.state = hunter.State.CHASE
	hunter.health -= 7
	var wounded: int = hunter.health
	var where: Vector2 = hunter.global_position
	world.player.invulnerability_timer = 0.0
	world.player.receive_hit(9999, hunter.position)
	await create_timer(2.0).timeout
	await _settle()
	_check(not world.player.dead and Catacombs.inside(world) != home, "Senu renasce %s" % ("no Porto" if home else "na torre de dentro"))
	if home:
		_check(hunter.global_position.distance_to(post) < 1.0 and hunter.state == hunter.State.WAIT and hunter.health == wounded, "Renascido no Porto: o caçador volta ao posto, ferido como estava")
	else:
		_check(hunter.global_position.distance_to(where) < 1.0, "Renascido numa torre daqui: o caçador fica onde estava")
	hunter.reset_enemy()
	world.player.heal_full()
	# A sombra desta morte não interessa aqui: recolhida na hora.
	var shade: Variant = world.store.data["shade"]
	if shade is Dictionary:
		world.player.position = Vector2(shade["x"], shade["y"])
		await _settle(6)

func _test_veil() -> void:
	var slab := _item(Plan.ID_VEIL)
	_check(slab != null and slab.active, "A laje sem nome está na parede")
	world.player.position = slab.position + Vector2(-4, 14)
	_check(world.activate(slab) and not world.hud.dialog_body.contains("(G)"), "Sem o Ren, o texto não entrega a tecla")
	world.hud.show_overlay("")
	paused = false
	world.player.controls_enabled = true
	_check(not Gallery.speak(world) and slab.active, "Sem o Ren a laje não ouve")
	Souls.grant(world.store.data, "ren")
	_check(world.activate(slab) and world.hud.dialog_body.contains("(G)"), "Com o Ren, o texto ensina a tecla")
	world.hud.show_overlay("")
	paused = false
	world.player.controls_enabled = true
	_check(Gallery.speak(world), "O nome abre a laje")
	await _settle()
	_check(Plan.ID_VEIL in world.store.data["collected"] and _item(Plan.ID_VEIL) == null, "A abertura fica lembrada")
	var wall := Layout.iso(Plan.at(Vector2(-13, -1)))
	_check(not world.player.test_move(Transform2D(0, wall), Layout.iso(Plan.at(Vector2(-13, -7))) - wall), "O corredor velado está livre")
	var nous := _item(Plan.SECRET_NOUS)
	var before := int(world.store.data["fragments"])
	world.player.position = nous.position + Vector2(4, 6)
	_check(world.activate(nous) and int(world.store.data["fragments"]) == before + 1, "O Nous secreto")
	var erased := _enemy("apagado_velado")
	erased.set_physics_process(false)
	_check(erased != null and erased.target == world.player and erased.shielded, "Um Apagado guarda o nicho, com escudo")
	_check(erased.is_in_group("crypt_enemies") and erased.is_in_group("erased_enemies") and erased is CryptEnemy, "O Apagado do nicho é das Catacumbas e continua Apagado")
	_check(erased.max_health == 110 and erased.modulate == Color(.62, .56, .78), "Com a vida e a sombra violeta dos Apagados da Galeria")
	var full: int = erased.health
	erased.receive_hit(30, erased.position + Vector2(10, 0), false)
	_check(erased.health == full, "Com escudo, o golpe não fere")
	# Só acorda se enxergar: no chão mais perto dele que fica atrás de rocha, não acorda.
	var hidden := Vector2.INF
	var space: PhysicsDirectSpaceState2D = erased.get_world_2d().direct_space_state
	for tile: Vector2i in Plan.tiles():
		var at := Layout.iso(Vector2(tile))
		var near: float = erased._metric(at - erased.global_position).length()
		if near > CryptEnemy.SIGHT * .9 or not Plan.walkable(Plan.tiles()[tile]) or world.player.test_move(Transform2D(0, at), Vector2(.1, .1)): continue
		if not space.intersect_ray(PhysicsRayQueryParameters2D.create(erased.global_position, at, 1)).is_empty():
			if hidden == Vector2.INF or near < erased._metric(hidden - erased.global_position).length(): hidden = at
	_check(hidden != Vector2.INF, "Há chão perto do nicho escondido pela rocha")
	if hidden != Vector2.INF:
		world.player.reset_at(hidden)
		erased.set_physics_process(true)
		await create_timer(.6).timeout
		erased.set_physics_process(false)
		_check(erased.state == erased.State.WAIT, "Senu perto, atrás da rocha: o Apagado não acorda (%s)" % Layout.unproject(hidden))
	_place(Vector2(-12.5, -6.0))
	erased.set_physics_process(true)
	await create_timer(.6).timeout
	erased.set_physics_process(false)
	_check(erased.state != erased.State.WAIT, "Na boca do nicho, à vista, acorda")
	erased.reset_enemy()
	# Persegue pela grade daqui (já com as peças do nicho) e volta ao posto quando Senu sobe.
	var post: Vector2 = erased.global_position
	erased.state = erased.State.CHASE
	erased.set_physics_process(true)
	_place(Vector2(-12.5, -3.0))
	var gap: float = erased.position.distance_to(world.player.position)
	await create_timer(2.0).timeout
	_check(erased.position.distance_to(world.player.position) < gap * .6, "O Apagado sai do nicho atrás de Senu")
	_check(CryptEnemy._grid != null and not CryptEnemy._grid_ids.has(Vector2i(-14, -9) + Plan.ORIGIN), "A grade refeita conhece o sarcófago do nicho")
	erased.set_physics_process(false)
	Catacombs._send_home(world)
	_check(erased.global_position.distance_to(post) < 1.0 and erased.state == erased.State.WAIT, "Senu saiu: o Apagado volta ao nicho")
	world.player.heal_full()
	world.player.position = erased.position + Vector2(0, 30)
	Gallery.speak(world)
	_check(not erased.shielded, "O mesmo nome quebra o escudo dele")

## Só a torre grava; reaberto, o mundo lembra de tudo.
func _test_save() -> void:
	world.player.heal_full()
	_place(Plan.MARKERS["lament_rest_spawn"])
	world._tower_closed_until = 0
	_check(world.activate(_item("lament_rest")), "Senu medita na Torre do Lamento")
	await _settle()
	world.hud.show_overlay("")
	paused = false
	world.tower_overlay_closed()
	var path: String = world.store.path
	var on_disk := SaveStore.new(path)
	_check(on_disk.load_progress() and on_disk.data["checkpoint"] == "lament_rest", "O arquivo guarda a Torre do Lamento")
	_check(int(on_disk.data["version"]) == 1, "O save continua na versão 1")
	world.queue_free()
	await process_frame
	await process_frame
	world = await _open(path)
	_calm()
	await _settle()
	_check(Catacombs.inside(world) and world.current_room == "a02", "Reaberto, Senu desperta nas Catacumbas")
	_check(world.hud.call("_area_name") == "Capela do Lamento", "Na Capela do Lamento")
	_check(world.get_meta("catacombs_gate").opened and not _item(Plan.ID_SHORTCUT).active, "O atalho continua aberto")
	_check(_item(Plan.ID_VEIL) == null and _item(Plan.SECRET_NOUS) == null, "O nicho continua aberto e vazio")
	_check(Plan.NOUS.all(func(id): return _item(id) == null), "Nenhum Nous volta")
	var room := Vector2i(-13, -9) + Plan.ORIGIN
	_check(get_first_node_in_group("catacombs_ground").tiles.has(room), "O chão velado aparece desde a carga")
	var former := SaveStore.fresh_data()
	for key in ["souls", "forge", "respecs", "shade", "mastery", "weapon_stage", "inscriptions"]: former.erase(key)
	var file := FileAccess.open(session_dir + "/antigo.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(former))
	file.close()
	var old := SaveStore.new(session_dir + "/antigo.json")
	_check(old.load_progress() and old.data["checkpoint"] == "hub", "Um save de antes das Catacumbas abre igual")

## Um registro com a sombra num lugar que voltou a fechar: ela espera do lado de fora.
func _reopen_with_shade(at: Vector2, boss: bool) -> Node2D:
	world.queue_free()
	await process_frame
	await process_frame
	var record := SaveStore.fresh_data()
	record["flags"]["boss"] = boss
	record["flags"]["complete"] = boss
	var spot := Layout.iso(Plan.at(at))
	record["shade"] = {"x": snappedf(spot.x, .01), "y": snappedf(spot.y, .01), "room": "a02", "fragments": 7, "coins": 50}
	var path := session_dir + "/sombra_%s.json" % boss
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	world = await _open(path)
	_calm()
	await _settle()
	return DeathShade.node(world)

func _free_spot(at: Vector2) -> bool:
	return not world.player.test_move(Transform2D(0, at), Vector2(.1, .1))

func _test_shades() -> void:
	var shade: Node2D = await _reopen_with_shade(Vector2(-13, -8), true)
	var slab := _item(Plan.ID_VEIL)
	_check(shade != null and slab != null, "Laje fechada e sombra gravada atrás dela")
	_check(shade.position.distance_to(slab.position) < 60.0 and _free_spot(shade.position), "A sombra espera diante da laje, em chão livre")
	var kept: Dictionary = world.store.data["shade"]
	_check(Vector2(kept["x"], kept["y"]).distance_to(Layout.iso(Plan.at(Vector2(-13, -8)))) < 1.0, "Só a figura muda de lugar: o registro continua igual")
	var normal := Layout.iso(Plan.at(Vector2(20.4, 22.4)))
	shade.position = normal
	Catacombs._free_shade(world)
	_check(shade.position == normal, "Em sala aberta, a sombra fica onde estava")
	shade.position = Layout.iso(Plan.at(Plan.SHADE_WAITS["slab"]))
	world.player.position = shade.position
	await _settle(6)
	_check(int(world.store.data["fragments"]) == 7 and int(world.store.data["coins"]) == 50, "E devolve tudo sem abrir a laje")
	shade = await _reopen_with_shade(Vector2(20.4, 22.4), false)
	_check(shade != null and Layout.room_at(shade.position) == "p4" and _free_spot(shade.position), "Porteiro de pé: a sombra espera na Guarita, antes da arena")
	_check(not world.boss_entry_gate.opened and shade.position.distance_to(world.boss_entry_gate.position) > 60.0, "Do lado de fora da Porta das Três Lembranças")
	world.player.position = shade.position
	await _settle(6)
	_check(int(world.store.data["fragments"]) == 7, "E devolve os Nous sem passar pelo Porteiro")
