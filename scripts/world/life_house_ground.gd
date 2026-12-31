extends Node2D

## Chão, paredes, muretas, luz e colisão da Casa da Vida (docs/CASA_DA_VIDA.md). Fica abaixo dos
## atores, como o piso das Catacumbas, de quem usa a poça de luz e a conta do fogo. As pinturas
## vêm de life_house_paint.gd. Só as paredes do fundo sobem; perto de uma passagem elas descem
## em degraus de uma fiada, como nas Catacumbas, para nunca cobrir Senu.

const Port = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Paint = preload("res://scripts/world/life_house_paint.gd")
const Crypt = preload("res://scripts/world/catacombs_ground.gd")

const WALL := 60.0
const COURSE := Crypt.COURSE
const COLUMNS := 4
const LIP := 7.0
const BACKDROP := Color("0b0a0d")
const EDGES := Crypt.EDGES
const NIGHT := Color(.30, .42, .70)
const DAY := Color(1.0, .92, .66)
## O pátio ao meio-dia, visto pelo vão da saída.
const OUTSIDE := Color("e6dcba")

var hero: Node2D
var game: Node
## Relógio do fogo, lido pela poça de luz e pela chama (catacombs_ground.gd).
var clock := 0.0
var tiles := {}
## Tiles que as paredes não podem cobrir: o chão e as muretas.
var _filled := {}
var _shafts: Node2D
var _sky: Node2D
var _sealed: Array = []


func _ready() -> void:
	name = "LifeHouseGround"
	z_index = -15
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tiles = Plan.tiles()
	_filled = tiles.duplicate()
	for local in Plan.inner_walls():
		_filled[local + Plan.ORIGIN] = Plan.inner_walls()[local]
	_build_collision()
	_build_chunks()
	_build_lights()


func _exit_tree() -> void:
	Paint.clear()


func _process(delta: float) -> void:
	clock += delta
	if is_instance_valid(game) and Engine.get_process_frames() % 30 == 0:
		set_darkness(game.day_night.darkness() if game.day_night != null else 0.0)
		set_sky(game.day_night.tint() if game.day_night != null else Color.WHITE)


## A conta do fogo é a das Catacumbas: a poça e a chama a pedem ao seu piso.
func fire(seed: float, time: float, quick := 1.0) -> float:
	return Crypt.fire(seed, time, quick)


func fire_level(_stir: float) -> float:
	return 1.0


## A luz das janelas da Ala da Luz segue a hora do Porto: 0 é dia claro, 1 é noite fechada.
func set_darkness(dark: float) -> void:
	_shafts.modulate = DAY.lerp(NIGHT, dark) * lerpf(1.0, .5, dark)


## O pátio no vão da saída tem a cor do céu do Porto (day_night.gd, tint).
func set_sky(tint: Color) -> void:
	_sky.modulate = Color(OUTSIDE * tint, 1)


## O Nicho só aparece depois que a parede dele cai.
func show_niche(value: bool) -> void:
	for node in _sealed:
		node.visible = value


func _draw() -> void:
	var area := Rect2(Port.iso(Vector2(tiles.keys()[0])), Vector2.ZERO)
	for tile in tiles:
		area = area.expand(Port.iso(Vector2(tile)))
	draw_rect(area.grow(700.0), BACKDROP)


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	body.collision_layer = 1
	body.collision_mask = 6
	add_child(body)
	for tile: Vector2i in tiles:
		for direction: Vector2i in EDGES:
			if tiles.has(tile + direction):
				continue
			var shape := SegmentShape2D.new()
			shape.a = Port.iso(Vector2(tile)) + EDGES[direction][0]
			shape.b = Port.iso(Vector2(tile)) + EDGES[direction][1]
			var collider := CollisionShape2D.new()
			collider.shape = shape
			body.add_child(collider)


