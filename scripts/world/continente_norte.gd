extends Node2D
## Terra firme ao norte do Porto (docs/CONTINENTE_NORTE.md): dunas, três estradas e um braço do Nilo, só para ver.
## Arte em assets/world/continente_norte_v1, feita por tools/blender/continente_norte/norte.py a partir do mapa do caderno.
## Senu não chega lá: a pé, o chão do Porto acaba nos muros de sempre; pela água, a margem de barranco segura o barco e o nado.
## Blocos de 512 px entram e saem conforme a câmera; poeira, fumaça e aves saem todas do _draw de um nó só.
## Desligar: project.godot [nono_veu] arte_3d2d/continente_norte=false ou "-- --norte-antigo" ou "-- --arte-antiga".
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const CameraNorte = preload("res://scripts/world/camera_norte.gd")
const ViajantesNorte = preload("res://scripts/world/viajantes_norte.gd")
const DIR := "res://assets/world/continente_norte_v1/"
## Peças feitas à parte; daqui só se lê. Pivô e tamanho vêm sempre do JSON.
const PIECES := "res://assets/world/terra_norte_v1/"
## Quanto além da tela um bloco começa a carregar, em px.
const AHEAD := 420.0
## [peça, tile da base, deslocamento da ordem em px]. A ordem é a da base; o portão e o muro, compridos, ficam atrás de quem passa por dentro.
const PLACES := [
	# Alexandria: portão de cidade, fechado.
	["terra_portao", Vector2(-.7, -36.65), -62.0], ["terra_marco_a", Vector2(-3.9, -38.6), 0.0], ["terra_marco_b", Vector2(-2.2, -42.6), 0.0],
	# Caravanas: o muro caiu e uma caravana parada ocupa a passagem.
	["terra_camelo_deitado_a", Vector2(27.35, -36.95), 0.0], ["terra_camelo_deitado_b", Vector2(28.6, -36.95), 0.0], ["geral_fardos_a", Vector2(27.75, -37.75), 0.0],
	["terra_camelo_pe_b", Vector2(26.3, -39.9), 0.0], ["terra_camelo_pe_a", Vector2(27.2, -40.9), 0.0], ["terra_tenda_a", Vector2(29.2, -41.2), 0.0],
	["terra_tenda_b", Vector2(24.1, -41.6), 0.0], ["geral_fardos_b", Vector2(28.0, -42.4), 0.0], ["terra_marco_b", Vector2(25.3, -44.4), 0.0],
	# Deserto do oeste: muro partido e a duna que andou por cima da estrada.
	["terra_muro", Vector2(-19.8, 10.75), -40.0], ["terra_marco_c", Vector2(-21.6, 11.3), 0.0], ["terra_marco_a", Vector2(-25.2, 12.4), 0.0]]
## Trechos do muro baixo que somem onde cada estrada sai.
const GAPS := [Vector2i(-3, -37), Vector2i(-2, -37), Vector2i(-1, -37), Vector2i(27, -37), Vector2i(28, -37), Vector2i(-20, 10)]
## Mais um trecho ao lado da caravana parada e outro ao lado do muro partido, para os viajantes passarem. Só desenho: o Senu continua do lado de dentro.
const PATHS := [Vector2i(26, -37), Vector2i(-20, 11)]
## Fogueira da tenda azul, em px a partir do pivô dela.
const FIRE := Vector2(-31, -6)
const KITES := [Vector2(1500, -1120), Vector2(3380, -430), Vector2(-1900, -470), Vector2(420, -760)]
static var _data := {}
static var _tiles := {}
var _view := Rect2()
var _blocks := {}      # Vector2i -> [Sprite2D do chão, Sprite2D da espuma ou null]
var _waiting := {}     # caminho -> true, pedido ao carregador
var _foam: Node2D
var _ground: Node2D
var _air: Air


