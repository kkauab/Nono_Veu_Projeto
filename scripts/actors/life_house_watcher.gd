extends "res://scripts/actors/life_house_enemy.gd"
## A Estátua do vigia (docs/CASA_DA_VIDA.md, seção 4). Só anda enquanto Senu está de costas; encarada,
## para no meio do passo e os olhos se acendem: 1,20 s, mais 0,55 s de aviso violeta, e o raio. Uma
## coluna no caminho segura o raio, e a pedra fica aberta por mais tempo.

const Sfx = preload("res://scripts/audio/sfx.gd")
const STARE := 1.20
const LOCK := .55
## A mira para de seguir Senu a este tanto do raio.
const AIM_LOCK := .30
const BEAM_TIME := .18
const OPENING := 1.10
const HELD_OPENING := 2.00
const BEAM := Vector2(170, 12)
const DAMAGE := 20
const LOOKED := .25
const TOO_NEAR := 36.0
## Senu pode virar o rosto por um instante sem soltar a pedra.
const GLANCE := .30
const EYES := -46.0
const DEATH := .95

var _ignored := 0.0
var _rest_left := 0.0
var _reach := 0.0              ## até onde o raio vai antes de bater em pedra
var _step_sound := 0.0
var _floor: Node2D


func _ready() -> void:
	archetype = "vigia"
	super._ready()
	max_health = 180
	health = max_health
	sight = 230.0
	detection_radius = sight
	_normal_damage = DAMAGE
	_floor = Node2D.new()
	_floor.z_index = -1
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.draw.connect(_draw_beam_floor)
	add_child(_floor)


## Senu está de frente para ela, e a vê?
func looked_at() -> bool:
	return _sees and (target.facing as Vector2).normalized().dot(_metric(global_position - target.global_position).normalized()) > LOOKED


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_floor.queue_redraw()


func _think(delta: float, offset: Vector2, distance: float) -> void:
	match state:
		State.CHASE:
			_rest_left -= delta
			facing = offset.normalized()
			if looked_at() or distance < TOO_NEAR:
				if _rest_left <= 0.0 and _sees and distance <= BEAM.x - 8.0:
					_begin_windup()
				return
			if _walk(_route_direction(), move_speed):
				# O passo de pedra se ouve: é o que avisa quem está de costas.
				_step_sound -= delta
				if _step_sound <= 0.0:
					_step_sound = .62
					Sfx.play(self, "hit_heavy", global_position, -17.0, .55)
		State.WINDUP:
			_ignored = 0.0 if looked_at() else _ignored + delta
			if state_timer > LOCK and _ignored > GLANCE and distance > TOO_NEAR:
				# Deu as costas: os olhos se apagam e ela volta a andar.
				state = State.CHASE
				return
			if state_timer > AIM_LOCK and distance > 1.0:
				_attack_direction = offset.normalized()
				facing = _attack_direction
				_visual_facing = facing
			if state_timer <= LOCK:
				if state_timer + delta > LOCK:
					Sfx.play(self, "enemy_windup", global_position, 1.0, .62)
				_reach = _measure()
			if state_timer <= 0.0:
				state = State.STRIKE
				_strike_length = BEAM_TIME
				state_timer = BEAM_TIME
				_strike_applied = false
				_reach = _measure()
				Sfx.play(self, "power_riposte", global_position, -2.0, .7)
		State.STRIKE:
			if not _strike_applied and _in_beam(offset):
				_strike_applied = true
				target.receive_attack(DAMAGE, global_position, self, false)
			if state_timer <= 0.0:
				if _was_held(offset):
					state = State.STAGGER
					_stagger_length = HELD_OPENING
					state_timer = HELD_OPENING
					Sfx.play(self, "hit_heavy", global_position, -3.0, .6)
				else:
					state = State.RECOVER
					_recovery_length = OPENING
					state_timer = OPENING
		State.RECOVER:
			if state_timer <= 0.0:
				state = State.CHASE
				_rest_left = .4


func _recovered() -> void:
	_rest_left = .4


func _begin_windup() -> void:
	super._begin_windup()
	_windup_length = STARE + LOCK
	state_timer = _windup_length
	_ignored = 0.0


## Quanto chão o raio cobre até a primeira pedra.
func _measure() -> float:
	var end := global_position + Vector2(_attack_direction.x, _attack_direction.y * .70) * BEAM.x
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, end, 1))
	return BEAM.x if hit.is_empty() else _metric(hit["position"] - global_position).length()


func _in_beam(offset: Vector2) -> bool:
	var along := offset.dot(_attack_direction)
	return along > -4.0 and along <= _reach + 4.0 and absf(offset.cross(_attack_direction)) <= BEAM.y * .5 + 6.0


