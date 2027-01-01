extends SceneTree
## Joga sozinho contra a Estátua, o Guardião e o Arquivista, no jogo de verdade, e grava quadros em tmp/casa_CENA/.
## --fixed-fps 30 --script tests/life_house_foes_capture.gd -- --qa --cena=vigia|selos|arquivista|pagina
## `--medir` não grava: joga a luta inteira e diz quanto durou (pode ser --headless).

const MainScene = preload("res://scenes/boot/main.tscn")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Encounter = preload("res://scripts/world/archivist_encounter.gd")
const FRAMES := {"vigia": 260, "selos": 270, "arquivista": 560, "pagina": 420}

var world: Node2D
var hero: Node2D
var foe: Node2D
var fight: Node
var scene := "vigia"
var clock := 0.0
var measure := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--qa" in args:
		quit(1)
		return
	measure = "--medir" in args
	for arg in args:
		if arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
	DirAccess.make_dir_recursive_absolute("user://qa")
	world = MainScene.instantiate()
	world.qa_save_path = "user://qa/casa_captura_%d.json" % OS.get_process_id()
	root.add_child(world)
	current_scene = world
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	hero = world.player
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var boss := scene in ["arquivista", "pagina"]
	if boss:
		fight = Encounter.of(world)
		foe = fight.boss
		world.store.data["collected"].append_array(["vida_placa_luz", "vida_placa_estantes", "vida_placa_nomes", "vida_registro"])
		hero.reset_at(Layout.iso(Plan.at(Vector2(39, 4))))
	else:
		foe = get_nodes_in_group("life_house_enemies").filter(func(enemy): return enemy.archetype == scene)[0]
		foe.set_physics_process(false)
		var apart := Vector2(130, 10)
		# O canto mais livre da Casa: nada sólido por perto de um nem de outro.
		var solid := get_nodes_in_group("world_obstacles").filter(func(prop): return prop is Node2D and Plan.has_point(Layout.unproject(prop.global_position))).map(func(prop): return prop.global_position)
		var best := 0.0
		var place := Vector2.ZERO
		for tile: Vector2i in Plan.tiles():
			var here := Layout.iso(Vector2(tile))
			if Plan.room_at(Vector2(tile)) != Plan.room_at(Layout.unproject(here + apart)) or not foe.clear_line(here + Vector2(-50, 0), here + apart + Vector2(30, 0)) or not foe.clear_line(here + Vector2(0, -50), here + Vector2(0, 50)) or not foe.clear_line(here + apart + Vector2(0, -50), here + apart + Vector2(0, 50)):
				continue
			var free: float = solid.map(func(at): return _metric(at - Geometry2D.get_closest_point_to_segment(at, here, here + apart)).length()).min()
			if free > best:
				best = free
				place = here
		hero.reset_at(place)
		foe.global_position = place + apart
	world.current_room = "archive"
	hero.controls_enabled = true
	hero.get_node("IsometricCamera").reset_smoothing()
	if not boss:
		world.hud.visible = false
	var folder := ProjectSettings.globalize_path("res://tmp/casa_" + scene)
	DirAccess.make_dir_recursive_absolute(folder)
	if not measure:
		for index in 30:
			await process_frame
	foe.set_physics_process(true)
	if scene == "pagina":
		await physics_frame
		await physics_frame
		fight.uncover(0)
		foe.global_position = Layout.iso(Plan.at(Vector2(41, 4)))
		await physics_frame
		await physics_frame
		foe.receive_hit(305, hero.global_position)
	var index := 0
	var lowest: int = hero.health
	while index < (9000 if measure else int(FRAMES[scene])):
		clock += 1.0 / 60.0 if measure else 1.0 / 30.0
		index += 1
		_play()
		if measure:
			if hero.health < 40:
				lowest = mini(lowest, hero.health)
				hero.heal_full()
				print("curado aos %.1f s, chefe com %d" % [clock, foe.health])
			await physics_frame
			if foe.dead:
				break
			continue
		await process_frame
		if index % 2:
			continue
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%03d.png" % [folder, index / 2])
	_walk(Vector2.ZERO)
	print("CAPTURA_OK ", scene, " %.1f s" % clock, " estado ", foe.state if is_instance_valid(foe) else -1, " vida ", foe.health if is_instance_valid(foe) else 0, " senu ", hero.health)
	quit()