## Toda a vida do norte num desenho só, 12 vezes por segundo, e só com o norte na tela.
class Air extends Node2D:
	var clock := 0.0
	var tick := 0.0
	var view := Rect2()
	var fires: Array[Vector2] = []
	var land := {}

	func _dry(point: Vector2) -> bool:
		return land.has(Vector2i(PortLayout.unproject(point).round()))

	func advance(delta: float, seen: Rect2) -> void:
		clock += delta
		tick += delta
		view = seen
		if tick < 1.0 / 12.0: return
		tick = 0.0
		queue_redraw()

	func _draw() -> void:
		_dust()
		for fire in fires:
			if view.grow(90).has_point(fire): _smoke(fire)
		for index in KITES.size(): _kite(index)

	## Véus baixos de areia que correm com o vento, um por célula sorteada.
	func _dust() -> void:
		for y in range(floori(view.position.y / 110.0), ceili(minf(view.end.y, -150.0) / 110.0)):
			for x in range(floori(view.position.x / 260.0) - 1, ceili(view.end.x / 260.0)):
				var roll := posmod(x * 7919 + y * 104729, 997) / 997.0
				if roll > .55: continue
				var turn := fposmod(clock / (5.5 + roll * 6.0) + roll * 9.0, 1.0)
				if turn > .6: continue
				var part := turn / .6
				var base := Vector2(x * 260.0 + part * 170.0 + roll * 120.0, y * 110.0 + roll * 190.0 + part * 14.0).floor()
				if not _dry(base) or not _dry(base + Vector2(60, 0)): continue
				var strength := sin(part * PI) * .55
				for line in 4:
					var from := base + Vector2(line * 9 - posmod(line * 13, 11), line * 3 + floorf(sin(clock * 2.0 + line + roll * 6.0) * 1.5))
					draw_rect(Rect2(from.floor(), Vector2(18 + posmod(line * 17 + x * 5, 22), 1)), Color(.93, .87, .72, strength * (1.0 - line * .16)))

	func _smoke(fire: Vector2) -> void:
		for index in 9:
			var part := fposmod(clock * .13 + index / 9.0, 1.0)
			var at := fire + Vector2(sin(part * 5.0 + index) * 3.0 + part * part * 26.0, -part * 62.0)
			var side := 2.0 + floorf(part * 5.0)
			draw_rect(Rect2((at - Vector2(side, side) * .5).floor(), Vector2(side, side)), Color(.90, .88, .82, (1.0 - part) * .55))
		if int(clock * 6.0) % 2 == 0: draw_rect(Rect2(fire.floor(), Vector2(2, 1)), Color("e8a04a"))
		draw_rect(Rect2((fire + Vector2(-1, 1)).floor(), Vector2(4, 1)), Color("b5562e"))

	## Milhafre em volta larga, com a sombra na areia.
	func _kite(index: int) -> void:
		var angle := clock * (.22 + index * .02) + index * 1.7
		var at: Vector2 = KITES[index] + Vector2(cos(angle) * 130.0, sin(angle) * 46.0)
		if not view.grow(80).has_point(at): return
		at = at.floor()
		var flap := 1.0 if fposmod(clock + index, 6.0) < 1.2 and int(clock * 7.0) % 2 == 0 else -1.0
		draw_rect(Rect2(at + Vector2(-4, 74), Vector2(9, 1)), Color(.25, .19, .10, .28))
		var dark := Color("4a3826")
		draw_rect(Rect2(at + Vector2(-1, -1), Vector2(3, 2)), dark)
		draw_rect(Rect2(at + Vector2(2 * signf(-sin(angle)), 0), Vector2(1, 1)), Color("a98a5c"))
		for side in [-1, 1]:
			draw_rect(Rect2(at + Vector2(side * 3 - 1, -1), Vector2(3, 1)), dark)
			draw_rect(Rect2(at + Vector2(side * 6 - 1, -1 + flap), Vector2(3, 1)), Color("6b5236"))


