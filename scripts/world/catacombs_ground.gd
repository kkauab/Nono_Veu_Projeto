extends Node2D

## Piso, paredes, água e colisão das Catacumbas do Eco (docs/CATACUMBAS.md). Fica abaixo dos
## atores, como o piso do Porto. Os dados vêm de catacombs_layout.gd.
##
## Só as paredes do fundo (noroeste e nordeste) sobem. Onde uma delas esconderia outro chão, ela
## desce em degraus de uma fiada, como muro quebrado: nunca cobre Senu nem um corredor.

const Port = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")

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
const SHADOW_INK := Color(.06, .06, .10, .74)
## Borda de cada lado do tile, no sentido horário do losango.
const EDGES := {Vector2i(1, 0): [Vector2(32, 0), Vector2(0, 16)], Vector2i(0, 1): [Vector2(0, 16), Vector2(-32, 0)],
	Vector2i(-1, 0): [Vector2(-32, 0), Vector2(0, -16)], Vector2i(0, -1): [Vector2(0, -16), Vector2(32, 0)]}

var revealed := false
var hero: Node2D
## Relógio do fogo: a chama de cada braseiro e a poça de luz dele leem o mesmo tempo.
var clock := 0.0
## A Tumba na luta das Irmãs: altura das chamas dela e brilho do Selo no chão, de 0 a 1. Mude por
## `dim_flames` e `glow_seal`, que chegam lá aos poucos. As duas carpideiras repintadas: `repaint`.
var tomb_fire := 1.0
var seal_glow := 0.0
var repainted := false
var _fire_goal := Vector2(1.0, 1.0)
var _seal_goal := Vector2(0.0, 1.0)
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


func _process(delta: float) -> void:
	clock += delta
	tomb_fire = move_toward(tomb_fire, _fire_goal.x, _fire_goal.y * delta)
	seal_glow = move_toward(seal_glow, _seal_goal.x, _seal_goal.y * delta)


func dim_flames(level: float, seconds := 1.0) -> void:
	level = clampf(level, 0.0, 1.0)
	_fire_goal = Vector2(level, absf(level - tomb_fire) / maxf(.01, seconds))


func glow_seal(level: float, seconds := .8) -> void:
	level = clampf(level, 0.0, 1.0)
	_seal_goal = Vector2(level, absf(level - seal_glow) / maxf(.01, seconds))


## Depois das Irmãs, as duas figuras raspadas da Capela aparecem pintadas.
func repaint(done: bool) -> void:
	if repainted == done:
		return
	repainted = done
	var chunk := get_node_or_null("Sala_cata_lamento")
	if chunk != null:
		chunk.queue_redraw()


## Quanto arde um fogo com este `stir`: só o ar parado da Tumba obedece a `dim_flames`.
func fire_level(stir: float) -> float:
	return tomb_fire if stir < 1.0 else 1.0


## O fôlego de um fogo, de 0 a 1: ondas lentas e uma mais curta, sem saltos. `seed` separa os fogos
## (vem do tile do braseiro) e `quick` pesa a onda curta: a chama usa toda, a poça só um pouco.
static func fire(seed: float, time: float, quick := 1.0) -> float:
	var slow := sin(time * 1.3 + seed) * .5 + sin(time * 2.9 + seed * 2.7) * .3
	var fast := sin(time * 7.1 + seed * 5.3) * .2 * quick
	return clampf(.5 + (slow + fast) * .5, 0.0, 1.0)


static func fire_seed(tile: Vector2) -> float:
	return fposmod(tile.x * 1.37 + tile.y * 2.11, TAU)


