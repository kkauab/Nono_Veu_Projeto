extends RefCounted

## Peças dos enigmas da Casa da Vida: a arte e os nós que a desenham. A arte vem de
## assets/world/casa_vida_v1 (pecas.json), com o pivô no centro da base, no chão. Por código só o
## que muda de forma: o feixe, as setas, a grade e o pedestal vazio.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Paint = preload("res://scripts/world/life_house_paint.gd")
const DIR := "res://assets/world/casa_vida_v1/"
const BRONZE := Color("b98d4a")
const STONE := Color("bfa984")
## Luz de sol dos enigmas: branca, só um fio quente. O dourado é aviso de golpe.
const SUN := Color(1, .985, .93)
## Altura do feixe, no meio do disco dos espelhos.
const BEAM := 28.0
## Altura da tampa das estantes.
const LID := 28.0
const CHALK := Color(1, .97, .88)
const SHADE := Color(.05, .03, .02)
const SLICE := 8


## A arte de cada peça e as contas de tela, para as classes daqui e para o gerenciador.
class Kit extends RefCounted:
	static var _arts := {}
	static var _table := {}

	static func clear() -> void:
		_arts.clear()
		_table.clear()

	## {texture, pivot}.
	static func art(name: String) -> Dictionary:
		if _arts.has(name):
			return _arts[name]
		if _table.is_empty():
			_table = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pecas.json"))
		if not _table.has(name):
			push_error("Peça da Casa da Vida sem arte: " + name)
			return {"texture": PlaceholderTexture2D.new(), "pivot": Vector2.ZERO}
		var meta: Dictionary = _table[name]
		var result := {"texture": load(DIR + str(meta["png"])), "pivot": Vector2(meta["pivo"][0], meta["pivo"][1]),
			"seats": meta.get("lugares", []).map(func(at): return Vector2(at[0], at[1]))}
		_arts[name] = result
		return result

	static func at_tile(tile: Vector2) -> Vector2:
		return Layout.iso(Plan.at(tile))

	## Um passo em tiles na tela, para medidas locais (Layout.iso mudaria de escala perto da origem).
	static func flat(step: Vector2) -> Vector2:
		return Vector2((step.x - step.y) * 32.0, (step.x + step.y) * 16.0)

	static func unflat(offset: Vector2) -> Vector2:
		return Vector2(offset.x / 64.0 + offset.y / 32.0, offset.y / 32.0 - offset.x / 64.0)

	## Uma ponta de seta rente ao chão (ou à tampa, com `rise`), apontada por `along`.
	static func chevron(canvas: CanvasItem, middle: Vector2, along: Vector2, size: float, rise: float, shade: Color, tint: Color) -> void:
		var across := Vector2(along.y, along.x) * size
		var up := Vector2(0, -rise)
		var points := PackedVector2Array([middle + flat(across - along * size * .55) + up, middle + flat(along * size * .55) + up, middle + flat(-across - along * size * .55) + up])
		canvas.draw_polyline(points, shade, 4.0)
		canvas.draw_polyline(points, tint, 2.0)

	## Um retângulo no chão, em meios lados de tiles.
	static func box(half: Vector2) -> PackedVector2Array:
		return PackedVector2Array([flat(-half), flat(Vector2(half.x, -half.y)), flat(half), flat(Vector2(-half.x, half.y))])

	## Um círculo no chão, de raio em tiles.
	static func flat_circle(radius: float, steps := 40) -> PackedVector2Array:
		var points := PackedVector2Array()
		for step in steps:
			points.append(flat(Vector2.from_angle(TAU * step / steps) * radius))
		return points

	static func diamond(radius: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(0, -16) * radius * 2, Vector2(32, 0) * radius * 2, Vector2(0, 16) * radius * 2, Vector2(-32, 0) * radius * 2])


# ---------------------------------------------------------------- nós

