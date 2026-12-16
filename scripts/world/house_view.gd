extends Node

## Giro da câmera dentro das casas (Gustavo, 14/12/2026; docs/MUNDO_CONSTRUCOES.md).
## Z gira a sala 90° para um lado e X para o outro; quatro toques dão a volta
## inteira. O giro é animado: piso, paredes, móveis e Senu acompanham o ângulo, e a
## sala para sempre num dos quatro lados isométricos, onde a pixel art e a colisão
## ficam certas (room_view.gd). Durante o giro Senu não anda e a porta não abre.
## A vista não é salva: ao sair (e ao entrar) a sala volta ao lado 0.

const RoomView = preload("res://scripts/world/room_view.gd")
const Catalog = preload("res://scripts/world/house_catalog.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const DURATION := .42
const QUARTER := PI * .5
## Opacidade de uma peça alta quando esconde Senu ou o lojista.
const SEE_THROUGH := .42

var game
var _house_id := ""
var _view: RoomView
var _from := 0.0
var _to := 0.0
var _clock := 1.0
var _queued := 0
var _player_tile := Vector2.ZERO
var _facing_k := 0
var _froze := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func turning() -> bool:
	return _clock < 1.0


## Lado de repouso atual da casa aberta (0 fora das casas).
func side() -> int:
	return _view.k if _view != null else 0


func _process(delta: float) -> void:
	if game == null:
		return
	_see_through(delta)
	if turning():
		_clock = minf(1.0, _clock + delta / DURATION)
		var eased := _clock * _clock * (3.0 - 2.0 * _clock)
		_apply(lerpf(_from, _to, eased))
		if _clock >= 1.0:
			_finish()
		return
	var step := 0
	if Input.is_action_just_pressed("rotate_view_left"):
		step = -1
	elif Input.is_action_just_pressed("rotate_view_right"):
		step = 1
	if step != 0:
		turn(step)


## Estantes, forno e armeiro de costas ficam translúcidos quando Senu (ou o lojista)
## passa atrás deles: com a sala girada, eles ficam encostados na parede da frente.
func _see_through(delta: float) -> void:
	var inside := str(game.inside_house)
	if inside == "":
		return
	var keeper_kind := Catalog.keeper_kind(Catalog.HOUSES.get(inside, {}))
	var watched: Array[Vector2] = [game.player.position]
	var pieces := get_tree().get_nodes_in_group("house_furniture")
	for piece in pieces:
		if piece.house_id == inside and piece.kind == keeper_kind:
			watched.append(piece.position)
	for piece in pieces:
		if piece.house_id != inside or not piece.has_method("hides"):
			continue
		var hidden := false
		for feet in watched:
			if feet != piece.position and piece.hides(feet):
				hidden = true
		var target := SEE_THROUGH if hidden else 1.0
		piece.modulate.a = move_toward(piece.modulate.a, target, delta * 4.0)


## Gira a sala aberta um quarto de volta (`step` = 1 ou -1). Um toque durante o
## giro fica guardado para depois dele.
func turn(step: int) -> bool:
	if turning():
		_queued = clampi(step, -1, 1)
		return true
	if not _can_turn():
		return false
	_attach(str(game.inside_house))
	_from = _view.angle
	_to = _from + clampi(step, -1, 1) * QUARTER
	_clock = 0.0
	_player_tile = _view.unproject(game.player.position)
	_facing_k = _view.k
	_froze = game.player.controls_enabled
	game.player.controls_enabled = false
	game.player.velocity = Vector2.ZERO
	game.house_busy = true
	return true


## Vira na hora, sem animação (testes e capturas).
func turn_now(step: int) -> bool:
	if not turn(step):
		return false
	_clock = 1.0
	_apply(_to)
	_finish()
	return true


func _can_turn() -> bool:
	var inside := str(game.inside_house)
	if inside == "" or not Catalog.HOUSES.has(inside) or game.house_busy or game.get("respawning"):
		return false
	if game.hud != null and str(game.hud.overlay) != "":
		return false
	return game.player != null and game.player.controls_enabled


func _attach(id: String) -> void:
	if _view != null and _house_id == id:
		return
	_house_id = id
	_view = RoomView.new(Catalog.HOUSES[id])
	var room := _interior()
	if room != null:
		room.set_view(_view)


func _interior() -> Node2D:
	for room in get_tree().get_nodes_in_group("house_interiors"):
		if room.house_id == _house_id:
			return room
	return null


## Põe tudo da sala no ângulo dado: piso e paredes, móveis, objetos, Senu e câmera.
func _apply(angle: float, move_player: bool = true) -> void:
	_view.set_angle(angle)
	var room := _interior()
	if room != null:
		room.set_view(_view)
	for furniture in get_tree().get_nodes_in_group("house_furniture"):
		if furniture.house_id != _house_id:
			continue
		furniture.position = _view.project(furniture.base_tile).round()
		furniture.set_view(_view.k)
		furniture.sync_physics()
	for item in get_tree().get_nodes_in_group("interactables"):
		if not ("base_tile" in item) or item.house_id != _house_id or item.leads_inside:
			continue
		item.position = _view.project(item.base_tile).round()
		item.mirrored = _view.k % 2 == 1
		item.queue_redraw()
	var player = game.player
	if not move_player:
		return
	player.position = _view.project(_player_tile)
	# Senu continua olhando para o mesmo lado da sala: a direção gira com a vista.
	while _facing_k != _view.k:
		var step := -1 if posmod(_view.k - _facing_k, 4) == 3 else 1
		player.facing = _turn_facing(player.facing, step)
		_facing_k = posmod(_facing_k + step, 4)
	var camera: Camera2D = player.get_node_or_null("IsometricCamera")
	if camera != null and camera.top_level:
		camera.global_position = _view.camera_point()
		camera.reset_smoothing()


func _finish() -> void:
	_view.set_angle(posmod(roundi(_to / QUARTER), 4) * QUARTER)
	_apply(_view.angle)
	game.house_busy = false
	if _froze:
		game.player.controls_enabled = true
	_froze = false
	if _queued != 0:
		var step := _queued
		_queued = 0
		turn(step)


## Volta a sala aberta (ou a última girada) ao lado 0, sem animação. Chamado pela
## porta antes de levar Senu para dentro ou para fora: ele não é movido aqui.
func reset() -> void:
	if _view == null:
		return
	if turning():
		_clock = 1.0
		if _froze:
			game.player.controls_enabled = true
		_froze = false
		game.house_busy = false
	_queued = 0
	_to = 0.0
	_apply(0.0, false)
	for piece in get_tree().get_nodes_in_group("house_furniture"):
		if piece.house_id == _house_id:
			piece.modulate.a = 1.0
	_view = null
	_house_id = ""


## Direção de Senu (espaço da entrada: y já sem o achatamento ISO_Y) girada um quarto
## de volta junto com a sala.
func _turn_facing(facing: Vector2, step: int) -> Vector2:
	var iso_y: float = game.player.ISO_Y
	var screen := Vector2(facing.x, facing.y * iso_y)
	var tile := RoomView._unproject_vector(screen)
	tile = Vector2(-tile.y, tile.x) if step > 0 else Vector2(tile.y, -tile.x)
	var turned := RoomView._iso_vector(tile)
	var result := Vector2(turned.x, turned.y / iso_y)
	return result.normalized() if result.length_squared() > .0001 else facing
