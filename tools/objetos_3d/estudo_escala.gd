extends SceneTree
## Estudo de espaço (só leitura): até quanto cada casa/armazém e cada barco do Porto pode crescer sem
## encostar em rota, porta, transição, NPC, item, mecanismo, totem, canteiro, árvore ou outra peça.
## Uso: godot --headless --path . --script res://tools/objetos_3d/estudo_escala.gd -- --qa
## Saída: linhas "ESCALA ..." no console e qa/objetos_3d/estudo_escala.json.

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Art = preload("res://scripts/world/port_art.gd")
const STEPS := [1.0, 1.1, 1.2, 1.25, 1.3, 1.4, 1.5, 1.6, 1.75, 2.0]
const CLEAR := 10.0       # folga de um corpo (Senu tem 5 px de raio) em volta de pontos
const ROUTE_CLEAR := 14.0 # a rota principal precisa de uma passagem
const BUILDINGS := ["warehouse", "grand_warehouse"]

var world: Node


func _init() -> void:
	_run.call_deferred()


func _props(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is PortProp:
			out.append(child)
		_props(child, out)


func _global_polys(prop: PortProp) -> Array:
	var out := []
	for poly in prop.foundation_polygons():
		var g := PackedVector2Array()
		for p in poly:
			g.append(prop.to_global(p))
		out.append(g)
	return out


func _scaled(poly: PackedVector2Array, pivot: Vector2, f: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(pivot + (p - pivot) * f)
	return out


func _near_poly(point: Vector2, poly: PackedVector2Array, clear: float) -> bool:
	if Geometry2D.is_point_in_polygon(point, poly):
		return true
	for i in poly.size():
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, poly[i], poly[(i + 1) % poly.size()])) < clear:
			return true
	return false


func _seg_hits(a: Vector2, b: Vector2, poly: PackedVector2Array, clear: float) -> bool:
	if Geometry2D.is_point_in_polygon(a, poly) or Geometry2D.is_point_in_polygon(b, poly):
		return true
	for i in poly.size():
		var c := poly[i]
		var d := poly[(i + 1) % poly.size()]
		if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
			return true
		var p := Geometry2D.get_closest_points_between_segments(a, b, c, d)
		if p[0].distance_to(p[1]) < clear:
			return true
	return false


func _obstacles(skip: Node) -> Dictionary:
	var points := []   # [pos, label]
	for node in get_nodes_in_group("interactables"):
		if node is Node2D and node != skip:
			var k: String = str(node.get("kind"))
			var label := "porta" if k == "door" else ("totem" if k in ["totem", "tower"] else "item/mecanismo:" + k)
			points.append([node.global_position, label])
	for node in get_nodes_in_group("townsfolk"):
		points.append([node.global_position, "NPC"])
		var stops = node.get("stops")
		if stops is Array:
			for stop in stops:
				points.append([stop["at"], "parada de NPC"])
				var path = stop.get("path")
				if path is PackedVector2Array:
					for q in path:
						points.append([q, "caminho de NPC"])
	for key in Layout.MARKERS:
		points.append([Layout.iso(Layout.MARKERS[key]), "marcador/transição:" + str(key)])
	for key in Layout.GATES:
		var gate = Layout.GATES[key]
		if gate is Vector2:
			points.append([Layout.iso(gate), "portão:" + str(key)])
		elif gate is Dictionary and gate.has("tile"):
			points.append([Layout.iso(gate["tile"]), "portão:" + str(key)])
	for node in get_nodes_in_group("sea_ladders"):
		points.append([node.global_position, "escada do mar"])
	for node in get_nodes_in_group("moor_posts"):
		points.append([node.global_position, "cabeço"])
	return {"points": points}


func _route() -> Array:
	var out := []
	var wps: Array = Layout.MAIN_ROUTE_WAYPOINTS
	for i in wps.size() - 1:
		out.append([Layout.iso(wps[i]), Layout.iso(wps[i + 1])])
	return out


