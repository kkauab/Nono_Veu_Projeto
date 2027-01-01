extends "res://scripts/actors/life_house_enemy.gd"
## O Arquivista (docs/CASA_DA_VIDA.md, seção 4): o guardião do Salão. No escuro ele não é ferido nem
## marcado; a luz dos espelhos o revela. Três golpes: a chuva de nomes (violeta), o sinal que apaga um
## espelho (dourado: aparado, volta e o revela) e, da metade em diante, a página em branco (violeta),
## que cala o Q de Senu. Espelhos, poças de luz, falas e recomeço são de archivist_encounter.gd.

const Name = preload("res://scripts/actors/falling_name.gd")
const Shroud = preload("res://scripts/actors/ink_shroud.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")

signal halved
signal wounded

const ID := "vida_arquivista"
## 420 dava lutas de menos de 60 s (docs/CASA_DA_VIDA.md, seção 4).
const HEALTH := 600
const HALF := 300
enum Blow { RAIN, SHUT, BLANK }
## clipe, aviso (s), fim do golpe (s), abertura (s). Os tempos dos clipes são os mesmos.
const BLOWS := [["chuva", .90, .30, .80], ["apagar", .60, .20, .70], ["pagina", 1.10, .35, 1.00]]
const REVEALED := 2.00
const RAIN_NAMES := 5
const RAIN_DAMAGE := 18
const BLANK_RADIUS := 80.0
const BLANK_DAMAGE := 28
const SILENCE := 4.0
const KEEP := Vector2(70, 105)   ## a distância que procura
const PAUSE := .85
const PAUSE_LATE := .55
const FADE := 2.6                ## da entrega até sumir

var encounter: Node
var fighting := false
var blow := Blow.RAIN
var in_light := false
var _late := false
var _wait := 0.0
var _rains := 0
var _shown := 0.0
var _side := 1.0
var _hero_step := Vector2.ZERO
var _hero_at := Vector2.INF
var _mark: Node2D


func _ready() -> void:
	archetype = "arquivista"
	enemy_id = ID
	super._ready()
	max_health = HEALTH
	health = max_health
	move_speed = 62.0
	sight = 460.0
	detection_radius = sight
	(get_child(0) as CollisionShape2D).shape.radius = 9.0
	_mark = Node2D.new()
	_mark.z_index = -1
	_mark.draw.connect(_draw_blank)
	add_child(_mark)
	_hide_or_show()


## Pode ser ferido agora: na luz, ou aberto pelo próprio sinal devolvido.
func revealed() -> bool:
	return in_light or state == State.STAGGER


## No escuro sai do grupo dos inimigos, para a mira não o denunciar.
func _hide_or_show() -> void:
	if revealed() and not dead:
		add_to_group("enemies")
	elif is_in_group("enemies"):
		remove_from_group("enemies")


func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		if _hero_at != Vector2.INF and delta > 0.0:
			_hero_step = _hero_step.lerp(_metric(target.global_position - _hero_at) / delta, .25)
		_hero_at = target.global_position
	in_light = not dead and is_instance_valid(encounter) and encounter.lit_at(global_position)
	super._physics_process(delta)
	if not is_inside_tree():
		return
	_hide_or_show()
	_shown = move_toward(_shown, 1.0 if revealed() or dead else 0.0, delta * 5.0)
	_mark.queue_redraw()


func _look(_delta: float, _distance: float) -> void:
	# Quem diz quando a luta começa e acaba é o encontro.
	_sees = fighting and clear_line(global_position, target.global_position)
	alert = fighting


func _rest(_delta: float) -> void:
	pass


func _woke() -> void:
	_wait = .5


func _recovered() -> void:
	_wait = .3


func _think(delta: float, offset: Vector2, distance: float) -> void:
	match state:
		State.CHASE:
			facing = offset.normalized()
			_wait -= delta
			if _wait <= 0.0 and (_sees or distance < 200.0):
				_choose(distance)
				return
			if distance > KEEP.y or not _sees:
				_walk(_route_direction(), move_speed)
			elif distance < KEEP.x:
				_walk(-facing, move_speed * .8)
			else:
				var push := facing.rotated(PI * .5 * _side)
				var step := Vector2(push.x, push.y * .70) * move_speed * .7
				if test_move(global_transform, step * .15):
					_side = -_side
				else:
					velocity = step
		State.WINDUP:
			if blow != Blow.BLANK and distance > 1.0:
				facing = offset.normalized()
				_visual_facing = facing
			if state_timer <= 0.0:
				state = State.STRIKE
				_strike_length = BLOWS[blow][2]
				state_timer = _strike_length
				_release(offset)
		State.STRIKE:
			if state_timer <= 0.0:
				state = State.RECOVER
				_recovery_length = BLOWS[blow][3]
				state_timer = _recovery_length
		State.RECOVER:
			if state_timer <= 0.0:
				state = State.CHASE
				_side = -_side
				_wait = PAUSE_LATE if _late else PAUSE