func _metric(vector: Vector2) -> Vector2:
	return Vector2(vector.x, vector.y / .7)


func _walk(way: Vector2) -> void:
	for row in [["move_left", -way.x], ["move_right", way.x], ["move_up", -way.y], ["move_down", way.y]]:
		if row[1] > .05:
			Input.action_press(row[0], minf(1.0, row[1]))
		else:
			Input.action_release(row[0])


func _toward(at: Vector2) -> void:
	_walk(_metric(at - hero.global_position).normalized())


func _play() -> void:
	if not is_instance_valid(foe) or foe.dead:
		_walk(Vector2.ZERO)
		return
	var away := _metric(foe.global_position - hero.global_position)
	# Sai de baixo do que vai estourar.
	for seal in get_nodes_in_group("ground_seals"):
		if seal._burst < 0.0 and seal._cancelled <= 0.0 and seal.warning - seal._time < .62 and seal.covers(hero.global_position, 8.0):
			var out := _metric(hero.global_position - seal.global_position)
			_walk(out.normalized() if out.length() > 4.0 else Vector2(-away.y, away.x).normalized())
			return
	for ink in get_nodes_in_group("ink_signs"):
		var gap := _metric(ink.global_position - hero.global_position)
		if not ink.returned and not ink.dead and gap.length() < 27.0 and hero.parry_cooldown_remaining <= 0.0:
			hero.facing = gap.normalized()
			hero.try_parry()
	match scene:
		"vigia":
			_against_watcher(away)
		"selos":
			if foe.state == foe.State.RECOVER or away.length() < 60.0:
				_strike(away)
			else:
				_walk(away.normalized() * .9 if away.length() > 95.0 else Vector2.ZERO)
		_:
			_against_archivist(away)


func _strike(away: Vector2) -> void:
	if away.length() > 34.0:
		_walk(away.normalized())
		return
	_walk(Vector2.ZERO)
	hero.facing = away.normalized()
	hero.try_attack(false)


func _against_watcher(away: Vector2) -> void:
	if clock < 2.6 and (foe.state == foe.State.CHASE or foe.state_timer > .55):
		# De costas: ela vem.
		hero.facing = -away.normalized()
		_walk(Vector2.ZERO)
	elif foe.state == foe.State.WINDUP and foe.state_timer < .27 or foe.state == foe.State.STRIKE:
		_walk(Vector2(-away.y, away.x).normalized())
	elif foe.state in [foe.State.RECOVER, foe.State.STAGGER]:
		_strike(away)
	else:
		_walk(Vector2.ZERO)
		hero.facing = away.normalized()


func _against_archivist(away: Vector2) -> void:
	if not foe.fighting:
		return
	if foe.blow == foe.Blow.BLANK and foe.state == foe.State.WINDUP and away.length() < foe.BLANK_RADIUS + 10.0:
		if foe.state_timer < .85:
			_walk(-away.normalized())
			return
	if foe.revealed():
		_strike(away)
		return
	for ink in get_nodes_in_group("ink_signs"):
		if not ink.returned and not ink.dead and ink.get("mirror") != null:
			# Fica no caminho do sinal.
			_toward(ink.global_position.lerp(ink.mirror.global_position, .35))
			return
	var best := -1
	for index in 3:
		if fight.lit[index] and (best < 0 or foe.global_position.distance_to(fight._pools[index].global_position) < foe.global_position.distance_to(fight._pools[best].global_position)):
			best = index
	if best < 0:
		for index in 3:
			if best < 0 or hero.global_position.distance_to(fight._glass[index].global_position) < hero.global_position.distance_to(fight._glass[best].global_position):
				best = index
		if hero.global_position.distance_to(fight._glass[best].global_position) < 40.0:
			fight.items[best].extra_activate(world)
		else:
			_toward(fight._glass[best].global_position)
		return
	# A poça fica entre Senu e ele: ele vem buscar a distância que prefere, e entra na luz.
	var pool: Vector2 = fight._pools[best].global_position
	var side: Vector2 = (pool - foe.global_position).normalized() * 62.0
	if hero.global_position.distance_to(pool + side) > 12.0:
		_toward(pool + side)
	else:
		_walk(Vector2.ZERO)
