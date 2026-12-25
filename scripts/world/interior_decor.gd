extends RefCounted

## Detalhes das casas (docs/MUNDO_CONSTRUCOES.md): peças de parede, friso, fuligem,
## porta, marcas no chão e luz. Tudo vem de chaves opcionais do catálogo; uma casa
## sem elas fica como antes. house_interior.gd chama estas funções no próprio _draw
## (abaixo dos atores) e cria um nó interior_light.gd para a luz animada. Tudo é
## desenhado pela vista da sala (room_view.gd), que pode estar girada.
##
## Paredes: "x0", "y0", "x1", "y1" (room_view.gd); "left" e "right" ainda valem
## como x0 e y0. Só aparecem as peças das paredes que estão no fundo da vista.
##
## Chaves do catálogo:
## - "panels": false tira os painéis de ankh repetidos das paredes de pedra.
## - "frieze": "kheker" | "lotus" pinta um friso no alto das paredes do fundo.
## - "wall_decor": [[peça, parede, posição ao longo da parede em tiles], ...]; a peça
##   "note" é o bilhete preso à parede, desenhado aqui mesmo.
## - "soot": [x, ...] fuligem subindo pela parede y0 (fornos).
## - "floor_marks": [["ash"|"scraps"|"cracks"|"charcoal"|"sand"|"straw"|"petals"|"salt"|"wet"|"ore", centro, raio em tiles], ...]
## - "lights": [["window", parede, posição], ["hearth", parede, posição],
##   ["glow", centro em tiles, raio], ...] (glow: braseiro; aquece também a parede ao lado)

const Layout = preload("res://scripts/world/port_layout.gd")
const InteriorArt = preload("res://scripts/world/interior_art.gd")
const RoomView = preload("res://scripts/world/room_view.gd")
const Moveis3D = preload("res://scripts/world/moveis_3d.gd")
const WALL_HEIGHT := 62.0
## Altura (px) da abertura das janelas de interiors_decor_v1, para a luz partir dela.
const WINDOW_LOW := 35.0
const WINDOW_HIGH := 51.0
const WINDOW_HALF := .17
## Vão da porta de saída quando a parede dela fica no fundo.
const DOOR_HALF := .34
const DOOR_HEIGHT := 44.0


static func draw_wall_pieces(canvas: CanvasItem, view: RoomView) -> void:
	for piece in view.house.get("wall_decor", []):
		var wall := RoomView.wall_name(str(piece[1]))
		if not view.is_back(wall):
			continue
		var name := str(piece[0])
		if name == "note":
			canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
			_note(canvas, view, wall, float(piece[2]))
			continue
		if Moveis3D.has_wall(name):
			var side := view.side(wall)
			canvas.draw_set_transform_matrix(view.wall_transform(wall, float(piece[2]), side))
			Moveis3D.draw_wall(canvas, name, side)
			continue
		var native := "left" if InteriorArt.placement(name) == "wall_left" else "right"
		canvas.draw_set_transform_matrix(view.wall_transform(wall, float(piece[2]), native))
		InteriorArt.draw(canvas, name, 0.0)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Bilhete de papiro preso por um prego (antes desenhado pelo próprio objeto).
static func _note(canvas: CanvasItem, view: RoomView, wall: String, along: float) -> void:
	_wall_poly(canvas, view, wall, [Vector2(along - .19, 15), Vector2(along + .19, 15), Vector2(along + .19, 27), Vector2(along - .19, 27)], Color("cbbf9c"))
	for row in range(3):
		var h := 23.0 - row * 3.0
		canvas.draw_line(view.wall_point(wall, along - .13, h).round(), view.wall_point(wall, along + .1, h).round(), Color("6a5e48"), 1)
	canvas.draw_rect(Rect2(view.wall_point(wall, along, 27).round() - Vector2(1, 0), Vector2(2, 2)), Color("8a5a3a"))


