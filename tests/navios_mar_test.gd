extends SceneTree
## Navios com mastro só onde há passagem de verdade para o mar aberto (pedido do Kauã, 22/12):
## - a água vem do layout atual (terra, pisos do cais, ponte, píer e aqueduto como bloqueio, ilhas e a terra ao
##   norte do continente_norte) e o mar aberto é o que chega à borda da grade larga;
## - um navio grande precisa de um canal com folga de um tile para cada lado (3 x 3 de água) do ponto onde
##   está até o mar aberto;
## - falha quando um navio parado com mastro (peça "boat" que desenha navio) ou uma parada/rota de navio
##   mercante fica em água sem saída;
## - barcos pequenos sem mastro (balsa, canoa, barco de pesca) podem ficar nas bacias fechadas.
## Lista as vagas que passam e as que saem.
## Uso: godot --headless --path . --script res://tests/navios_mar_test.gd -- --qa [--objetos-antigos]

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Norte = preload("res://scripts/world/continente_norte.gd")
const Catalog = preload("res://scripts/world/port_life_catalog.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")

const BOX := Rect2i(-70, -90, 210, 210)
## Peças "boat" que não são navio de mastro (barcos pequenos das bacias).
const SEM_MASTRO := ["balsa", "canoa", "pesca"]

var checks := 0
var failures: Array[String] = []
var blocked := {}
var open_sea := {}
var last_bad := Vector2.INF


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)


func _free(tile: Vector2i) -> bool:
	return BOX.has_point(tile) and not blocked.has(tile)


## O casco cabe: o tile e os oito em volta são água.
func _wide(tile: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _free(tile + Vector2i(x, y)):
				return false
	return true


func _flood() -> void:
	var queue: Array[Vector2i] = []
	for x in range(BOX.position.x + 1, BOX.end.x - 1):
		for y in [BOX.position.y + 1, BOX.end.y - 2]:
			queue.append(Vector2i(x, y))
	for y in range(BOX.position.y + 1, BOX.end.y - 1):
		for x in [BOX.position.x + 1, BOX.end.x - 2]:
			queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var tile := queue[head]
		head += 1
		if open_sea.has(tile) or not _wide(tile):
			continue
		open_sea[tile] = true
		for step in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not open_sea.has(tile + step):
				queue.append(tile + step)


## Um navio parado em `tile` (centro do casco) chega ao mar aberto: algum tile a até 2 de distância está no
## canal largo (o casco atracado encosta no cais, por isso o próprio tile pode não ter folga).
func _reaches(tile: Vector2) -> bool:
	var base := Vector2i(roundi(tile.x), roundi(tile.y))
	for y in range(-2, 3):
		for x in range(-2, 3):
			if open_sea.has(base + Vector2i(x, y)):
				return true
	return false


func _route_ok(points: Array) -> bool:
	for index in range(points.size()):
		if not _reaches(points[index]):
			last_bad = points[index]
			return false
		if index > 0:
			var a: Vector2 = points[index - 1]
			var b: Vector2 = points[index]
			var steps := int(ceil(a.distance_to(b) * 2.0))
			for k in range(1, steps):
				var p := a.lerp(b, float(k) / steps)
				if not open_sea.has(Vector2i(roundi(p.x), roundi(p.y))) and not _reaches(p):
					last_bad = p
					return false
	return true


func _run() -> void:
	var main := MainScene.instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	var world: Node = main if main.has_method("activate") else main.get_node_or_null("PortDemo")
	if world == null:
		for child in main.get_children():
			if child.has_method("activate"):
				world = child
	for tile in Layout.land_tiles():
		blocked[tile] = true
	for tile in Layout.tile_catalog():
		blocked[tile] = true
	for tile in Layout.sea_only_tiles():
		blocked[tile] = true
	for tile in Norte.tiles():
		blocked[tile] = true
	_flood()
	check(open_sea.size() > 1000, "mar aberto encontrado (%d tiles)" % open_sea.size())
	var lines: Array[String] = []
	for node in world.actors.get_children():
		if node is PortProp and node.kind == "boat":
			var tile := Layout.unproject(node.position)
			var art_name: String = Objetos3D.boat_art(node)[0] if Objetos3D.on() else ""
			var small: bool = art_name.begins_with("barco_")
			if Objetos3D.on() and art_name == "":
				check(false, "barco pequeno sem vaga junto ao cais (vaga vazia): %s" % tile)
				continue
			var ok := _reaches(tile)
			lines.append("VAGA boat %s %s %s" % [tile, "pequeno" if small else "navio", "passa" if ok else "SEM SAIDA"])
			if not small:
				check(ok, "navio com mastro em água sem saída para o mar: %s" % tile)
	for definition in Catalog.SHIPS:
		var route: Array = definition["arrive"] + definition["astern"] + definition["leave"]
		var berth: Vector2 = definition["arrive"][-1]
		var ok := _route_ok(definition["arrive"]) and _route_ok([berth] + definition["astern"] + definition["leave"])
		lines.append("VAGA mercante %s %s %s%s" % [definition["id"], berth, "passa" if ok else "SEM SAIDA em ", "" if ok else str(last_bad)])
		check(ok, "rota do navio mercante %s sem passagem para o mar" % definition["id"])
	for line in lines:
		print(line)
	print("NAVIOS MAR CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(1 if not failures.is_empty() else 0)
