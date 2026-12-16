extends Node2D
## Efeitos dos glifos num inimigo (fase 4, weapon_inscriptions.gd): a queimadura do fogo de
## Sekhmet e a lentidão da água de Hapi. Fica como filho do inimigo enquanto algum efeito dura,
## desenha um sinal pequeno sobre ele e some sozinho, devolvendo a velocidade original.

const NODE_NAME := "GlyphStatus"
const BURN_TICKS := 3
const BURN_STEP := .5
const SLOW_TIME := 1.5
const SLOW_SCALE := .6
const FIRE := Color("ff9a4a")
const WATER := Color("5cd6f0")

var burn_left := 0
var burn_damage := 0
var slow_left := 0.0
var _burn_clock := 0.0
var _base_speed := -1.0
var _time := 0.0

static func of(enemy: Node) -> Node:
	var found := enemy.get_node_or_null(NODE_NAME)
	if found != null and not found.is_queued_for_deletion(): return found
	var status: Node2D = load("res://scripts/actors/glyph_status.gd").new()
	status.name = NODE_NAME
	status.z_index = 1
	enemy.add_child(status)
	return status

## Queima por três tiques de meio segundo; um acerto novo renova a contagem.
func burn(damage: int) -> void:
	burn_damage = maxi(burn_damage if burn_left > 0 else 0, damage)
	burn_left = BURN_TICKS
	_burn_clock = BURN_STEP

func slow() -> void:
	var enemy := get_parent()
	if _base_speed < 0.0 and enemy.get("move_speed") != null:
		_base_speed = float(enemy.get("move_speed"))
		enemy.set("move_speed", _base_speed * SLOW_SCALE)
	slow_left = SLOW_TIME

func slowed() -> bool:
	return slow_left > 0.0

func _physics_process(delta: float) -> void:
	_time += delta
	var enemy := get_parent()
	if enemy == null or bool(enemy.get("dead")):
		_finish()
		return
	if burn_left > 0:
		_burn_clock -= delta
		if _burn_clock <= 0.0:
			_burn_clock += BURN_STEP
			burn_left -= 1
			# Sem empurrão: o golpe "vem" do próprio corpo.
			enemy.call("receive_hit", burn_damage, (enemy as Node2D).global_position, false)
	if slow_left > 0.0:
		slow_left -= delta
		if slow_left <= 0.0: _restore_speed()
	if burn_left <= 0 and slow_left <= 0.0:
		_finish()
	else:
		queue_redraw()

func _restore_speed() -> void:
	if _base_speed >= 0.0 and is_instance_valid(get_parent()):
		get_parent().set("move_speed", _base_speed)
	_base_speed = -1.0
	slow_left = 0.0

func _finish() -> void:
	_restore_speed()
	burn_left = 0
	# Libera o nome já: um acerto no mesmo quadro cria um efeito novo.
	name = NODE_NAME + "_fim"
	set_physics_process(false)
	queue_free()

func _exit_tree() -> void:
	_restore_speed()

func _draw() -> void:
	if burn_left > 0:
		# Três línguas de fogo que tremulam acima da cabeça.
		for index in range(3):
			var x := -6.0 + index * 6.0
			var height := 4.0 + 2.0 * absf(sin(_time * 9.0 + index * 1.7))
			draw_rect(Rect2(x - 1, -40 - height, 2, height), FIRE)
			draw_rect(Rect2(x - 1, -40 - height, 2, 1), Color("ffe1a0"))
	if slow_left > 0.0:
		# Um anel de água aos pés.
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .45))
		draw_arc(Vector2.ZERO, 12.0 + sin(_time * 5.0), 0, TAU, 20, Color(WATER, .8), 1.0)
		draw_set_transform(Vector2.ZERO)
