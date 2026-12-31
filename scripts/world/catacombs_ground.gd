extends Node2D

## Piso, paredes, água e colisão das Catacumbas do Eco (docs/CATACUMBAS.md). Fica abaixo dos
## atores, como o piso do Porto. Os dados vêm de catacombs_layout.gd.
##
## Só as paredes do fundo (noroeste e nordeste) sobem. Onde uma delas esconderia outro chão, ela
## desce em degraus de uma fiada, como muro quebrado: nunca cobre Senu nem um corredor.

const Port = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const Painted = preload("res://scripts/world/catacumbas_pintadas.gd")

const WALL := 60.0
const COURSE := 10.0
const LIP := 7.0
## Colunas por tile de parede: a menor largura de um degrau do muro quebrado.
const COLUMNS := 4
const BACKDROP := Color("070d10")
const GOLD := Color("c9a25a")
const VIOLET := Color("8a7fb8")
const PLASTER := Color("a59a84")
const OCHRE := Color("9a5a3c")
## Borda de cada lado do tile, no sentido horário do losango.
const EDGES := {Vector2i(1, 0): [Vector2(32, 0), Vector2(0, 16)], Vector2i(0, 1): [Vector2(0, 16), Vector2(-32, 0)],
	Vector2i(-1, 0): [Vector2(-32, 0), Vector2(0, -16)], Vector2i(0, -1): [Vector2(0, -16), Vector2(32, 0)]}

var revealed := false
var hero: Node2D
## Chão e paredes vêm da pintura (catacumbas_pintadas.gd); as salas só guardam os dados delas.
var painted := false
## Chão pisável e fundo (água funda, poço), pelos tiles do mundo.
var tiles := {}
## O chão mais a rocha do labirinto: até onde vai a sala, para as paredes.
var _filled := {}
var _body: StaticBody2D


func _ready() -> void:
	name = "CatacombsGround"
	z_index = -15
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("catacombs_ground")
	rebuild()


## Refaz chão, paredes e colisão; chamado de novo quando o Nicho Velado se abre.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	tiles = Plan.tiles(revealed)
	_filled = tiles.duplicate()
	for tile in Plan.maze_solids():
		_filled[tile] = {"room": "cata_nichos", "kind": "rock", "theme": "crypt", "color": Plan.room("cata_nichos")["color"]}
	_build_collision()
	painted = Painted.on()
	if painted:
		var art := Painted.new()
		art.revealed = revealed
		add_child(art)
	_build_chunks()
	_build_lights()
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Port.iso(Vector2(_filled.keys()[0])), Vector2.ZERO)
	for tile in _filled:
		area = area.expand(Port.iso(Vector2(tile)))
	draw_rect(area.grow(900.0), BACKDROP)


func _build_collision() -> void:
	_body = StaticBody2D.new()
	_body.name = "Walls"
	_body.collision_layer = 1
	_body.collision_mask = 6
	add_child(_body)
	# A beira da água funda e do poço barra o passo, não o olhar (crypt_enemy.gd).
	var brink := StaticBody2D.new()
	brink.name = "Brink"
	brink.collision_layer = 1
	brink.collision_mask = 6
	brink.add_to_group("crypt_brinks")
	add_child(brink)
	for tile: Vector2i in tiles:
		if not Plan.walkable(tiles[tile]):
			continue
		for direction: Vector2i in EDGES:
			var near: Dictionary = tiles.get(tile + direction, {})
			if not near.is_empty() and Plan.walkable(near):
				continue
			var shape := SegmentShape2D.new()
			shape.a = Port.iso(Vector2(tile)) + EDGES[direction][0]
			shape.b = Port.iso(Vector2(tile)) + EDGES[direction][1]
			var collider := CollisionShape2D.new()
			collider.shape = shape
			(_body if near.is_empty() else brink).add_child(collider)


