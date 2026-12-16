extends RefCounted

## Vista girada de uma casa (Gustavo, 14/12/2026; docs/MUNDO_CONSTRUCOES.md).
## A sala gira em torno de um ponto da grade (`pivot`) em passos de 90°. Parada,
## só existem os quatro lados isométricos, onde a pixel art, a colisão e a
## profundidade ficam certas; durante o giro o ângulo é contínuo e quem desenha
## usa `project`, que vale para qualquer ângulo.
##
## Paredes físicas da sala: "x0" (x menor; a antiga "left"), "y0" (y menor; a
## antiga "right"), "x1" (x maior) e "y1" (y maior, onde fica a porta). Cada uma
## vira, conforme o giro, parede do fundo ("left"/"right") ou rebordo da frente.

const Layout = preload("res://scripts/world/port_layout.gd")
const WALLS := ["x0", "y0", "x1", "y1"]
const ALIASES := {"left": "x0", "right": "y0"}
const INWARD := {"x0": Vector2(1, 0), "y0": Vector2(0, 1), "x1": Vector2(-1, 0), "y1": Vector2(0, -1)}
## Sentido em que a posição "ao longo" da parede cresce.
const TANGENT := {"x0": Vector2(0, 1), "y0": Vector2(1, 0), "x1": Vector2(0, 1), "y1": Vector2(1, 0)}
const QUARTER := PI * .5
## Cosseno e seno exatos dos quatro lados de repouso.
const REST := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
## Para onde a câmera olha: uma parede é do fundo quando a face de dentro aponta para ela.
const CAMERA := Vector2(.70710678, .70710678)

var house: Dictionary = {}
var origin := Vector2.ZERO
var size := Vector2.ONE
var pivot := Vector2.ZERO
## Ângulo atual (radianos) e o lado de repouso mais próximo (0..3).
var angle := 0.0
var k := 0
var _cos := 1.0
var _sin := 0.0


func _init(data: Dictionary, turn: float = 0.0) -> void:
	house = data
	origin = Vector2(data["origin"])
	size = Vector2(data["size"])
	pivot = pivot_of(data)
	set_angle(turn)


## Um centro de tile perto do meio da sala: girar em torno dele leva tiles inteiros
## em tiles inteiros, mesmo nas salas de lados com paridades diferentes (6 × 5).
static func pivot_of(data: Dictionary) -> Vector2:
	return (Vector2(data["origin"]) + (Vector2(data["size"]) - Vector2.ONE) * .5).floor()


static func wall_name(name: String) -> String:
	return str(ALIASES.get(name, name))


func set_angle(value: float) -> void:
	angle = value
	k = posmod(roundi(value / QUARTER), 4)
	if absf(value - roundf(value / QUARTER) * QUARTER) < .0001:
		_cos = REST[k].x
		_sin = REST[k].y
	else:
		_cos = cos(value)
		_sin = sin(value)


func at_rest() -> bool:
	return absf(angle - roundf(angle / QUARTER) * QUARTER) < .0001


## A mesma sala parada no lado de repouso mais próximo.
func rest() -> RefCounted:
	return get_script().new(house, k * QUARTER)


## Quanto falta (ou sobra) para o lado de repouso mais próximo, em radianos.
func delta() -> float:
	return angle - roundf(angle / QUARTER) * QUARTER


func rotate(d: Vector2) -> Vector2:
	return Vector2(d.x * _cos - d.y * _sin, d.x * _sin + d.y * _cos)


func unrotate(d: Vector2) -> Vector2:
	return Vector2(d.x * _cos + d.y * _sin, -d.x * _sin + d.y * _cos)


## Tile da sala (coordenadas físicas) → tile da vista.
func view_tile(tile: Vector2) -> Vector2:
	return pivot + rotate(tile - pivot)


## Tile da vista → tile físico.
func base_tile(view: Vector2) -> Vector2:
	return pivot + unrotate(view - pivot)


func project(tile: Vector2) -> Vector2:
	return Layout.iso(view_tile(tile))


## Ponto da tela nesta vista → tile físico.
func unproject(point: Vector2) -> Vector2:
	return base_tile(Layout.unproject(point))


## Retângulo da sala na vista parada: origem e tamanho em tiles.
func view_origin() -> Vector2i:
	var low := Vector2(INF, INF)
	for corner in [Vector2.ZERO, Vector2(size.x - 1, 0), Vector2(0, size.y - 1), size - Vector2.ONE]:
		low = low.min(view_tile(origin + corner))
	return Vector2i(low.round())


