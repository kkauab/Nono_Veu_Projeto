extends SceneTree

# A luz das salas (interior_light.gd) só é redesenhada com Senu dentro, e uma última
# vez ao sair. Rode com -- --qa.
const MainScene = preload("res://scenes/boot/main.tscn")
const Catalog = preload("res://scripts/world/house_catalog.gd")
const Gallery = preload("res://scripts/world/names_gallery.gd")
var checks := 0
var failures: Array[String] = []
var world: Node2D
var draws := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures.append(text)


## Quantas vezes cada luz se redesenhou em `frames` quadros.
func _count(frames: int) -> Dictionary:
	for id in draws: draws[id] = 0
	for k in frames: await process_frame
	return draws.duplicate()


func _start() -> void:
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	paused = false
	draws.clear()
	for room in get_nodes_in_group("house_interiors"):
		var light: Node2D = room.get_node_or_null("Light")
		if light == null: continue
		draws[room.house_id] = 0
		light.draw.connect(func(): draws[room.house_id] += 1)


func _item(id: String) -> Node:
	for node in world.actors.get_children():
		if "item_id" in node and node.item_id == id: return node
	return null


func _only(count: Dictionary, id: String, text: String) -> void:
	for other in count:
		if other == id: _check(count[other] >= 10, "%s: a luz da sala anima (%d)" % [text, count[other]])
		else: _check(count[other] == 0, "%s: a luz de %s fica parada (%d)" % [text, other, count[other]])


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		print("NOTE append -- --qa")
		quit(1)
		return
	await _start()
	_check(draws.size() == 10, "Dez salas com luz (%d)" % draws.size())
	for k in 4: await process_frame
	_only(await _count(12), "", "Na rua")
	for id in Catalog.HOUSES:
		if not draws.has(id): continue
		var door := _item("porta_" + id)
		world.player.reset_at(door.position + Vector2(2, 4))
		await physics_frame
		_check(world.activate(door), "Entrar em " + id)
		while world.inside_house != id: await process_frame
		# Chegou com a tela ainda escura: a luz já anima durante a entrada.
		_only(await _count(12), id, "Entrando em " + id)
		while world.house_busy: await process_frame
		if world.get_node("HouseView").turn(1):
			_only(await _count(12), id, "Girando " + id)
			while world.house_busy: await process_frame
		world.hud.show_overlay("pause")
		await _count(4)
		world.hud.show_overlay("")
		paused = false
		_only(await _count(12), id, "Depois da pausa em " + id)
		var out := _item("saida_" + id)
		world.player.position = out.position
		await physics_frame
		_check(world.activate(out), "Sair de " + id)
		for other in draws: draws[other] = 0
		var before := 0
		while world.inside_house == id:
			before = draws[id]
			await process_frame
		_check(before >= 1, "%s: a luz anima enquanto a tela escurece (%d)" % [id, before])
		await process_frame
		await process_frame
		_only(await _count(12), "", "Fora de " + id)
		while world.house_busy: await process_frame
	var hall: String = Gallery.GALLERY.get("id", "")
	for id in draws: if not Catalog.HOUSES.has(id): hall = id
	Gallery.arrive(world, Gallery.GALLERY["spawn"], true)
	await process_frame
	await process_frame
	_only(await _count(12), hall, "Na Galeria")
	world.free()
	await process_frame
	# Jogo que já começa com Senu numa sala, sem passar pela porta.
	await _start()
	var first: String = Catalog.HOUSES.keys()[3]
	world.player.position = preload("res://scripts/world/port_layout.gd").iso(Catalog.HOUSES[first]["spawn"])
	await process_frame
	await process_frame
	_only(await _count(12), first, "Começando dentro de " + first)
	print("INTERIOR LIGHT CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
