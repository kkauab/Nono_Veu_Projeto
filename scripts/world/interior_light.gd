extends Node2D

## Luz da casa: raio de sol das janelas (com poeira flutuando), o clarão do forno e
## o dos braseiros nas paredes e no chão, que tremulam. Fica entre o piso e os
## móveis e segue a vista da sala (room_view.gd), girada ou não: o raio só sai da
## janela quando a parede dela está no fundo; nas da frente, só a mancha no chão.
const Decor = preload("res://scripts/world/interior_decor.gd")
const RoomView = preload("res://scripts/world/room_view.gd")
var house: Dictionary = {}
var view: RoomView
var _time := 0.0
var _floor := PackedVector2Array()
var _senu_inside := true

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1
	_time = fposmod(float(house["origin"].x) * .13, 5.0)
	if view == null:
		view = RoomView.new(house)

func _process(delta: float) -> void:
	_time += delta
	# Só redesenha com Senu na sala, e uma última vez quando ele sai: as 10 salas
	# redesenhadas com ele na rua custavam uns 9 ms por quadro.
	var senu := get_tree().get_first_node_in_group("player") as Node2D
	var inside := senu == null or Rect2(view.origin, view.size).grow(4).has_point(view.unproject(senu.position))
	if inside or _senu_inside:
		queue_redraw()
	_senu_inside = inside

func _draw() -> void:
	_floor = _floor_polygon()
	for light in house.get("lights", []):
		match str(light[0]):
			"window":
				_window(RoomView.wall_name(str(light[1])), float(light[2]))
			"hearth":
				_hearth(RoomView.wall_name(str(light[1])), float(light[2]))
			"glow":
				_glow(Vector2(light[1]), float(light[2]))

## Piso da sala no ângulo atual: a luz no chão não passa dele (com a sala girada,
## o clarão de um braseiro junto de uma parede da frente sairia para o escuro).
func _floor_polygon() -> PackedVector2Array:
	var low := view.origin - Vector2(.5, .5)
	var high := view.origin + view.size - Vector2(.5, .5)
	return PackedVector2Array([view.project(low), view.project(Vector2(high.x, low.y)), view.project(high), view.project(Vector2(low.x, high.y))])

func _floor_light(polygon: PackedVector2Array, color: Color) -> void:
	for part in Geometry2D.intersect_polygons(polygon, _floor):
		draw_colored_polygon(part, color)

## O sol entra descendo e se afasta da parede: a borda de baixo da janela cai
## perto dela, a de cima mais longe.
func _window(wall: String, along: float) -> void:
	var inward: Vector2 = RoomView.INWARD[wall]
	var tangent: Vector2 = RoomView.TANGENT[wall]
	var near := .7
	var far := 1.75
	var drift := .35
	var corners := PackedVector2Array()
	var sill := PackedVector2Array()
	for side in [-Decor.WINDOW_HALF, Decor.WINDOW_HALF]:
		var s: float = along + side
		sill.append(view.wall_point(wall, s, Decor.WINDOW_LOW))
		sill.append(view.wall_point(wall, s, Decor.WINDOW_HIGH))
		for depth in [near, far]:
			corners.append(view.project(view.wall_foot(wall, s) + inward * depth + tangent * depth * drift))
	var patch := PackedVector2Array([corners[0], corners[1], corners[3], corners[2]])
	var lit := view.is_back(wall)
	if lit:
		var beam := Geometry2D.convex_hull(sill + patch)
		draw_colored_polygon(beam, Color(1, .93, .72, .06))
	_floor_light(patch, Color(1, .9, .64, .17))
	# Sombra da treliça no chão.
	for cut in [.36, .64]:
		draw_line(patch[0].lerp(patch[3], cut).round(), patch[1].lerp(patch[2], cut).round(), Color(0, 0, 0, .06), 1)
	draw_line(patch[0].lerp(patch[1], .5).round(), patch[3].lerp(patch[2], .5).round(), Color(0, 0, 0, .06), 1)
	if not lit:
		return
	# Poeira subindo devagar dentro do raio.
	for mote in range(6):
		var phase := fposmod(_time * .07 + mote * .17, 1.0)
		var spot: Vector2 = sill[mote % 4].lerp(patch[(mote + 1) % 4], .25 + .6 * phase)
		spot += Vector2(sin(_time * .9 + mote) * 3.0, 0)
		draw_rect(Rect2(spot.round(), Vector2.ONE), Color(1, .95, .8, .35 * sin(phase * PI)))

## Clarão do fogo: sobe pela parede em torno de `along` e se espalha no chão.
func _hearth(wall: String, along: float) -> void:
	var flicker := .85 + sin(_time * 11.0) * .08 + sin(_time * 3.7) * .07
	if view.is_back(wall):
		var span := view.wall_range(wall)
		for band in range(6):
			var half := 1.6 - band * .2
			var low := band * 6.0
			var points := PackedVector2Array([
				view.wall_point(wall, clampf(along - half, span.x, span.y), low), view.wall_point(wall, clampf(along + half, span.x, span.y), low),
				view.wall_point(wall, clampf(along + half * .8, span.x, span.y), low + 18.0), view.wall_point(wall, clampf(along - half * .8, span.x, span.y), low + 18.0)])
			draw_colored_polygon(points, Color(1, .55, .22, .028 * flicker))
	var hearth: Vector2 = view.wall_foot(wall, along) + RoomView.INWARD[wall] * .8
	for ring in range(4):
		_floor_light(Decor.iso_ellipse(view, hearth, 2.6 - ring * .55), Color(1, .58, .24, .03 * flicker))

## Clarão de um braseiro: anéis quentes no chão e, se ele estiver junto de uma
## parede do fundo, uma mancha subindo por ela atrás do fogo.
func _glow(at: Vector2, radius: float) -> void:
	var flicker := .85 + sin(_time * 9.0 + at.x) * .08 + sin(_time * 4.3) * .07
	for ring in range(4):
		_floor_light(Decor.iso_ellipse(view, at, radius * (1.0 - ring * .2)), Color(1, .62, .26, .026 * flicker))
	for wall in RoomView.WALLS:
		var inward: Vector2 = RoomView.INWARD[wall]
		var tangent: Vector2 = RoomView.TANGENT[wall]
		var foot := view.wall_foot(wall, 0.0)
		# Distância do braseiro até a parede, medida para dentro da sala.
		if (at - foot).dot(inward) < 1.4 and view.is_back(wall):
			_wall_glow(wall, at.dot(tangent), radius * .55, flicker)

func _wall_glow(wall: String, along: float, half: float, flicker: float) -> void:
	var span := view.wall_range(wall)
	for band in range(5):
		var width := half * (1.0 - band * .16)
		var low := 8.0 + band * 7.0
		var a := clampf(along - width, span.x, span.y)
		var b := clampf(along + width, span.x, span.y)
		if b - a < .05:
			continue
		draw_colored_polygon(PackedVector2Array([
			view.wall_point(wall, a, low), view.wall_point(wall, b, low),
			view.wall_point(wall, clampf(along + width * .8, span.x, span.y), low + 16.0), view.wall_point(wall, clampf(along - width * .8, span.x, span.y), low + 16.0)]),
			Color(1, .6, .25, .03 * flicker))
