extends RefCounted
## Objetos 3D com textura (docs/OBJETOS_3D_INVENTARIO.md), lote 1: barcos.
## Só troca o desenho: IDs, saves, colisões, rotas e regras são os mesmos.
## Chave Arte3D2D "objetos" (ligada por padrão; `-- --objetos-antigos` ou
## `arte_3d2d/objetos=false` voltam ao navio do atlas v7 e ao casco boat_v4).
##
## Arte em assets/world/objetos_3d_v1/ (tools/objetos_3d/instalar_objetos.gd e instalar_casco.gd):
## - navio mercante 2x, proa nordeste ("ne") ou noroeste ("nw", renderizado virado, não espelhado),
##   vela aberta/enrolada, convés cheio/vazio; o casco encalhado do Recife;
## - camadas do casco do barco do Senu (fundo e borda, 16 direções) no formato do atlas do remo.

const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sea = preload("res://scripts/world/sea.gd")
const Margem = preload("res://scripts/world/margem.gd")
const IsleGround = preload("res://scripts/world/isle_ground.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
## Vagas gravadas (calculá-las leva segundos): o arquivo do projeto e, se ele estiver velho, uma cópia
## recalculada em user:// (em --qa, user://qa/). Valem só com a mesma assinatura do que as decide.
const VAGAS_FILE := "res://assets/world/objetos_3d_v1/vagas.json"
const DIR := "res://assets/world/objetos_3d_v1/"
const WATER_SHADER := preload("res://assets/shaders/objetos_navio_agua.gdshader")
## Navio de cenário atracado: vela enrolada, convés cheio.
const MOORED := "navio_ne_enrolada_cheio"
## Peças "boat" com arte própria, pelo tile (port_dressing.gd).
const BOAT_BY_TILE := {Vector2(89.6, 71.8): "navio_encalhado"}
## Bacias sem saída para o mar (tests/navios_mar_test.gd): no lugar do navio de mastro, barco pequeno sem mastro,
## amarrado paralelo ao cais como o navio (canoa de junco e barco de pesca no Cais dos Esquecidos, balsa na Ponte).
const PEQUENOS := {Vector2(8, 5): "canoa", Vector2(15, 5.5): "pesca", Vector2(37, 13): "balsa"}
## Barco pequeno: casco baixo, pouca água sobre ele e anéis menores.
const DEPTH_PEQUENO := 3.0
const RING_PEQUENO := 30.0
## Atracado, o navio fica com o costado paralelo à borda do chão mais próxima (píer, cais ou praia),
## com GAP_MIN a GAP_MAX px de água entre a linha d'água e o piso, e nenhuma parte da pegada inteira
## (vergas, remo, pontas) sobre o chão. A borda é lida do layout (PortLayout) quando o navio aparece:
## se o mapa mudar, a vaga acompanha. Só o desenho anda; pivô, rotas, pegada e paradas não mudam.
const GAP_MIN := 6.0
const GAP_MAX := 12.0
## Até onde o navio pode ir para encostar, em px, a partir do ponto de hoje.
const REACH := 220.0
## Água em volta do casco 2x: quantos px ficam submersos e o raio dos anéis.
const DEPTH := 11.0
const RING := 84.0

static var _entries: Dictionary = {}
static var _hulls: Dictionary = {}
static var _loaded := false
static var _casco: Dictionary = {}
static var _casco_atlas: Texture2D
static var _casco_tried := false


## Chave dos barcos pequenos nas bacias fechadas: desligada até o print ser aprovado.
## Liga com [nono_veu] arte_3d2d/barcos_pequenos=true no project.godot ou com "-- --barcos-pequenos".
static func pequenos_on() -> bool:
	return bool(ProjectSettings.get_setting("nono_veu/arte_3d2d/barcos_pequenos", false)) or "--barcos-pequenos" in OS.get_cmdline_user_args()


static func on() -> bool:
	return Arte3D2D.on("objetos") and _load()


static func _load() -> bool:
	if _loaded:
		return not _entries.is_empty()
	_loaded = true
	var path := DIR + "manifest.json"
	if not FileAccess.file_exists(path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	for name in data.get("props", {}):
		var item: Dictionary = data["props"][name]
		var file := DIR + str(item["texture"])
		var texture: Texture2D = load(file) if ResourceLoader.exists(file) else null
		if texture == null and FileAccess.file_exists(file):
			texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(file)))
		if texture == null:
			continue
		_entries[name] = {"texture": texture, "pivot": Vector2i(item["pivot"][0], item["pivot"][1]),
			"canvas": Vector2i(item["canvas"][0], item["canvas"][1]),
			"content_size": Vector2(item["content_size"][0], item["content_size"][1]),
			"foundations": item.get("foundations", []), "mastro_topo": item.get("mastro_topo", [0, -200]),
			"linha_dagua": _points(item.get("linha_dagua", [])), "chao": _points(item.get("chao", []))}
		var hull_file := DIR + str(item.get("casco", ""))
		if item.has("casco"):
			var hull: Texture2D = load(hull_file) if ResourceLoader.exists(hull_file) else null
			if hull == null and FileAccess.file_exists(hull_file):
				hull = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(hull_file)))
			if hull != null:
				_entries[name]["casco"] = hull
	return not _entries.is_empty()


