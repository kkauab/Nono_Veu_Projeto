extends SceneTree
## Chão natural das ilhas (Bennu, Íbis e Recife): a imagem cobre todo tile andável, a costa e os temas não mudam, o piso antigo não é
## desenhado por baixo, Senu sai da água nos pontos da praia, e a chave desligada volta ao chão antigo.
const Main = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const IsleLayout = preload("res://scripts/world/isle_layout.gd")
const FarIslesLayout = preload("res://scripts/world/far_isles_layout.gd")
const Margem = preload("res://scripts/world/margem.gd")
const IsleGround = preload("res://scripts/world/isle_ground.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Sea = preload("res://scripts/world/sea.gd")
const Swim = preload("res://scripts/world/sea_swim.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func ok(value: bool, what: String) -> void:
	checks += 1
	if not value: failures.append(what)

## Uma ilha: a imagem cobre todo tile andável, a areia seca para onde Senu nada, e as saídas da água funcionam.
func _isle(world, catalog: Dictionary, id: String, exit_count: int) -> void:
	var info: Dictionary = IsleGround.ISLES[id]
	ok(IsleGround.on(id), "%s: chão natural ligado" % id)
	ok(world.layout.get_node_or_null(str(info["node"])) != null, "%s: chão natural montado" % id)
	var image := Image.load_from_file(ProjectSettings.globalize_path(info["dir"] + "chao.png"))
	var surface := Image.load_from_file(ProjectSettings.globalize_path(info["dir"] + "superficie.png"))
	ok(image.get_width() <= 4096 and image.get_height() <= 4096, "%s: imagem cabe em placas antigas" % id)
	var island: Dictionary = IsleLayout.tiles() if id == "isle" else FarIslesLayout.tiles(id)
	for tile: Vector2i in island:
		ok(catalog[tile]["theme"] == island[tile], "%s: tema do tile %s" % [id, tile])
		if not IsleGround.covers(tile):
			ok(island[tile] == "wood", "%s: só o píer fica fora da imagem %s" % [id, tile])
			continue
		# Onde Senu pisa (6 px para dentro da borda de colisão) há chão opaco.
		var bare := 0
		for corner: Vector2 in [Vector2.ZERO, Vector2(.4, .4), Vector2(-.4, .4), Vector2(.4, -.4), Vector2(-.4, -.4)]:
			var inner := Vector2(tile) + corner
			if not (catalog.has(Vector2i((inner + Vector2(.12, 0)).round())) and catalog.has(Vector2i((inner - Vector2(.12, 0)).round())) and catalog.has(Vector2i((inner + Vector2(0, .12)).round())) and catalog.has(Vector2i((inner - Vector2(0, .12)).round()))): continue
			if image.get_pixelv(Vector2i(Layout.iso(inner) - info["origin"])).a < .6: bare += 1
		ok(bare == 0, "%s: água sob os pés em %s (%d pontos)" % [id, tile, bare])
		# Onde Senu nada, encostado na borda de colisão, a areia seca já acabou (alfa cheio = chão). A face em pé da rocha
		# e a parede do lago (7 em superficie.png) ficam atrás de quem nada, como os paredões do Porto.
		for face: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if catalog.has(tile + face): continue
			var dry := 0
			for along: float in [-.4, -.2, 0.0, .2, .4]:
				var at := Vector2(tile) + Vector2(face) * .64 + Vector2(face.y, face.x) * along
				if catalog.has(Vector2i(at.round())): continue
				if catalog.has(Vector2i((at + Vector2(face.y, face.x) * .14).round())) or catalog.has(Vector2i((at - Vector2(face.y, face.x) * .14).round())): continue
				var spot := Vector2i(Layout.iso(at) - info["origin"])
				# superficie.png tem 1 px a cada 4: a face pode começar no vizinho.
				var wall := false
				if id != "isle":
					for near: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						wall = wall or roundi(surface.get_pixelv(spot / 4 + near).r * 255.0 / 32.0) == 7
				if image.get_pixelv(spot).a > .95 and not wall: dry += 1
			ok(dry == 0, "%s: Senu nadaria no chão em %s %s (%d pontos)" % [id, tile, face, dry])
	# As saídas da água continuam nos mesmos lugares e levam Senu ao chão.
	var exits := get_nodes_in_group("sea_ladders").filter(func(point): return IsleGround.isle_of(Vector2i(Layout.unproject(point.position).round())) == id)
	ok(exits.size() == exit_count, "%s: %d saídas na margem (%d)" % [id, exit_count, exits.size()])
	for point in exits:
		ok(point.label == "Sair pela areia", "nome da saída")
		Swim.start(world, point.water)
		ok(Swim.ladder_in_reach(world) == point, "saída ao alcance de quem nada em %s" % point.item_id)
		Sea.climb(world, point)
		var view: Node = world.player.get_meta("sea_transfer") if world.player.has_meta("sea_transfer") else null
		ok(view != null and view.state == "wade", "sai andando, sem pulo, em %s" % point.item_id)
		var tries := 0
		while world.sea_busy and tries < 240:
			await process_frame
			tries += 1
		ok(not world.sea_busy and world.player.visible and world.player.global_position.distance_to(point.global_position) < 12, "Senu sai pela areia em %s" % point.item_id)
		ok(catalog.has(Vector2i(Layout.unproject(world.player.global_position).round())), "em chão firme em %s" % point.item_id)


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1); return
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	world.hud.show_overlay("")
	var catalog := Layout.tile_catalog()
	var gone: Dictionary = {"isle": 5, "ibis": 4, "wreck": 5}
	for id: String in IsleGround.ISLES:
		await _isle(world, catalog, id, gone[id])
	for chunk in world.layout.get_children():
		if "coordinates" in chunk and str(chunk.name).begins_with("Ground_"):
			ok(not chunk.coordinates.any(func(tile): return IsleGround.covers(tile)), "piso antigo por baixo em %s" % chunk.name)
	var art: Node = world.layout.get_node("SeaLadders")
	ok(not art.spots.any(func(spot): return IsleGround.beach(spot["tile"])), "nenhuma escada desenhada na praia")
	# As plantas da margem não têm colisão e não tapam nada com que se mexe.
	var plants := get_nodes_in_group("isle_plants")
	ok(plants.size() >= 30, "papiros do Íbis (%d)" % plants.size())
	for plant: Node2D in plants:
		ok(plant.get_child_count() == 0 and not plant.is_in_group("world_obstacles"), "planta sem colisão")
		for item in get_nodes_in_group("interactables"):
			var d: Vector2 = item.global_position - plant.global_position
			ok(item.kind == "sea_ladder" or not (absf(d.x) < 26 and d.y < -2 and d.y > -58), "papiro tapa %s" % item.item_id)
	ok(Margem.sobre_margem(Vector2(12, 78)) and Margem.sobre_margem(Vector2(80, 65)) and Margem.sobre_margem(Vector2(45, 66)) and not Margem.sobre_margem(Vector2(30, 60)), "margem.gd responde pelas três ilhas")
	Arte3D2D.set_on("ilha_natural", false)
	ok(not IsleGround.on() and not IsleGround.beach(Vector2i(45, 70)), "chave desligada volta ao chão antigo")
	ok(IsleGround.on("ibis") and IsleGround.beach(Vector2i(12, 78)), "cada ilha tem a sua chave")
	Arte3D2D.set_on("ilha_ibis", false)
	Arte3D2D.set_on("ilha_recife", false)
	ok(not IsleGround.beach(Vector2i(12, 78)) and not IsleGround.beach(Vector2i(80, 65)) and not Margem.sobre_margem(Vector2(12, 78)), "Íbis e Recife voltam ao chão antigo")
	for key in ["ilha_natural", "ilha_ibis", "ilha_recife"]: Arte3D2D.set_on(key, true)
	print("ISLE_GROUND checks=", checks, " passed=", checks - failures.size(), " failures=", failures.slice(0, 8))
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
