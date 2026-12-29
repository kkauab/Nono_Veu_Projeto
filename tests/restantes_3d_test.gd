extends SceneTree
## Últimas peças antigas trocadas (scripts/world/restantes_3d.gd) no mundo real em --qa:
## - nenhuma peça de cena à vista fica com o desenho antigo (barcos e vegetação têm módulos próprios);
## - fogo com três quadros; altar das Adagas cheio, vazio depois de pegar e vazio ao carregar um save;
## - adagas, objetos de missão, braseiros e altar do Bennu continuam ao alcance da mão com a base nova;
## - com --objetos-antigos nada disso aparece.
## Uso: godot --headless --path . --script res://tests/restantes_3d_test.gd -- --qa [--objetos-antigos]
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Restantes = preload("res://scripts/world/restantes_3d.gd")
const Isle = preload("res://scripts/world/isle.gd")
const KINDS := ["torch", "arch", "temple", "warehouse", "stairs", "bollard", "wall", "rubble", "kit_esfinge"]

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _all(node: Node, out: Array) -> Array:
	for child in node.get_children():
		out.append(child)
		_all(child, out)
	return out


## Existe chão livre para Senu (círculo de 8 px) a menos de `reach` px do item?
func _reachable(world: Node2D, at: Vector2, reach: float) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.collision_mask = 1
	for k in 24:
		for distance in [reach - 2.0, reach - 10.0]:
			var point: Vector2 = at + Vector2.from_angle(TAU * k / 24.0) * distance
			query.transform = Transform2D(0, point)
			if Layout.tile_catalog().has(Vector2i(Layout.unproject(point).floor())) and world.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
				return true
	return false


func _run() -> void:
	var antigo := "--objetos-antigos" in OS.get_cmdline_user_args()
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 6: await physics_frame
	var nodes := _all(world, [])
	var count := {}
	var items := {}
	for node in nodes:
		if node is PortInteractable: items[node.item_id] = node
		if not node is PortProp or node.kind not in KINDS or not node.is_visible_in_tree(): continue
		var tile := Layout.unproject(node.global_position)
		if antigo:
			check(not node.has_meta("bairro3d"), "--objetos-antigos: %s antigo em %s" % [node.kind, tile])
			continue
		check(node.has_meta("bairro3d"), "desenho novo em %s %s" % [node.kind, tile])
		if node.has_meta("bairro3d"):
			var name: String = node.get_meta("bairro3d")["name"]
			count[name] = int(count.get(name, 0)) + 1
	check(items.has("adagas"), "o lugar das Adagas existe")
	if antigo:
		check(Bairros3D.ilha_3d("rock_a", Vector2.ZERO).is_empty(), "--objetos-antigos: pedra antiga na ilha")
		check(items["adagas"].footprint().is_empty(), "--objetos-antigos: adagas sem base nova")
	else:
		for name in ["rest_braseiro_pedra", "rest_braseiro_cais", "rest_braseiro_ruina", "rest_arco_inteiro", "rest_arco_ruina", "rest_templete_claustro",
			"rest_templete_ibis", "rest_casa_sal", "rest_escada_sinos", "rest_cabeco", "rest_muro_claustro", "rest_muro_ibis"]:
			check(count.has(name), "peça %s no jogo" % name)
		for name in Restantes.FOGO:
			var art := Bairros3D.entry(name)
			var frames := {}
			for k in 3: frames[Bairros3D.quadro(art, k / 7.0 + .01)] = true
			check(frames.size() == 3, "%s com três quadros de fogo" % name)
		for piece in Restantes.ILHA: check(not Bairros3D.ilha_3d(piece, Vector2.ZERO).is_empty(), "peça da ilha %s" % piece)
		for name in Restantes.MISSAO.values(): check(not Bairros3D.entry(name).is_empty(), "peça %s" % name)
		var altar: PortInteractable = items["adagas"]
		check(altar._mech_piece() == "rest_adagas", "altar com as Adagas")
		altar.active = false
		check(altar._mech_piece() == "rest_adagas_vazio", "altar vazio depois de pegar")
		altar.active = true
		check(altar.footprint().size() == 4, "altar das Adagas tem base sólida")
		var bennu := 0
		for id: String in items:
			var item: PortInteractable = items[id]
			if item is Isle.IsleFixture and item.kind in ["isle_brazier", "isle_altar"]:
				bennu += 1
				check(item.footprint().size() >= 4, "%s com base nova" % id)
			elif item.kind not in ["daggers", "quest_object"]: continue
			if not item.is_visible_in_tree(): continue
			check(_reachable(world, item.global_position, 43.0), "%s ao alcance da mão (%s)" % [id, Layout.unproject(item.global_position)])
		check(bennu == 4, "três braseiros e o altar do Bennu (%d)" % bennu)
		# Save com as Adagas já recolhidas: o altar volta vazio, sem poder pegar de novo.
		altar.free()
		world.store.data["collected"].append("adagas")
		world._add_item("adagas", "daggers", Vector2(42, 26), "Adagas")
		var back: PortInteractable = null
		for node in world.actors.get_children():
			if node is PortInteractable and node.item_id == "adagas": back = node
		check(back != null and not back.active and back._mech_piece() == "rest_adagas_vazio", "save antigo mostra o altar vazio")
	print("RESTANTES3D CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