## Quanto o fogo de um tile se mexe: na Tumba o ar não corre e as chamas ficam quase paradas.
static func fire_stir(tile: Vector2) -> float:
	return .25 if Plan.room_at(Plan.at(tile)) == "cata_tumba" else 1.0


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
		pool.ground = self
		pool.seed = fire_seed(light[0])
		pool.stir = fire_stir(light[0])
		add_child(pool)
	for seal in Plan.SEALS:
		if Plan.room_at(Plan.at(seal[0])) == "cata_tumba":
			var glow := SealGlow.new()
			glow.name = "SeloAceso"
			glow.position = Port.iso(Plan.at(seal[0])).round()
			glow.radius = seal[1]
			glow.ground = self
			add_child(glow)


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
		if style in PaintedLife.STYLES:
			var painted := PaintedLife.new()
			painted.name = "Pintura"
			painted.chunk = self
			add_child(painted)

	func _draw() -> void:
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
				_lotus_frieze(a, b, tile, dim)
				_plate(a, b, 0, 1, 52, 57, Color("2b4449").darkened(dim))
			"shadows":
				# Sombras pintadas, sem dono. Uma em cada três ergue o braço. A cabeça e o gesto
				# ficam em PaintedLife: elas olham para onde Senu vai.
				var ink := SHADOW_INK
				var tall := 34.0 + number % 3 * 3
				_plate(a, b, .3, .7, 3, tall - 13, ink)
				_plate(a, b, .22, .78, tall - 17, tall - 9, ink)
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
					if ground.repainted:
						_sister(a, b, tile.y - Plan.ORIGIN.y == 22, dim)
					else:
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

	## Friso de lótus e botões, como nas tumbas tebanas: flor aberta e botão alternados numa faixa
	## clara entre dois filetes, de um tile para o outro sem emenda.
	func _lotus_frieze(a: Vector2, b: Vector2, tile: Vector2i, dim: float) -> void:
		_plate(a, b, 0, 1, 36, 50, Color("c2b089").darkened(.18 + dim))
		var sepal := Color("4f7a58").darkened(dim)
		var petal := Color("3f6f9a").darkened(dim)
		var stem := Color("4f7a58").darkened(.15 + dim)
		for index in range(3):
			var u := (index + .5) / 3.0
			draw_line(_at(a, b, u, 37), _at(a, b, u, 41), stem, 1)
			if (index + tile.x + tile.y) % 2 == 0:
				# Flor aberta: cálice verde e três pétalas azuis em leque.
				_quad(PackedVector2Array([_at(a, b, u - .05, 44), _at(a, b, u, 41), _at(a, b, u + .05, 44), _at(a, b, u, 45)]), sepal)
				for lean in [-.09, 0.0, .09]:
					_quad(PackedVector2Array([_at(a, b, u + lean * .4 - .025, 44), _at(a, b, u + lean * .4 + .025, 44),
						_at(a, b, u + lean + .012, 49 - absf(lean) * 14), _at(a, b, u + lean - .012, 49 - absf(lean) * 14)]), petal)
			else:
				# Botão fechado.
				_quad(PackedVector2Array([_at(a, b, u - .035, 42), _at(a, b, u + .035, 42), _at(a, b, u + .012, 47), _at(a, b, u - .012, 47)]), sepal)
				_spot(_at(a, b, u, 47).round() - Vector2(0, 1), Vector2(1, 1), petal)
		for h in [36.0, 50.0]:
			draw_line(_at(a, b, 0, h), _at(a, b, 1, h), GOLD.darkened(.2 + dim), 1)

	## Uma carpideira de braços erguidos.
	func _mourner(a: Vector2, b: Vector2, dim: float) -> void:
		var robe := Color("cbbfa5").darkened(dim)
		var skin := Color("8a5a3e").darkened(dim)
		# Os braços balançam em PaintedLife.
		_quad(PackedVector2Array([_at(a, b, .28, 10), _at(a, b, .72, 10), _at(a, b, .6, 32), _at(a, b, .4, 32)]), robe)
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

	## As duas de volta, de mãos dadas na quina entre os tiles: o braço de fora erguido como o das
	## outras, o de dentro baixado. O mesmo rosto; uma em ouro velho, a outra em violeta.
	func _sister(a: Vector2, b: Vector2, violet: bool, dim: float) -> void:
		var robe := (Color("a596dc") if violet else Color("e2b85c")).darkened(dim * .35)
		var skin := Color("a56c49").darkened(dim * .35)
		var inner := 1.0 if violet else -1.0
		_plate(a, b, .16 if violet else 0.0, 1.0 if violet else .84, 9, 50, Color("7a4a36").darkened(dim * .5))
		_quad(PackedVector2Array([_at(a, b, .26, 10), _at(a, b, .74, 10), _at(a, b, .6, 32), _at(a, b, .4, 32)]), robe)
		draw_line(_at(a, b, .5, 11), _at(a, b, .5, 24), robe.darkened(.28), 1)
		_plate(a, b, .41, .59, 24, 26, robe.lightened(.4))
		draw_line(_at(a, b, .5 - inner * .08, 31), _at(a, b, .5 - inner * .27, 46), skin, 2)
		draw_line(_at(a, b, .5 + inner * .08, 30), _at(a, b, .5 + inner * .5, 21), skin, 2)
		_disc(_at(a, b, .5, 37), 4.0, Color("1d1a1c"))
		_spot(_at(a, b, .5, 37).round() + Vector2(-1, -1), Vector2(3, 4), skin)