## Um espelho aceso o incomoda mais do que Senu; de perto, na segunda metade, abre a página.
func _choose(distance: float) -> void:
	var mirror: Node2D = encounter.brightest(global_position) if is_instance_valid(encounter) else null
	if _late and distance < BLANK_RADIUS + 12.0 and blow != Blow.BLANK:
		blow = Blow.BLANK
	elif mirror != null and _rains > 0:
		blow = Blow.SHUT
	else:
		blow = Blow.RAIN
	_rains = _rains + 1 if blow == Blow.RAIN else 0
	_begin_windup()
	_windup_length = BLOWS[blow][1]
	state_timer = _windup_length
	Sfx.play(self, "enemy_windup", global_position, 2.0, [.85, 1.05, .6][blow])
	if blow == Blow.RAIN:
		_rain()


## As sombras já estão no chão durante o aviso: uma onde Senu está, uma para onde ele vai, as outras em volta.
func _rain() -> void:
	var hero := target.global_position
	var ahead := hero + Vector2(_hero_step.x, _hero_step.y * .70) * .8
	var spots := [hero, ahead if ahead.distance_to(hero) > 26.0 else hero + Vector2(44, 0)]
	var turn := randf() * TAU
	for index in RAIN_NAMES - 2:
		var way := Vector2.from_angle(turn + TAU * index / (RAIN_NAMES - 2)) * randf_range(46.0, 74.0)
		spots.append(hero + Vector2(way.x, way.y * .70))
	for index in RAIN_NAMES + (2 if _late else 0):
		if index >= spots.size():
			var way := Vector2.from_angle(turn + 1.0 + PI * index) * 98.0
			spots.append(hero + Vector2(way.x, way.y * .70))
		var plate := Name.new()
		plate.writer = self
		plate.target = target
		plate.damage = RAIN_DAMAGE
		plate.warning = BLOWS[Blow.RAIN][1] + index * .07
		plate.shape = index
		get_parent().add_child(plate)
		plate.global_position = spots[index]


func _release(offset: Vector2) -> void:
	match blow:
		Blow.RAIN:
			Sfx.play(self, "hit_heavy", global_position, -4.0, .7)
		Blow.SHUT:
			var mirror: Node2D = encounter.brightest(global_position) if is_instance_valid(encounter) else null
			if mirror == null:
				return
			var ink := Shroud.new()
			ink.writer = self
			ink.target = target
			ink.mirror = mirror
			get_parent().add_child(ink)
			ink.global_position = global_position + (mirror.global_position - global_position).normalized() * 10.0
			Sfx.play(self, "swing_heavy", global_position, -4.0, 1.2)
		Blow.BLANK:
			Sfx.play(self, "power_shadow", global_position, 1.0, .8)
			if offset.length() <= BLANK_RADIUS + 4.0:
				var result: int = target.receive_attack(BLANK_DAMAGE, global_position, self, false)
				if result == SenuPlayer.AttackResult.HIT:
					# A página apaga o Q: todas as armas esperam, e o HUD mostra a contagem de sempre.
					for index in target._power_cooldowns.size():
						target._power_cooldowns[index] = maxf(target._power_cooldowns[index], SILENCE)


## No escuro o golpe passa por ele.
func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if dead or not fighting:
		return
	if not revealed():
		if is_instance_valid(encounter):
			encounter.missed()
		return
	var opened := state == State.STAGGER
	var left := state_timer
	var length := _stagger_length
	var before := health
	# Um golpe forte não o atordoa: só o sinal devolvido o abre.
	super.receive_hit(amount, from_position, false)
	_knockback *= .3
	if dead:
		state_timer = _death_length()
		_shown = 1.0
		return
	if opened:
		state_timer = left
		_stagger_length = length
	if stagger and amount >= 24:
		_hurt_visual = .17
	wounded.emit()
	if before > HALF and health <= HALF:
		_late = true
		halved.emit()


## Aparado, o sinal o acha no escuro: fica aberto, à vista, por 2 s.
func sign_returned(amount: int, from_position: Vector2) -> void:
	if dead:
		return
	state = State.STAGGER
	_stagger_length = REVEALED
	state_timer = REVEALED
	_hide_or_show()
	receive_hit(amount, from_position, true)
	Sfx.play(self, "hit_heavy", global_position, -1.0, .9)