func view_size() -> Vector2i:
	return Vector2i(size.round()) if k % 2 == 0 else Vector2i(int(size.y), int(size.x))


## Onde a câmera para: o meio da sala, um pouco acima, como Interior.camera_point.
func camera_point() -> Vector2:
	return project(origin + (size - Vector2.ONE) * .5) + Vector2(0, -22)


# --- Paredes ----------------------------------------------------------------------

func wall_foot(wall: String, along: float) -> Vector2:
	match wall_name(wall):
		"x0": return Vector2(origin.x - .5, along)
		"y0": return Vector2(along, origin.y - .5)
		"x1": return Vector2(origin.x + size.x - .5, along)
		_: return Vector2(along, origin.y + size.y - .5)


## Primeira e última posição ao longo da parede.
func wall_range(wall: String) -> Vector2:
	if wall_name(wall) in ["x0", "x1"]:
		return Vector2(origin.y - .5, origin.y + size.y - .5)
	return Vector2(origin.x - .5, origin.x + size.x - .5)


func wall_point(wall: String, along: float, lift: float = 0.0) -> Vector2:
	return project(wall_foot(wall, along)) + Vector2(0, -lift)


## > 0: a face de dentro da parede está virada para a câmera (parede do fundo).
func facing(wall: String) -> float:
	return rotate(INWARD[wall_name(wall)]).dot(CAMERA)


func is_back(wall: String) -> bool:
	return facing(wall) > .001


## Lado da tela no repouso mais próximo: "left"/"right" (fundo) ou
## "front_left"/"front_right" (rebordo).
func side(wall: String) -> String:
	var inward: Vector2 = INWARD[wall_name(wall)]
	var turned := Vector2(inward.x * REST[k].x - inward.y * REST[k].y, inward.x * REST[k].y + inward.y * REST[k].x).round()
	if turned == Vector2(1, 0): return "left"
	if turned == Vector2(0, 1): return "right"
	if turned == Vector2(-1, 0): return "front_right"
	return "front_left"


## Vetor de tela de um tile ao longo da parede, no ângulo atual.
func wall_axis(wall: String) -> Vector2:
	var name := wall_name(wall)
	var foot := wall_foot(name, 0.0)
	return project(foot + TANGENT[name]) - project(foot)


## Transformação para desenhar uma peça de parede pintada para o lado `native`
## ("left" ou "right") com o pé em `along`. Parada: espelha quando a parede está do
## outro lado. Girando: a peça acompanha a inclinação da parede.
func wall_transform(wall: String, along: float, native: String) -> Transform2D:
	var anchor := wall_point(wall, along)
	var mirror := native != side(wall)
	if at_rest():
		anchor = anchor.round()
		return Transform2D(Vector2(-1 if mirror else 1, 0), Vector2(0, 1), anchor)
	var rest_axis: Vector2 = rest().wall_axis(wall)
	var axis := wall_axis(wall)
	var shear := Transform2D(Vector2(axis.x / rest_axis.x, (axis.y - rest_axis.y) / rest_axis.x), Vector2(0, 1), anchor)
	return shear * Transform2D(Vector2(-1 if mirror else 1, 0), Vector2(0, 1), Vector2.ZERO)


## Leva o desenho do piso feito no repouso mais próximo para o ângulo atual:
## identidade quando parado.
func floor_transform() -> Transform2D:
	var center := Layout.iso(pivot)
	var turn := delta()
	var x_axis := _iso_vector(_turn(_unproject_vector(Vector2(1, 0)), turn))
	var y_axis := _iso_vector(_turn(_unproject_vector(Vector2(0, 1)), turn))
	return Transform2D(x_axis, y_axis, center - x_axis * center.x - y_axis * center.y)


static func _turn(d: Vector2, value: float) -> Vector2:
	return Vector2(d.x * cos(value) - d.y * sin(value), d.x * sin(value) + d.y * cos(value))


static func _iso_vector(d: Vector2) -> Vector2:
	return Vector2((d.x - d.y) * 32.0, (d.x + d.y) * 16.0)


static func _unproject_vector(point: Vector2) -> Vector2:
	return Vector2(point.x / 64.0 + point.y / 32.0, point.y / 32.0 - point.x / 64.0)