## Uma peça parada: sombra de contato, figura e, se for sólida, o corpo.
class Piece extends Node2D:
	## No desenho do pano, a contar de baixo: onde ele começa a ceder e onde o cordão o aperta.
	const CLOTH_TOP := 36.0
	const CORD := 12.0
	var picture := ""
	var radius := 0.0
	## Meios lados em tiles, quando a base não é quadrada (a mesa dos nomes).
	var half := Vector2.ZERO
	var solid := false
	## Altura em que a peça fica: sobre a mesa ou com Senu. Ela se ordena pelo pé.
	var lift := 0.0
	## Quanto o pano foi esticado para o lado, em pixels, preso em cima e no cordão.
	var pull := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if half == Vector2.ZERO:
			half = Vector2(radius, radius)
		if not solid:
			return
		var body := StaticBody2D.new()
		body.name = "Corpo"
		body.collision_layer = 1
		body.collision_mask = 6
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = Kit.box(half)
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		add_to_group("world_obstacles")

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		var local := Kit.unflat(to_local(point)).abs()
		return local.x < half.x + clearance / 28.6 and local.y < half.y + clearance / 28.6

	func show_art(name: String) -> void:
		if picture != name:
			picture = name
			queue_redraw()

	func raise(height: float) -> void:
		if lift != height:
			lift = height
			queue_redraw()

	func _draw() -> void:
		if picture == "":
			return
		if half != Vector2.ZERO:
			draw_colored_polygon(Kit.box(half + Vector2(.05, .05)), Color(.01, .02, .03, .28))
		var source := Kit.art(picture)
		var corner: Vector2 = -(source["pivot"] as Vector2).round() - Vector2(0, roundf(lift))
		if absf(pull) < .5:
			draw_texture(source["texture"], corner)
			return
		# Linha a linha, para os pixels continuarem nítidos: o alto fica, o cordão vai com a mão.
		var wide: float = source["texture"].get_width()
		var tall: int = source["texture"].get_height()
		for row in range(tall):
			var part := clampf((row - tall + CLOTH_TOP) / (CLOTH_TOP - CORD), 0.0, 1.0)
			var bend := roundf(pull * part * part * (1.0 if row <= tall - CORD else .8))
			draw_texture_rect_region(source["texture"], Rect2(corner + Vector2(bend, row), Vector2(wide, 1)), Rect2(0, row, wide, 1))
		var knot := corner + Vector2(wide * .5 + roundf(pull), tall - CORD)
		var hand := knot + Vector2(signf(pull) * (10.0 + absf(pull)), 3.0 - absf(pull) * .5)
		draw_line(knot, hand, Color("5b2219"), 3.0)
		draw_line(knot, hand, Color("b4553d"), 1.0)


## Uma estante sobre o trilho: o corpo inteiro e a figura cortada em colunas, cada uma ordenada
## no eixo da estante, para Senu passar pela frente e por trás dela.
class Shelf extends AnimatableBody2D:
	var picture := ""
	var axis := "h"
	var size := 3
	var shake := 0.0
	## Lado (−1 ou 1) → 0 fim do trilho, 1 trilho travado por outra, 2 caminho livre.
	var ways := {-1: 0, 1: 0}
	var _signs: Array = []

	## A ponta de seta na tampa: diz para onde a estante corre mesmo com o trilho tapado.
	class Sign extends Node2D:
		## Quanto o nó desce para se ordenar à frente das colunas que ele cobre.
		const FRONT := 8.0
		var shelf: Shelf
		var way := 1

		func _draw() -> void:
			var kind: int = shelf.ways[way]
			if kind == 0:
				return
			var along := Vector2(way, 0) if shelf.axis == "h" else Vector2(0, way)
			var free := kind == 2
			Kit.chevron(self, Vector2(shelf.shake, -FRONT), along, .20, LID, Color(SHADE, .75 if free else .35), CHALK if free else Color(SHADE, .55))

	class Column extends Node2D:
		var shelf: Shelf
		var index := 0

		func _draw() -> void:
			var source := Kit.art(shelf.picture)
			var region := Rect2(index * SLICE, 0, SLICE, source["texture"].get_height())
			draw_texture_rect_region(source["texture"], Rect2((Vector2(index * SLICE, 0) - source["pivot"] - position).round() + Vector2(roundf(shelf.shake), 0), region.size), region)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		y_sort_enabled = true
		sync_to_physics = false
		collision_layer = 1
		collision_mask = 6
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = _outline(.44, .06)
		collider.shape = shape
		add_child(collider)
		add_to_group("world_obstacles")
		var source := Kit.art(picture)
		for index in range(ceili(source["texture"].get_width() / float(SLICE))):
			var column := Column.new()
			column.shelf = self
			column.index = index
			var x: float = index * SLICE + SLICE * .5 - source["pivot"].x
			column.position = Vector2(x, x * (.5 if axis == "h" else -.5)).round()
			add_child(column)
		for way in [-1, 1]:
			var arrow := Sign.new()
			arrow.shelf = self
			arrow.way = way
			var reach: float = (size * .5 - .5) * way
			arrow.position = (Kit.flat(Vector2(reach, 0) if axis == "h" else Vector2(0, reach)) + Vector2(0, Sign.FRONT)).round()
			add_child(arrow)
			_signs.append(arrow)

	func show_ways(next: Dictionary) -> void:
		if ways != next:
			ways = next
			for arrow in _signs:
				arrow.queue_redraw()

	func _outline(half: float, trim: float) -> PackedVector2Array:
		var reach := Vector2(size * .5 - trim, half) if axis == "h" else Vector2(half, size * .5 - trim)
		return PackedVector2Array([Kit.flat(-reach), Kit.flat(Vector2(reach.x, -reach.y)), Kit.flat(reach), Kit.flat(Vector2(-reach.x, reach.y))])

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		var local := Kit.unflat(to_local(point)).abs()
		var reach := Vector2(size * .5, .5) if axis == "h" else Vector2(.5, size * .5)
		return local.x < reach.x + clearance / 28.6 and local.y < reach.y + clearance / 28.6

	## `first` é o primeiro tile no eixo, com fração enquanto desliza.
	func settle(first: float, line: int) -> void:
		var middle := first + (size - 1) * .5
		position = Kit.at_tile(Vector2(middle, line) if axis == "h" else Vector2(line, middle)).round()

	func rattle(value: float) -> void:
		if shake != value:
			shake = value
			for child in get_children():
				if child is Column or child is Sign:
					child.queue_redraw()


