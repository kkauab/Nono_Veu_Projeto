extends Node2D
## Marca da mira, deitada no chão do mundo, no lugar do ponteiro do mouse. Só desenho: quem decide a direção é
## player_aim.gd. Fica em `actors` para passar por trás dos corpos; solta no chão, passa por cima do cenário.
const Prefs = preload("res://scripts/core/aim_prefs.gd")
const Aim = preload("res://scripts/actors/player_aim.gd")
const GOLD := Color("ffd977")
const PALE := Color("fff3c9")
const EMBER := Color("e0913a")
const DARK := Color("1a1008")
const FLAT := .55

var game: Node
var _target: Node2D
var _clock := 0.0


static func build(owner_game: Node) -> void:
	var mark = load("res://scripts/world/aim_mark.gd").new()
	mark.name = "AimMark"
	mark.game = owner_game
	owner_game.actors.add_child(mark)


func _process(delta: float) -> void:
	_clock += delta
	visible = shown()
	if not visible: return
	var player: Node2D = game.player
	var at: Vector2 = player.aim.point(player)
	_target = Aim.enemy_at(player, at) if Prefs.assist else null
	z_index = 0
	if Prefs.mark == "pes":
		global_position = player.global_position - Vector2(0, 1)
	elif _target != null:
		global_position = _target.global_position - Vector2(0, 1)
	else:
		global_position = at.round()
		z_index = 1
	queue_redraw()


func shown() -> bool:
	var player: Node2D = game.player
	return Prefs.modern() and player != null and player.aim.active and player.controls_enabled and not player.dead \
		and player.is_visible_in_tree() and game.hud.overlay == "" and not game.opening_active


func _draw() -> void:
	match Prefs.mark:
		"graos": _draw_grains()
		"pes": _draw_feet()
		_: _draw_seal()


func _draw_seal() -> void:
	if _target != null:
		var radius := _ring_radius()
		_ring(Vector2(0, 2), radius, DARK, .13)
		_ring(Vector2(0, 1), radius, GOLD, .13)
		_ring(Vector2(0, 1), radius + 1.0, EMBER, .13)
		return
	_ring(Vector2(0, 1), 8.0, DARK, .13)
	_ring(Vector2.ZERO, 8.0, GOLD, .13)
	_dot(Vector2(-1, 0), Vector2(3, 1), DARK)
	_dot(Vector2(0, -1), Vector2(1, 3), DARK)
	_dot(Vector2.ZERO, Vector2.ONE, PALE)


func _draw_grains() -> void:
	var on_enemy := _target != null
	var around := _ring_radius() - 1.0 if on_enemy else 3.0
	for i in range(18 if on_enemy else 11):
		var angle := i * 2.4 + _clock * (1.2 if on_enemy else .8)
		var reach := around + float((i * 37) % 5)
		var height := fmod(_clock * 9.0 + i * 5.0, 11.0)
		var tint := EMBER if height > 8.0 else (GOLD if i % 2 == 1 else PALE)
		var at := Vector2(cos(angle) * reach, sin(angle) * reach * FLAT - height * .6)
		var size := Vector2(2, 2) if i % 3 == 0 else Vector2(2, 1)
		_dot(at + Vector2(0, 1), size, DARK)
		_dot(at, size, tint)


func _draw_feet() -> void:
	var player: Node2D = game.player
	var aim: float = player.aim_direction().angle()
	for ring in range(3):
		for i in range(-14, 15):
			var angle := aim + i * .045 * (1.0 - ring * .22)
			var reach := 17.0 + ring * 2.0
			_dot(Vector2(cos(angle) * reach, sin(angle) * reach * Aim.ISO_Y + 1.0), Vector2.ONE, Color("7a4b1b") if ring == 0 else GOLD)
	if _target != null:
		draw_set_transform(_target.global_position - global_position)
		_ring(Vector2.ZERO, _ring_radius() - 2.0, GOLD, .2)
		draw_set_transform(Vector2.ZERO)


func _ring_radius() -> float:
	return 25.0 if bool(_target.get("is_boss")) else 17.0


## Anel deitado, pixel a pixel, com quatro aberturas de `gap` quartos de volta.
func _ring(center: Vector2, radius: float, tint: Color, gap: float) -> void:
	var steps := ceili(radius * 7.0)
	for i in range(steps):
		var turn := float(i) / steps
		if absf(fmod(turn * 4.0, 1.0) - .5) < gap: continue
		_dot(center + Vector2(cos(turn * TAU) * radius, sin(turn * TAU) * radius * FLAT), Vector2.ONE, tint)


func _dot(at: Vector2, size: Vector2, tint: Color) -> void:
	draw_rect(Rect2(at.round(), size), tint)