## Um desenho por sala: as que estão fora da tela são descartadas pelo Godot.
func _build_chunks() -> void:
	for entry in Plan.ROOMS:
		var chunk := RoomChunk.new()
		chunk.name = "Sala_" + str(entry["id"])
		chunk.ground = self
		chunk.room = entry
		chunk.coordinates = tiles.keys().filter(func(tile): return tiles[tile] == entry["id"])
		chunk.coordinates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		chunk.position = Port.iso(Vector2(chunk.coordinates[0])).round()
		# As muretas não são chão, mas encostam na parede do fundo: ela continua atrás delas.
		var low := Plan.inner_walls().keys().filter(func(local): return Plan.inner_walls()[local] == entry["id"])
		for tile: Vector2i in chunk.coordinates + low.map(func(local): return local + Plan.ORIGIN):
			for direction: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
				if not _filled.has(tile + direction):
					chunk.walls.append(_plan_wall(tile, direction, chunk.position))
		add_child(chunk)
		if entry["id"] == "vida_nicho":
			_sealed.append(chunk)


func _build_lights() -> void:
	for light in Plan.LIGHTS:
		var pool := Crypt.LightPool.new()
		pool.position = Port.iso(Plan.at(light[0]))
		pool.radius = light[1]
		pool.shapes = _lit_shapes(light[0], pool.position)
		pool.ground = self
		pool.seed = Crypt.fire_seed(light[0])
		add_child(pool)
		if Plan.room_at(Plan.at(light[0])) == "vida_nicho":
			_sealed.append(pool)
	_shafts = Shafts.new()
	_shafts.name = "Janelas"
	add_child(_shafts)
	_sky = Patio.new()
	_sky.name = "Patio"
	add_child(_sky)
	set_sky(Color.WHITE)


## A sala da lâmpada, com as paredes do fundo: a luz não pinta o vazio nem passa das paredes.
func _lit_shapes(lamp: Vector2, origin: Vector2) -> Array[PackedVector2Array]:
	for entry in Plan.ROOMS:
		var rect := Rect2(entry["rect"])
		var area := Rect2(Plan.at(rect.position) - Vector2(.5, .5), rect.size)
		if not area.has_point(Plan.at(lamp)):
			continue
		var up := Vector2(0, -WALL)
		var back := Port.iso(area.position) - origin
		var right := Port.iso(Vector2(area.end.x, area.position.y)) - origin
		var left := Port.iso(Vector2(area.position.x, area.end.y)) - origin
		return [PackedVector2Array([left, left + up, back + up, right + up, right, Port.iso(area.end) - origin])]
	return []


## Uma parede de um tile: pontas no chão e a altura de cada coluna, em fiadas inteiras.
func _plan_wall(tile: Vector2i, direction: Vector2i, origin: Vector2) -> Dictionary:
	var a: Vector2 = Port.iso(Vector2(tile)) + EDGES[direction][0]
	var b: Vector2 = Port.iso(Vector2(tile)) + EDGES[direction][1]
	var heights := []
	for column in range(COLUMNS):
		heights.append(minf(_clear_height(a.lerp(b, (column + .1) / COLUMNS)), _clear_height(a.lerp(b, (column + .9) / COLUMNS))))
	return {"a": a - origin, "b": b - origin, "heights": heights, "left": direction.x != 0, "tile": tile - Plan.ORIGIN}


## Até onde a parede sobe a partir de um ponto da borda sem cobrir outro chão.
func _clear_height(point: Vector2) -> float:
	var rise := 4.0
	while rise <= WALL + 4.0:
		if _filled.has(Vector2i(Port.unproject(point - Vector2(0, rise)).round())):
			return maxf(COURSE, floorf((rise - 4.0) / COURSE) * COURSE)
		rise += 4.0
	return WALL


# ---------------------------------------------------------------- desenho de uma sala

