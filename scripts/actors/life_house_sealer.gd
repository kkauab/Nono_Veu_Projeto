extends "res://scripts/actors/life_house_enemy.gd"
## O Guardião dos selos (docs/CASA_DA_VIDA.md, seção 4). De escudo erguido, mantém Senu à distância e
## levanta um selo debaixo dos pés dele a cada 3,2 s. O selo fere qualquer um que esteja em cima,
## inclusive os outros guardas da Casa.

const Seal = preload("res://scripts/actors/ground_seal.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const RANGE := 185.0
const NEAR := 80.0
const WARNING := .80
const OPENING := .90
const EVERY := 3.2
const DAMAGE := 18
const RADIUS := 34.0
const LOWER := .30             ## do estouro até baixar a mão

var _wait := 0.0
var _seal: Node2D
var _side := 1.0


func _ready() -> void:
	archetype = "selos"
	super._ready()
	max_health = 160
	health = max_health
	sight = 200.0
	detection_radius = sight
	_normal_damage = DAMAGE
	_side = 1.0 if hash(enemy_id) % 2 else -1.0


func _woke() -> void:
	_wait = .4


func _think(delta: float, offset: Vector2, distance: float) -> void:
	_wait -= delta
	match state:
		State.CHASE:
			facing = offset.normalized()
			if not _sees or distance > RANGE:
				_walk(_route_direction(), move_speed)
			elif _wait <= 0.0:
				_begin_windup()
			elif distance < NEAR:
				# Recua atrás do escudo, sem dar as costas.
				_backwards = _walk(-facing, move_speed)
				if _backwards and _metric(velocity).dot(facing) > 0.0:
					velocity = Vector2.ZERO
					_backwards = false
			else:
				var push := facing.rotated(PI * .5 * _side)
				var step := Vector2(push.x, push.y * .70) * move_speed * .6
				if test_move(global_transform, step * .15):
					_side = -_side
				else:
					velocity = step
		State.WINDUP:
			if distance > 1.0:
				_visual_facing = facing
			if state_timer <= 0.0:
				state = State.STRIKE
				_strike_length = LOWER
				state_timer = LOWER
		State.STRIKE:
			if state_timer <= 0.0:
				state = State.RECOVER
				_recovery_length = OPENING
				state_timer = OPENING
		State.RECOVER:
			if state_timer <= 0.0:
				state = State.CHASE
				_side = -_side


func _begin_windup() -> void:
	super._begin_windup()
	_windup_length = WARNING
	state_timer = WARNING
	_wait = EVERY
	_seal = Seal.new()
	_seal.writer = self
	_seal.target = target
	_seal.radius = RADIUS
	_seal.warning = WARNING
	_seal.damage = DAMAGE
	_seal.position = target.position
	get_parent().add_child(_seal)
	Sfx.play(self, "enemy_windup", global_position, 0.0, .9)


## Atordoado ou morto com a mão erguida: o selo se apaga.
func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	var raising := state == State.WINDUP
	super.receive_hit(amount, from_position, stagger)
	_knockback *= .5
	if raising and state != State.WINDUP and is_instance_valid(_seal):
		_seal.cancel()


func reset_enemy() -> void:
	super.reset_enemy()
	_wait = 0.0


func _draw_warning() -> void:
	pass


## A luz na mão erguida, a mesma do chão.
func _draw_over() -> void:
	if state not in [State.WINDUP, State.STRIKE]:
		return
	var full := _animation_progress() if state == State.WINDUP else 1.0 - _animation_progress()
	var at := Vector2(-_visual_facing.y * 9.0 + _visual_facing.x * 6.0, -51.0 - 3.0 * full).round()
	draw_circle(at, 4.0 + 5.0 * full, Color(Defense.DODGE, .22 * full))
	draw_circle(at, 1.5 + 2.5 * full, Color(Defense.DODGE, .9 * full))
	draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color("fffdf0", full))