## O raio bateu em algo e Senu estava atrás: foi a coluna que o segurou.
func _was_held(offset: Vector2) -> bool:
	return _reach < BEAM.x - 1.0 and offset.dot(_attack_direction) > _reach and absf(offset.cross(_attack_direction)) < 46.0


func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	super.receive_hit(amount, from_position, stagger)
	# Pedra: o golpe quase não a empurra.
	_knockback *= .25
	if dead:
		state_timer = DEATH
		Sfx.play(self, "hit_kill", global_position, -2.0, .6)


func reset_enemy() -> void:
	super.reset_enemy()
	_rest_left = 0.0


# ---------------------------------------------------------------- desenho

func _death_length() -> float:
	return DEATH


func _animated() -> bool:
	return false


## Parada no meio do passo, fica como estava: a pedra não volta à pose de descanso.
func _cel_now(sheet) -> Array:
	if state in [State.CHASE, State.WAIT] and _distance_walked > 0.0 and _hurt_visual <= 0.0:
		var stride: float = sheet.data["passada"]
		return ["walk", fposmod(_distance_walked, stride) / stride * sheet.duration("walk")]
	return super._cel_now(sheet)


func _draw_warning() -> void:
	pass


func _flat(along: float, across: float) -> Vector2:
	var point := _attack_direction * along + _attack_direction.orthogonal() * across
	return Vector2(point.x, point.y * .70)


## A faixa violeta no chão é exatamente onde o raio fere.
func _draw_beam_floor() -> void:
	var tone := Defense.DODGE
	var half := BEAM.y * .5
	if state == State.WINDUP and state_timer <= LOCK:
		var full := 1.0 - state_timer / LOCK
		_floor.draw_colored_polygon(PackedVector2Array([_flat(10, -half), _flat(_reach, -half), _flat(_reach, half), _flat(10, half)]), Color(tone, .10 + .16 * full))
		var line := Color(tone, .45 + .5 * full)
		for side: float in [-half, half]:
			_floor.draw_line(_flat(10, side), _flat(_reach, side), line, 2.0 if state_timer <= AIM_LOCK else 1.0)
		_floor.draw_line(_flat(10, 0), _flat(lerpf(10.0, _reach, full), 0), line, 1.0)
	elif state == State.STRIKE:
		var left := state_timer / BEAM_TIME
		_floor.draw_colored_polygon(PackedVector2Array([_flat(8, -half), _flat(_reach, -half), _flat(_reach, half), _flat(8, half)]), Color(tone, .55 * left))


func _eyes() -> Vector2:
	return Vector2(_visual_facing.x * 5.0, EYES + _visual_facing.y * 3.0)


func _draw_over() -> void:
	if state == State.WINDUP and _visual_facing.y > -.3:
		# A luz cresce nos olhos enquanto Senu a encara, e treme quando a mira trava.
		var full := _animation_progress()
		var wide := 2.0 + 7.0 * full + (sin(_time * 40.0) if state_timer <= LOCK else 0.0)
		draw_circle(_eyes(), wide, Color(Defense.DODGE, .10 + .22 * full))
		draw_circle(_eyes(), wide * .5, Color(Defense.DODGE, .18 + .3 * full))
		draw_rect(Rect2((_eyes() - Vector2(wide, 0)).round(), Vector2(roundf(wide * 2.0), 1)), Color("fffdf0", .35 + .5 * full))
	if state == State.STRIKE:
		var left := state_timer / BEAM_TIME
		var from := _eyes()
		var to := _flat(_reach, 0) + Vector2(0, -8)
		for layer in [[11.0, Color(Defense.DODGE, .28 * left)], [6.0, Color(Defense.DODGE, .65)], [2.0, Color("fffdf0")]]:
			draw_line(from, to, layer[1], layer[0])
		for spark in 7:
			var way := Vector2.from_angle(spark * .9 + 3.4) * Vector2(6.0 + 16.0 * (1.0 - left), 4.0 + 10.0 * (1.0 - left))
			draw_rect(Rect2((to + way).round(), Vector2(2, 2)), Color("f4ecff" if spark % 2 else "c9b0ff", left))
	elif state in [State.RECOVER, State.STAGGER]:
		# Pó de pedra que escorre enquanto ela está aberta.
		for grain in 4:
			var age := fposmod(_time * 1.1 + grain * .27, 1.0)
			draw_rect(Rect2(Vector2(-9.0 + grain * 6.0, roundf(-50.0 + age * 46.0)), Vector2(1, 2)), Color(.72, .74, .76, .7 * (1.0 - age)))