## Um desenho por sala: as que estão fora da tela são descartadas pelo Godot.
func _build_chunks() -> void:
	var groups := {}
	for tile: Vector2i in _filled:
		var id: String = _filled[tile]["room"]
		if not groups.has(id):
			groups[id] = []
		groups[id].append(tile)
	for id in groups:
		var chunk := RoomChunk.new()
		chunk.name = "Sala_" + str(id)
		chunk.ground = self
		chunk.room_id = id
		chunk.coordinates = groups[id]
		chunk.position = Port.iso(Vector2(groups[id][0])).round()
		chunk.coordinates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		for tile: Vector2i in chunk.coordinates:
			for direction: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
				if _filled.has(tile + direction) or _open_stair(tile, direction):
					continue
				chunk.walls.append(_plan_wall(tile, direction, chunk.position))
		add_child(chunk)
	var water := Water.new()
	water.name = "Water"
	water.ground = self
	add_child(water)


func _build_lights() -> void:
	for light in Plan.LIGHTS + (Plan.SECRET_LIGHTS if revealed else []):
		var pool := LightPool.new()
		pool.position = Port.iso(Plan.at(light[0]))
		pool.radius = light[1]
		pool.shapes = _lit_shapes(light[0], pool.position)
		add_child(pool)


## Até onde uma lâmpada alcança: a sala dela com as paredes do fundo e o chão das vizinhas.
## Sem isto a luz pintaria o vazio em volta das salas.
func _lit_shapes(lamp: Vector2, origin: Vector2) -> Array[PackedVector2Array]:
	var own := PackedVector2Array()
	var others: Array[PackedVector2Array] = []
	for entry in Plan.ROOMS + Plan.PASSAGES:
		if entry.get("secret", false) and not revealed:
			continue
		var rect := Rect2(entry["rect"])
		var area := Rect2(Plan.at(rect.position) - Vector2(.5, .5), rect.size)
		var back := Port.iso(area.position) - origin
		var right := Port.iso(Vector2(area.end.x, area.position.y)) - origin
		var front := Port.iso(area.end) - origin
		var left := Port.iso(Vector2(area.position.x, area.end.y)) - origin
		if own.is_empty() and area.has_point(Plan.at(lamp)):
			var up := Vector2(0, -WALL)
			own = PackedVector2Array([left, left + up, back + up, right + up, right, front])
		else:
			others.append(PackedVector2Array([back, right, front, left]))
	var result: Array[PackedVector2Array] = [own]
	for floor_shape in others:
		if own.is_empty():
			result.append(floor_shape)
		else:
			# Onde a parede da sala já recebe luz, o chão de trás não soma outra vez.
			result.append_array(Geometry2D.clip_polygons(floor_shape, own))
	return result


## A boca da escada de chegada não tem parede.
static func _open_stair(tile: Vector2i, direction: Vector2i) -> bool:
	var local := tile - Plan.ORIGIN
	return direction == Vector2i(0, -1) and local.y == -7 and local.x >= 5 and local.x <= 7


## Uma parede de um tile: pontas no chão e a altura de cada coluna.
func _plan_wall(tile: Vector2i, direction: Vector2i, origin: Vector2) -> Dictionary:
	var center := Port.iso(Vector2(tile))
	var a: Vector2 = center + EDGES[direction][0]
	var b: Vector2 = center + EDGES[direction][1]
	var heights := PackedFloat32Array()
	for column in range(COLUMNS):
		heights.append(minf(_clear_height(a.lerp(b, (column + .1) / COLUMNS)), _clear_height(a.lerp(b, (column + .9) / COLUMNS))))
	if heights[0] < WALL and heights[COLUMNS - 1] < WALL and _alone(tile, direction):
		# Canto chanfrado de lado: um meio-fio, não uma fileira de dentes.
		heights.fill(COURSE)
	return {"a": a - origin, "b": b - origin, "heights": heights, "left": direction.x != 0, "tile": tile, "full": heights[0] >= WALL and heights[COLUMNS - 1] >= WALL}


