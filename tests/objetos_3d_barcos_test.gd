extends SceneTree
## Barcos 3D com textura (scripts/world/objetos_3d.gd), no mundo real em --qa:
## - nenhum barco parado (navios do cais, navios mercantes atracados) tem parte da pegada inteira no chão
##   (piso do cais ou terra): casco, vergas, remo, proa e popa ficam sobre a água;
## - atracado, encosta pelo costado: 6 a 12 px de água entre a linha d'água e o piso, com a proa
##   paralela a um eixo do mapa (as bordas do cais);
## - nenhum tampa a vaga do barco do Senu;
## - todos têm a água nova (shader do casco 2x, perfil da quilha e anéis animados);
## - o casco do barco do Senu tem as 16 direções nas duas camadas.
## Uso: godot --headless --path . --script res://tests/objetos_3d_barcos_test.gd -- --qa

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const Margem = preload("res://scripts/world/margem.gd")
const Sea = preload("res://scripts/world/sea.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _floor_hits(points: PackedVector2Array, at: Vector2) -> int:
	var hits := 0
	for p in points:
		if Objetos3D.over_floor(p + at):
			hits += 1
	return hits


## O barco pequeno tem a corda até o poste ou o cais (Line2D parada, com barriga).
func _rope(label: String, node: Node) -> void:
	var rope: Line2D = node.get_node_or_null("Amarra")
	check(rope != null and rope.points.size() == 3, "%s: amarrado com corda até o poste ou o cais" % label)


## Confere um navio parado desenhado com a arte `name` e o pivô em `at` (px do mundo).
func _moored(label: String, name: String, at: Vector2, must_dock: bool, afasta := 0.0) -> void:
	var item := Objetos3D.entry(name)
	check(not item.is_empty(), "%s: arte %s instalada" % [label, name])
	if item.is_empty():
		return
	var whole := Objetos3D._sampled(name, "chao", 0.0)
	check(_floor_hits(whole, at) == 0, "%s: nada do navio (pegada inteira) fica sobre o piso do cais" % label)
	if must_dock:
		check(_floor_hits(Objetos3D._sampled(name, "chao", Objetos3D.GAP_MIN), at) == 0, "%s: %d px de água também na popa, na proa e no remo" % [label, int(Objetos3D.GAP_MIN)])
	check(not Objetos3D._blocks_senu(whole, at), "%s: não tampa a vaga do barco do Senu" % label)
	if must_dock:
		# navio_<proa>_..., barco_<tipo>_<proa>
		var heading := name.get_slice("_", 2) if name.begins_with("barco_") else name.get_slice("_", 1)
		check(heading in ["ne", "sw", "nw", "se"], "%s: atracado com o costado paralelo a um eixo do mapa (%s)" % [label, heading])
		var near := Objetos3D._sampled(name, "linha_dagua", Objetos3D.GAP_MIN)
		# Barco pequeno: encosta de lado ("lado") ou pela ponta ("ponta", a balsa de travessia).
		var mode := Objetos3D.small_mode(name)
		var far := Objetos3D._contact(name, heading, mode == "ponta") if mode != "" else Objetos3D._broadside(Objetos3D._sampled(name, "linha_dagua", Objetos3D.GAP_MAX), heading)
		# Navio da cena do cais (cais_vivo.gd): fica `afasta` px mais longe, para a prancha.
		var desvio := Vector2.ZERO
		if afasta > 0.0:
			for lado in [Objetos3D.heading_vector(heading).orthogonal(), -Objetos3D.heading_vector(heading).orthogonal()]:
				if _floor_hits(far, at + lado * afasta) > 0:
					desvio = lado * afasta
		check(_floor_hits(near, at) == 0, "%s: pelo menos %d px de água entre o casco e o cais" % [label, int(Objetos3D.GAP_MIN)])
		check(_floor_hits(far, at + desvio) > 0, "%s: o %s encosta no cais a até %d px" % [label, "ponta" if mode == "ponta" else "costado", int(Objetos3D.GAP_MAX + desvio.length())])
		if mode != "":
			# Nenhuma parte (casco, vara, remos, cabo) toca areia, margem, água rasa, tablado ou ponte, com 2 px de
			# folga; e quem encosta é um cais de verdade (tablado ou pedra), não a praia.
			var touched := 0
			for p in Objetos3D._sampled(name, "chao", 2.0):
				if Objetos3D.over_floor(p + at) or Margem.tipo(p + at) == Margem.AGUA_RASA:
					touched += 1
			check(touched == 0, "%s: nada do barco pequeno toca areia, água rasa, tablado ou ponte (%d pontos)" % [label, touched])
			var quay := false
			for q in far:
				quay = quay or Objetos3D.over_quay(q + at)
			check(quay, "%s: amarrado junto a um cais de madeira ou pedra, não na praia" % label)
			if mode == "lado":
				check(Objetos3D._broadside_touch(far, at, heading), "%s: o cais encosta no costado da proa à popa, de um lado só (paralelo à borda)" % label)
		# Ângulo: o chão que o costado encosta fica de lado (perpendicular à proa), não na proa nem na popa.
		var touch := Vector2.ZERO
		var n := 0
		for q in far:
			if Objetos3D.over_floor(q + at):
				touch += q
				n += 1
		if n > 0 and mode != "lado":   # barco pequeno de lado: conferido acima (_broadside_touch)
			# Barco pequeno: o costado fica a poucos px do meio do casco, então mede do meio (média do costado
			# dos dois lados) e não do pivô, que fica 6 px abaixo dele; o navio grande segue medido do pivô.
			var middle := Vector2.ZERO
			if name.begins_with("barco_") and mode != "ponta":
				for q in far:
					middle += q
				middle /= far.size()
			var side := Layout.unproject(at + touch / n) - Layout.unproject(at + middle)
			var along_x := heading in ["nw", "se"]   # proa ao longo do eixo x do mapa: o cais fica em y
			if mode == "ponta":
				along_x = not along_x   # pela ponta: o cais fica na direção da proa
			var ratio := absf(side.y) / maxf(absf(side.x), .001) if along_x else absf(side.x) / maxf(absf(side.y), .001)
			check(ratio >= 2.0, "%s: casco paralelo à borda do cais (desvio %.0f°)" % [label, rad_to_deg(atan(1.0 / maxf(ratio, .001)))])
	_sprite_over_floor(label, name, at)


## A arte inteira (casco, mastro, vela, remo) não pode cobrir chão que esteja na FRENTE do navio: o píer
## na frente seria desenhado por baixo dele. Chão atrás (acima na tela) pode ficar escondido pela vela.
func _sprite_over_floor(label: String, name: String, at: Vector2) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(Objetos3D.DIR + name + ".png"))
	var item := Objetos3D.entry(name)
	if image == null or item.is_empty():
		check(false, "%s: arte legível para medir a silhueta" % label)
		return
	var pivot := Vector2(item["pivot"])
	var bad := 0
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			if image.get_pixel(x, y).a < .5:
				continue
			var world := at + Vector2(x, y) - pivot
			if world.y <= at.y:
				continue
			if Objetos3D.over_floor(world):
				bad += 1
	check(bad == 0, "%s: nenhuma parte da arte cobre o cais na frente do navio (%d px)" % [label, bad * 4])