static func _points(source: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in source:
		out.append(Vector2(p[0], p[1]))
	return out


## Entrada no formato dos monumentos (port_art.gd `_big_entry`), ou vazio.
static func entry(name: String) -> Dictionary:
	if not on():
		return {}
	return _entries.get(name, {})


## A peça "boat" do porto: o navio atracado 2x (port_art.gd mede altura e colunas por ela).
static func boat_entry() -> Dictionary:
	return entry(MOORED)


static var _floor: Dictionary = {}
static var _berths: Dictionary = {}


## Chão de verdade: o piso construído (tile_catalog: píeres, praças) e a terra firme.
static func floor_tiles() -> Dictionary:
	if _floor.is_empty():
		_floor = Layout.land_tiles().duplicate()
		_floor.merge(Layout.tile_catalog())
		# Altura da face de cada chão até a água (port_layout.gd): píer de madeira 11 px, cais de pedra
		# 20, margem de terra SHORE_DEPTH.
		var catalog := Layout.tile_catalog()
		for tile in _floor:
			var depth := Layout.SHORE_DEPTH
			if catalog.has(tile):
				var item: Variant = catalog[tile]
				depth = 11.0 if item is Dictionary and str(item.get("theme", "")) == "wood" else 20.0
			_depth[tile] = depth
	return _floor


static var _depth := {}


## O ponto (px do mundo, no plano da água) cai sobre o tampo ou sobre a face de um chão.
static func over_floor(point: Vector2) -> bool:
	var key := Vector2i(point.round())
	if _over.has(key):
		return _over[key]
	var floor := floor_tiles()
	# Margem desenhada pelo chão natural (areia, lama, degrau) além de land_tiles (margem.gd).
	var hit := Margem.tipo(Vector2(key)) == Margem.MARGEM
	for s in ([] if hit else [0.0, 5.0, 10.0, 11.0, 15.0, 16.0, 20.0]):
		var tile := Vector2i((Layout.unproject(Vector2(key) - Vector2(0, s)) + Vector2(.5, .5)).floor())
		if floor.has(tile) and float(_depth.get(tile, 0.0)) >= s:
			hit = true
			break
	_over[key] = hit
	return hit


static var _over := {}


static func _diamond(tile: Vector2) -> PackedVector2Array:
	var c := Layout.iso(tile)
	var h := Vector2(32, 16) * Layout.WORLD_SCALE
	return PackedVector2Array([c + Vector2(-h.x, 0), c + Vector2(0, -h.y), c + Vector2(h.x, 0), c + Vector2(0, h.y)])


## Losangos do chão perto de um ponto (raio em px).
static func _floor_near(at: Vector2, radius: float) -> Array:
	var out := []
	var centre := Layout.unproject(at)
	var reach := ceili(radius / 24.0) + 2
	var floor := floor_tiles()
	for y in range(floori(centre.y) - reach, ceili(centre.y) + reach + 1):
		for x in range(floori(centre.x) - reach, ceili(centre.x) + reach + 1):
			var tile := Vector2i(x, y)
			if floor.has(tile) and Layout.iso(Vector2(tile)).distance_to(at) < radius + 80.0:
				out.append([Vector2(tile), _diamond(Vector2(tile))])
	return out


static func _moved(poly: PackedVector2Array, at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(p + at)
	return out


static func _touches(poly: PackedVector2Array, lands: Array) -> bool:
	for land in lands:
		if not Geometry2D.intersect_polygons(poly, land[1]).is_empty():
			return true
	return false


## Proas paralelas à borda do chão mais perto: chão ao lado em x do mapa → borda ao longo de y
## (na tela sobe para a direita): ne/sw; chão em y → borda ao longo de x (desce): nw/se.
static func _parallel(at: Vector2, lands: Array) -> Array:
	var here := Layout.unproject(at)
	var closest := Vector2.INF
	for land in lands:
		if (land[0] - here).length() < (closest - here).length():
			closest = land[0]
	if closest == Vector2.INF:
		return []
	var d: Vector2 = closest - here
	return ["ne", "sw"] if absf(d.x) > absf(d.y) else ["nw", "se"]


## Pontos a cada `step` px ao longo de um polígono (e o meio), para testar chão por tile: rápido o
## bastante para ler a borda do cais quando o navio aparece.
static var _samples: Dictionary = {}


static func _sampled(name: String, part: String, grow: float) -> PackedVector2Array:
	var key := name + part + str(grow)
	if _samples.has(key):
		return _samples[key]
	var poly: PackedVector2Array = entry(name)[part]
	if grow != 0.0:
		var grown := Geometry2D.offset_polygon(poly, grow)
		poly = grown[0] if not grown.is_empty() else poly
	var out := PackedVector2Array()
	var centre := Vector2.ZERO
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		centre += a
		var n := maxi(1, ceili(a.distance_to(b) / 4.0))
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	centre /= maxf(1.0, poly.size())
	for k in 9:
		out.append(centre.lerp(poly[k * poly.size() / 9], .5))
	out.append(centre)
	_samples[key] = out
	return out


## O chão fica SHORE_DEPTH px acima da água: o pé do cais na linha d'água aparece esse tanto mais
## baixo na tela que o losango do piso.
## Só os pontos do meio do casco (o costado), sem proa e popa.
static func _broadside(points: PackedVector2Array, heading: String) -> PackedVector2Array:
	var axis := heading_vector(heading)
	var reach := 0.0
	for p in points:
		reach = maxf(reach, absf(p.dot(axis)))
	var out := PackedVector2Array()
	for p in points:
		if absf(p.dot(axis)) < reach * .45:
			out.append(p)
	return out


static func _on_floor(points: PackedVector2Array, at: Vector2) -> bool:
	for p in points:
		if over_floor(p + at):
			return true
	return false


## Onde o barco do Senu atraca (sea.gd DOCKS): o navio parado não pode tampar a vaga dele.
const SENU_DOCK_CLEAR := 44.0


static func _blocks_senu(points: PackedVector2Array, at: Vector2) -> bool:
	for id in Sea.DOCKS:
		var dock: Vector2 = Layout.iso(Sea.DOCKS[id]["water"])
		for p in points:
			if (p + at).distance_to(dock) < SENU_DOCK_CLEAR:
				return true
	return false


## Vaga do navio 2x perto de `origin` (px do mundo): {"heading", "shift"} com o casco paralelo à borda
## do cais e a folga certa, ou {} se não há chão perto (mar aberto: fica como está).
static func berth(origin: Vector2, sail := "enrolada", small := "") -> Dictionary:
	var key := str(origin.round()) + (sail if small == "" else small)
	_read_saved()
	if _berths.has(key):
		return _berths[key]
	var result := {}
	var lands := _floor_near(origin, REACH + 120.0)
	# As quatro proas paralelas aos eixos do mapa (as bordas do cais correm ao longo deles); só vale a que
	# encosta pelo COSTADO: o chão a até GAP_MAX px tem de estar no meio do casco, não na proa nem na popa.
	var headings := ["ne", "sw", "nw", "se"] if not lands.is_empty() else []
	var towards := Vector2.ZERO
	var nearest := INF
	for land in lands:
		var d := Layout.iso(land[0]).distance_to(origin)
		if d < nearest:
			nearest = d
			towards = (Layout.iso(land[0]) - origin).normalized()
	var best_cost := INF
	for heading in headings:
		var name := "navio_%s_%s_cheio" % [heading, sail] if small == "" else "barco_%s_%s" % [small, heading]
		var item := entry(name)
		if item.is_empty() or item["chao"].is_empty():
			continue
		var whole := _sampled(name, "chao", GAP_MIN)   # popa, proa, remo e vergas também com 6 px de água
		var near := _sampled(name, "linha_dagua", GAP_MIN)
		var far := _broadside(_sampled(name, "linha_dagua", GAP_MAX), heading)
		# Perpendicular à borda, na direção do chão: o navio desliza de lado até encostar.
		var side: Vector2 = heading_vector(heading).orthogonal()
		if side.dot(towards) < 0.0:
			side = -side
		for along in range(-48, 49, 16):
			for step in range(-120, int(REACH) + 1, 4):
				var at := origin + side * step + heading_vector(heading) * along
				if _on_floor(whole, at):
					if step > 0:
						break
					continue
				if _blocks_senu(whole, at):
					continue
				if _on_floor(near, at) or not _on_floor(far, at):
					continue
				if not _side_touch(far, at, heading):
					continue
				var cost := (at - origin).length()
				if cost < best_cost:
					best_cost = cost
					result = {"heading": heading, "shift": (at - origin).round()}
	_berths[key] = result
	_save_user()
	return result


## O chão que o costado encosta fica de lado (perpendicular à proa), não na quina do cais.
static func _side_touch(far: PackedVector2Array, at: Vector2, heading: String) -> bool:
	var touch := Vector2.ZERO
	var n := 0
	for q in far:
		if over_floor(q + at):
			touch += q
			n += 1
	if n == 0:
		return false
	var side := Layout.unproject(at + touch / n) - Layout.unproject(at)
	if heading in ["nw", "se"]:
		return absf(side.y) >= 2.0 * absf(side.x)
	return absf(side.x) >= 2.0 * absf(side.y)


static func _tile_key(canvas: Node2D, table: Dictionary) -> Variant:
	var tile := Layout.unproject(canvas.global_position)
	for key in table:
		if tile.distance_to(key) < .3:
			return key
	return null


## Arte e deslocamento de um navio de cenário: o encalhado pelo tile; os outros na vaga paralela ao cais.
static func boat_art(canvas: Node2D) -> Array:
	var key: Variant = _tile_key(canvas, BOAT_BY_TILE)
	if key != null:
		return [BOAT_BY_TILE[key], aground(BOAT_BY_TILE[key], canvas.global_position)]
	var small: Variant = _tile_key(canvas, PEQUENOS) if pequenos_on() else null
	if small != null:
		var spot := berth(canvas.global_position, "", PEQUENOS[small])
		if not spot.is_empty():
			return ["barco_%s_%s" % [PEQUENOS[small], spot["heading"]], spot["shift"]]
		return ["barco_%s_ne" % PEQUENOS[small], Vector2.ZERO]
	var place := berth(canvas.global_position)
	if place.is_empty():
		return [MOORED, Vector2.ZERO]
	return ["navio_%s_enrolada_cheio" % place["heading"], place["shift"]]


## O encalhado fica no recife, ao lado da areia da ilha, mas nada dele sobre o chão: o menor
## deslocamento (passos de 4 px) que tira a pegada inteira de cima do piso.
static var _aground := {}


static func aground(name: String, origin: Vector2) -> Vector2:
	var key := name + str(origin.round())
	_read_saved()
	if _aground.has(key):
		return _aground[key]
	var whole := _sampled(name, "chao", 0.0)
	var best := Vector2.ZERO
	if _on_floor(whole, origin):
		best = Vector2(INF, INF)
		for r in range(4, 97, 4):
			for k in 16:
				var shift := (Vector2.RIGHT.rotated(k * TAU / 16.0) * r).round()
				if shift.length() < best.length() and not _on_floor(whole, origin + shift):
					best = shift
			if best.x != INF:
				break
		if best.x == INF:
			best = Vector2.ZERO
	_aground[key] = best
	_save_user()
	return best


## Assinatura do que decide as vagas: chão (land_tiles e tile_catalog com temas), chaves do chão natural,
## margens desenhadas e a arte dos navios. Muda qualquer um, as vagas gravadas deixam de valer.
static func signature() -> String:
	var parts := PackedStringArray()
	parts.append(str(Layout.land_tiles().keys()).md5_text())
	var catalog := Layout.tile_catalog()
	var themes := PackedStringArray()
	for tile in catalog:
		var item: Variant = catalog[tile]
		themes.append("%s%s" % [tile, item.get("theme", "") if item is Dictionary else ""])
	parts.append("".join(themes).md5_text())
	parts.append(str(PortoNatural.on()))
	for id in IsleGround.ISLES:
		parts.append(str(IsleGround.on(id)) + FileAccess.get_md5(str(IsleGround.ISLES[id]["dir"]) + "margem.json"))
	parts.append(FileAccess.get_md5(PortoNatural.DIR + "margem.json"))
	parts.append(FileAccess.get_md5(DIR + "manifest.json"))
	parts.append("v2")
	return "|".join(parts).md5_text()


static var _saved_read := false
static var _signature := ""


static func _user_file() -> String:
	return "user://qa/objetos_3d_vagas.json" if "--qa" in OS.get_cmdline_user_args() else "user://objetos_3d_vagas.json"


static func _read_saved() -> void:
	if _saved_read:
		return
	_saved_read = true
	_signature = signature()
	for path in [VAGAS_FILE, _user_file()]:
		if not FileAccess.file_exists(path):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary or str(data.get("assinatura", "")) != _signature:
			continue
		for key in data.get("vagas", {}):
			var item: Dictionary = data["vagas"][key]
			_berths[key] = {} if item.is_empty() else {"heading": str(item["heading"]), "shift": Vector2(item["shift"][0], item["shift"][1])}
		for key in data.get("encalhados", {}):
			_aground[key] = Vector2(data["encalhados"][key][0], data["encalhados"][key][1])
		return


static func saved_data() -> Dictionary:
	var vagas := {}
	for key in _berths:
		var item: Dictionary = _berths[key]
		vagas[key] = {} if item.is_empty() else {"heading": item["heading"], "shift": [item["shift"].x, item["shift"].y]}
	var encalhados := {}
	for key in _aground:
		encalhados[key] = [_aground[key].x, _aground[key].y]
	return {"assinatura": _signature if _signature != "" else signature(), "vagas": vagas, "encalhados": encalhados}


static func _save_user() -> void:
	var path := _user_file()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(saved_data(), " "))


## Arquivo do projeto com as vagas atuais (tools/objetos_3d/gravar_vagas.gd).
static func save_project() -> void:
	var file := FileAccess.open(VAGAS_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(saved_data(), " "))


## Assenta na água, já ao montar o mundo (sea.gd `seat_ship`), um navio de cenário ou um trade_ship.
## Devolve false sem a arte nova (aí vale a água antiga).
static func seat_node(node: Node2D) -> bool:
	if not on():
		return false
	var art: Array
	if node.get("ship_id") != null:
		art = [trade_art(str(node.state), str(node.heading)), Vector2.ZERO]
	else:
		art = boat_art(node)
	if entry(art[0]).is_empty():
		return false
	node.set_meta("objetos_navio", art[0] + str(art[1]))
	_seat(node, art[0], art[1])
	return true


## Desenha um navio de cenário ("boat" do port_dressing) e o assenta na água na primeira vez.
static func draw_boat(canvas: CanvasItem) -> bool:
	if not on() or not canvas is Node2D:
		return false
	var art := boat_art(canvas)
	return draw_ship(canvas, art[0], art[1])


## Desenha a arte `name` com o pivô em `shift` e mantém a água do casco em dia.
static func draw_ship(canvas: CanvasItem, name: String, shift := Vector2.ZERO) -> bool:
	var item := entry(name)
	if item.is_empty():
		return false
	canvas.draw_texture(item["texture"], shift - Vector2(item["pivot"]))
	if canvas.get_meta("objetos_navio", "") != name + str(shift):
		canvas.set_meta("objetos_navio", name + str(shift))
		_seat.call_deferred(canvas, name, shift)
	return true


## As oito proas renderizadas (o modelo gira no Blender; 0 = nordeste, +45° anti-horário).
const HEADINGS := {"ne": 0, "n": 45, "nw": 90, "w": 135, "sw": 180, "s": 225, "se": 270, "e": 315}


## Direção na tela de uma proa: o eixo do modelo projetado na isometria 2:1.
static func heading_vector(heading: String) -> Vector2:
	var a := deg_to_rad(float(HEADINGS.get(heading, 0)))
	return Vector2((cos(a) - sin(a)) * .7071, -(cos(a) + sin(a)) * .3536).normalized()


## A proa renderizada mais perto de um movimento na tela.
static func heading_of(move: Vector2) -> String:
	var best := "ne"
	var score := -INF
	for heading in HEADINGS:
		var dot := heading_vector(heading).dot(move.normalized())
		if dot > score:
			score = dot
			best = heading
	return best


## Arte do navio mercante pelo estado do trade_ship: vela enrolada só atracado.
static func trade_art(state: String, heading: String, full := true) -> String:
	return "navio_%s_%s_%s" % [heading, "enrolada" if state == "docked" else "aberta", "cheio" if full else "vazio"]


## Linha d'água no casco (shader próprio, como harbor_pixel_moored mas para arte de qualquer tamanho),
## balanço de 1 px e anéis de espuma; troca o perfil da quilha quando a arte muda.
static func _seat(canvas: CanvasItem, name: String, shift: Vector2) -> void:
	if not is_instance_valid(canvas):
		return
	var item := entry(name)
	if item.is_empty():
		return
	var material := canvas.material as ShaderMaterial
	if material == null or material.shader != WATER_SHADER:
		material = ShaderMaterial.new()
		material.shader = WATER_SHADER
		material.set_shader_parameter("phase", fposmod(canvas.position.x * .021 + canvas.position.y * .017, TAU))
		canvas.material = material
	material.set_shader_parameter("hull_bottom", hull_bottom(name))
	material.set_shader_parameter("columns", float(item["canvas"].x))
	material.set_shader_parameter("half", float(item["pivot"].x))
	material.set_shader_parameter("shift", shift)
	material.set_shader_parameter("depth", DEPTH_PEQUENO if name.begins_with("barco_") else DEPTH)
	var rings: Rings = canvas.get_node_or_null("ObjetosAgua")
	if rings == null:
		# A água antiga (sea.gd ShipWater) tem anéis do tamanho do navio v7.
		var old := canvas.get_node_or_null("ShipWater")
		if old != null:
			old.queue_free()
		rings = Rings.new()
		rings.name = "ObjetosAgua"
		canvas.add_child(rings)
	rings.centre = shift + Vector2(0, -6)
	rings.radius = RING_PEQUENO if name.begins_with("barco_") else RING
	var opaque: Opaque = canvas.get_node_or_null("CascoOpaco")
	if opaque == null:
		opaque = Opaque.new()
		opaque.name = "CascoOpaco"
		opaque.use_parent_material = true
		canvas.add_child(opaque)
	opaque.texture = item.get("casco", null)
	opaque.at = shift - Vector2(item["pivot"])
	opaque.queue_redraw()


## Casco opaco por cima do navio translúcido: quando alguém passa atrás e o cenário fica transparente
## (world_prop.gd), só mastro, vela e cordas somem; o casco continua inteiro. Compensa a transparência
## herdada do navio com self_modulate (alfa = 1 / alfa do pai).
class Opaque extends Node2D:
	var texture: Texture2D
	var at := Vector2.ZERO

	func _process(_delta: float) -> void:
		var parent := get_parent() as CanvasItem
		var alpha := parent.modulate.a if parent != null else 1.0
		visible = texture != null and alpha < .99
		if visible:
			self_modulate = Color(1, 1, 1, 1.0 / maxf(alpha, .05))

	func _draw() -> void:
		if texture != null:
			draw_texture(texture, at)


## Quilha por coluna da arte, numa textura N×1 (R = (y + 176) / 255, y a partir do pivô): a reta
## pelos fundos do meio do casco, como Sea.keel_line; as pontas curvas ficam no ar.
static func hull_bottom(name: String) -> ImageTexture:
	if _hulls.has(name):
		return _hulls[name]
	var item := entry(name)
	var image: Image = item["texture"].get_image()
	if image.is_compressed():
		image.decompress()
	var pivot: Vector2i = item["pivot"]
	var width := image.get_width()
	var bottom := PackedFloat32Array()
	bottom.resize(width)
	for x in width:
		bottom[x] = NAN
		for y in range(image.get_height() - 1, -1, -1):
			if image.get_pixel(x, y).a > .5:
				bottom[x] = y - pivot.y
				break
	var keel: Vector2 = Sea.keel_line(bottom)
	var line := Image.create_empty(width, 1, false, Image.FORMAT_R8)
	for x in width:
		line.set_pixel(x, 0, Color(clampf(roundf(keel.x * x + keel.y) + 176.0, 0.0, 254.0) / 255.0, 0, 0))
	_hulls[name] = ImageTexture.create_from_image(line)
	return _hulls[name]


## Topo do mastro a partir do pivô (para quem quiser pousar nele).
static func mast_top(name := MOORED) -> Vector2:
	var item := entry(name)
	if item.is_empty():
		return Vector2.ZERO
	return Vector2(item["mastro_topo"][0], item["mastro_topo"][1])


## Anéis de espuma em volta do casco 2x, atrás dele.
class Rings extends Node2D:
	var centre := Vector2.ZERO
	var radius := RING
	var _clock := 0.0
	var _tick := 0.0

	func _ready() -> void:
		show_behind_parent = true
		_clock = fposmod(get_parent().position.x * .013, 4.0)

	func _process(delta: float) -> void:
		_clock += delta
		_tick += delta
		if _tick >= 1.0 / 12.0:
			_tick = 0.0
			queue_redraw()

	func _draw() -> void:
		for ring in range(2):
			var age := fposmod(_clock * .35 + ring * .5, 1.0)
			draw_set_transform(centre, 0, Vector2(1, .38))
			draw_arc(Vector2.ZERO, roundf(radius + age * 22.0 * radius / RING), 0, TAU, 56, Color(.84, .93, .88, .3 * (1.0 - age)), 1)
		draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- casco do barco do Senu

## Camadas "fundo"/"borda" do casco com textura, no formato de senu_3d2d_v1_remo.json; vazio sem a arte.
static func casco_senu() -> Dictionary:
	if not Arte3D2D.on("objetos"):
		return {}
	if not _casco_tried:
		_casco_tried = true
		var path := DIR + "casco_senu.json"
		var file := DIR + "casco_senu.png"
		if FileAccess.file_exists(path):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			_casco_atlas = load(file) if ResourceLoader.exists(file) else null
			if _casco_atlas == null and FileAccess.file_exists(file):
				_casco_atlas = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(file)))
			if data is Dictionary and _casco_atlas != null:
				_casco = data.get("casco", {})
	return _casco


static func casco_atlas() -> Texture2D:
	casco_senu()
	return _casco_atlas


## O casco com textura sem o Senu (barco vazio), centro do barco em `at`.
static func draw_casco(canvas: CanvasItem, direction: int, at: Vector2) -> bool:
	var casco := casco_senu()
	if casco.is_empty():
		return false
	var key := str(posmod(direction, 16))
	for layer in ["fundo", "borda"]:
		var rect: Array = casco.get(layer, {}).get(key, [])
		if rect.size() < 6:
			return false
		canvas.draw_texture_rect_region(_casco_atlas, Rect2(at + Vector2(float(rect[4]), float(rect[5])), Vector2(float(rect[2]), float(rect[3]))),
			Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])))
	return true


## Para testes: esquece o que foi carregado.
static func reset() -> void:
	_loaded = false
	_entries.clear()
	_hulls.clear()
	_berths.clear()
	_aground.clear()
	_floor.clear()
	_depth.clear()
	_over.clear()
	_saved_read = false
	_signature = ""
	_samples.clear()
	_casco_tried = false
	_casco = {}
	_casco_atlas = null
