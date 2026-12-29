extends SceneTree
## Escolhe onde ficam os postes de scripts/world/street_lamps.gd e imprime a lista POSTS.
## Uso: godot --headless --path . --script res://tools/noite/escolher_postes.gd -- --qa
## Só imprime; a lista é colada à mão, para o mapa não mudar sozinho.

const Layout = preload("res://scripts/world/port_layout.gd")
const Dressing = preload("res://scripts/world/port_dressing.gd")
const Life = preload("res://scripts/world/port_life_catalog.gd")
const Houses = preload("res://scripts/world/house_catalog.gd")
const Travellers = preload("res://scripts/world/viajantes_norte.gd")
const Lamps = preload("res://scripts/world/street_lamps.gd")
## Peça de cada bairro; os lugares fechados e a arena do Porteiro ficam de fora.
const PIECES := {
	"hub": "jard_lampiao", "p1": "merc_tocha", "market": "merc_tocha", "p2": "merc_tocha", "bridge": "carav_lanterna", "p3": "merc_tocha",
	"lower_dock": "carav_lanterna", "garden": "jard_lampiao", "p4": "merc_tocha", "aqueduct": "carav_lanterna", "pilgrim": "carav_lanterna",
	"bellcourt": "merc_tocha", "scriptorium": "merc_tocha", "caravan": "carav_lanterna", "kilns": "merc_tocha", "salt_road": "carav_lanterna",
	"beacon": "merc_tocha", "oracle": "merc_tocha", "reservoir": "jard_lampiao", "copper_dock": "carav_lanterna", "cistern": "carav_lanterna",
	"sluice": "carav_lanterna", "cloister": "jard_lampiao",
}
## Distância mínima entre duas luzes, em tiles.
const SPACING := 3.9
## No meio de um largo, só onde a luz da borda não chega e com folga para passar dos dois lados.
const MIDDLE_SPACING := 4.4
const MIDDLE_ROOM := 34.0
const ROOM_FOR_FOLK := 1.1
const WAY_ROOM := 1.7


class ProbeWorld extends "res://scripts/world/port_demo.gd":
	func _exit_to_desktop() -> void: pass


func _init() -> void:
	_run.call_deferred()


func _crowded(at: Vector2, placed: Array) -> bool:
	var point := Layout.iso(at)
	for polygon: PackedVector2Array in placed:
		for index in range(polygon.size()):
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, polygon[index], polygon[(index + 1) % polygon.size()])) < MIDDLE_ROOM: return true
	return false


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		push_error("Use -- --qa.")
		quit(1)
		return
	var world := ProbeWorld.new()
	root.add_child(world)
	await process_frame
	var site := Dressing._site()
	var lit: Array[Vector2] = []
	var avoid: Array[Vector2] = []
	for node in world.actors.get_children():
		if node.is_in_group("street_lamps"):
			continue
		if node is PortProp and node.kind == "torch":
			lit.append(Layout.unproject(node.position))
		if node is PortProp and node.solid:
			site["placed"].append_array(Dressing._ground_of(node))
		elif "_feet" in node:
			for polygon in node._feet:
				site["placed"].append(Transform2D(0, node.position) * polygon)
		if node is PortInteractable and node.kind != "townsfolk":
			avoid.append(Layout.unproject(node.position))
	# Estradas dos viajantes do norte: a faixa inteira fica livre.
	var road := PackedVector2Array()
	for travellers in world.find_children("*", "", true, false).filter(func(node): return node.get_script() == Travellers):
		for path in travellers.estradas.values():
			travellers._preparar(path)
			for step in range(0, int(path.fim), 8):
				for side in [0.0, 12.0, -12.0, 22.0, -22.0]: road.append(path.no(float(step), side * path.aberta(float(step))))
	print("pontos de estrada ", road.size())
	for folk in Life.TOWNSFOLK:
		for stop in folk.get("route", []):
			avoid.append(stop[0])
	for id in Houses.HOUSES:
		avoid.append(Houses.HOUSES[id]["door"])
		avoid.append(Houses.HOUSES[id]["outside"])
	var candidates := []
	for room in Layout.ROOMS:
		if not PIECES.has(room["id"]):
			continue
		var rect := Rect2(room["rect"])
		var from := rect.position - Vector2(.5, .5) + Vector2(.35, .35)
		var to := rect.end - Vector2(.5, .5) - Vector2(.35, .35)
		var x := from.x
		while x <= to.x:
			for y in [from.y, to.y]: candidates.append([Vector2(x, y), PIECES[room["id"]]])
			x += .3
		var y := from.y
		while y <= to.y:
			for side in [from.x, to.x]: candidates.append([Vector2(side, y), PIECES[room["id"]]])
			y += .3
		for inner_x in range(int(rect.size.x) - 4):
			for inner_y in range(int(rect.size.y) - 4):
				candidates.append([rect.position + Vector2(inner_x + 2, inner_y + 2), PIECES[room["id"]], true])
	var free := []
	for candidate: Array in candidates:
		var at: Vector2 = candidate[0]
		if avoid.any(func(spot): return spot.distance_to(at) < ROOM_FOR_FOLK):
			continue
		# Bocas de passagem: nenhum poste no vão nem logo na saída dele.
		if Layout.CONNECTORS.any(func(way): return Rect2(Vector2(way["rect"].position) - Vector2(.5, .5), way["rect"].size).grow(WAY_ROOM).has_point(at)):
			continue
		var foot := Layout.iso(at)
		var on_road := false
		for point in road:
			if point.distance_squared_to(foot) < 400.0:
				on_road = true
				break
		if on_road:
			continue
		var base := PackedVector2Array()
		for point in Lamps.BASE: base.append(point * 1.6 + Layout.iso(at))
		var ground: Array[PackedVector2Array] = [base]
		var middle: bool = candidate.size() > 2
		if middle and (avoid.any(func(spot): return spot.distance_to(at) < 1.6) or _crowded(at, site["placed"])):
			continue
		if Dressing._fits(ground, site):
			free.append(candidate)
	print("candidatos ", candidates.size(), " livres ", free.size(), " luzes ", lit.size())
	var chosen := []
	while true:
		# O livre mais longe de qualquer luz: preenche os trechos escuros primeiro.
		var best := []
		var gap := 0.0
		for candidate: Array in free:
			var nearest := INF
			for light in lit: nearest = minf(nearest, light.distance_to(candidate[0]))
			if nearest > maxf(gap, MIDDLE_SPACING if candidate.size() > 2 else SPACING):
				gap = nearest
				best = candidate
		if best.is_empty():
			break
		lit.append(best[0])
		chosen.append(best)
	print("const POSTS := [")
	for post in chosen: print("\t[Vector2(%.2f, %.2f), \"%s\"]," % [post[0].x, post[0].y, post[1]])
	print("]")
	print("total ", chosen.size())
	quit()
