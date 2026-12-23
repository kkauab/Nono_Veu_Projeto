extends SceneTree
## Porto natural (docs/PORTO_NATURAL.md): a chave só troca o desenho. Compara o mundo com ela ligada e desligada:
## colisões, chão, terra, obstáculos, escadas do mar e interativos têm de ser os mesmos.
const Main = preload("res://scenes/boot/main.tscn")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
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
		if child is CollisionShape2D and child.shape != null and child.get_parent() is StaticBody2D:
			var at: Vector2 = child.global_position
			var key := ""
			if child.shape is SegmentShape2D: key = "s%s%s" % [(at + child.shape.a).round(), (at + child.shape.b).round()]
			elif child.shape is ConvexPolygonShape2D: key = "p%s%s" % [at.round(), child.shape.points]
			else: key = "%s%s" % [child.shape.get_class(), at.round()]
			# Ligada ou não, camada e máscara também contam: um muro invisível que deixasse passar mudaria a chave.
			key += " %s %d/%d r%.3f" % [child.disabled, child.get_parent().collision_layer, child.get_parent().collision_mask, child.global_rotation]
			out[key] = int(out.get(key, 0)) + 1
		_shapes(child, out)

func _survey(on: bool) -> Dictionary:
	Arte3D2D.set_on("porto_natural", on)
	seed(7)
	var world = Main.instantiate()
	root.add_child(world)
	for k in 3: await process_frame
	var shapes := {}
	_shapes(world, shapes)
	var items := {}
	for node in world.actors.get_children():
		if node is PortInteractable: items["%s %s %s" % [node.item_id, node.kind, node.position.round()]] = true
	var mine := get_nodes_in_group("porto_natural")
	var result := {"shapes": shapes, "tiles": world.layout.tile_themes.duplicate(), "land": world.layout.land.duplicate(), "walls": world.layout.walls.duplicate(),
		"obstacles": get_nodes_in_group("world_obstacles").size(), "ladders": get_nodes_in_group("sea_ladders").map(func(l): return l.position.round()), "items": items, "mine": mine.size(), "ground": world.layout.has_node("PortoNatural")}
	if on:
		var rebuilt := {}
		var seen := {}
		for spot in PortoNatural.data().get("muros_novos", []): rebuilt[Vector2i(Vector2(spot[0], spot[1]).round())] = true
		for node: Node2D in mine:
			var bodies := {}
			_shapes(node, bodies)
			var tile := Vector2i(PortLayout.unproject(node.position).round())
			check(bodies.is_empty() and not node.is_in_group("world_obstacles"), "peça de desenho sem colisão em %s" % tile)
			# Os muros soltos redesenhados ficam no piso, no lugar da peça antiga, que só some da vista e mantém base e colisão.
			var redrawn: bool = node is PortoNatural.Relief and rebuilt.has(tile)
			if redrawn: seen[tile] = true
			check(redrawn or not world.layout.tiles.has(tile), "nenhum muro, planta ou casa nova sobre o chão pisável: %s" % tile)
		check(seen.size() == rebuilt.size(), "todo muro solto redesenhado aparece no lugar do antigo (%d de %d)" % [seen.size(), rebuilt.size()])
		_ground(world)
	world.queue_free()
	for k in 3: await process_frame
	return result

## O chão do Porto inteiro vem da imagem: todo tile de piso ou terra tem pintura no centro, a madeira não, e o piso antigo não fica por baixo.
func _ground(world: Node) -> void:
	var images := {}
	for block: Array in PortoNatural.data()["blocos"]:
		images[Rect2i(Vector2i(PortoNatural.corner(block)), Vector2i.ZERO)] = Image.load_from_file(ProjectSettings.globalize_path(PortoNatural._path("chao", block)))
	var alpha := func(point: Vector2) -> float:
		for corner: Rect2i in images:
			var at := Vector2i(point.floor()) - corner.position
			if Rect2i(Vector2i.ZERO, images[corner].get_size()).has_point(at) and images[corner].get_pixelv(at).a > 0.0: return images[corner].get_pixelv(at).a
		return 0.0
	for tile: Vector2i in world.layout.tiles.keys() + world.layout.land.keys():
		if tile.y > 50 or world.layout.walls.has(tile): continue
		var wood: bool = world.layout.tile_themes.get(tile, "") == "wood"
		check(PortoNatural.covers(tile) != wood, "piso ou terra na imagem, madeira no desenho de sempre: %s" % tile)
		if not wood: check(alpha.call(PortLayout.iso(Vector2(tile))) > .95, "chão pintado no centro de %s" % tile)
	for chunk in world.layout.get_children():
		if "coordinates" in chunk: check(not chunk.coordinates.any(func(tile): return PortoNatural.covers(tile)), "sem piso antigo por baixo em %s" % chunk.name)

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var before := await _survey(false)
	var after := await _survey(true)
	check(before["mine"] == 0 and not before["ground"], "chave desligada: nada do Porto natural no mundo")
	check(after["mine"] > 50 and after["ground"], "chave ligada: o Porto natural está no mundo (%d peças)" % after["mine"])
	for part in ["shapes", "tiles", "land", "walls", "obstacles", "ladders", "items"]:
		check(before[part] == after[part], "igual com e sem o Porto natural: " + part)
	check(before["shapes"].size() > 2000, "a comparação leu as colisões (%d)" % before["shapes"].size())
	print("PORTO NATURAL CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
