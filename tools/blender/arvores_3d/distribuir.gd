extends SceneTree
## Gera assets/world/arvores_3d_v1/arvores.json: qual desenho e qual base vai em cada árvore, arbusto, junco e tronco. Sem sorteio.
## Rode de novo sempre que o mapa mudar (casa, navio, piso ou árvore de lugar); depois rode tests/arvores_3d_test.gd.
## Uso: godot --headless --path . -s res://tools/blender/arvores_3d/distribuir.gd -- --qa
const Main = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Arvores = preload("res://scripts/world/arvores_3d.gd")
const IsleGround = preload("res://scripts/world/isle_ground.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
var _superficies := {}
const BASES := ["canteiro_a", "canteiro_b", "canteiro_g", "quebrada_a", "quebrada_b", "quebrada_g", "monte_a", "monte_b", "monte_c", "canteiro_m", "canteiro_l", "quebrada_p", "quebrada_q", "monte_p", "monte_q", "monte_t", "relva_a", "relva_b", "relva_g", "relva_p", "relva_q"]
const RAIO := {"canteiro_a": 31, "canteiro_b": 25, "canteiro_g": 41, "canteiro_m": 34, "canteiro_l": 39, "quebrada_a": 29, "quebrada_b": 29, "quebrada_g": 42, "monte_a": 21, "monte_b": 21, "monte_c": 24, "quebrada_p": 24, "quebrada_q": 24, "monte_p": 18, "monte_q": 18, "monte_t": 22, "relva_a": 22, "relva_b": 22, "relva_g": 32, "relva_p": 17, "relva_q": 17}
## Arbustos, juncos e troncos: desenhos possíveis e a caixa do desenho antigo (o que ele já cobria).
const PLANTAS := {"bush_a": ["arbusto_a", "arbusto_b", "arbusto_c", "arbusto_d"], "bush_b": ["florido_a", "florido_b", "florido_c", "florido_d"],
	"reeds": ["juncos_a", "juncos_b", "juncos_c", "juncos_d"], "driftwood": ["tronco_a", "tronco_b"]}
const ANTIGAS := {"bush_a": [-15, -21, 15, 2], "bush_b": [-15, -21, 15, 2], "reeds": [-19, -43, 19, 2], "driftwood": [-19, -15, 19, 2]}
const PERIOD := 8
const V7 := [-42, -98, 42, 2]
## Pontos de sicômoro e acácia escolhidos à mão (tile da peça); o resto são tamareiras.
const FIXAS := {Vector2(12, 21): "sicomoro", Vector2(12, 29): "acacia", Vector2(18, 28): "sicomoro", Vector2(21, 21): "acacia",
	Vector2(46.4, 70.4): "sicomoro", Vector2(43.4, 66.2): "acacia", Vector2(17.8, 78.2): "acacia", Vector2(86, 66.4): "acacia",
	Vector2(48.6, 72.2): "jovem", Vector2(40.4, 73.6): "jovem_b", Vector2(61.4, 32.4): "seca_b"}
const TAMAREIRAS := ["tamareira", "inclinada_b", "seca", "tamareira_dupla", "alta_b", "jovem", "tamareira_b", "seca_b", "tamareira_dupla_b", "inclinada", "alta", "jovem_b"]
var VARIANTES: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Arvores.DIR + "variantes.json"))
func _initialize() -> void:
	_run.call_deferred()

