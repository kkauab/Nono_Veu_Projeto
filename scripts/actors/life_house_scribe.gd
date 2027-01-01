extends "res://scripts/actors/life_house_enemy.gd"
## O Escriba sem rosto (docs/CASA_DA_VIDA.md, seção 4). Escreve três sinais no ar e os lança, um a
## cada 0,70 s. Leve e arisco: procura distância e linha de visão, sai de lado entre uma escrita e
## outra e recua de frente quando Senu encosta. O sinal aparado volta, fere em dobro e o cala.

const InkSign = preload("res://scripts/actors/ink_sign.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const REED = preload("res://assets/audio/ambient/vida_calamo.wav")

const SIGNS := 3
const GAP := .70
const FOLLOW := .16            ## do último sinal até baixar a pena
const OPENING := .90
const RETURNED_OPENING := 1.60
const FLEE := 60.0
const NEAR := 105.0            ## mais perto que isto, abre distância enquanto espera
const FLEE_TIME := 1.1         ## depois disso escreve mesmo encurralado
const FLEE_REST := 1.6
## O terceiro sinal mira onde Senu vai estar, até este tanto de segundos à frente.
const LEAD := .45

var _written := 0
var _wait := 0.0
var _side := 1.0
var _fleeing := 0.0
var _flee_rest := 0.0
var _hero_step := Vector2.ZERO
var _hero_at := Vector2.INF
var _reed: AudioStreamPlayer2D


func _ready() -> void:
	archetype = "escriba"
	super._ready()
	max_health = 90
	health = max_health
	_normal_damage = InkSign.DAMAGE
	_side = 1.0 if hash(enemy_id) % 2 else -1.0
	_reed = AudioStreamPlayer2D.new()
	_reed.stream = REED
	_reed.bus = "SFX"
	_reed.volume_db = -9.0
	_reed.max_distance = 420.0
	add_child(_reed)


func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		if _hero_at != Vector2.INF and delta > 0.0:
			_hero_step = _hero_step.lerp(_metric(target.global_position - _hero_at) / delta, .25)
		_hero_at = target.global_position
	super._physics_process(delta)
	if _reed.playing and state not in [State.WINDUP, State.STRIKE]:
		_reed.stop()


func _woke() -> void:
	_wait = .25


func _recovered() -> void:
	_wait = .15


func _think(delta: float, offset: Vector2, distance: float) -> void:
	match state:
		State.CHASE:
			_position_self(delta, offset, distance)
		State.WINDUP:
			_aim(offset)
			if state_timer <= 0.0:
				state = State.STRIKE
				_strike_length = GAP * (SIGNS - 1) + FOLLOW
				state_timer = _strike_length
				_written = 0
		State.STRIKE:
			_aim(offset)
			var elapsed := _strike_length - state_timer
			if _written < SIGNS and elapsed >= GAP * _written:
				_launch()
			if state_timer <= 0.0:
				state = State.RECOVER
				_recovery_length = OPENING
				state_timer = OPENING
		State.RECOVER:
			if state_timer <= 0.0:
				state = State.CHASE
				_wait = .55
				_side = -_side


## Entre uma escrita e outra: foge de perto, procura a linha de visão e sai de lado.
func _position_self(delta: float, offset: Vector2, distance: float) -> void:
	var way := offset.normalized()
	facing = way
	_wait -= delta
	_flee_rest -= delta
	if distance < FLEE and _flee_rest <= 0.0:
		_fleeing = FLEE_TIME
		_flee_rest = FLEE_TIME + FLEE_REST
	if _fleeing > 0.0:
		_fleeing -= delta
		if distance < NEAR and _back_away(way, 1.25):
			return
		_fleeing = 0.0
		_wait = 0.0
	if not _sees or distance > sight:
		_walk(_route_direction(), move_speed)
		return
	if _wait <= 0.0:
		_begin_windup()
		return
	if distance < NEAR and _back_away(way, 1.0):
		return
	if not _walk_sideways(way):
		_side = -_side


func _back_away(way: Vector2, haste: float) -> bool:
	_backwards = _walk(-way, move_speed * haste)
	# Uma quina que o faria passar por Senu não é fuga.
	if _backwards and _metric(velocity).dot(way) > 0.0:
		velocity = Vector2.ZERO
		_backwards = false
	return _backwards


func _walk_sideways(way: Vector2) -> bool:
	var push := way.rotated(PI * .5 * _side)
	var step := Vector2(push.x, push.y * .70) * move_speed * .8
	if test_move(global_transform, step * .12):
		return false
	velocity = step
	return true


func _aim(offset: Vector2) -> void:
	if offset.length() > 1.0:
		facing = offset.normalized()
		_attack_direction = facing
		_visual_facing = facing


func _begin_windup() -> void:
	super._begin_windup()
	_written = 0
	_reed.pitch_scale = 1.15
	_reed.play()
	Sfx.play(self, "enemy_windup", global_position, -3.0, 1.25)


func _launch() -> void:
	var glyph := InkSign.new()
	glyph.writer = self
	glyph.target = target
	glyph.shape = _written
	glyph.direction = _attack_direction
	if _written == SIGNS - 1:
		var away := _metric(target.global_position - global_position)
		var ahead := away + _hero_step * minf(away.length() / InkSign.SPEED, LEAD)
		if ahead.length() > 1.0:
			glyph.direction = ahead.normalized()
	glyph.position = position + Vector2(glyph.direction.x, glyph.direction.y * .70) * 9.0
	get_parent().add_child(glyph)
	_written += 1
	Sfx.play(self, "swing_enemy", global_position, -5.0, 1.35 + .08 * _written)


## Quem bate de perto o assusta: a próxima coisa que faz é abrir distância.
func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	super.receive_hit(amount, from_position, stagger)
	_flee_rest = minf(_flee_rest, .2)


## O próprio sinal de volta: para de escrever e fica aberto por mais tempo.
func sign_returned(amount: int, from_position: Vector2) -> void:
	receive_hit(amount, from_position, true)
	if dead:
		return
	state = State.STAGGER
	_stagger_length = RETURNED_OPENING
	state_timer = RETURNED_OPENING
	Sfx.play(self, "hit_heavy", global_position, -4.0, 1.2)


## Acordado por um nome errado: surge à mesa e já sabe onde Senu está.
func awaken() -> void:
	_arrival = 0.0
	alert = true


func reset_enemy() -> void:
	super.reset_enemy()
	_wait = 0.0
	_fleeing = 0.0
	_flee_rest = 0.0


# ---------------------------------------------------------------- desenho

## Três pingos de tinta que o seguem no chão.
func _draw_ground() -> void:
	for drop in 3:
		var age := fposmod(_time * .5 + _breath_phase + drop / 3.0, 1.0)
		var at := Vector2(-4.0 + drop * 4.0, 1.0 + (drop % 2) * 2.0) - Vector2(facing.x, facing.y * .7) * 5.0
		draw_rect(Rect2(at.round(), Vector2(3, 1)), Color(InkSign.INK, .7 * (1.0 - age) * _arrival))


## Um risco dourado no chão diz para onde vai o próximo sinal.
func _draw_warning() -> void:
	if _written >= SIGNS:
		return
	var progress := next_sign_progress()
	var way := Vector2(_attack_direction.x, _attack_direction.y * .70)
	for dash in 5:
		var near := 16.0 + dash * 9.0
		if near < 16.0 + 46.0 * progress:
			draw_line((way * near).round(), (way * (near + 5.0)).round(), Color(Defense.PARRY, .25 + .5 * progress), 1.0)


## O sinal nasce traço a traço diante da pena.
func _draw_over() -> void:
	if state not in [State.WINDUP, State.STRIKE] or _written >= SIGNS:
		return
	var progress := next_sign_progress()
	if progress > 0.0:
		var at := Vector2(_visual_facing.x * 15.0, -33.0 + _visual_facing.y * 6.0)
		InkSign.draw_glyph(self, _written, at, Defense.PARRY, progress * 1.1)


## Quanto do próximo sinal já está escrito, de 0 a 1.
func next_sign_progress() -> float:
	if state == State.WINDUP:
		return clampf(1.0 - state_timer / _windup_length, 0.0, 1.0)
	if state != State.STRIKE or _written >= SIGNS:
		return 0.0
	return clampf((_strike_length - state_timer - GAP * (_written - 1) - .2) / (GAP - .2), 0.0, 1.0)