## O que se mexe nas paredes pintadas de uma sala, por cima do desenho parado dela: as carpideiras
## balançam os braços fora de compasso e param com Senu perto; as sombras da Câmara viram a cabeça
## para onde Senu vai (meio segundo à frente) e, com ele parado, uma ensaia o golpe da khopesh;
## as estrelas da Tumba cintilam; nos nichos, um pano de linho balança e um amuleto brilha; no
## Salão das Duas Vozes, cada onda pintada solta um eco que corre para fora, uma voz de cada vez.
class PaintedLife extends Node2D:
	const STYLES := ["mourners", "shadows", "tomb", "loculi", "voices"]
	const STEP := 1.0 / 12.0
	const LINEN := Color("b9ad8c")
	const SKIN := Color("8a5a3e")
	var chunk: Node2D
	var _figures: Array = []
	var _center := Vector2.ZERO
	var _time := 0.0
	var _tick := 0.0
	var _last := Vector2.INF
	var _velocity := Vector2.ZERO
	var _ahead := Vector2.ZERO
	var _still := 0.0
	var _gesture_wait := 1.5

	## Retângulo em quadrilátero: sai no mesmo lote das linhas (draw_rect abriria outro a cada troca).
	func _box(area: Rect2, color: Color) -> void:
		var corners := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
		draw_primitive(corners, PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var count := 0
		for wall in chunk.walls:
			if not wall["full"]:
				continue
			var a: Vector2 = wall["a"]
			var b: Vector2 = wall["b"]
			var tile: Vector2i = wall["tile"]
			var number := posmod(tile.x * 7 + tile.y * 13, 97)
			var dim := .25 if wall["left"] else 0.0
			var base := {"a": a, "b": b, "dim": dim, "number": number, "phase": fposmod(number * 2.39, TAU)}
			_center += a.lerp(b, .5)
			count += 1
			match chunk.style:
				"mourners":
					var local := tile - Plan.ORIGIN
					if not (local.x == -1 and local.y in [21, 22]):
						base.merge({"kind": "mourner", "speed": .75 + posmod(number, 7) * .07, "clock": number * .37})
						_figures.append(base)
				"voices":
					# Tiles vizinhos em contratempo: as duas vozes se alternam ao longo da parede.
					base.merge({"kind": "voice", "warm": (tile.x + tile.y) % 2 == 0})
					_figures.append(base)
				"shadows":
					base.merge({"kind": "shadow", "tall": 34.0 + number % 3 * 3, "look": 0.0, "lift": 0.0, "gesture": -1.0, "raised": number % 3 == 0})
					_figures.append(base)
				"tomb":
					for star in range(4):
						if posmod(number + star * 3, 4) == 0:
							var spot := {"kind": "star", "at": a.lerp(b, .14 + star * .24) + Vector2(0, -(38 + posmod(number * (star + 3), 16))), "speed": .7 + star * .23}
							_figures.append(base.merged(spot))
				"loculi":
					for niche in [[7.0, 24.0, number], [32.0, 49.0, number * 3 + 1]]:
						var state := posmod(niche[2], 5)
						var extra := {"low": niche[0], "high": niche[1], "phase": fposmod(niche[2] * 1.7, TAU)}
						if state in [3, 4] and posmod(niche[2], 3) == 0:
							extra["kind"] = "linen"
							extra["u"] = .7 if state == 3 else .3
							_figures.append(base.merged(extra))
						elif state == 2 and posmod(niche[2], 2) == 0:
							extra["kind"] = "glint"
							_figures.append(base.merged(extra))
		_center /= maxf(1.0, count)

	func _process(delta: float) -> void:
		var hero: Node2D = chunk.ground.hero
		if _figures.is_empty() or not is_instance_valid(hero) or hero.global_position.distance_to(global_position + _center) > 900.0:
			_last = Vector2.INF
			return
		_time += delta
		var at := hero.global_position
		if _last.x != INF and delta > 0.0:
			_velocity = _velocity.lerp((at - _last) / delta, clampf(delta * 6.0, 0.0, 1.0))
		_last = at
		_ahead = at + _velocity * .5
		_still = _still + delta if _velocity.length() < 12.0 else 0.0
		var attacking := float(hero.get("attack_timer")) > 0.0
		if chunk.style == "shadows":
			_gesture_wait -= delta
			if _gesture_wait <= 0.0 and _still > 1.0:
				_gesture_wait = randf_range(2.6, 4.2)
				var idle := _figures.filter(func(figure: Dictionary) -> bool: return not figure["raised"] and figure["gesture"] < 0.0)
				if not idle.is_empty():
					idle.pick_random()["gesture"] = 0.0
		for figure in _figures:
			var spot: Vector2 = global_position + (figure["a"] as Vector2).lerp(figure["b"], .5)
			match figure["kind"]:
				"mourner":
					# Param quando Senu chega perto, no meio do gesto.
					var calm := smoothstep(70.0, 140.0, spot.distance_to(at))
					figure["clock"] += delta * calm
				"shadow":
					var aim := clampf((_ahead.x - spot.x) / 90.0, -1.0, 1.0)
					figure["look"] = move_toward(figure["look"], aim, delta * 3.0)
					if figure["gesture"] >= 0.0:
						figure["gesture"] += delta
						# Sobe, segura e desce; o golpe de Senu desfaz o ensaio.
						var g: float = figure["gesture"]
						figure["lift"] = smoothstep(0.0, .7, g) * (1.0 - smoothstep(1.6, 2.3, g))
						if g > 2.3 or attacking:
							figure["gesture"] = -1.0
					else:
						figure["lift"] = move_toward(figure["lift"], 0.0, delta * 3.0)
		_tick -= delta
		if _tick <= 0.0:
			_tick = STEP
			queue_redraw()

	func _at(a: Vector2, b: Vector2, u: float, h: float) -> Vector2:
		return a.lerp(b, u) + Vector2(0, -h)

	func _disc(center: Vector2, radius: float, color: Color) -> void:
		var edge := PackedVector2Array()
		for side in range(8):
			edge.append(center + Vector2.from_angle((side + .5) * TAU / 8.0) * radius)
		# Em quadriláteros, como em RoomChunk: polígono custaria uma chamada por cabeça.
		for index in range(1, 7, 2):
			draw_primitive(PackedVector2Array([edge[0], edge[index], edge[index + 1], edge[index + 2]]), PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _draw() -> void:
		for figure in _figures:
			var a: Vector2 = figure["a"]
			var b: Vector2 = figure["b"]
			var dim: float = figure["dim"]
			match figure["kind"]:
				"mourner":
					var t: float = figure["clock"] * figure["speed"]
					var skin := SKIN.darkened(dim)
					# Cada braço no seu tempo: fora de compasso entre si e entre as figuras.
					for arm in [[.42, .24, sin(t + figure["phase"]) * .3], [.58, .76, -sin(t * 1.17 + figure["phase"] + 2.1) * .3]]:
						var shoulder := _at(a, b, arm[0], 31)
						var hand := shoulder + (_at(a, b, arm[1], 45) - shoulder).rotated(arm[2])
						draw_line(shoulder.round(), hand.round(), skin, 2)
					_disc(_at(a, b, .5, 37), 3.5, Color("1d1a1c").darkened(dim * .5))
					_box(Rect2(_at(a, b, .5, 37).round() + Vector2(-1, 0), Vector2(3, 3)), skin)
				"shadow":
					var tall: float = figure["tall"]
					var look: float = figure["look"]
					var head := _at(a, b, .5 + look * .09, tall - 4)
					_disc(head, 4.5, SHADOW_INK)
					if absf(look) > .35:
						# O perfil: nariz e queixo para o lado em que olha.
						_box(Rect2(head.round() + Vector2(4 if look > 0.0 else -6, -1), Vector2(2, 2)), SHADOW_INK)
					var lift: float = figure["lift"]
					if lift > .04:
						var shoulder := _at(a, b, .72, tall - 12)
						var hand := shoulder.lerp(_at(a, b, .97, tall + 2), lift) + Vector2(0, 7.0 * (1.0 - lift))
						draw_line(shoulder.round(), hand.round(), SHADOW_INK, 3)
						if lift > .5:
							# A khopesh: a lâmina se curva para trás a partir da mão.
							var blade := PackedVector2Array([hand, hand + Vector2(3, -4), hand + Vector2(7, -5), hand + Vector2(9, -3)])
							for index in range(3):
								draw_line(blade[index].round(), blade[index + 1].round(), Color(SHADOW_INK, SHADOW_INK.a * (lift - .5) * 2.0), 2 if index == 0 else 1)
				"voice":
					var wave := fposmod(_time * .45 + (0.0 if figure["warm"] else .5), 1.0)
					var reach := 5.0 + wave * 18.0
					var tone := (Color("e0a066") if figure["warm"] else Color("86c4c8")).darkened(dim)
					var echo := PackedVector2Array()
					for step in range(13):
						var angle := step * PI / 12.0
						echo.append(_at(a, b, clampf(.5 + cos(angle) * reach / 40.0, 0, 1), 18 + sin(angle) * reach * 1.25).round())
					for index in range(12):
						draw_line(echo[index], echo[index + 1], Color(tone, .75 * sin(wave * PI)), 1)
				"star":
					var shine := pow(maxf(0.0, sin(_time * figure["speed"] + figure["phase"])), 6.0)
					if shine < .05:
						continue
					var at: Vector2 = (figure["at"] as Vector2).round()
					var tone := Color("fff1c4").darkened(dim)
					_box(Rect2(at, Vector2.ONE), Color(tone, shine))
					for arm in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						_box(Rect2(at + arm, Vector2.ONE), Color(tone, shine * .45))
				"linen":
					# Um pano de linho pendurado na boca do nicho: a corrente de ar o balança.
					var top := _at(a, b, figure["u"], figure["high"] - 1).round()
					var tone := LINEN.darkened(.2 + dim)
					for row in range(9):
						var sway := roundf(sin(_time * 1.3 + figure["phase"] - row * .35) * row / 8.0 * 2.0)
						_box(Rect2(top + Vector2(sway, row), Vector2(2, 1)), tone if row % 3 else tone.darkened(.25))
				"glint":
					# Um amuleto esquecido no nicho aberto pega a luz de tempos em tempos.
					var at := _at(a, b, .68, figure["low"] + 3).round()
					var flash := pow(maxf(0.0, sin(_time * .9 + figure["phase"])), 10.0)
					_box(Rect2(at, Vector2(2, 1)), GOLD.darkened(.25 + dim - flash * .4))
					if flash > .08:
						for arm in [Vector2(2, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(1, -1), Vector2(0, 1)]:
							_box(Rect2(at + arm, Vector2.ONE), Color(1.0, .92, .66, flash * .7))


## Luz quente no chão, em anéis: soma cor ao piso e às paredes, não aos atores.
class LightPool extends Node2D:
	const RINGS := 7
	const SIDES := 32
	## A luz respira com a chama: mais forte quando ela sobe, sem piscar (só as ondas lentas).
	const BREATH := Vector2(.70, 1.22)
	var radius := 90.0
	var shapes: Array[PackedVector2Array] = []
	var ground: Node2D
	var seed := 0.0
	var stir := 1.0

	func _ready() -> void:
		z_index = 1
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive

	## Só o tom muda, sem redesenhar os anéis.
	func _process(_delta: float) -> void:
		if ground == null or not is_instance_valid(ground.hero) or ground.hero.global_position.distance_to(global_position) > 1100.0:
			return
		var breath: float = lerpf(BREATH.x, BREATH.y, .5 + (ground.fire(seed, ground.clock, .6) - .5) * stir) * lerpf(.3, 1.0, ground.fire_level(stir))
		modulate = Color(breath, breath, breath)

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


## O Selo da Tumba aceso, por cima do traço apagado que a sala desenha: o mesmo desenho em luz
## somada. A força é `ground.seal_glow`; só o tom muda, sem redesenhar.
class SealGlow extends Node2D:
	const GOLD_LIGHT := Color("e8c06a")
	const VIOLET_LIGHT := Color("9a86e0")
	var ground: Node2D
	var radius := 168.0

	func _ready() -> void:
		z_index = 1
		visible = false
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive

	func _process(_delta: float) -> void:
		visible = ground.seal_glow > .004
		if visible:
			var breath: float = ground.seal_glow * (.94 + .06 * sin(ground.clock * 1.6))
			modulate = Color(breath, breath, breath)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
		for band in [[radius, 12.0, .10], [radius, 6.0, .22], [radius, 2.0, .95], [radius - 9.0, 1.0, .7]]:
			draw_arc(Vector2.ZERO, band[0], 0, TAU, 64, Color(GOLD_LIGHT, band[2]), band[1])
		for point in range(16):
			var from := Vector2.from_angle(point * TAU / 16.0) * radius * (.62 if point % 2 == 0 else .3)
			var to := Vector2.from_angle((point + 1) * TAU / 16.0) * radius * (.62 if point % 2 == 1 else .3)
			draw_line(from, to, Color(VIOLET_LIGHT, .2), 5)
			draw_line(from, to, Color(VIOLET_LIGHT, .9), 1)
		draw_set_transform(Vector2.ZERO)


## A chama de um braseiro ou lâmpada, filha da peça (sai na mesma ordem por profundidade dela).
## Em pixels, a 10 quadros por segundo como fogo desenhado à mão: a altura segue `fire`, a mesma
## conta da poça de luz; as línguas balançam e de vez em quando uma fagulha sobe.
class Flame extends Node2D:
	const STEP := .1
	var ground: Node2D
	var seed := 0.0
	## Largura da base e altura mínima, em px.
	var size := Vector2(7, 7)
	## 1 solta; menos, mais parada (fire_stir).
	var stir := 1.0
	var _frame := -1
	var _halo: Node2D

	## Retângulo em quadrilátero: sai no mesmo lote das linhas (draw_rect abriria outro a cada troca).
	func _box(area: Rect2, color: Color) -> void:
		var corners := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
		draw_primitive(corners, PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# O ar em volta da chama clareia e escurece com ela: luz somada, atrás da chama.
		_halo = Node2D.new()
		_halo.name = "Halo"
		_halo.show_behind_parent = true
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_halo.material = additive
		_halo.draw.connect(_draw_halo)
		add_child(_halo)

	func _process(_delta: float) -> void:
		if not is_instance_valid(ground.hero) or ground.hero.global_position.distance_to(global_position) > 1000.0:
			return
		var frame := int(ground.clock / STEP)
		if frame != _frame:
			_frame = frame
			queue_redraw()
			_halo.queue_redraw()

	## Anéis de luz em degraus (sem degradê liso, como pixel): o raio e a força seguem o fôlego
	## lento do fogo, o mesmo da poça no chão, para não piscar.
	func _draw_halo() -> void:
		var breath: float = .5 + (ground.fire(seed, _frame * STEP, .6) - .5) * stir
		# No ar parado (stir < 1) o halo não cresce nem encolhe; só a força varia um pouco.
		var level: float = ground.fire_level(stir)
		var reach := size.x * (3.15 + (breath - .5) * 1.1 * (1.0 if stir >= 1.0 else 0.0)) * lerpf(.6, 1.0, level)
		var center := Vector2(0, -size.y * .6)
		for ring in range(4):
			var radius := roundf(reach * (1.0 - ring * .22))
			var tone := Color(.95, .48, .16, (.045 + breath * .035) * lerpf(.4, 1.0, level))
			var edge := PackedVector2Array()
			for side in range(16):
				edge.append((center + Vector2.from_angle(side * TAU / 16.0) * radius).round())
			for index in range(1, 15, 2):
				_halo.draw_primitive(PackedVector2Array([edge[0], edge[index], edge[index + 1], edge[mini(index + 2, 15)]]), PackedColorArray([tone, tone, tone, tone]), PackedVector2Array())

	func _draw() -> void:
		var time := _frame * STEP
		var lift: float = .5 + (ground.fire(seed, time) - .5) * stir
		# Baixa (dim_flames), a chama encolhe até uma brasa rente ao bojo.
		var tall := maxi(2, int((size.y + roundf(lift * size.y * .55)) * lerpf(.3, 1.0, ground.fire_level(stir))))
		var dark := Color(.70, .20, .07)
		var mid := Color(1.0, .55, .12)
		var core := Color(1.0, .84, .36)
		for row in range(tall):
			var t := float(row) / tall
			var width := maxi(1, roundi(size.x * (1.0 - pow(t, .85))))
			# A língua se curva mais em cima; a base fica presa ao bojo.
			var sway := roundi(sin(time * 9.0 + seed * 3.0 - row * .7) * t * 1.6 * stir)
			var left := sway - width / 2
			_box(Rect2(left, -row - 1, width, 1), dark if t > .72 else mid)
			if width > 2 and t < .62:
				_box(Rect2(left + 1, -row - 1, width - 2, 1), core if t < .42 else mid)
		# Fagulha: sobe um pixel por quadro em um a cada três ciclos, mais fraca no alto.
		var cycle := posmod(_frame + roundi(seed * 10.0), 24)
		if cycle < 8 and posmod(int((_frame + roundi(seed * 10.0)) / 24.0), 3) == 0:
			var spark := Vector2(roundi(sin(seed + cycle * .8) * 2.0), -tall - 2 - cycle * 2)
			_box(Rect2(spark, Vector2.ONE), Color(1.0, .74, .34, .9 * (1.0 - cycle / 8.0)))


## O que se move na água: brilhos lentos e os anéis de quem anda nela. Só trabalha com Senu perto.
class Water extends Node2D:
	const STEP := .12
	const RIPPLE_LIFE := .9
	var ground: Node2D
	var _wet: Array[Vector2i] = []
	var _deep: Array[Vector2i] = []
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
			if ground.tiles[tile]["kind"] == "deep":
				_deep.append(tile)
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

	func _mist(area: Rect2, color: Color) -> void:
		var corners := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
		draw_primitive(corners, PackedColorArray([color, color, color, color]), PackedVector2Array())

	func _draw() -> void:
		for tile in _wet:
			var center := Port.iso(Vector2(tile))
			var phase := posmod(tile.x * 5 + tile.y * 11, 17) / 17.0
			var wave := sin((_clock * .5 + phase) * TAU)
			if wave < .35:
				continue
			var at := (center + Vector2((phase - .5) * 26.0, (posmod(tile.x * 3 + tile.y * 7, 5) - 2) * 3.0)).round()
			draw_line(at, at + Vector2(5 + roundf(wave * 5), 0), Color(.60, .84, .84, .14 + wave * .16), 1)
		# Névoa baixa sobre a água funda: fiapos que vagueiam devagar e respiram, nunca somem de vez.
		for tile in _deep:
			var seed := posmod(tile.x * 7 + tile.y * 13, 29) / 29.0
			var drift := Vector2(sin(_clock * .23 + seed * TAU) * 10.0, cos(_clock * .17 + seed * 5.0) * 2.0)
			var at := (Port.iso(Vector2(tile)) + drift + Vector2(0, -3)).round()
			var breath := .35 + .65 * (.5 + .5 * sin(_clock * .45 + seed * TAU))
			for band in range(3):
				var width: int = [30, 22, 12][band]
				_mist(Rect2(at + Vector2(-width / 2 + band * 2, -band * 2), Vector2(width, 2)), Color(.74, .86, .88, (.09 + band * .04) * breath))
		for ripple in _ripples:
			var t: float = ripple["age"] / RIPPLE_LIFE
			draw_set_transform(ripple["at"], 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 5.0 + t * 15.0, 0, TAU, 20, Color(.72, .90, .88, (1.0 - t) * .5), 1)
			draw_set_transform(Vector2.ZERO)