func _all(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		_all(c, out)

## Quantas peças a copa cobre a mais que a palmeira v7 cobria. Na terra só contam as interativas.
func _covers(g: Vector2, tree: String, others: Array, all_props: bool, old: Array = V7) -> int:
	var box: Array = VARIANTES[tree]["caixa"]
	var total := 0
	for o in others:
		if not (o is PortInteractable or all_props): continue
		var d: Vector2 = o.global_position - g
		var hid := func(b: Array) -> bool: return d.x > b[0] - 6 and d.x < b[2] + 6 and d.y < -6 and d.y > b[1]
		if hid.call(box) and not hid.call(old): total += 1
	return total
## Onde a pedra aflora na textura de areia: a mesma conta de build_ground_v8.gd (`wear` >= .58, tema 1).
func _laje(at: Vector2) -> bool:
	var px := fposmod(floorf(at.x), 512.0) + .5
	var py := fposmod(floorf(at.y), 256.0) + .5
	var f := Vector2((px / 32.0 + py / 16.0) * .5 + .5, (py / 16.0 - px / 32.0) * .5 + .5) / 2.0
	var i := f.floor()
	var t := (f - i) * (f - i) * (Vector2(3, 3) - 2.0 * (f - i))
	var nodes := int(PERIOD / 2.0)
	var n := func(x: int, y: int) -> float:
		var h: int = (posmod(int(i.x) + x, nodes) * 374761393 + posmod(int(i.y) + y, nodes) * 668265263 + 14 * 1442695041) & 0x7fffffff
		h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
		return float((h ^ (h >> 16)) & 0xffff) / 65535.0
	return lerpf(lerpf(n.call(0, 0), n.call(1, 0), t.x), lerpf(n.call(0, 1), n.call(1, 1), t.x), t.y) >= .58

func _iso_gap(a: Vector2, b: Vector2) -> float:
	return Vector2(a.x - b.x, (a.y - b.y) * 2).length()

## Ilhas e Porto naturais: o que está pintado no chão (superficie.png, 1 px a cada 4): "grama" (também lama e musgo), "areia" (também rocha) ou "grama_laje" onde sobrou piso.
func _natural(g: Vector2, id: String) -> String:
	var info: Dictionary = IsleGround.ISLES[id] if id != "porto" else {"dir": PortoNatural.DIR, "origin": Vector2(PortoNatural.data()["canto"][0], PortoNatural.data()["canto"][1]), "step": 32.0}
	if not _superficies.has(id): _superficies[id] = Image.load_from_file(ProjectSettings.globalize_path(info["dir"] + "superficie.png"))
	var map: Image = _superficies[id]
	var seen := {}
	for y in range(-12, 13, 4):
		for x in range(-24, 25, 4):
			var at := Vector2i((g + Vector2(x, y - 4) - info["origin"]) / 4.0)
			var kind := roundi(map.get_pixelv(at).r * 255.0 / float(info["step"]))
			seen[kind] = int(seen.get(kind, 0)) + 1
	if int(seen.get(4, 0)) > 14: return "grama_laje"
	return "grama" if int(seen.get(2, 0)) + int(seen.get(3, 0)) > int(seen.get(1, 0)) + int(seen.get(5, 0)) else "areia"


## O piso desenhado sob a peça; o sufixo _laje quer dizer que há pedra à mostra e a base tem de ser aberta.
func _piso(g: Vector2, tile: Vector2i, catalog: Dictionary) -> String:
	if IsleGround.paints(tile): return _natural(g, IsleGround.isle_of(tile))
	if PortoNatural.on() and PortoNatural.covers(tile): return _natural(g, "porto")
	var theme := "terra"
	if catalog.has(tile): theme = catalog[tile]["theme"]
	elif posmod(int(floor(tile.x / 3.0)) * 41 + int(floor(tile.y / 3.0)) * 67, 9) == 0: theme = "terra_jardim"
	if theme in ["sand", "terra"]:
		# O piso desenhado sob o tronco: laje aflorada na areia ou calçada vizinha pedem piso aberto.
		var paved := 0
		var seen := 0
		for y in range(-15, 16, 3):
			for x in range(-30, 31, 3):
				if absf(x) / 30.0 + absf(y) / 15.0 > 1.0: continue
				seen += 1
				var at := g + Vector2(x, y - 5)
				var under := Vector2i(Layout.unproject(at).round())
				var other: String = catalog[under]["theme"] if catalog.has(under) else "terra"
				if (other in ["garden", "mosaic", "aqueduct", "stone", "crypt"]) or _laje(at): paved += 1
		if paved > seen * .12: theme += "_laje"
	return theme


## A base cabe aqui: não invade água, madeira, muro nem a base do vizinho.
func _fits(at: Vector2, radius: float, tile: Vector2i, theme: String, others: Array, catalog: Dictionary, land: Dictionary, walls: Dictionary) -> bool:
	for corner in [Vector2(radius, 0), Vector2(-radius, 0), Vector2(0, radius * .5), Vector2(0, -radius * .5)]:
		var under := Vector2i(Layout.unproject(at + corner).round())
		if catalog.has(tile) != catalog.has(under) or land.has(tile) != land.has(under) or walls.has(under): return false
		if catalog.has(under) and catalog[under]["theme"] == "wood": return false
	# Losangos da textura do mosaico: cada um fica inteiro à mostra ou inteiro sob o canteiro.
	if catalog.has(tile) and theme == "mosaic":
		for half in [Vector2(0, 48), Vector2(128, 112)]:
			var gem: Vector2 = half + ((at - half) / Vector2(256, 128)).round() * Vector2(256, 128)
			var gap: float = absf(gem.x - at.x) + absf(gem.y - at.y) * 2
			if gap < radius + 25 and gap + 25 > radius: return false
	for o in others:
		if o is PortProp:
			# Folga visível até a base pintada do vizinho.
			for polygon in o.foundation_polygons():
				for n in polygon.size():
					for step in 5:
						var q: Vector2 = o.global_position + polygon[n].lerp(polygon[(n + 1) % polygon.size()], step / 5.0) - at
						if absf(q.x) / radius + absf(q.y) * 2 / radius < 1.0 + 14.0 / radius: return false
		var d: Vector2 = o.global_position - at
		if absf(d.x) / radius + absf(d.y) * 2 / radius < 1.15: return false
	return true


func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1); return
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var all: Array = []
	_all(world, all)
	var palms := all.filter(func(c): return Arvores.replaces(c) and c.kind in Arvores.TREES)
	palms.sort_custom(func(a, b): return [a.global_position.y, a.global_position.x] < [b.global_position.y, b.global_position.x])
	var others := all.filter(func(c): return c is Node2D and "kind" in c and c not in palms and c.name != "BaseArvore")
	var catalog := Layout.tile_catalog()
	var land := Layout.land_tiles()
	var walls := Layout.wall_tiles()
	var fixed := {}
	for tile in FIXAS: fixed[Arvores.key(Layout.iso(tile))] = FIXAS[tile]
	var places := {}
	var plants := all.filter(func(c): return Arvores.replaces(c) and c.kind in PLANTAS)
	plants.sort_custom(func(a, b): return [a.global_position.y, a.global_position.x] < [b.global_position.y, b.global_position.x])
	var count := {}
	var floors := {}
	var done: Array = []
	for p in palms:
		var g: Vector2 = p.global_position
		var k := Arvores.key(g)
		var tile := Vector2i(Layout.unproject(g).round())
		var h := posmod(roundi(g.x) * 7919 + roundi(g.y) * 104729, 1009)
		var tree: String = fixed.get(k, "")
		if tree == "":
			# Começa num ponto fixo da lista e fica com a primeira que não repete a vizinha nem cobre peça nova.
			var best := 999
			for n in TAMAREIRAS.size():
				var option: String = TAMAREIRAS[(h + n) % TAMAREIRAS.size()]
				var cost := _covers(g, option, others, catalog.has(tile)) * 10
				for other in done:
					var gap := _iso_gap(other[0], g)
					if other[1] == option and gap < 520: cost += 4
					elif other[1].trim_suffix("_b") == option.trim_suffix("_b") and gap < 260: cost += 2
				if cost < best:
					best = cost
					tree = option
			if best >= 10: print("COBRE ", tree, " ", Layout.unproject(g))
		elif _covers(g, tree, others, false) > 0:
			print("ATENCAO ", tree, " cobre algo interativo em ", Layout.unproject(g))
		done.append([g, tree])
		count[tree] = int(count.get(tree, 0)) + 1
		var big := tree == "sicomoro"
		var theme := _piso(g, tile, catalog)
		floors[theme] = int(floors.get(theme, 0)) + 1
		var base := ""
		if theme == "grama": base = "relva_g" if big else ["relva_a", "relva_b"][h % 2]
		elif theme == "areia": base = "monte_c" if big or tree == "acacia" else ["monte_a", "monte_b", "monte_c"][h % 3]
		elif theme in ["garden", "mosaic"]: base = "canteiro_g" if big else ["canteiro_a", "canteiro_b"][h % 2]
		elif theme in ["sand", "terra"]: base = "monte_c" if tree.begins_with("tamareira_dupla") or tree in ["sicomoro", "acacia"] else ["monte_a", "monte_b", "monte_c"][h % 3]
		else: base = "quebrada_g" if big else ["quebrada_a", "quebrada_b"][h % 2]
		var shift := Vector2(0, -6)
		var ok := false
		for option in ({"canteiro_g": ["canteiro_g", "canteiro_m"], "canteiro_b": ["canteiro_b", "canteiro_a", "canteiro_l", "quebrada_a"], "canteiro_a": ["canteiro_a", "canteiro_b", "canteiro_l", "quebrada_a"]}.get(base, [base, "monte_a"] if base.begins_with("monte") else [base])):
			for push in [Vector2(0, -6), Vector2(-6, -6), Vector2(6, -6), Vector2(0, -10), Vector2(0, -2), Vector2(-10, -4), Vector2(10, -4), Vector2(8, -7), Vector2(-8, -7), Vector2(10, -8)]:
				if _fits(g + push, float(RAIO[option]), tile, theme, others, catalog, land, walls):
					base = option
					shift = push
					ok = true
					break
			if ok: break
		if not ok:
			var near := others.filter(func(o): return absf(o.global_position.x - g.x) < 46 and absf(o.global_position.y - g.y) < 24).map(func(o): return str(o.kind))
			print("APERTADA ", Layout.unproject(g), " ", theme, " ", base, " ", near)
		places[k] = {"arvore": tree, "base": base, "desvio": [shift.x, shift.y], "piso": theme}
	# Arbustos, juncos e troncos das ilhas: versões alternadas, sem repetir a vizinha.
	var used := {}
	for p in plants:
		var g: Vector2 = p.global_position
		var tile := Vector2i(Layout.unproject(g).round())
		var options: Array = PLANTAS[p.kind]
		var near := all.filter(func(c): return c is Node2D and "kind" in c and c != p and c.name != "BaseArvore")
		var pick := ""
		var best := 999
		for n in options.size():
			var option: String = options[(int(used.get(p.kind, 0)) + n) % options.size()]
			var cost := _covers(g, option, near, true, ANTIGAS[p.kind]) * 10 + n
			if cost < best:
				best = cost
				pick = option
		used[p.kind] = int(used.get(p.kind, 0)) + 1
		if best >= 10: print("COBRE ", pick, " ", Layout.unproject(g))
		if _covers(g, pick, near, false, ANTIGAS[p.kind]) > 0: print("ATENCAO ", pick, " cobre algo interativo em ", Layout.unproject(g))
		count[pick] = int(count.get(pick, 0)) + 1
		var theme := _piso(g, tile, catalog)
		var paved: bool = theme.ends_with("_laje") or theme in ["garden", "mosaic", "aqueduct", "terra_jardim"]
		var h := posmod(roundi(g.x) + roundi(g.y), 2)
		var base: String = "monte_t" if p.kind == "driftwood" and theme != "grama" else ["relva_p", "relva_q"][h] if theme == "grama" else ["quebrada_p", "quebrada_q"][h] if paved else ["monte_p", "monte_q"][h]
		var shift := Vector2(0, -4)
		var ok := false
		for push in [Vector2(0, -4), Vector2(0, -6), Vector2(-4, -4), Vector2(4, -4), Vector2(0, -8), Vector2(0, -2), Vector2(-6, -6), Vector2(6, -6)]:
			if _fits(g + push, float(RAIO[base]), tile, theme, near.filter(func(c): return not c in plants), catalog, land, walls):
				shift = push
				ok = true
				break
		if not ok: print("APERTADA ", p.kind, " ", Layout.unproject(g), " ", theme, " ", base)
		floors["planta " + theme] = int(floors.get("planta " + theme, 0)) + 1
		places[Arvores.key(g)] = {"arvore": pick, "base": base, "desvio": [shift.x, shift.y], "piso": theme}
	var f := FileAccess.open(Arvores.DIR + "arvores.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"variantes": VARIANTES, "bases": BASES, "lugares": places}, "\t"))
	f.close()
	print("DISTRIBUIR ", palms.size(), " + ", plants.size(), " arvores=", count, " pisos=", floors)
	world.queue_free()
	await process_frame
	quit()