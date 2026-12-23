extends SceneTree
## Árvores 3D+2D: tabela fixa, colisão igual à da palmeira v7, base no chão, copa transparente e volta ao v7.
const Main = preload("res://scenes/boot/main.tscn")
const Arvores = preload("res://scripts/world/arvores_3d.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const IsleGround = preload("res://scripts/world/isle_ground.gd")
const Art = preload("res://scripts/world/port_art.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func ok(value: bool, what: String) -> void:
	checks += 1
	if not value: failures.append(what)

func _all(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		_all(c, out)

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1); return
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	var all: Array = []
	_all(world, all)
	var palms := all.filter(func(c): return Arvores.replaces(c))
	var places: Dictionary = Arvores.data().get("lugares", {})
	ok(palms.size() == places.size(), "tabela cobre todas as palmeiras (%d de %d)" % [places.size(), palms.size()])
	var catalog := Layout.tile_catalog()
	var new := 0
	var special := 0
	var plants := 0
	var kinds := {}
	var v7 := Art.footprint("palm")
	for p in palms:
		var e: Dictionary = Arvores.entry(p)
		ok(not e.is_empty(), "sem lugar na tabela: %s" % p.global_position)
		if e.is_empty(): continue
		var base: Node2D = p.get_node_or_null("BaseArvore")
		ok(base != null and base.z_index == -1 and base.top_level, "base sob a árvore %s" % p.global_position)
		var tile := Vector2i(Layout.unproject(p.global_position).round())
		ok(not catalog.has(tile) or catalog[tile]["theme"] != "wood", "árvore na madeira %s" % tile)
		if not catalog.has(tile) or catalog[tile]["theme"] in ["mosaic", "garden", "aqueduct"]:
			ok(str(e["base"]) != "", "pedra sem base %s" % tile)
		if IsleGround.paints(tile):
			ok(str(e["base"]).begins_with("relva") or str(e["base"]).begins_with("monte") or str(e["piso"]) == "grama_laje", "canteiro na grama da ilha %s" % tile)
		var laje: bool = str(e["piso"]).ends_with("_laje") or e["piso"] in ["garden", "mosaic", "aqueduct", "terra_jardim"]
		ok(p.kind == "driftwood" or not laje or not str(e["base"]).begins_with("monte"), "%s nasce da pedra %s" % [p.kind, tile])
		plants += int(not p.kind in Arvores.TREES)
		new += int(not p._arvore.is_empty())
		ok(not p._arvore.is_empty() and Arvores.data()["variantes"].has(e["arvore"]), "árvore antiga em %s" % tile)
		kinds[e["arvore"]] = int(kinds.get(e["arvore"], 0)) + 1
		if e["arvore"] in ["sicomoro", "acacia"]:
			special += 1
			ok(Layout.room_at(p.global_position) in ["garden", "isle", "ibis", "wreck"], "%s fora do Jardim e das ilhas" % e["arvore"])
		if p is PortProp and p.kind == "palm":
			ok(p.foundation_polygons() == ([v7] as Array[PackedVector2Array]) or p.mirror, "colisão da palmeira mudou %s" % tile)
	ok(new == palms.size(), "todas trocadas (%d de %d)" % [new, palms.size()])
	ok(special == 8, "sicômoro e acácia em 8 pontos (%d)" % special)
	ok(kinds.size() == 28, "as 14 árvores e as 14 plantas aparecem (%d)" % kinds.size())
	ok(plants == 30, "30 arbustos, juncos e troncos (%d)" % plants)
	for p in palms:
		if p is PortProp or not str(Arvores.entry(p).get("arvore", "")).begins_with("juncos"): continue
		world.player.global_position = p.global_position + Vector2(4, -20)
		p._process(.5)
		ok(p.modulate.a < .5, "junco fica transparente")
		world.player.global_position = p.global_position + Vector2(0, 40)
		p._process(.5)
		ok(p.modulate.a == 1.0, "junco volta a ficar opaco")
		break
	# Copa transparente quando Senu passa atrás.
	for p in palms:
		if Arvores.entry(p).get("arvore", "") != "sicomoro" or not p is PortProp: continue
		world.player.global_position = p.global_position + Vector2(20, -60)
		p._opacity = 1.0
		p._visibility_tick = 1.0
		p._process(.5)
		ok(p._opacity < .5, "sicômoro fica transparente")
		world.player.global_position = p.global_position + Vector2(0, 40)
		p._visibility_tick = 1.0
		p._process(.5)
		ok(p._opacity == 1.0, "sicômoro volta a ficar opaco")
	# Chave desligada: tudo como antes.
	Arte3D2D.set_on("arvores", false)
	Arvores.reset()
	var old := PortProp.new()
	old.kind = "palm"
	old.position = palms[0].global_position
	root.add_child(old)
	ok(old._arvore.is_empty() and old.get_node_or_null("BaseArvore") == null, "chave desligada volta ao v7")
	Arte3D2D.set_on("arvores", true)
	Arvores.reset()
	print("ARVORES_3D checks=", checks, " passed=", checks - failures.size(), " novas=", new, " tipos=", kinds, " failures=", failures.slice(0, 8))
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)