func _blocker(polys: Array, obst: Dictionary, others: Array, route: Array) -> String:
	for poly in polys:
		for seg in route:
			if _seg_hits(seg[0], seg[1], poly, ROUTE_CLEAR):
				return "rota principal"
		for item in obst["points"]:
			if _near_poly(item[0], poly, CLEAR):
				return item[1]
		for other in others:
			for op in other[1]:
				if not Geometry2D.intersect_polygons(poly, op).is_empty():
					return ("árvore" if other[0].kind == "palm" else "peça:" + other[0].kind)
	return ""


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE needs -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 4:
		await process_frame
	var props := []
	_props(world, props)
	var route := _route()
	var all_polys := []
	for p in props:
		if p.kind != "reeds":
			all_polys.append([p, _global_polys(p)])
	var rows := []
	var counts := {}
	for prop in props:
		if not prop.kind in BUILDINGS:
			continue
		var base := _global_polys(prop)
		var others := all_polys.filter(func(o): return o[0] != prop)
		var obst := _obstacles(null)
		# Conflitos que já existem hoje não contam (porta da própria casa, rota encostada etc.).
		var already := _blocker(base, obst, others, route)
		var best := 1.0
		var stop := ""
		for f in STEPS:
			if f == 1.0:
				continue
			var polys := base.map(func(q): return _scaled(q, prop.global_position, f))
			var why := _blocker(polys, obst, others, route)
			if why != "" and why != already:
				stop = why
				break
			best = f
		var tile := Layout.unproject(prop.global_position)
		rows.append({"tipo": prop.kind, "tile": [snappedf(tile.x, .25), snappedf(tile.y, .25)], "cabe": best, "impede": stop, "hoje": already})
		counts[stop if stop != "" else "(nada até 2x)"] = counts.get(stop if stop != "" else "(nada até 2x)", 0) + 1
		print("ESCALA casa %s (%.2f, %.2f) cabe=%.2f impede=%s hoje=%s" % [prop.kind, tile.x, tile.y, best, stop, already])
	# Barcos de cenário (sem pegada): elipse do casco na água; não pode encostar em terra nem em outro barco.
	var boats := props.filter(func(p): return p.kind == "boat")
	for boat in boats:
		var ext: Vector2 = Art.prop_extent("boat")
		var best := 1.0
		var stop := ""
		for f in STEPS:
			if f == 1.0:
				continue
			var hull := PackedVector2Array()
			for k in 16:
				var a := k * TAU / 16
				hull.append(boat.global_position + Vector2(cos(a) * ext.x * .45 * f, sin(a) * ext.x * .2 * f - ext.x * .1 * f))
			var why := ""
			for q in hull:
				var t := Vector2i((Layout.unproject(q) + Vector2(.5, .5)).floor())
				if Layout.is_land(t):
					why = "cais/terra"
					break
			if why == "":
				for other in boats:
					if other != boat and other.global_position.distance_to(boat.global_position) < ext.x * .45 * f * 2:
						why = "outro barco"
						break
			if why == "":
				for item in _obstacles(null)["points"]:
					if _near_poly(item[0], hull, CLEAR):
						why = item[1]
						break
			if why != "":
				stop = why
				break
			best = f
		var tile := Layout.unproject(boat.global_position)
		rows.append({"tipo": "boat", "tile": [snappedf(tile.x, .25), snappedf(tile.y, .25)], "cabe": best, "impede": stop})
		print("ESCALA barco (%.2f, %.2f) cabe=%.2f impede=%s" % [tile.x, tile.y, best, stop])
	for ship in get_nodes_in_group("trade_ships"):
		var berth: Vector2 = ship.arrive[ship.arrive.size() - 1]
		var tile := Layout.unproject(berth)
		# Casco 2x na vaga: elipse do navio de hoje (atlas boat) dobrada; conta terra e o que houver por perto.
		var ext: Vector2 = Art.prop_extent("boat")
		for f in [1.0, 1.5, 2.0]:
			var land := 0
			var near := {}
			for k in 24:
				var a := k * TAU / 24
				var q := berth + Vector2(cos(a) * ext.x * .45 * f, sin(a) * ext.x * .2 * f - ext.x * .1 * f)
				if Layout.is_land(Vector2i((Layout.unproject(q) + Vector2(.5, .5)).floor())):
					land += 1
			for item in _obstacles(null)["points"]:
				if item[0].distance_to(berth) < ext.x * .5 * f + 30:
					near[item[1]] = near.get(item[1], 0) + 1
			print("ESCALA navio %s vaga (%.2f, %.2f) x%.1f pontos_em_terra=%d/24 perto=%s" % [ship.ship_id, tile.x, tile.y, f, land, near])
	print("ESCALA resumo ", counts, " casas=", rows.filter(func(r): return r["tipo"] in BUILDINGS).size())
	var f := FileAccess.open(ProjectSettings.globalize_path("res://qa/objetos_3d/estudo_escala.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f.close()
	quit()