## O que fica rente ao chão: frestas, trilhos, pano caído e a marca do destino da estante.
class Floor extends Node2D:
	## [arte, tile]
	var marks: Array = []
	## Tiles dos espelhos de onde o pano já caiu.
	var cloths: Array = []
	## {from, to, axis, line, size}: a estante que Senu pode empurrar agora, ou vazio.
	var aim := {}
	## A mesma marca, mais clara, por cima de móveis e paredes: o destino nunca fica escondido.
	var over := Node2D.new()

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = -14
		over.name = "DestinoPorCima"
		# Soma com o do pai: acima dos atores.
		over.z_index = 17
		over.draw.connect(func(): _draw_aim(over, .6))
		add_child(over)

	func point_to(next: Dictionary) -> void:
		if aim != next:
			aim = next
			queue_redraw()
			over.queue_redraw()

	func _draw() -> void:
		for mark in marks + cloths.map(func(tile): return ["pano_caido", tile]):
			var source := Kit.art(mark[0])
			draw_texture(source["texture"], (Kit.at_tile(Vector2(mark[1])) - source["pivot"]).round())
		_draw_aim(self, 1.0)

	## O chão que a estante vai ocupar além de onde já está, com uma seta por tile.
	func _draw_aim(canvas: Node2D, strength: float) -> void:
		if aim.is_empty():
			return
		var way := signi(aim["to"] - aim["from"])
		var along := Vector2(way, 0) if aim["axis"] == "h" else Vector2(0, way)
		var line: Vector2 = Vector2(0, aim["line"]) if aim["axis"] == "h" else Vector2(aim["line"], 0)
		var side := Vector2(along.y, along.x).abs() * .42
		var lead: float = (aim["from"] + (aim["size"] - 1 if way > 0 else 0)) * way
		var count := absi(aim["to"] - aim["from"])
		var near := line + along * (lead + .5)
		var far := line + along * (lead + count + .44)
		var shape := PackedVector2Array([Kit.at_tile(near - side), Kit.at_tile(far - side), Kit.at_tile(far + side), Kit.at_tile(near + side)])
		canvas.draw_polyline(shape, Color(SHADE, .5 * strength), 3.0)
		canvas.draw_polyline(shape, Color(CHALK, .75 * strength), 1.0)
		for step in range(1, count + 1):
			Kit.chevron(canvas, Kit.at_tile(line + along * (lead + step)), along, .18, 0.0, Color(SHADE, .6 * strength), Color(CHALK, .95 * strength))