## Uma peça parada, desenhada pelo pivô do JSON; a ordem pode ficar atrás da base.
class Piece extends Node2D:
	var texture: Texture2D
	var pivot: Vector2

	func _draw() -> void:
		draw_texture(texture, -pivot)


static func on() -> bool:
	if "--norte-antigo" in OS.get_cmdline_user_args() or not Arte3D2D.on("continente_norte") or data().is_empty(): return false
	return ResourceLoader.exists(_path("chao", Vector2i(data()["blocos"][0][0], data()["blocos"][0][1])))


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DIR + "norte.json"):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "norte.json"))
		if read is Dictionary:
			_data = read
			for tile in read["tiles"]: _tiles[Vector2i(tile[0], tile[1])] = true
	return _data


## Tiles da terra nova, sem os do Porto. Vazio com a chave desligada.
static func tiles() -> Dictionary:
	return _tiles if on() else {}


static func _path(what: String, block: Vector2i) -> String:
	return DIR + "%s_%d_%d.png" % [what, block.x, block.y]


static func corner(block: Vector2i) -> Vector2:
	return Vector2(data()["canto"][0], data()["canto"][1]) + Vector2(block) * float(data()["lado"])


func _ready() -> void:
	name = "ContinenteNorte"
	show_behind_parent = true
	_foam = Node2D.new()
	_ground = Node2D.new()
	add_child(_foam)
	add_child(_ground)
	_air = Air.new()
	_air.name = "Vento"
	_air.land = tiles()
	_air.z_as_relative = false
	_air.z_index = 5
	add_child(_air)
	_shore()
	_people_the_place.call_deferred()


## A margem segura o barco e o nado, no pé do barranco que se vê.
func _shore() -> void:
	var body := StaticBody2D.new()
	body.name = "Margem"
	body.collision_layer = 1
	body.collision_mask = 6
	add_child(body)
	for side in ["oeste", "leste"]:
		var line: Array = data()[side]
		for index in line.size() - 1:
			var shape := SegmentShape2D.new()
			shape.a = Vector2(line[index][0], line[index][1])
			shape.b = Vector2(line[index + 1][0], line[index + 1][1])
			var collision := CollisionShape2D.new()
			collision.shape = shape
			body.add_child(collision)


func _process(delta: float) -> void:
	var port := get_viewport()
	var seen := port.get_canvas_transform().affine_inverse() * port.get_visible_rect()
	_stream(seen)
	var near := seen.position.y < -100.0
	_air.visible = near
	if near: _air.advance(delta, seen)


## Pede os blocos perto da câmera sem parar o quadro; só um bloco já à vista (depois de um salto da câmera) é carregado na hora.
func _stream(seen: Rect2) -> void:
	if seen == _view and _waiting.is_empty(): return
	_view = seen
	var wide := seen.grow(AHEAD)
	var side := float(data()["lado"])
	for item in data()["blocos"]:
		var block := Vector2i(item[0], item[1])
		var area := Rect2(corner(block), Vector2(side, side))
		if not wide.intersects(area):
			if _blocks.has(block) and not seen.grow(AHEAD + 200.0).intersects(area):
				for sprite in _blocks[block]:
					if sprite != null: sprite.queue_free()
				_blocks.erase(block)
			continue
		if _blocks.has(block): continue
		var path := _path("chao", block)
		if seen.intersects(area): _show(block, load(path))
		elif not _waiting.has(path):
			ResourceLoader.load_threaded_request(path)
			_waiting[path] = block
	for path: String in _waiting.keys():
		var block: Vector2i = _waiting[path]
		if _blocks.has(block):
			ResourceLoader.load_threaded_get(path)
			_waiting.erase(path)
		elif ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_show(block, ResourceLoader.load_threaded_get(path))
			_waiting.erase(path)


