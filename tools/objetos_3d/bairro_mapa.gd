extends SceneTree
## Mapa de texto de um bairro (Layout.ROOMS) no jogo montado em --qa, para escolher onde pôr casas e a
## peça-marco sem fechar rota nem encostar em item, porta ou interativo. Só leitura.
## Uso: godot --headless --path . --script res://tools/objetos_3d/bairro_mapa.gd -- --qa --so=market
## Legenda: '.' piso livre  '=' faixa de rota/morador/passagem (1,1 tile)  '#' muro  ' ' fora
##          letra = peça de cena (lista abaixo)  '!' interativo  'D' porta de casa  'M' marcador  'T' morador
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Dressing = preload("res://scripts/world/port_dressing.gd")
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")

func _init() -> void:
	_run.call_deferred()

func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), .0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--so="):
			only = arg.substr(5)
	var world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	var land := Layout.land_tiles()
	var catalog := Layout.tile_catalog()
	var walls := Layout.wall_tiles()
	var lanes: Array = Dressing._lanes()
	for room in Layout.ROOMS:
		if only != "" and room["id"] != only:
			continue
		var rect: Rect2i = Rect2i(room["rect"]).grow(2)
		var marks := {}
		var legend := {}
		var letters := "abcdefghijklmnopqrstuvwxyz"
		var props := []
		for node in world.actors.get_children():
			var tile := Vector2i((Layout.unproject(node.global_position) + Vector2(.5, .5)).floor())
			if not rect.has_point(tile):
				continue
			var label := ""
			if node is PortProp:
				var kind: String = node.kind
				if not legend.has(kind):
					legend[kind] = letters[legend.size() % letters.length()]
				label = legend[kind]
				props.append("%s %s (%.1f; %.1f)" % [label, kind, Layout.unproject(node.global_position).x, Layout.unproject(node.global_position).y])
			elif node.is_in_group("interactables"):
				label = "!"
				props.append("! %s %s (%.1f; %.1f)" % [node.name, str(node.get("kind")), Layout.unproject(node.global_position).x, Layout.unproject(node.global_position).y])
			elif node.is_in_group("townsfolk"):
				label = "T"
			if label != "":
				marks[tile] = label
		for id in HouseCatalog.HOUSES:
			var door := Vector2i(Vector2(HouseCatalog.HOUSES[id]["door"]).round())
			if rect.has_point(door):
				marks[door] = "D"
				props.append("D casa %s porta %s" % [id, HouseCatalog.HOUSES[id]["door"]])
		for key in Layout.MARKERS:
			var m := Vector2i(Vector2(Layout.MARKERS[key]).round())
			if rect.has_point(m):
				marks[m] = "M"
				props.append("M %s %s" % [key, Layout.MARKERS[key]])
		print("BAIRRO %s \"%s\" rect %s tema %s" % [room["id"], room["name"], room["rect"], room.get("theme", "")])
		var header := "      "
		for x in range(rect.position.x, rect.end.x):
			header += str(posmod(x, 10))
		print(header)
		for y in range(rect.position.y, rect.end.y):
			var line := "%5d " % y
			for x in range(rect.position.x, rect.end.x):
				var t := Vector2i(x, y)
				var c := " "
				if land.has(t) or catalog.has(t):
					c = "."
					for lane in lanes:
						if _seg_dist(Vector2(t), Vector2(lane[0]), Vector2(lane[1])) <= Dressing.LANE_HALF_WIDTH:
							c = "="
							break
				if walls.has(t):
					c = "#"
				if marks.has(t):
					c = marks[t]
				line += c
			print(line)
		for p in props:
			print("   ", p)
	quit()