func _water(label: String, node: Node2D) -> void:
	var material := node.material as ShaderMaterial
	check(material != null and material.shader == Objetos3D.WATER_SHADER, "%s: shader da água do casco 2x" % label)
	if material != null:
		check(material.get_shader_parameter("hull_bottom") is Texture2D, "%s: perfil da quilha na água" % label)
		check(float(material.get_shader_parameter("columns")) >= 256.0, "%s: perfil na largura da arte nova" % label)
	var rings := node.get_node_or_null("ObjetosAgua")
	check(rings != null and rings.is_processing(), "%s: anéis de espuma animados" % label)


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		push_error("objetos_3d_barcos_test requires -- --qa")
		quit(1)
		return
	var world = MainScene.instantiate()
	root.add_child(world)
	current_scene = world
	await physics_frame
	await physics_frame
	check(world.store.path.begins_with("user://qa/"), "o teste nunca usa o save real")
	# Com --objetos-antigos este teste não se aplica (a volta ao antigo é conferida em tests/bairros_3d_test.gd).
	if "--objetos-antigos" in OS.get_cmdline_user_args() or "--arte-antiga" in OS.get_cmdline_user_args():
		print("OBJETOS_3D_BARCOS desligado por --objetos-antigos: nada a conferir")
		quit(0)
		return
	check(Objetos3D.on(), "a arte nova dos barcos está ligada e instalada")
	# Vagas gravadas no projeto: a assinatura tem de bater com o chão, as margens e a arte de agora.
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(Objetos3D.VAGAS_FILE)) if FileAccess.file_exists(Objetos3D.VAGAS_FILE) else null
	check(saved is Dictionary and str(saved.get("assinatura", "")) == Objetos3D.signature(),
		"vagas.json do projeto em dia (senão: tools/objetos_3d/gravar_vagas.gd -- --qa)")
	for i in 4:
		await process_frame
	var boats := 0
	for node in world.actors.get_children():
		if node is PortProp and node.kind == "boat":
			boats += 1
			var art := Objetos3D.boat_art(node)
			var label := "barco do cais em %s" % str(Layout.unproject(node.position).snapped(Vector2(.1, .1)))
			if art[0] == "":
				check(false, "%s: barco pequeno sem vaga em água funda junto ao cais (vaga vazia)" % label)
				continue
			_moored(label, art[0], node.global_position + art[1], art[0] != "navio_encalhado")
			if art[0].begins_with("barco_"):
				# Desenhado no filho BarcoArte, posto na vaga: a profundidade é a da vaga, não a do nó.
				var arte: Node2D = node.get_node_or_null("BarcoArte")
				check(arte != null and arte.position == art[1] + Vector2(0, Objetos3D.SORT_PEQUENO), "%s: barco pequeno desenhado na vaga (BarcoArte)" % label)
				check(node.y_sort_enabled, "%s: o nó ordena os filhos pela vaga (y-sort)" % label)
				if arte != null:
					_water(label, arte)
					_rope(label, arte)
			else:
				_water(label, node)
			if art[0].begins_with("barco_"):
				var extra: Node2D = node.get_node_or_null("BarcoExtra")
				if Objetos3D.PEQUENOS.values().any(func(spec): return spec.has("extra") and str(spec["arte"]) == art[0].get_slice("_", 1)):
					check(extra != null, "%s: o segundo barco pequeno está no cais" % label)
				if extra != null:
					_moored(label + " (barco extra)", str(extra.get_meta("arte")), node.global_position + Vector2(extra.get_meta("shift")), true)
					check(extra.position == Vector2(extra.get_meta("shift")) + Vector2(0, Objetos3D.SORT_PEQUENO), "%s: barco extra desenhado na vaga dele" % label)
					_water(label + " (barco extra)", extra)
					_rope(label + " (barco extra)", extra)
	check(boats >= 5, "os barcos do cais estão no mapa (%d)" % boats)
	for ship in get_nodes_in_group("trade_ships"):
		for i in 4000:
			if ship.state == "docked":
				break
			ship.advance(.25)
		check(ship.state == "docked", "%s atraca" % ship.ship_id)
		check(ship.heading == ship.berth_heading and not ship.berth_heading.is_empty(), "%s fica de lado na vaga lida do cais" % ship.ship_id)
		_moored(ship.ship_id, Objetos3D.trade_art("docked", ship.heading), ship.global_position, true, ship.afasta)
		ship.queue_redraw()
		await process_frame
		_water(ship.ship_id, ship)
	var casco := Objetos3D.casco_senu()
	for layer in ["fundo", "borda"]:
		var ok := 0
		for d in 16:
			if (casco.get(layer, {}).get(str(d), []) as Array).size() == 6:
				ok += 1
		check(ok == 16, "casco do barco do Senu: camada %s nas 16 direções (%d)" % [layer, ok])
	print("OBJETOS_3D_BARCOS %d verificações, %d falhas" % [checks, failures.size()])
	for failure in failures:
		print("FALHA ", failure)
	quit(1 if failures.size() > 0 else 0)