## Friso no alto de uma parede do fundo, entre a cornija e o topo, sobre uma faixa
## escura: "kheker" (feixes atados, em três cores) ou "lotus" (flor aberta e botão
## alternados). A parede da esquerda, mais escura, recebe as cores mais apagadas.
static func draw_frieze(canvas: CanvasItem, view: RoomView, wall: String) -> void:
	var style := str(view.house.get("frieze", ""))
	if style == "":
		return
	var span := view.wall_range(wall)
	var first := span.x
	var length := span.y - span.x
	var normal := view.rotate(RoomView.INWARD[wall])
	var shade := .22 * normal.x * normal.x
	_wall_poly(canvas, view, wall, [Vector2(first, 50), Vector2(first + length, 50), Vector2(first + length, 60), Vector2(first, 60)], Color("1e343a").darkened(shade))
	var step := .125 if style == "kheker" else .25
	for index in range(int(round(length / step))):
		var at := first + (index + .5) * step
		if style == "kheker":
			var tone: Color = [Color("c39e65"), Color("3e7373"), Color("be733a")][index % 3].darkened(shade)
			_wall_poly(canvas, view, wall, [Vector2(at - .035, 51), Vector2(at + .035, 51), Vector2(at + .035, 57), Vector2(at + .015, 59), Vector2(at - .015, 59), Vector2(at - .035, 57)], tone)
			_wall_poly(canvas, view, wall, [Vector2(at - .045, 53.5), Vector2(at + .045, 53.5), Vector2(at + .045, 55), Vector2(at - .045, 55)], tone.darkened(.35))
		elif index % 2 == 0:
			_wall_poly(canvas, view, wall, [Vector2(at, 51), Vector2(at - .09, 58), Vector2(at - .03, 56), Vector2(at, 59), Vector2(at + .03, 56), Vector2(at + .09, 58)], Color("3f6c9c").darkened(shade))
			_wall_poly(canvas, view, wall, [Vector2(at - .012, 51), Vector2(at + .012, 51), Vector2(at + .012, 55), Vector2(at - .012, 55)], Color("609087").darkened(shade))
		else:
			_wall_poly(canvas, view, wall, [Vector2(at, 51), Vector2(at - .04, 54), Vector2(at, 58), Vector2(at + .04, 54)], Color("609087").darkened(shade))
			_wall_poly(canvas, view, wall, [Vector2(at - .03, 56), Vector2(at + .03, 56), Vector2(at, 58.5)], Color("e0bd7e").darkened(shade))
	for h in [50.0, 60.0]:
		canvas.draw_line(view.wall_point(wall, first, h).round(), view.wall_point(wall, first + length, h).round(), Color("c39e65").darkened(.2 + shade), 1)


## Vão da porta de saída numa parede do fundo: luz do dia lá fora, umbrais de
## pedra e verga com cornija. Na lona, a entrada da tenda com as abas amarradas.
static func draw_doorway(canvas: CanvasItem, view: RoomView, wall: String, along: float) -> void:
	var fabric := str(view.house.get("wall_style", "stone")) == "fabric"
	var a := along - DOOR_HALF
	var b := along + DOOR_HALF
	_wall_poly(canvas, view, wall, [Vector2(a, 0), Vector2(b, 0), Vector2(b, DOOR_HEIGHT), Vector2(a, DOOR_HEIGHT)], Color("e9d7a6"))
	_wall_poly(canvas, view, wall, [Vector2(a, 30), Vector2(b, 30), Vector2(b, DOOR_HEIGHT), Vector2(a, DOOR_HEIGHT)], Color("f3e7c4"))
	_wall_poly(canvas, view, wall, [Vector2(a, 0), Vector2(b, 0), Vector2(b, 9), Vector2(a, 9)], Color("c9b583"))
	if fabric:
		var cloth: Color = Color(view.house["wall"]).darkened(.15)
		_wall_poly(canvas, view, wall, [Vector2(a - .08, DOOR_HEIGHT + 4), Vector2(a + .12, DOOR_HEIGHT + 4), Vector2(a - .02, 22), Vector2(a - .1, 0)], cloth)
		_wall_poly(canvas, view, wall, [Vector2(b - .12, DOOR_HEIGHT + 4), Vector2(b + .08, DOOR_HEIGHT + 4), Vector2(b + .1, 0), Vector2(b + .02, 22)], cloth)
		for side in [a, b]:
			canvas.draw_line(view.wall_point(wall, side, 22).round(), view.wall_point(wall, side, 26).round(), Color("c9a25a"), 2)
		_wall_poly(canvas, view, wall, [Vector2(a - .14, DOOR_HEIGHT + 3), Vector2(b + .14, DOOR_HEIGHT + 3), Vector2(b + .14, DOOR_HEIGHT + 7), Vector2(a - .14, DOOR_HEIGHT + 7)], Color("5a4630"))
		return
	for side in [[a - .07, a], [b, b + .07]]:
		_wall_poly(canvas, view, wall, [Vector2(side[0], 0), Vector2(side[1], 0), Vector2(side[1], DOOR_HEIGHT), Vector2(side[0], DOOR_HEIGHT)], Color("a09a7e"))
	_wall_poly(canvas, view, wall, [Vector2(a - .12, DOOR_HEIGHT), Vector2(b + .12, DOOR_HEIGHT), Vector2(b + .12, DOOR_HEIGHT + 6), Vector2(a - .12, DOOR_HEIGHT + 6)], Color("c39e65"))
	_wall_poly(canvas, view, wall, [Vector2(a - .15, DOOR_HEIGHT + 6), Vector2(b + .15, DOOR_HEIGHT + 6), Vector2(b + .15, DOOR_HEIGHT + 9), Vector2(a - .15, DOOR_HEIGHT + 9)], Color("3e7373"))
	canvas.draw_line(view.wall_point(wall, a, 1).round(), view.wall_point(wall, a, DOOR_HEIGHT).round(), Color("646b60"), 1)
	canvas.draw_line(view.wall_point(wall, b, 1).round(), view.wall_point(wall, b, DOOR_HEIGHT).round(), Color("646b60"), 1)