class RoomChunk extends Node2D:
	var ground: Node2D
	var room := {}
	var coordinates: Array = []
	var walls: Array = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var texture := Port.ground_texture(room["theme"])
		var tint: Color = room["tint"]
		for tile: Vector2i in coordinates:
			var center := _iso(Vector2(tile))
			var top := PackedVector2Array([center + Vector2(0, -16), center + Vector2(32, 0), center + Vector2(0, 16), center + Vector2(-32, 0)])
			var uvs := PackedVector2Array()
			for corner in top:
				uvs.append((corner + position) / Port.GROUND_SIZE)
			draw_primitive(top, PackedColorArray([tint, tint, tint, tint]), uvs, texture)
		var area: Rect2 = Rect2(room["rect"]).grow_individual(.5, .5, -.5, -.5)
		if room["id"] == "vida_registro":
			_page()
		for band in Plan.BANDS:
			if area.has_point(band[0].get_center()):
				_band(band[0], band[1], band[2])
		for runner in Plan.RUNNERS:
			if area.has_point(runner[0].position + Vector2(.2, .2)):
				_tiles_quad(runner[0], runner[1])
				_band(runner[0].grow_individual(0, -.12, 0, -.12), .08, runner[2])
		for wall in walls:
			var inward := Vector2(32, 16) if wall["left"] else Vector2(-32, 16)
			for reach in [.42, .2]:
				_flat(PackedVector2Array([wall["a"], wall["b"], wall["b"] + inward * reach, wall["a"] + inward * reach]), Color(.05, .03, .02, .20))
		for wall in walls:
			_wall(wall)
		for tile: Vector2i in coordinates:
			for direction: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if not ground._filled.has(tile + direction):
					_lip(tile, direction)

	## Pontos perto da origem do nó: longe dela, a precisão do desenho não fecha faixas finas.
	func _iso(tile: Vector2) -> Vector2:
		return Port.iso(tile) - position

	func _flat(points: PackedVector2Array, color: Color) -> void:
		var spot := Paint.white() / Vector2(Paint.atlas().get_size())
		draw_primitive(points, PackedColorArray([color, color, color, color]), PackedVector2Array([spot, spot, spot, spot]), Paint.atlas())

	func _tiles_quad(area: Rect2, color: Color) -> void:
		var from := Plan.at(area.position)
		var to := Plan.at(area.end)
		_flat(PackedVector2Array([_iso(from), _iso(Vector2(to.x, from.y)), _iso(to), _iso(Vector2(from.x, to.y))]), color)

	func _band(area: Rect2, width: float, color: Color) -> void:
		_tiles_quad(Rect2(area.position, Vector2(area.size.x, width)), color)
		_tiles_quad(Rect2(Vector2(area.position.x, area.end.y - width), Vector2(area.size.x, width)), color)
		_tiles_quad(Rect2(area.position + Vector2(0, width), Vector2(width, area.size.y - width * 2)), color)
		_tiles_quad(Rect2(Vector2(area.end.x - width, area.position.y + width), Vector2(width, area.size.y - width * 2)), color)

	## A folha pautada do Registro.
	func _page() -> void:
		_tiles_quad(Plan.PAGE, Color(.93, .84, .63, .34))
		for x in range(1, int(Plan.PAGE.size.x)):
			_tiles_quad(Rect2(Plan.PAGE.position + Vector2(x - .025, 0), Vector2(.05, Plan.PAGE.size.y)), Plan.RED)
		for y in range(1, int(Plan.PAGE.size.y)):
			_tiles_quad(Rect2(Plan.PAGE.position + Vector2(0, y - .025), Vector2(Plan.PAGE.size.x, .05)), Plan.RED)

	func _variant(tile: Vector2i) -> int:
		var number := posmod(tile.x * 7 + tile.y * 13, 97)
		match str(room["wall"]):
			"entrada":
				return 3 if tile == Vector2i(-1, 5) else number % 3
			"luz":
				return 3 if tile in Plan.WINDOWS else (2 if (tile.x + tile.y) % 3 == 0 else 0)
			"salao":
				return posmod(tile.x + tile.y, 2) * 2 + number % 2
		return number % 4

	func _wall(wall: Dictionary) -> void:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var heights: Array = wall["heights"]
		var tone := Color(.74, .72, .78) if wall["left"] else Color.WHITE
		# As passagens têm parede lisa: a pintura é da sala.
		var inside: bool = Rect2i(room["rect"]).has_point(wall["tile"])
		var cell := Paint.wall_cell(room["wall"] if inside else "entrada", _variant(wall["tile"]) if inside else posmod(wall["tile"].x + wall["tile"].y, 3))
		var from := 0
		while from < heights.size():
			# Colunas vizinhas da mesma altura saem num pedaço só.
			var to := from + 1
			while to < heights.size() and heights[to] == heights[from]:
				to += 1
			var u := float(from) / heights.size()
			var v := float(to) / heights.size()
			var up := Vector2(0, -float(heights[from]))
			var region := Rect2(cell.position.x + u * 32.0, cell.end.y + up.y, (v - u) * 32.0, -up.y)
			picture(self, a.lerp(b, u), a.lerp(b, v), up, region, tone)
			if heights[from] < WALL:
				# A pedra partida, vista de cima: a mesma borda clara das ruínas das Catacumbas.
				var left := a.lerp(b, u) + up
				var right := a.lerp(b, v) + up
				_flat(PackedVector2Array([left, right, right + Vector2(0, 2), left + Vector2(0, 2)]), Color(Paint.PALE.lightened(.15) * tone, 1))
			from = to

	## Um pedaço da pintura deitado no ângulo da parede.
	static func picture(node: CanvasItem, a: Vector2, b: Vector2, up: Vector2, region: Rect2, tone: Color) -> void:
		var size := Vector2(Paint.atlas().get_size())
		var uvs := PackedVector2Array([Vector2(region.position.x, region.end.y) / size, region.end / size, Vector2(region.end.x, region.position.y) / size, region.position / size])
		node.draw_primitive(PackedVector2Array([a, b, b + up, a + up]), PackedColorArray([tone, tone, tone, tone]), uvs, Paint.atlas())

	func _lip(tile: Vector2i, direction: Vector2i) -> void:
		var a: Vector2 = _iso(Vector2(tile)) + EDGES[direction][0]
		var b: Vector2 = _iso(Vector2(tile)) + EDGES[direction][1]
		var up := Vector2(0, -LIP)
		var color := Paint.SAND.darkened(.56 if direction.x != 0 else .44)
		_flat(PackedVector2Array([a, b, b + up, a + up]), color)
		_flat(PackedVector2Array([a + up, b + up, b + up + Vector2(0, 1), a + up + Vector2(0, 1)]), Paint.GOLD.darkened(.25))


