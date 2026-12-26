extends RefCounted

## Nome de cada trecho da água no letreiro do HUD (docs/MUNDO_PROPOSTA_2026-10-30.md):
## a bacia e o canal, dentro da costa, são o próprio Porto; a Baía das Garças fica entre
## o píer de Sabu e a Ilha do Bennu; dali para fora, onde estão o Íbis e o Recife, é mar aberto.
## Só depende da costa de port_layout.gd, para o HUD não carregar a navegação inteira.

const Layout = preload("res://scripts/world/port_layout.gd")
const HARBOR := "Porto dos Esquecidos"
const BAY := "Baía das Garças"
const OPEN_SEA := "Mar Aberto"
## Contorno da baía em tiles. A costa é conferida antes, então ele pode entrar na terra.
const BAY_AREA := [Vector2(20, 36), Vector2(66, 36), Vector2(62, 58), Vector2(58, 72), Vector2(58, 80),
	Vector2(30, 80), Vector2(28, 56), Vector2(20, 47)]
## Quanto é preciso passar da divisa para o nome mudar: remar em cima dela não faz o letreiro piscar.
const EDGE := 1.5

static func at_tile(tile: Vector2) -> String:
	if Geometry2D.is_point_in_polygon(tile, PackedVector2Array(Layout.COAST)): return HARBOR
	return BAY if Geometry2D.is_point_in_polygon(tile, PackedVector2Array(BAY_AREA)) else OPEN_SEA

## Nome no ponto do mundo; `previous` é o que o letreiro mostra agora.
static func at(point: Vector2, previous: String = "") -> String:
	var tile: Vector2 = Layout.unproject(point)
	var area := at_tile(tile)
	if area == previous or previous not in [HARBOR, BAY, OPEN_SEA]: return area
	for step: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		if at_tile(tile + step * EDGE) == previous: return previous
	return area
