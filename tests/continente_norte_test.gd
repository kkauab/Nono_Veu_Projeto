extends SceneTree
## Terra ao norte (docs/CONTINENTE_NORTE.md): só se vê. Com e sem ela, chão, muros, escadas e itens são os mesmos; a única
## colisão nova é a margem. Barco e nado param nela, voltam para o mar e nunca começam a partida lá dentro.
const Main = preload("res://scenes/boot/main.tscn")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Norte = preload("res://scripts/world/continente_norte.gd")
const Sea = preload("res://scripts/world/sea.gd")
const Swim = preload("res://scripts/world/sea_swim.gd")
const Margem = preload("res://scripts/world/margem.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		push_error(text)

func _shapes(node: Node, out: Dictionary) -> void:
	for child in node.get_children():
		if child is CollisionShape2D and child.shape != null and child.get_parent() is StaticBody2D and child.get_parent().name != "Margem":
			var key := "%s %s" % [child.global_position.round(), child.shape.get_class()]
			if child.shape is SegmentShape2D: key += "%s%s" % [child.shape.a.round(), child.shape.b.round()]
			elif child.shape is ConvexPolygonShape2D: key += str(child.shape.points)
			key += " %s %d/%d" % [child.disabled, child.get_parent().collision_layer, child.get_parent().collision_mask]
			out[key] = int(out.get(key, 0)) + 1
		_shapes(child, out)

func _survey(on: bool) -> Dictionary:
	Arte3D2D.set_on("continente_norte", on)
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	for k in 4: await process_frame
	var shapes := {}
	_shapes(world, shapes)
	var items := {}
	for node in world.actors.get_children():
		if node is PortInteractable: items["%s %s %s" % [node.item_id, node.kind, node.position.round()]] = true
	var result := {"shapes": shapes, "tiles": world.layout.tile_themes.duplicate(), "land": world.layout.land.duplicate(), "walls": world.layout.walls.duplicate(), "items": items, "checkpoint": str(world.store.data["checkpoint"]),
		"boat": world.boat.global_position, "player": world.player.global_position, "node": world.layout.has_node("ContinenteNorte"), "pieces": get_nodes_in_group("continente_norte").size(), "far": world.layout.far_land.size()}
	if on: await _limits(world)
	world.queue_free()
	for k in 3: await process_frame
	return result

func _coast(x: float) -> float:
	var line: Array = Norte.data()["oeste"]
	for index in line.size() - 1:
		if x >= line[index][0] and x <= line[index + 1][0]:
			return lerpf(line[index][1], line[index + 1][1], inverse_lerp(line[index][0], line[index + 1][0], x))
	return -INF

func _limits(world) -> void:
	var far: Dictionary = world.layout.far_land
	check(far.size() > 3000, "a terra nova foi lida (%d tiles)" % far.size())
	check(not far.keys().any(func(tile): return world.layout.tiles.has(tile) or world.layout.land.has(tile)), "a terra nova não toca no chão nem na terra do Porto")
	var inside := func(point: Vector2) -> bool: return far.has(Vector2i(PortLayout.unproject(point).round()))
	for node in world.actors.get_children():
		if node.is_in_group("continente_norte") or not node is Node2D: continue
		if node is PortInteractable or node is CharacterBody2D or node.is_in_group("enemies"): check(not inside.call(node.global_position), "nada de jogo na terra nova: %s" % node.name)
	check(not get_nodes_in_group("continente_norte").any(func(node): return node is CollisionObject2D or node.is_processing()), "as peças do norte não colidem nem processam")
	for dock in Sea.DOCKS:
		Sea.moor(world, dock)
		check(not inside.call(world.boat.global_position) and Margem.tipo(world.boat.global_position) != Margem.MARGEM, "o píer %s continua na água" % dock)
	# Partida que voltasse com barco e Senu na água que virou terra: o retorno ao santuário põe os dois no lugar certo.
	for spot in [Vector2(-3000, -900), Vector2(-2400, -600), Vector2(3000, -900)]:
		Swim.start(world, spot)
		world.boat.global_position = spot
		Sea.respawn(world)
		check(world.boat.global_position.distance_to(PortLayout.iso(Sea.DOCKS[Sea.dock_for_checkpoint(world)]["water"])) < 1.0 and not Swim.active(world), "barco volta ao píer a partir de %s" % spot)
	# Medido contra a linha da margem: um tile da terra nova tem a metade de baixo na água quando a linha o corta.
	# A nado e de barco, contra a margem inteira, inclusive nas duas pontas.
	Swim.start(world, Vector2(-2600, -100))
	world.set_physics_process(false)
	for x in range(-3590, -2260, 70):
		var start := Vector2(x, _coast(x) + 90.0)
		if world.layout.land.has(Vector2i(PortLayout.unproject(start).round())): continue
		for aim in [Vector2(0, -1), Vector2(-.7, -.7), Vector2(.7, -.7)]:
			world.player.global_position = start
			await physics_frame
			for k in 90: Swim.swim_step(world, aim, true, .05)
			var stopped: Vector2 = world.player.global_position
			check(stopped.y > _coast(clampf(stopped.x, -4090, -2241)) - 6.0, "o nado para na margem em x=%d: %s" % [x, stopped])
			for k in 40: Swim.swim_step(world, Vector2(0, 1), true, .05)
			check(world.player.global_position.distance_to(stopped) > 25.0, "e volta para o mar em x=%d" % x)
	Swim.stop(world)
	world.boat.set_physics_process(false)
	for x in range(-3560, -2300, 140):
		var start := Vector2(x, _coast(x) + 170.0)
		if world.layout.land.has(Vector2i(PortLayout.unproject(start).round())): continue
		world.boat.global_position = start
		world.boat.velocity = Vector2.ZERO
		await physics_frame
		for k in 150:
			world.boat.drive(Vector2(0, -1), true, 1.0 / 60.0)
			await physics_frame
		var stopped: Vector2 = world.boat.global_position
		check(stopped.y > _coast(clampf(stopped.x, -4090, -2241)), "o barco para na margem em x=%d: %s" % [x, stopped])
		for k in 90:
			world.boat.drive(Vector2(0, 1), true, 1.0 / 60.0)
			await physics_frame
		check(world.boat.global_position.distance_to(stopped) > 25.0, "e o barco volta para o mar em x=%d" % x)
	Sea.moor(world, "sabu")

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var before := await _survey(false)
	var after := await _survey(true)
	check(not before["node"] and before["pieces"] == 0 and before["far"] == 0, "chave desligada: nada do norte no mundo")
	check(after["node"] and after["pieces"] > 10, "chave ligada: terreno e peças no mundo (%d)" % after["pieces"])
	for part in ["shapes", "tiles", "land", "walls", "items", "checkpoint", "boat", "player"]: check(before[part] == after[part], "igual com e sem o norte: " + part)
	print("CONTINENTE NORTE CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
