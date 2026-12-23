extends SceneTree
## Vagas dos navios 2x (só leitura): para cada navio de cenário e cada vaga de navio mercante, procura a
## posição e a direção mais perto da de hoje em que o casco fica com o COSTADO PARALELO à borda do cais,
## com 6 a 12 px de água entre a linha d'água e o piso, e sem nenhuma parte do navio (pegada inteira no
## chão: vergas, remo, pontas) sobre terra. Escala 2x, ou 1,8x/1,7x se 2x não couber.
## Uso: godot --headless --path . --script res://tools/objetos_3d/vagas_navios.gd
## Saída: linhas "VAGA ..." e qa/objetos_3d/vagas_navios.json.

const Layout = preload("res://scripts/world/port_layout.gd")
const PIECES := "res://qa/objetos_3d/pecas_v3/"
const HEADINGS := ["ne", "n", "nw", "w", "sw", "s", "se", "e"]
## Para cada direção de borda do cais, as proas paralelas a ela.
const PARALLEL := {"desce": ["nw", "se"], "sobe": ["ne", "sw"]}
const SITES := {
	"cenario_8_5": Vector2(8, 5), "cenario_15_5.5": Vector2(15, 5.5), "cenario_37_13": Vector2(37, 13),
	"cenario_38_39": Vector2(38, 39), "recife_89.6_71.8": Vector2(89.6, 71.8),
	"mercante_embarcadouro": Vector2(29.5, 39.6), "mercante_cobre": Vector2(47.5, 45.2)}
const MIN_GAP := 6.0
const MAX_GAP := 12.0

var land_polys := []


func _init() -> void:
	# Chão de verdade: o piso construído (píeres, praças: tile_catalog) e a terra firme da costa.
	var floor := Layout.land_tiles().duplicate()
	floor.merge(Layout.tile_catalog())
	for tile in floor:
		land_polys.append([Vector2(tile), _diamond(Vector2(tile))])
	print("VAGA chao ", land_polys.size())
	var out := {}
	for site in SITES:
		out[site] = _search(site, SITES[site])
	var f := FileAccess.open(ProjectSettings.globalize_path("res://qa/objetos_3d/vagas_navios.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	quit()


func _diamond(tile: Vector2) -> PackedVector2Array:
	var c := Layout.iso(tile)
	var h := Vector2(32, 16) * Layout.WORLD_SCALE
	return PackedVector2Array([c + Vector2(-h.x, 0), c + Vector2(0, -h.y), c + Vector2(h.x, 0), c + Vector2(0, h.y)])


func _poly(meta: Dictionary, key: String, at: Vector2, scale: float, pivot: Vector2) -> PackedVector2Array:
	# Polígonos do Blender: px relativos ao pivô da renderização; o pivô do jogo é o meio do casco.
	var pts := PackedVector2Array()
	var source: Array = meta[key] if key == "chao_inteiro" else meta[key][0]
	for p in source:
		pts.append(at + (Vector2(p[0], p[1]) - pivot) * scale)
	return pts


func _pivot(meta: Dictionary) -> Vector2:
	var c := Vector2.ZERO
	for p in meta["foundations"][0]:
		c += Vector2(p[0], p[1])
	return (c / meta["foundations"][0].size()).round()


func _near_land(poly: PackedVector2Array) -> Array:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	box = box.grow(80)
	return land_polys.filter(func(l): return box.has_point(Layout.iso(l[0])))


func _overlaps(poly: PackedVector2Array, lands: Array) -> bool:
	for l in lands:
		if not Geometry2D.intersect_polygons(poly, l[1]).is_empty():
			return true
	return false


func _gap(poly: PackedVector2Array, lands: Array) -> float:
	var best := INF
	for l in lands:
		var d: PackedVector2Array = l[1]
		for i in poly.size():
			for j in d.size():
				var pts := Geometry2D.get_closest_points_between_segments(poly[i], poly[(i + 1) % poly.size()], d[j], d[(j + 1) % d.size()])
				best = minf(best, pts[0].distance_to(pts[1]))
	return best


## Proas paralelas à borda de cais mais próxima: terra ao lado em x do mapa → borda ao longo de y,
## que na tela sobe para a direita (ne/sw); terra em y → borda ao longo de x, desce (nw/se).
func _parallel_to(at: Vector2, lands: Array) -> Array:
	var here := Layout.unproject(at)
	var closest := Vector2.INF
	for l in lands:
		if (l[0] - here).length() < (closest - here).length():
			closest = l[0]
	if closest == Vector2.INF:
		return HEADINGS
	var d := closest - here
	return PARALLEL["sobe"] if absf(d.x) > absf(d.y) else PARALLEL["desce"]


func _search(site: String, tile: Vector2) -> Dictionary:
	var origin := Layout.iso(tile)
	var best := {}
	for scale in [1.0, 0.9, 0.85]:
		for heading in HEADINGS:
			var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIECES + "navio_%s_enrolada_cheio.json" % heading))
			if not meta.has("chao_inteiro"):
				continue
			var pivot := _pivot(meta)
			for dy in range(-6, 7):
				for dx in range(-8, 9):
					var at := origin + Vector2(dx * 8, dy * 4)
					var whole := _poly(meta, "chao_inteiro", at, scale, pivot)
					var lands := _near_land(whole)
					if _overlaps(whole, lands):
						continue
					var hull := _poly(meta, "foundations", at, scale, pivot)
					var gap := _gap(hull, lands)
					var parallel: bool = heading in _parallel_to(at, lands)
					var docks := gap >= MIN_GAP and gap <= MAX_GAP
					var cost := at.distance_to(origin) + (0.0 if docks else 400.0) + (0.0 if parallel else 200.0)
					if best.is_empty() or cost < best["custo"]:
						best = {"direcao": heading, "escala": 2.0 * scale, "desloca_px": [at.x - origin.x, at.y - origin.y],
							"folga_px": snappedf(gap, .1), "encosta": docks, "custo": cost}
		if not best.is_empty() and best["encosta"]:
			break
	print("VAGA %s %s" % [site, best])
	return best