func reset_enemy() -> void:
	super.reset_enemy()
	fighting = false
	_late = false
	_wait = 0.0
	_rains = 0
	blow = Blow.RAIN


func go_home() -> void:
	if not dead:
		reset_enemy()


# ---------------------------------------------------------------- desenho

func _death_length() -> float:
	return 1.8 + FADE


func _animated() -> bool:
	return true


func _cel_now(sheet) -> Array:
	var clip: String = BLOWS[blow][0]
	match state:
		State.WINDUP:
			return [clip, _animation_progress() * sheet.event_time(clip, "contato")]
		State.STRIKE, State.RECOVER:
			var from: float = sheet.event_time(clip, "contato" if state == State.STRIKE else "recuperacao")
			var to: float = sheet.event_time(clip, "recuperacao") if state == State.STRIKE else sheet.duration(clip) - .001
			return [clip, lerpf(from, to, _animation_progress())]
		State.DEAD:
			return ["death", minf(_death_length() - state_timer, sheet.duration("death") - .001)]
		State.STAGGER:
			return ["stagger", _animation_progress() * (sheet.duration("stagger") - .001)]
	# Ele não tem o clipe "attack", que enemy_3d2d_view.gd consulta sempre.
	if _hurt_visual > 0.0:
		return ["hurt", (1.0 - _hurt_visual / .17) * (sheet.duration("hurt") - .001)]
	if _animation_moving:
		var stride: float = sheet.data["passada"]
		return ["walk", fposmod(_distance_walked, stride) / stride * sheet.duration("walk")]
	return ["idle", _time]


## A vida dele está na barra do HUD; em cima da cabeça, o denunciaria no escuro.
func _shows_health() -> bool:
	return false


## Mais sombra do que corpo enquanto está no escuro; os olhos não se apagam.
func _draw() -> void:
	self_modulate = Color(.42, .44, .72, .62).lerp(Color.WHITE, _shown)
	super._draw()


func _draw_warning() -> void:
	pass


func _draw_over() -> void:
	if dead and state_timer < FADE:
		# A tinta dele sobe em gotas claras.
		for drop in 12:
			var age := fposmod(_time * .5 + drop * .083, 1.0)
			draw_rect(Rect2(Vector2(sin(drop * 2.4) * 15.0, -8.0 - age * 62.0).round(), Vector2(2, 2)), Color(1.0, .93, .72, 1.0 - age))
	elif state == State.WINDUP and blow == Blow.SHUT:
		var full := _animation_progress()
		var at := Vector2(_visual_facing.x * 18.0, -52.0 + _visual_facing.y * 6.0).round()
		draw_circle(at, 3.0 + 7.0 * full, Color(Defense.PARRY, .25 * full))
		draw_circle(at, 1.0 + 3.0 * full, Color(Defense.PARRY, .9 * full))


## A página em branco: um círculo que empalidece do centro para a borda.
func _draw_blank() -> void:
	if blow != Blow.BLANK or state not in [State.WINDUP, State.STRIKE]:
		return
	var full := _animation_progress()
	var tone := Defense.DODGE
	var ring := func(size: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for step in 49:
			points.append((Vector2.from_angle(TAU * step / 48.0) * Vector2(size, size * .70)).round())
		return points
	if state == State.STRIKE:
		_mark.draw_colored_polygon(ring.call(BLANK_RADIUS), Color(1.0, .98, .94, .85 * (1.0 - full)))
		_mark.draw_polyline(ring.call(BLANK_RADIUS * (1.0 + .08 * full)), Color(tone, 1.0 - full), 2.0)
		return
	_mark.draw_colored_polygon(ring.call(BLANK_RADIUS), Color(tone, .12))
	_mark.draw_colored_polygon(ring.call(maxf(2.0, BLANK_RADIUS * full)), Color(.95, .92, 1.0, .10 + .22 * full))
	_mark.draw_polyline(ring.call(BLANK_RADIUS), Color(tone, .5 + .5 * full), 2.0)
	for line in 7:
		# As linhas escritas que a página vai perdendo.
		var y := -42.0 + line * 14.0
		var wide := sqrt(maxf(0.0, 1.0 - pow(y / 56.0, 2))) * BLANK_RADIUS * .8 * (1.0 - full)
		if wide > 4.0:
			_mark.draw_line(Vector2(-wide, y), Vector2(wide * .6, y), Color(tone, .5), 1.0)