## Meio tile de luz, da beira ao centro (ou o contrário). Cada pedaço se ordena com os atores: o
## feixe passa por trás e pela frente deles como uma coisa do mundo.
class Ray extends Node2D:
	## Pontas a partir do centro do nó, no chão.
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	## Onde a luz bate: 0 nada, 1 espelho, 2 parede ou pano.
	var spark := 0

	func _draw() -> void:
		var up := Vector2(0, -BEAM)
		if spark > 0:
			var reach := 5.0 if spark == 1 else 8.0
			for layer in [[reach, .22], [reach * .55, .5], [2.0, 1.0]]:
				draw_colored_polygon(PackedVector2Array([up + Vector2(0, -layer[0]), up + Vector2(layer[0], 0), up + Vector2(0, layer[0]), up + Vector2(-layer[0], 0)]), Color(SUN, layer[1]))
			if spark == 1:
				draw_rect(Rect2(up + Vector2(-9, 0), Vector2(18, 1)), Color(SUN, .6))
				draw_rect(Rect2(up + Vector2(0, -9), Vector2(1, 18)), Color(SUN, .6))
			return
		var side := Vector2(0, 5)
		draw_colored_polygon(PackedVector2Array([a - side, b - side, b + side, a + side]), Color(SUN, .20))
		for layer in [[5.0, .16], [2.5, .34], [1.0, .85]]:
			var tall := Vector2(0, layer[0])
			draw_colored_polygon(PackedVector2Array([a + up - tall, b + up - tall, b + up + tall, a + up + tall]), Color(SUN, layer[1]))


## O pedestal de uma placa, com a grade que a guarda: `bars` vai de 1 (fechada) a 0 (no chão).
class Stand extends Node2D:
	const TALL := 8.0
	const CAGE := 40.0
	var plate := ""
	var bars := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var body := StaticBody2D.new()
		body.name = "Corpo"
		body.collision_layer = 1
		body.collision_mask = 6
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = Kit.diamond(.38)
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		add_to_group("world_obstacles")

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		var local := Kit.unflat(to_local(point)).abs()
		return maxf(local.x, local.y) < .38 + clearance / 28.6

	func _draw() -> void:
		draw_colored_polygon(Kit.diamond(.44), Color(.01, .02, .03, .28))
		_bars([Vector2(-.36, -.36), Vector2(-.36, 0), Vector2(0, -.36), Vector2(-.36, .36), Vector2(.36, -.36)])
		if plate != "":
			# A peça pronta já vem com o suporte.
			var source := Kit.art(plate)
			draw_texture(source["texture"], -source["pivot"])
			_front()
			return
		var up := Vector2(0, -TALL)
		var foot := Kit.diamond(.27)
		draw_colored_polygon(PackedVector2Array([foot[3], foot[2], foot[2] + up, foot[3] + up]), STONE.darkened(.08))
		draw_colored_polygon(PackedVector2Array([foot[2], foot[1], foot[1] + up, foot[2] + up]), STONE.darkened(.34))
		draw_colored_polygon(PackedVector2Array([foot[0] + up, foot[1] + up, foot[2] + up, foot[3] + up]), STONE.lightened(.12))
		draw_polyline(PackedVector2Array([foot[3] + up, foot[2] + up, foot[1] + up]), Paint.BLUE, 2)
		_front()

	func _front() -> void:
		_bars([Vector2(0, .36), Vector2(.36, 0)])
		if bars > .05:
			var top := Vector2(0, -CAGE * bars)
			var rim := Kit.diamond(.36)
			draw_polyline(PackedVector2Array([rim[0] + top, rim[1] + top, rim[2] + top, rim[3] + top, rim[0] + top]), Color("14131a"), 4)
			draw_polyline(PackedVector2Array([rim[0] + top, rim[1] + top, rim[2] + top, rim[3] + top, rim[0] + top]), BRONZE, 2)

	func _bars(places: Array) -> void:
		for place in places:
			var foot := Kit.flat(place).round()
			if bars > .05:
				draw_rect(Rect2(foot + Vector2(-2, -CAGE * bars), Vector2(4, CAGE * bars)), Color("14131a"))
				draw_rect(Rect2(foot + Vector2(-1, -CAGE * bars), Vector2(2, CAGE * bars)), BRONZE)
			else:
				draw_rect(Rect2(foot + Vector2(-2, -1), Vector2(4, 2)), Color("14131a"))