## Polígono na parede a partir de pontos (posição ao longo, altura em px).
static func _wall_poly(canvas: CanvasItem, view: RoomView, wall: String, points: Array, color: Color) -> void:
	var polygon := PackedVector2Array()
	for point: Vector2 in points:
		var spot := view.wall_point(wall, point.x, point.y).round()
		if polygon.is_empty() or polygon[polygon.size() - 1] != spot:
			polygon.append(spot)
	# Motivos estreitos podem virar uma linha ao arredondar: esses ficam de fora.
	if polygon.size() >= 3 and not Geometry2D.triangulate_polygon(polygon).is_empty():
		canvas.draw_colored_polygon(polygon, color)


## Fuligem: faixas translúcidas que escurecem e se abrem para cima, na parede y0.
static func draw_soot(canvas: CanvasItem, view: RoomView) -> void:
	if not view.is_back("y0"):
		return
	var span := view.wall_range("y0")
	for x in view.house.get("soot", []):
		for band in range(10):
			var low := 8.0 + band * 5.4
			var high := minf(WALL_HEIGHT, low + 5.4)
			for layer in range(3):
				var half := (.5 + band * .07) * (1.0 - layer * .28)
				var a := clampf(float(x) - half, span.x, span.y)
				var b := clampf(float(x) + half, span.x, span.y)
				var points := PackedVector2Array([view.wall_point("y0", a, low), view.wall_point("y0", b, low), view.wall_point("y0", b, high), view.wall_point("y0", a, high)])
				for index in points.size():
					points[index] = points[index].round()
				canvas.draw_colored_polygon(points, Color(.03, .025, .02, .035 + band * .009))


