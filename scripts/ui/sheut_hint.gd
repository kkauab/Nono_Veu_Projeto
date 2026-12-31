extends "res://scripts/ui/interaction_prompt.gd"
## "V · Prender a sombra", sobre a verdadeira das Irmãs do Eco, no mesmo desenho do convite de
## interação. Quando ele aparece é com sisters_encounter.hinting(); aqui se escolhe o lugar: em
## volta dela, onde não tampe sinal de golpe, Senu nem o eco.

## Lugares, a partir dos pés dela (px do mundo), e o ponto da caixa que encosta em cada um.
const SPOTS := [
	[Vector2(0, -98), Vector2(.5, 1)], [Vector2(36, -66), Vector2(0, .5)], [Vector2(-36, -66), Vector2(1, .5)],
	[Vector2(0, -126), Vector2(.5, 1)], [Vector2(0, 14), Vector2(.5, 0)],
]
const SENU := Rect2(-16, -62, 32, 66)
const HER := Rect2(-20, -88, 40, 92)
## Vantagem que outro lugar precisa ter para o aviso mudar: sem isso ele pularia a cada quadro.
const KEEP := .5
const EASE := .1

var encounter: Node
var _pick := 0
var _from := Vector2.INF


func setup(owner_hud: Control) -> void:
	super.setup(owner_hud)
	name = "SheutHint"
	key = "V"
	_caption = "Prender a sombra"


func showing() -> bool:
	return hud != null and hud.overlay == "" and is_instance_valid(encounter) and is_instance_valid(encounter.sister) and encounter.hinting()


func _process(delta: float) -> void:
	if not showing():
		_age = 0.0
		_from = Vector2.INF
		if _drawn:
			queue_redraw()
		return
	position = hud._offset
	size = Vector2(960, 540) * hud._factor
	_target = encounter.sister
	_age += delta
	_choose()
	var goal := _corner(_pick)
	_from = goal if _from == Vector2.INF else _from.lerp(goal, 1.0 - exp(-delta / EASE))
	queue_redraw()


## Pixels do HUD por pixel do mundo.
func _zoom() -> float:
	return maxf(.01, hud.game.world_to_ui(Vector2.RIGHT).x - hud.game.world_to_ui(Vector2.ZERO).x)


## O tamanho da caixa, em pixels do mundo.
func _box() -> Vector2:
	var wide := FACE.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x
	return Vector2(KEY + GAP + wide, KEY) * .5 * hud._factor / _zoom()


func _corner(index: int) -> Vector2:
	return SPOTS[index][0] - _box() * SPOTS[index][1]


## Onde o aviso está agora, no mundo.
func area() -> Rect2:
	return Rect2(encounter.sister.global_position + (_from if _from != Vector2.INF else _corner(_pick)), _box())


func _cost(index: int) -> float:
	var spot := Rect2(encounter.sister.global_position + _corner(index), _box())
	var cost := index * .1
	if encounter.signs.touches(spot, true):
		cost += 4.0
	elif encounter.signs.touches(spot):
		cost += 2.0
	if spot.intersects(Rect2(hud.game.player.global_position + SENU.position, SENU.size)):
		cost += 3.0
	var echo: Node2D = encounter.sister.echo
	if is_instance_valid(echo) and echo.figure.visible and spot.intersects(Rect2(echo.global_position + HER.position, HER.size)):
		cost += 1.0
	var corner: Vector2 = (hud.game.world_to_ui(spot.position) - hud._offset) / hud._factor
	if not Rect2(20, 20, 920, 385).encloses(Rect2(corner, spot.size * _zoom() / hud._factor)):
		cost += 6.0
	return cost


func _choose() -> void:
	var best := _pick
	var least := _cost(_pick) - KEEP
	for index in SPOTS.size():
		var cost := _cost(index)
		if cost < least:
			least = cost
			best = index
	_pick = best


func layout() -> Dictionary:
	var f := maxf(.01, .5 * hud._factor * get_viewport().get_final_transform().get_scale().x)
	var px := maxi(1, roundi(TEXT * f))
	var wide := FACE.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at: Vector2 = (hud.game.world_to_ui(area().position) - hud._offset) / hud._factor * 2.0 * f
	return {"f": f, "px": px, "row": roundf(px * LEADING), "lines": PackedStringArray([_caption]), "rect": Rect2(at.round(), Vector2((KEY + GAP) * f + wide, KEY * f))}