func _show(block: Vector2i, texture: Texture2D) -> void:
	var ground := Sprite2D.new()
	ground.texture = texture
	ground.centered = false
	ground.position = corner(block)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.add_child(ground)
	var foam: Sprite2D
	if data()["espumas"].any(func(item) -> bool: return Vector2i(item[0], item[1]) == block):
		foam = Sprite2D.new()
		foam.texture = load(_path("espuma", block))
		foam.centered = false
		foam.position = corner(block)
		foam.scale = Vector2(2, 2)
		foam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var wave := ShaderMaterial.new()
		wave.shader = preload("res://assets/shaders/isle_beach_foam.gdshader")
		foam.material = wave
		_foam.add_child(foam)
	_blocks[block] = [ground, foam]


## Depois que o mundo montou os atores e o Porto natural pôs os muros.
func _people_the_place() -> void:
	var stage := get_parent().get_parent() if is_inside_tree() else null
	var actors := stage.get_node_or_null("DepthSortedWorld") as Node2D if stage != null else null
	if actors == null: return
	_watch_from_above(stage)
	var travels := ViajantesNorte.on()
	var gaps := {}
	for tile: Vector2i in GAPS + (PATHS if travels else []): gaps[Vector2i((PortLayout.iso(Vector2(tile)) + Vector2(.5, .5)).floor())] = true
	for node in actors.get_children():
		if not node.is_in_group("porto_natural"): continue
		if node is PortoNatural.Relief and gaps.has(Vector2i(node.position)): node.visible = false
		elif node is PortoNatural.Plant and node.reeds >= 0 and not _near_water(node.position): node.visible = false   # junco da praia que virou areia
	var gate: Piece
	for place in PLACES:
		var entry := piece(place[0])
		if entry.is_empty(): continue
		var node := Piece.new()
		node.texture = entry["texture"]
		node.pivot = Vector2(entry["pivot"]) + Vector2(0, place[2])
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node.position = PortLayout.iso(place[1]).round() + Vector2(0, place[2])
		node.add_to_group("continente_norte")
		actors.add_child(node)
		if place[0] == "terra_portao": gate = node
		if place[0] == "terra_tenda_b": _air.fires.append(PortLayout.iso(place[1]).round() + FIRE)


	if travels: _open_the_roads(stage, actors, gate)


## Quem guarda o Senu, a câmera e o progresso; os nós que precisam dele moram aqui para não mexer no coordenador.
func _host(stage: Node) -> Node:
	var host := stage
	while host != null and not "world_stage" in host: host = host.get_parent()
	return host


func _watch_from_above(stage: Node) -> void:
	var host := _host(stage)
	if host == null or not CameraNorte.on(): return
	var above := CameraNorte.new()
	above.game = host
	add_child(above)


func _open_the_roads(stage: Node, actors: Node2D, gate: Piece) -> void:
	var host := _host(stage)
	if host == null: return
	var travels := ViajantesNorte.new()
	travels.game = host
	travels.layout = get_parent()
	travels.actors = actors
	travels.portao(gate, Piece)
	travels.remendar(self)
	add_child(travels)


func _near_water(point: Vector2) -> bool:
	var layout := get_parent() as PortLayout
	var center := Vector2i(PortLayout.unproject(point).round())
	for y in range(-1, 2):
		for x in range(-1, 2):
			var tile := center + Vector2i(x, y)
			if not (layout.tiles.has(tile) or layout.land.has(tile) or layout.far_land.has(tile)): return true
	return false


## {texture, pivot} de uma peça do norte ou, para fardos, das peças de bairro. Vazio se ainda não existe: o lugar fica sem ela.
static func piece(id: String) -> Dictionary:
	if not id.begins_with("terra_"): return Bairros3D.entry(id)
	if not FileAccess.file_exists(PIECES + id + ".json") or not ResourceLoader.exists(PIECES + id + ".png"): return {}
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(PIECES + id + ".json"))
	return {"texture": load(PIECES + id + ".png"), "pivot": Vector2(meta["pivot"][0], meta["pivot"][1])} if meta is Dictionary else {}