static func draw_floor_marks(canvas: CanvasItem, house: Dictionary, view: RoomView) -> void:
	for mark in house.get("floor_marks", []):
		var kind: String = mark[0]
		var center: Vector2 = mark[1]
		var radius: float = mark[2]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%s|%s" % [house["origin"], kind, center])
		match kind:
			"ash":
				for ring in range(3):
					canvas.draw_colored_polygon(iso_ellipse(view, center, radius * (1.0 - ring * .3)), Color(.06, .055, .05, .09))
				for speck in range(int(36 * radius)):
					var at := _scatter(rng, view, center, radius)
					canvas.draw_rect(Rect2(at, Vector2(rng.randi_range(1, 2), 1)), [Color("2a2826"), Color("4a4d4a"), Color("6a6862")][rng.randi() % 3])
			"charcoal":
				for speck in range(int(22 * radius)):
					var at := _scatter(rng, view, center, radius)
					canvas.draw_rect(Rect2(at, Vector2(rng.randi_range(1, 3), rng.randi_range(1, 2))), Color("1b1d1c"))
					if rng.randf() < .3:
						canvas.draw_rect(Rect2(at, Vector2.ONE), Color("4a4d4a"))
			"scraps":
				# Rebarbas foscas e raras: brilho dourado no chão se confunde com óbolos.
				for speck in range(int(5 * radius)):
					var at := _scatter(rng, view, center, radius)
					canvas.draw_rect(Rect2(at, Vector2(rng.randi_range(1, 2), 1)), [Color("6e4a2c"), Color("6e4a2c"), Color("9c6a3a")][rng.randi() % 3])
			"sand":
				# Areia que entra pela porta e se junta nos cantos.
				for ring in range(2):
					canvas.draw_colored_polygon(iso_ellipse(view, center, radius * (1.0 - ring * .4)), Color(.78, .68, .48, .07))
				for speck in range(int(30 * radius)):
					canvas.draw_rect(Rect2(_scatter(rng, view, center, radius), Vector2.ONE), [Color("bdad89"), Color("a09a7e"), Color("dbcfaa")][rng.randi() % 3])
			"straw":
				for blade in range(int(14 * radius)):
					var at := _scatter(rng, view, center, radius)
					var tip := at + (Vector2.from_angle(rng.randf() * TAU) * Vector2(1, .5) * rng.randf_range(2, 4)).round()
					canvas.draw_line(at, tip, [Color("e0bd7e"), Color("c39e65"), Color("a27d50")][rng.randi() % 3], 1)
			"petals":
				# Pétalas de lótus azul e branco, folhas e migalhas de resina: nada dourado.
				for petal in range(int(10 * radius)):
					canvas.draw_rect(Rect2(_scatter(rng, view, center, radius), Vector2(rng.randi_range(1, 2), 1)), [Color("2d4f7c"), Color("f3e7c4"), Color("609087"), Color("be733a")][rng.randi() % 4])
			"salt":
				# Sal grosso pisado: uma mancha clara e grãos brancos (nada dourado).
				canvas.draw_colored_polygon(iso_ellipse(view, center, radius), Color(.95, .93, .86, .08))
				for grain in range(int(26 * radius)):
					canvas.draw_rect(Rect2(_scatter(rng, view, center, radius), Vector2.ONE), [Color("eee0ba"), Color("f3e7c4"), Color("dbcfaa")][rng.randi() % 3])
			"wet":
				# Piso molhado de salmoura ou do cais: manchas escuras sem brilho.
				for ring in range(2):
					canvas.draw_colored_polygon(iso_ellipse(view, center + Vector2(ring * .15, -ring * .1), radius * (1.0 - ring * .35)), Color(.02, .06, .08, .1))
			"ore":
				# Lascas de minério de cobre: malaquita verde e pedra avermelhada, foscas.
				for chip in range(int(8 * radius)):
					canvas.draw_rect(Rect2(_scatter(rng, view, center, radius), Vector2(rng.randi_range(1, 2), 1)), [Color("3f7f66"), Color("6a3f27"), Color("526765")][rng.randi() % 3])
			"cracks":
				for branch in range(3):
					var point := view.project(center).round()
					var heading := Vector2.from_angle(rng.randf() * TAU) * Vector2(1, .5)
					var line := PackedVector2Array([point])
					for step in range(int(4 * radius)):
						heading = heading.rotated(rng.randf_range(-.6, .6)).normalized() * Vector2(1, .5).length()
						point += (heading * rng.randf_range(5, 9)).round()
						line.append(point)
					canvas.draw_polyline(line, Color(0, 0, 0, .22), 1)


static func iso_ellipse(view: RoomView, center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in range(20):
		points.append(view.project(center + Vector2.from_angle(step * TAU / 20.0) * radius).round())
	return points


static func _scatter(rng: RandomNumberGenerator, view: RoomView, center: Vector2, radius: float) -> Vector2:
	var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius
	return view.project(center + offset).round()
