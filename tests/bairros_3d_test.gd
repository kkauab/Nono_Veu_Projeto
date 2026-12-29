extends SceneTree
## Bairros 3D (scripts/world/bairros_3d.gd) no mundo real em --qa:
## - ligado: Mercado e Fornos trocados, só dentro dos seus bairros; nenhuma peça fora deles com a arte nova;
## - portal do Mercado na posição final dos pés, com quatro bases (pés e restos de muro), o vão livre e a
##   folga ao sul mantida; a colisão dos pés do arco antigo saiu; o pouso "market_arch" fica no portal;
## - casas que cresceram bloqueiam a base nova; brasas e fumaça presentes nos Fornos;
## - com --objetos-antigos: nada trocado, o arco antigo no lugar com a colisão dele.
## Uso: godot --headless --path . --script res://tests/bairros_3d_test.gd -- --qa [--objetos-antigos]
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func _blocked(world: Node, tile: Vector2) -> bool:
	var point := Layout.iso(tile)
	for node in get_nodes_in_group("world_obstacles"):
		if node.has_method("blocks_ground_point") and node.blocks_ground_point(point): return true
	return false

func _arch(world: Node) -> Node:
	for node in world.actors.get_children():
		if node is PortProp and node.kind == "arch" and Layout.unproject(node.position).distance_to(Vector2(27.25, 1.4)) < .5: return node
	return null

func _run() -> void:
	var antigo := "--objetos-antigos" in OS.get_cmdline_user_args()
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 4: await process_frame
	var arch := _arch(world)
	check(arch != null, "arco/portal do Mercado existe")
	if antigo:
		check(Bairros3D.applied.is_empty(), "--objetos-antigos: nada trocado")
		for node in world.actors.get_children():
			check(not node.has_meta("bairro3d") and not node.name.begins_with("Bairro3D_"), "--objetos-antigos: sem peça nova em %s" % node.name)
		if arch != null:
			check(Layout.unproject(arch.position).distance_to(Vector2(27.25, 1.29)) < .05, "arco antigo na posição de hoje")
			var bodies := arch.get_children().filter(func(c): return c is StaticBody2D)
			check(bodies.size() == 1 and bodies[0].name != "BaseBairro3D", "arco antigo com a colisão dele")
	else:
		var names := {}
		for item in Bairros3D.applied: names[item["peca"]] = true
		for name in ["merc_deposito", "merc_pesagem", "merc_portal", "merc_mastro", "forn_forja", "forn_grande", "forn_bigorna", "jard_fonte", "jard_shaduf", "jard_pergola", "jard_lampiao", "jard_estatua", "jard_banco", "jard_canteiro"]:
			check(names.has(name), "peça %s no jogo" % name)
		var fileiras: Array = []
		for node in world.actors.get_children():
			if not node is PortProp or not node.has_meta("bairro3d"): continue
			# As trocas gerais (Bairros3D.GLOBAL) valem fora dos bairros.
			var geral: Variant = Bairros3D.GLOBAL.get(node.kind, "")
			if (geral is Array and node.get_meta("bairro3d")["name"] in geral) or str(geral) == node.get_meta("bairro3d")["name"]: continue
			# Marcos grandes: trocados onde estiverem, sempre com a mesma base do monumento antigo.
			if node.kind in Bairros3D.MARCOS and str(node.get_meta("bairro3d")["name"]).begins_with(Bairros3D.MARCOS[node.kind]):
				check(node._blocks and not node._foundations.is_empty(), "marco %s mantém a base e a colisão" % node.kind)
				continue
			var tile := Layout.unproject(node.position)
			# Últimas peças antigas (restantes_3d.gd): valem no mapa inteiro.
			if node.get_meta("bairro3d")["name"] == Bairros3D.Restantes.pick(node.kind, tile): continue
			# Casas de fileira (leva geral): só no lugar das casas antigas, e nunca igual à vizinha.
			if node.get_meta("bairro3d")["name"].contains("_fileira_"):
				check(node.kind == "warehouse", "casa de fileira só no lugar de casa antiga: %s" % tile)
				fileiras.append([tile, node.get_meta("bairro3d")["name"]])
				continue
			var inside := false
			for room in Layout.ROOMS:
				if room["id"] in ["market", "kilns", "garden", "bellcourt", "scriptorium", "archive", "oracle", "salt_road", "p2", "caravan", "beacon", "a02", "buried", "pilgrim"] and Rect2(room["rect"]).grow(.6).has_point(tile): inside = true
			check(inside, "peça nova só dentro do bairro: %s em %s" % [node.kind, tile])
		check(fileiras.size() >= 55, "casas de fileira no jogo (%d)" % fileiras.size())
		for a: Array in fileiras:
			for b: Array in fileiras:
				if a != b and Vector2(a[0]).distance_to(b[0]) < 1.6:
					check(a[1] != b[1], "vizinhas diferentes: %s e %s" % [a[0], b[0]])
		if arch != null:
			check(Layout.unproject(arch.position).distance_to(Bairros3D.PORTAL_TILE) < .05, "portal na posição final dos pés")
			var shapes := 0
			for child in arch.get_children():
				if child is StaticBody2D:
					check(child.name == "BaseBairro3D", "colisão dos pés do arco antigo saiu")
					shapes += child.get_child_count()
			check(shapes == 4, "portal com quatro bases (tem %d)" % shapes)
			check(_blocked(world, Vector2(26.97, 0.14)), "pé norte bloqueia")
			check(_blocked(world, Vector2(26.97, 2.44)), "pé sul bloqueia")
		for tile in [Vector2(26.97, 1.29), Vector2(26.6, 1.29), Vector2(27.4, 1.29), Vector2(26.97, 3.5), Vector2(26.6, 3.7)]:
			check(not _blocked(world, tile), "passagem livre em %s" % tile)
		var glows := 0
		var smokes := 0
		for node in world.actors.get_children():
			for child in node.get_children():
				if child is Bairros3D.Glow: glows += 1
				if child is Bairros3D.Smoke: smokes += 1
		check(glows >= 4 and smokes >= 4, "brasas (%d) e fumaça (%d) nos Fornos" % [glows, smokes])
		var birds := world.get_node_or_null("BirdLife")
		if birds == null:
			for child in world.get_children(): if child.get("perches_by_id") != null: birds = child
		if birds != null and birds.perches_by_id.has("market_arch"):
			var perch: Dictionary = birds.perches_by_id["market_arch"]
			check(perch["enabled"] and Vector2(perch["ground"]).distance_to(arch.position) < 12 and perch["alt"] > 150, "pouso market_arch no alto do portal (alt %s)" % perch["alt"])
	print("BAIRROS3D CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