## Nenhum tile vizinho continua a mesma parede.
func _alone(tile: Vector2i, direction: Vector2i) -> bool:
	var along := Vector2i(absi(direction.y), absi(direction.x))
	for side in [tile + along, tile - along]:
		if _filled.has(side) and not _filled.has(side + direction):
			return false
	return true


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
	var room_id := ""
	var coordinates: Array = []
	var walls: Array = []
	var style := ""
	var tone := Color.WHITE

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var room := Plan.room(room_id)
		style = str(room["wall"])
		tone = Color(room["color"]).darkened(.08)

	func _draw() -> void:
		if ground.painted:
			return
		for tile: Vector2i in coordinates:
			_floor(tile)
		for tile: Vector2i in coordinates:
			_floor_details(tile)
		for seal in Plan.SEALS:
			if Plan.room_at(Plan.at(seal[0])) == room_id:
				_seal(_iso(Plan.at(seal[0])), seal[1], seal[2])
		for tile: Vector2i in coordinates:
			_water_steps(tile)
		if room_id == "cata_rotunda":
			_well()
		for wall in walls:
			_contact(wall)
		for wall in walls:
			_wall(wall)
		for tile: Vector2i in coordinates:
			for direction: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if not ground._filled.has(tile + direction):
					_lip(tile, direction)

	## Pontos perto da origem do nó: longe dela, a precisão do desenho não fecha faixas finas.
	func _iso(tile: Vector2) -> Vector2:
		return Port.iso(tile) - position

	# Quadriláteros soltos e linhas saem no mesmo lote da placa de vídeo; polígonos, polilinhas e
	# círculos custam uma chamada cada. Por isso tudo aqui é feito de quadriláteros.
	func _quad(points: PackedVector2Array, color: Color) -> void:
		draw_primitive(points, PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _path(points: PackedVector2Array, color: Color, width: float) -> void:
		for index in range(points.size() - 1):
			draw_line(points[index], points[index + 1], color, width)

	func _spot(at: Vector2, size: Vector2, color: Color) -> void:
		_quad(PackedVector2Array([at, at + Vector2(size.x, 0), at + size, at + Vector2(0, size.y)]), color)

	## Um disco pequeno, em oito lados.
	func _disc(center: Vector2, radius: float, color: Color) -> void:
		var edge := PackedVector2Array()
		for side in range(8):
			edge.append(center + Vector2.from_angle((side + .5) * TAU / 8.0) * radius)
		_fill(edge, color)

	func _fill(points: PackedVector2Array, color: Color) -> void:
		for index in range(1, points.size() - 1, 2):
			var last := mini(index + 2, points.size() - 1)
			_quad(PackedVector2Array([points[0], points[index], points[index + 1], points[last]]), color)

	func _diamond(center: Vector2) -> PackedVector2Array:
		return PackedVector2Array([center + Vector2(0, -16), center + Vector2(32, 0), center + Vector2(0, 16), center + Vector2(-32, 0)])

	func _floor(tile: Vector2i) -> void:
		var entry: Dictionary = ground._filled[tile]
		if entry["kind"] in ["rock", "pit"]:
			return
		var center := _iso(Vector2(tile))
		var top := _diamond(center)
		var color: Color = entry["color"]
		var texture := Port.ground_texture(entry["theme"])
		if texture != null:
			var uvs := PackedVector2Array()
			for corner in top:
				uvs.append((corner + position) / Port.GROUND_SIZE)
			var tint := Port.ground_tint(color)
			draw_primitive(top, PackedColorArray([tint, tint, tint, tint]), uvs, texture)
		else:
			_quad(top, color)

	func _floor_details(tile: Vector2i) -> void:
		var entry: Dictionary = ground._filled[tile]
		if entry["kind"] in ["rock", "pit"]:
			return
		var center := _iso(Vector2(tile))
		var top := _diamond(center)
		var noise := posmod(tile.x * 31 + tile.y * 57, 23)
		if entry["kind"] == "floor" and noise < 3:
			# Laje rachada, em pontos fixos.
			var turn := 1 if noise == 1 else -1
			_path(PackedVector2Array([center + Vector2(-11 * turn, -5), center + Vector2(-2 * turn, 0), center + Vector2(1, 4), center + Vector2(9 * turn, 6)]), Color(.05, .07, .08, .5), 1)
		match entry["kind"]:
			"shallow":
				_quad(top, Color(.10, .29, .32, .58))
			"deep":
				_quad(top, Color(.02, .09, .12, .93))

	## Onde a pedra seca encontra a água, e a água rasa encontra a fossa: um degrau.
	func _water_steps(tile: Vector2i) -> void:
		var kind: String = ground._filled[tile]["kind"]
		var center := _iso(Vector2(tile))
		if kind == "deep":
			# As duas bordas de trás descem: a fossa tem fundo, não é uma mancha.
			var pool := PackedVector2Array()
			for deep in Plan.DEEP:
				if deep.has_point(tile - Plan.ORIGIN):
					var area := Rect2(Vector2(deep.position + Plan.ORIGIN) - Vector2(.5, .5), Vector2(deep.size))
					pool = PackedVector2Array([_iso(area.position), _iso(Vector2(area.end.x, area.position.y)), _iso(area.end), _iso(Vector2(area.position.x, area.end.y))])
			for direction: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
				if ground._filled.get(tile + direction, {}).get("kind", "") == "deep":
					continue
				var from: Vector2 = center + ground.EDGES[direction][0]
				var to: Vector2 = center + ground.EDGES[direction][1]
				for band in range(3):
					var low := Vector2(0, (3 - band) * 5.0)
					var face := PackedVector2Array([from, to, to + low, from + low])
					for part in Geometry2D.intersect_polygons(face, pool):
						_fill(part, Color(.20, .40, .42, .16 if direction.x != 0 else .24))
			return
		if kind not in ["floor", "shallow"]:
			return
		for direction: Vector2i in ground.EDGES:
			var near: Dictionary = ground._filled.get(tile + direction, {})
			var other := str(near.get("kind", ""))
			var a: Vector2 = center + ground.EDGES[direction][0]
			var b: Vector2 = center + ground.EDGES[direction][1]
			var toward_view := direction.x > 0 or direction.y > 0
			if kind == "floor" and other in ["shallow", "deep"]:
				if toward_view:
					var low_a := a + Vector2(0, 5)
					var low_b := b + Vector2(0, 5)
					# Na beira da sala o degrau acaba junto com o piso, sem ponta no vazio.
					if not ground._filled.has(tile + Vector2i(direction.y, direction.x)):
						if a.y > b.y:
							low_a = a + Vector2(signf(b.x - a.x) * 10, 0)
						else:
							low_b = b + Vector2(signf(a.x - b.x) * 10, 0)
					_quad(PackedVector2Array([a, b, low_b, low_a]), Color("3c4a48"))
					draw_line(low_a, low_b, Color(.62, .82, .80, .5), 1)
				draw_line(a, b, Color("93a19a"), 1)
			elif kind == "shallow" and other == "deep":
				draw_line(a, b, Color(.55, .78, .78, .38), 1)

	## O poço: as duas paredes de dentro que se veem descem até o escuro.
	func _well() -> void:
		var well := Rect2(Vector2(Plan.WELL.position + Plan.ORIGIN) - Vector2(.5, .5), Vector2(Plan.WELL.size))
		var hole := PackedVector2Array([_iso(well.position), _iso(Vector2(well.end.x, well.position.y)), _iso(well.end), _iso(Vector2(well.position.x, well.end.y))])
		_quad(hole, Color("04080b"))
		for band in range(5, 0, -1):
			var drop := Vector2(0, band * 9.0)
			var shade := 1.0 - (band - 1) / 5.0
			for side in [[hole[3], hole[0], Color("4a4c50")], [hole[0], hole[1], Color("63625f")]]:
				var face := PackedVector2Array([side[0], side[1], side[1] + drop, side[0] + drop])
				for piece in Geometry2D.intersect_polygons(face, hole):
					_fill(piece, Color("04080b").lerp(side[2], shade * .8))

	func _seal(center: Vector2, radius: float, color: Color) -> void:
		draw_set_transform(center, 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(color, .55), 2)
		draw_arc(Vector2.ZERO, radius - 9, 0, TAU, 64, Color(color.darkened(.2), .5), 1)
		var star := PackedVector2Array()
		for point in range(17):
			var angle := point * TAU / 16.0
			star.append(Vector2.from_angle(angle) * radius * (.62 if point % 2 == 0 else .3))
		_path(star, Color(color.darkened(.15), .5), 1)
		draw_set_transform(Vector2.ZERO)

	## Sombra de contato no piso, ao pé da parede.
	func _contact(wall: Dictionary) -> void:
		var inward := Vector2(32, 16) if wall["left"] else Vector2(-32, 16)
		for reach in [.42, .2]:
			_quad(PackedVector2Array([wall["a"], wall["b"], wall["b"] + inward * reach, wall["a"] + inward * reach]), Color(.01, .02, .03, .17))

	func _lip(tile: Vector2i, direction: Vector2i) -> void:
		var center := _iso(Vector2(tile))
		var a: Vector2 = center + ground.EDGES[direction][0]
		var b: Vector2 = center + ground.EDGES[direction][1]
		var up := Vector2(0, -ground.LIP)
		var color := tone.darkened(.5 if direction.x != 0 else .4)
		_quad(PackedVector2Array([a, b, b + up, a + up]), color)
		draw_line(a + up, b + up, color.lightened(.3), 1)

	# ------------------------------------------------------------ paredes

	func _wall(wall: Dictionary) -> void:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var heights: PackedFloat32Array = wall["heights"]
		var color := tone.darkened(.28) if wall["left"] else tone
		var tile: Vector2i = wall["tile"]
		var seed := tile.x + tile.y * 3
		var from := 0
		while from < heights.size():
			# Colunas vizinhas da mesma altura saem num bloco só.
			var to := from + 1
			while to < heights.size() and heights[to] == heights[from]:
				to += 1
			_masonry(a.lerp(b, float(from) / heights.size()), a.lerp(b, float(to) / heights.size()), heights[from], color, seed)
			from = to
		draw_line(a + Vector2(0, -1), b + Vector2(0, -1), color.darkened(.42), 2)
		if wall["full"]:
			_dress(a, b, color, tile, wall["left"])

	func _masonry(a: Vector2, b: Vector2, height: float, color: Color, seed: int) -> void:
		var up := Vector2(0, -height)
		_quad(PackedVector2Array([a, b, b + up, a + up]), color)
		var row := 1
		while row * ground.COURSE < height:
			var lift := Vector2(0, -row * ground.COURSE)
			draw_line(a + lift, b + lift, color.darkened(.18), 1)
			if absf(b.x - a.x) > 20.0:
				var joint := a.lerp(b, .25 if (row + seed) % 2 == 0 else .75) + lift
				draw_line(joint, joint + Vector2(0, ground.COURSE), color.darkened(.22), 1)
			row += 1
		draw_line(a + up, b + up, color.lightened(.22), 2)

	func _at(a: Vector2, b: Vector2, u: float, h: float) -> Vector2:
		return a.lerp(b, u) + Vector2(0, -h)

	func _plate(a: Vector2, b: Vector2, u0: float, u1: float, h0: float, h1: float, color: Color) -> void:
		_quad(PackedVector2Array([_at(a, b, u0, h0), _at(a, b, u1, h0), _at(a, b, u1, h1), _at(a, b, u0, h1)]), color)

	## O que está pintado ou cavado em cada sala, um motivo por tile de parede cheia.
	func _dress(a: Vector2, b: Vector2, color: Color, tile: Vector2i, left: bool) -> void:
		var dim := .25 if left else 0.0
		var number := posmod(tile.x * 7 + tile.y * 13, 97)
		match style:
			"frieze":
				_loculus(a, b, 9, 28, number, dim)
				_frieze(a, b, dim)
			"loculi":
				_loculus(a, b, 7, 24, number, dim)
				_loculus(a, b, 32, 49, number * 3 + 1, dim)
			"flooded":
				_loculus(a, b, 33, 50, number, dim)
				_plate(a, b, 0, 1, 0, 22, Color(.08, .24, .23, .5))
				draw_line(_at(a, b, 0, 22), _at(a, b, 1, 22), Color(.55, .72, .62, .5), 1)
				for drip in range(3):
					var u := .15 + drip * .3
					draw_line(_at(a, b, u, 22), _at(a, b, u, 14 - posmod(number * (drip + 2), 9)), Color(.45, .62, .52, .4), 1)
			"garland":
				_plate(a, b, 0, 1, 0, 13, Color("6b382e").darkened(dim))
				draw_line(_at(a, b, 0, 14), _at(a, b, 1, 14), GOLD.darkened(.2 + dim), 1)
				var rope := PackedVector2Array()
				for step in range(9):
					var u := step / 8.0
					rope.append(_at(a, b, u, 46 - sin(u * PI) * 10))
				_path(rope, Color("5f7d4e").darkened(dim), 3)
				for step in [2, 4, 6]:
					_spot(rope[step] + Vector2(-1, -1), Vector2(2, 2), Color("b8604a").darkened(dim))
				draw_line(rope[0], rope[0] + Vector2(0, 9), Color("b8604a").darkened(dim), 2)
				_plate(a, b, 0, 1, 52, 57, Color("2b4449").darkened(dim))
			"shadows":
				# Sombras pintadas, sem dono. Uma em cada três ergue o braço.
				var ink := Color(.06, .06, .10, .74)
				var tall := 34.0 + number % 3 * 3
				_plate(a, b, .3, .7, 3, tall - 13, ink)
				_plate(a, b, .22, .78, tall - 17, tall - 9, ink)
				_disc(_at(a, b, .5, tall - 4), 4.5, ink)
				if number % 3 == 0:
					draw_line(_at(a, b, .74, tall - 12), _at(a, b, .95, tall + 4), ink, 3)
				draw_line(_at(a, b, 0, 53), _at(a, b, 1, 53), VIOLET.darkened(.1 + dim), 1)
			"voices":
				# Ondas de som que saem de um ponto e encontram as do tile vizinho.
				for ring in range(3):
					var wave := PackedVector2Array()
					for step in range(13):
						var angle := step * PI / 12.0
						var reach := 7.0 + ring * 7.0
						wave.append(_at(a, b, clampf(.5 + cos(angle) * reach / 40.0, 0, 1), 18 + sin(angle) * reach * 1.25))
					_path(wave, (OCHRE if (tile.x + tile.y) % 2 == 0 else Color("4c7f86")).darkened(dim), 1)
				_disc(_at(a, b, .5, 18), 2.0, GOLD.darkened(dim))
				_plate(a, b, 0, 1, 50, 56, Color("2b4449").darkened(dim))
			"mourners":
				_plate(a, b, 0, 1, 8, 52, Color(OCHRE.darkened(.25 + dim), .42))
				if _scraped(tile):
					_scrape(a, b)
				else:
					_mourner(a, b, dim)
				draw_line(_at(a, b, 0, 52), _at(a, b, 1, 52), GOLD.darkened(.15 + dim), 1)
				draw_line(_at(a, b, 0, 8), _at(a, b, 1, 8), GOLD.darkened(.3 + dim), 1)
			"tomb":
				_plate(a, b, 0, 1, 34, 57, Color("23243c").darkened(dim))
				for star in range(4):
					var spot := _at(a, b, .14 + star * .24, 38 + posmod(number * (star + 3), 16)).round()
					_spot(spot, Vector2(2, 2) if star == number % 4 else Vector2.ONE, Color("d9c98f").darkened(dim))
				_plate(a, b, 0, .16, 0, 34, color.lightened(.09))
				_plate(a, b, 0, 1, 30, 34, GOLD.darkened(.3 + dim))
				_loculus(a, b, 7, 25, number, dim)

	## Um nicho de sepultamento: aberto, fechado com laje pintada ou com a laje quebrada.
	func _loculus(a: Vector2, b: Vector2, low: float, high: float, number: int, dim: float) -> void:
		var state := posmod(number, 5)
		_plate(a, b, .15, .87, low - 1, high + 1, tone.darkened(.42 + dim * .5))
		_plate(a, b, .19, .83, low, high, Color("0a1014"))
		if state in [0, 1]:
			_plate(a, b, .19, .83, low, high, PLASTER.darkened(.18 + dim))
			draw_line(_at(a, b, .19, high), _at(a, b, .83, high), PLASTER.lightened(.1).darkened(dim), 1)
			var mark := OCHRE.darkened(dim)
			var middle := (low + high) * .5
			if state == 0:
				# Laço de corda e risco: um nome que já não se lê.
				draw_line(_at(a, b, .34, middle), _at(a, b, .68, middle), mark, 1)
				draw_line(_at(a, b, .34, middle - 3), _at(a, b, .55, middle - 3), mark, 1)
			else:
				draw_line(_at(a, b, .51, middle - 5), _at(a, b, .51, middle + 2), mark, 1)
				draw_line(_at(a, b, .42, middle), _at(a, b, .60, middle), mark, 1)
				_spot(_at(a, b, .51, middle + 5).round() - Vector2(1, 1), Vector2(3, 2), mark)
		elif state == 2:
			_quad(PackedVector2Array([_at(a, b, .19, low), _at(a, b, .6, low), _at(a, b, .42, low + 7), _at(a, b, .19, high - 3)]), PLASTER.darkened(.24 + dim))
		else:
			# Alguém ainda está lá dentro.
			_plate(a, b, .19, .83, low, low + 2, tone.darkened(.55))
			var bone := Color("9c927c").darkened(.12 + dim)
			var skull := _at(a, b, .36 if state == 3 else .62, low + 4).round()
			_spot(skull + Vector2(-2, -2), Vector2(4, 3), bone)
			_spot(skull + Vector2(-1, -1), Vector2.ONE, Color("0a1014"))
			draw_line(_at(a, b, .48 if state == 3 else .28, low + 3), _at(a, b, .74 if state == 3 else .5, low + 3), bone.darkened(.15), 1)

	func _frieze(a: Vector2, b: Vector2, dim: float) -> void:
		_plate(a, b, 0, 1, 44, 56, Color("1e343a").darkened(dim))
		for index in range(6):
			var u := (index + .5) / 6.0
			var color: Color = [Color("c39e65"), Color("3e7373"), Color("be733a")][index % 3]
			_plate(a, b, u - .055, u + .055, 46, 53, color.darkened(dim))
			_plate(a, b, u - .03, u + .03, 53, 55, color.darkened(dim))
		for h in [44.0, 56.0]:
			draw_line(_at(a, b, 0, h), _at(a, b, 1, h), GOLD.darkened(.25 + dim), 1)

	## Uma carpideira de braços erguidos.
	func _mourner(a: Vector2, b: Vector2, dim: float) -> void:
		var robe := Color("cbbfa5").darkened(dim)
		var skin := Color("8a5a3e").darkened(dim)
		_quad(PackedVector2Array([_at(a, b, .28, 10), _at(a, b, .72, 10), _at(a, b, .6, 32), _at(a, b, .4, 32)]), robe)
		draw_line(_at(a, b, .42, 31), _at(a, b, .24, 45), skin, 2)
		draw_line(_at(a, b, .58, 31), _at(a, b, .76, 45), skin, 2)
		_disc(_at(a, b, .5, 37), 3.5, Color("1d1a1c"))
		_spot(_at(a, b, .5, 37).round() + Vector2(-1, 0), Vector2(3, 3), skin)

	## Duas figuras raspadas, lado a lado: ORIGIN + (-1; 21) e (-1; 22).
	func _scraped(tile: Vector2i) -> bool:
		var local := tile - Plan.ORIGIN
		return local.x == -1 and local.y in [21, 22]

	func _scrape(a: Vector2, b: Vector2) -> void:
		_plate(a, b, .16, .84, 9, 48, PLASTER.darkened(.3))
		for stroke in range(7):
			var h := 13.0 + stroke * 5.0
			draw_line(_at(a, b, .22 + stroke % 3 * .05, h), _at(a, b, .74 - stroke % 2 * .08, h + 4), PLASTER.darkened(.48), 1)
		var frame := PackedVector2Array([_at(a, b, .13, 8), _at(a, b, .87, 8), _at(a, b, .87, 50), _at(a, b, .13, 50), _at(a, b, .13, 8)])
		_path(frame, Color("d98a55"), 1)


## Luz quente no chão, em anéis: soma cor ao piso e às paredes, não aos atores.
class LightPool extends Node2D:
	const RINGS := 7
	const SIDES := 32
	var radius := 90.0
	var shapes: Array[PackedVector2Array] = []

	func _ready() -> void:
		z_index = 1
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive

	func _draw() -> void:
		var tone := Color(.95, .50, .18, .036)
		var warm := PackedColorArray([tone, tone, tone])
		for ring in range(RINGS):
			var reach := radius * (1.0 - float(ring) / RINGS)
			var circle := PackedVector2Array()
			for side in range(SIDES):
				circle.append(Vector2.from_angle(side * TAU / SIDES) * Vector2(reach, reach * .56))
			for shape in shapes:
				if shape.is_empty():
					continue
				for lit in Geometry2D.intersect_polygons(circle, shape):
					# Triângulos soltos entram num lote só; polígonos, um por um.
					var corners := Geometry2D.triangulate_polygon(lit)
					for index in range(0, corners.size(), 3):
						draw_primitive(PackedVector2Array([lit[corners[index]], lit[corners[index + 1]], lit[corners[index + 2]]]), warm, PackedVector2Array())


## O que se move na água: brilhos lentos e os anéis de quem anda nela. Só trabalha com Senu perto.
class Water extends Node2D:
	const STEP := .12
	const RIPPLE_LIFE := .9
	var ground: Node2D
	var _wet: Array[Vector2i] = []
	var _center := Vector2.ZERO
	var _clock := 0.0
	var _tick := 0.0
	var _ripples: Array = []
	var _last := {}
	var _splash := 0.0

	func _ready() -> void:
		z_index = 1
		for tile: Vector2i in ground.tiles:
			if ground.tiles[tile]["kind"] in ["shallow", "deep"]:
				_wet.append(tile)
				_center += Port.iso(Vector2(tile))
		_center /= maxf(1.0, _wet.size())

	func _process(delta: float) -> void:
		if not is_instance_valid(ground.hero) or ground.hero.global_position.distance_to(_center) > 900.0:
			return
		_clock += delta
		_tick -= delta
		_splash = maxf(0.0, _splash - delta)
		if _tick > 0.0:
			return
		_tick = STEP
		for ripple in _ripples:
			ripple["age"] += STEP
		_ripples = _ripples.filter(func(ripple: Dictionary) -> bool: return ripple["age"] < RIPPLE_LIFE)
		_stir(ground.hero, true)
		for enemy in get_tree().get_nodes_in_group("crypt_enemies"):
			_stir(enemy, false)
		queue_redraw()

	## Um passo na água rasa abre um anel; o de Senu também soa.
	func _stir(walker: Node2D, is_hero: bool) -> void:
		var at := walker.global_position
		var key := walker.get_instance_id()
		if at.distance_to(_last.get(key, Vector2.INF)) < 13.0:
			return
		_last[key] = at
		var entry: Dictionary = ground.tiles.get(Vector2i(Port.unproject(at).round()), {})
		if entry.get("kind", "") != "shallow":
			return
		_ripples.append({"at": at, "age": 0.0})
		if is_hero and _splash <= 0.0:
			_splash = .42
			if Sfx.has_bank("water_plop"):
				Sfx.play(self, "water_plop", at, -9.0)

	func _draw() -> void:
		for tile in _wet:
			var center := Port.iso(Vector2(tile))
			var phase := posmod(tile.x * 5 + tile.y * 11, 17) / 17.0
			var wave := sin((_clock * .5 + phase) * TAU)
			if wave < .35:
				continue
			var at := (center + Vector2((phase - .5) * 26.0, (posmod(tile.x * 3 + tile.y * 7, 5) - 2) * 3.0)).round()
			draw_line(at, at + Vector2(5 + roundf(wave * 5), 0), Color(.60, .84, .84, .14 + wave * .16), 1)
		for ripple in _ripples:
			var t: float = ripple["age"] / RIPPLE_LIFE
			draw_set_transform(ripple["at"], 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 5.0 + t * 15.0, 0, TAU, 20, Color(.72, .90, .88, (1.0 - t) * .5), 1)
			draw_set_transform(Vector2.ZERO)