## O pátio no vão da saída: a pintura clara do vão, na cor da hora.
class Patio extends Node2D:
	const TILE := Vector2(-1, 5)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Port.iso(Plan.at(TILE))

	func _draw() -> void:
		var edge: Array = EDGES[Vector2i(-1, 0)]
		var cell := Rect2(Paint.wall_cell("entrada", 3))
		var hole := Rect2(Paint.DOORWAY)
		var a: Vector2 = (edge[0] as Vector2).lerp(edge[1], hole.position.x / cell.size.x)
		var b: Vector2 = (edge[0] as Vector2).lerp(edge[1], hole.end.x / cell.size.x)
		RoomChunk.picture(self, a, b, Vector2(0, -hole.size.y), Rect2(cell.position + hole.position, hole.size), Color.WHITE)


## A claridade das janelas no chão da Ala da Luz, em três degraus. Curta e fraca: quem atravessa
## a sala é o feixe do enigma (entrega 2).
class Shafts extends Node2D:
	func _ready() -> void:
		z_index = 1
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive

	func _draw() -> void:
		var tone := Color(1, 1, 1, .08)
		for window in Plan.WINDOWS:
			var inward := Vector2(1, 0) if window.x == -3 else Vector2(0, 1)
			var side := Vector2(inward.y, inward.x)
			for ring in [[.0, 2.0, .30], [.2, 1.7, .24], [.4, 1.4, .18]]:
				var near: Vector2 = Plan.at(Vector2(window) - inward * (.45 - ring[0]))
				var far: Vector2 = Plan.at(Vector2(window) + inward * ring[1])
				var shape := PackedVector2Array([Port.iso(near - side * ring[2]), Port.iso(near + side * ring[2]), Port.iso(far + side * (ring[2] + .16)), Port.iso(far - side * (ring[2] + .16))])
				draw_primitive(shape, PackedColorArray([tone, tone, Color(tone, .05), Color(tone, .05)]), PackedVector2Array())
