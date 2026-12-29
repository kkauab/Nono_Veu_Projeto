extends VeilEnemy
## Criaturas da noite do Porto (docs/DIA_E_NOITE.md): o Vulto Sem Rosto e o Chacal de Cinza.
## Mesmos estados, golpes e combate de enemy.gd; aqui ficam o surgir da fumaça, o desfazer de
## manhã, o passeio de quem ainda não viu Senu e o jeito de lutar de cada um. Quem cria e apaga é
## night_creatures.gd. A arte vem de tools/noite/criaturas; os olhos e as brasas são desenhados por
## cima da noite, em night_light.gd (grupo "night_glow").

const HEALTH := {"vulto": 95, "chacal": 45}
const DAMAGE := {"vulto": 8, "chacal": 7}
const SIGHT := {"vulto": 190.0, "chacal": 205.0}
const RISE := .8
const LEAVE := .9
## Vulto perto de uma luminária acesa: mais lento e mais frágil.
const LIT_SPEED := .58
const LIT_DAMAGE := 1.5
## Chacal: de onde salta, até onde a mordida pega e a que distância os outros rodeiam.
const LEAP_FROM := 60.0
const BITE_REACH := 30.0
const CIRCLE := 86.0
## Segundos que um chacal segura a vez sem conseguir morder.
const TURN_TIME := 2.6
const ROAM := 2.6
## Quanto da cor de dia o manto do Vulto recupera à noite.
const MOONLIGHT := .20

## Diz se um ponto do chão está sob uma luminária acesa.
var lit_at := Callable()
## A cor que multiplica o mundo agora (day_night.gd tint).
var sky := Callable()
## Dividida pelos três: {"members": [], "turn": quem morde agora, "since": segundos com a vez, "bit": já deu o bote}.
var pack := {}
var lit := false
var _base_speed := 80.0
var _rising := RISE
var _leaving := 0.0
var _look := 0.0
var _side := 1.0
var _roam_to := Vector2.INF
var _roam_wait := 0.0
var _covered := false


func _ready() -> void:
	super._ready()
	max_health = HEALTH[archetype]
	health = max_health
	_normal_damage = DAMAGE[archetype]
	_normal_reach = 44.0 if archetype == "vulto" else LEAP_FROM + 10.0
	detection_radius = SIGHT[archetype]
	_base_speed = move_speed
	_side = 1.0 if hash(enemy_id) % 2 == 0 else -1.0
	_roam_wait = 1.0 + float(hash(enemy_id) % 30) * .1
	add_to_group("night_glow")
	# Ninguém acerta fumaça: entra na luta quando termina de surgir.
	remove_from_group("enemies")
	collision_layer = 0


func settled() -> bool:
	return _rising <= 0.0 and _leaving <= 0.0 and not dead


## Amanheceu, ou Senu caiu: desfaz-se sem deixar nada.
func leave() -> void:
	if dead or _leaving > 0.0:
		return
	_leaving = LEAVE
	velocity = Vector2.ZERO
	collision_layer = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")


func _physics_process(delta: float) -> void:
	if _leaving > 0.0:
		_leaving -= delta
		queue_redraw()
		if _leaving <= 0.0:
			queue_free()
		return
	if _rising > 0.0:
		_rising -= delta
		queue_redraw()
		if _rising <= 0.0:
			add_to_group("enemies")
			collision_layer = 4
		return
	_look -= delta
	if _look <= 0.0:
		_look = .2
		lit = archetype == "vulto" and lit_at.is_valid() and lit_at.call(global_position)
		_covered = _behind_something()
	move_speed = _base_speed * (LIT_SPEED if lit else 1.0)
	if archetype == "chacal":
		_share_turn(delta)
	super._physics_process(delta)
	if state == State.WAIT and not dead:
		_roam(delta)


func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if _rising > 0.0 or _leaving > 0.0:
		return
	super.receive_hit(roundi(amount * LIT_DAMAGE) if lit else amount, from_position, stagger)


# ---------------------------------------------------------------- matilha

## Um morde por vez. A vez passa depois do bote, quando o dono dela não pode atacar ou demora.
func _share_turn(delta: float) -> void:
	if pack.is_empty():
		return
	if pack["turn"] == null or not is_instance_valid(pack["turn"]) or not pack["turn"].can_bite():
		_pass_turn()
	if pack["turn"] != self:
		# O uivo de um acorda os outros.
		if state == State.WAIT and is_instance_valid(pack["turn"]) and pack["turn"].state != State.WAIT and is_instance_valid(target) and _metric(target.global_position - global_position).length() < detection_radius * 1.6:
			state = State.CHASE
		return
	pack["since"] += delta
	# O próximo só parte quando este termina de recuar: sobra um respiro entre as mordidas.
	if state == State.CHASE and (pack["bit"] or pack["since"] > TURN_TIME):
		_pass_turn()


func can_bite() -> bool:
	return settled() and state != State.WAIT and state != State.STAGGER


func _pass_turn() -> void:
	var members: Array = pack["members"].filter(func(one): return is_instance_valid(one) and one.can_bite())
	pack["since"] = 0.0
	pack["bit"] = false
	if members.is_empty():
		pack["turn"] = null
		return
	var at := members.find(pack["turn"] if is_instance_valid(pack["turn"]) else null)
	pack["turn"] = members[(at + 1) % members.size()]


func my_turn() -> bool:
	return pack.is_empty() or pack["turn"] == self


func _begin_windup() -> void:
	if archetype == "chacal" and not my_turn():
		# Senu avançou em quem esperava: recua mostrando os dentes.
		var away := -facing
		velocity = Vector2(away.x, away.y * .70) * move_speed * .8
		return
	if not _clear_shot():
		# Mureta no meio: dá a volta em vez de golpear a pedra.
		var way := super._route_direction()
		velocity = Vector2(way.x, way.y * .70) * move_speed
		return
	super._begin_windup()


func _clear_shot() -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _apply_strike() -> void:
	if archetype != "chacal":
		super._apply_strike()
		return
	var leap := _normal_reach
	_normal_reach = BITE_REACH
	super._apply_strike()
	_normal_reach = leap
	pack["bit"] = true


func _route_direction() -> Vector2:
	if archetype != "chacal" or my_turn():
		return super._route_direction()
	var from: Vector2 = _metric(global_position - target.global_position)
	var distance := from.length()
	if distance > CIRCLE * 1.7 or distance < 1.0:
		return super._route_direction()
	var out := from / distance
	var around := out.orthogonal() * _side
	if test_move(global_transform, Vector2(around.x, around.y * .70) * 10.0):
		_side = -_side
	return (around + out * clampf((CIRCLE - distance) / 26.0, -1.0, 1.0)).normalized()


# ---------------------------------------------------------------- passeio

## Sem Senu por perto, ronda devagar em volta de onde surgiu.
func _roam(delta: float) -> void:
	_roam_wait -= delta
	if _roam_to == Vector2.INF:
		if _roam_wait > 0.0:
			return
		_roam_wait = randf_range(1.6, 4.2)
		_roam_to = _pick_step()
		return
	var way := _metric(_roam_to - global_position)
	if way.length() < 5.0 or _roam_wait < -6.0:
		_roam_to = Vector2.INF
		_roam_wait = randf_range(1.6, 4.2)
		return
	facing = way.normalized()
	velocity = Vector2(facing.x, facing.y * .70) * _base_speed * .34
	var before := global_position
	move_and_slide()
	var travel := _metric(global_position - before)
	if travel.length() < .05:
		_roam_to = Vector2.INF
		return
	_distance_walked += travel.length()
	_animation_moving = true
	_visual_facing = facing
	queue_redraw()


func _pick_step() -> Vector2:
	_ensure_navigation(self)
	var here := PortLayout.unproject(_spawn_position)
	for attempt in range(6):
		var tile := Vector2i((here + Vector2(randf_range(-ROAM, ROAM), randf_range(-ROAM, ROAM))).round())
		if not _tile_ids.has(tile):
			continue
		var goal := PortLayout.iso(Vector2(tile))
		var free := true
		for step in range(1, 9):
			var point := global_position.lerp(goal, step / 8.0)
			if not _tile_ids.has(Vector2i(PortLayout.unproject(point).round())) or not _navigation_ground_clear(point):
				free = false
				break
		if free:
			return goal
	return Vector2.INF


# ---------------------------------------------------------------- desenho

## [estado, progresso] para a vista: surgir é a morte de trás para a frente.
func _pose() -> Array:
	if _rising > 0.0:
		return [State.DEAD, clampf(_rising / RISE, 0.0, 1.0)]
	if _leaving > 0.0:
		return [State.DEAD, 1.0 - clampf(_leaving / LEAVE, 0.0, 1.0)]
	return [state, _animation_progress()]


func _draw() -> void:
	var pose := _pose()
	var here: float = 1.0 - pose[1] if pose[0] == State.DEAD else 1.0
	var long := archetype == "chacal"
	var shadow := PackedVector2Array()
	var along := Vector2(_visual_facing.x, _visual_facing.y * .70).normalized() if long else Vector2.ZERO
	for i in range(20):
		var round := Vector2.from_angle(TAU * i / 20.0)
		shadow.append(Vector2(round.x * 11.0, round.y * 4.6) + along * signf(round.dot(along)) * (10.0 if long else 0.0))
	draw_colored_polygon(Geometry2D.convex_hull(shadow), Color(.01, .015, .025, .42 * here))
	if state == State.WINDUP or state == State.STRIKE:
		_draw_warning()
	var tint := Color("fff0cb") if _hurt_visual > 0.0 else _moonlit()
	View3D2D.draw_actor(self, archetype, pose[0], _distance_walked, _animation_moving, _visual_facing, tint, 1.0, pose[1], _time + _breath_phase, _hurt_visual / .17, _art_variant())
	if health < max_health and settled():
		var top := -48.0 if long else -68.0
		draw_rect(Rect2(-11.5, top, 23, 3), Color("302b36"))
		draw_rect(Rect2(-11.5, top, 23.0 * health / max_health, 3), Color("d39e82"))
	if state == State.STAGGER:
		for i in range(3):
			var angle := _time * 4.0 + i * TAU / 3.0
			draw_rect(Rect2(cos(angle) * 10.0, (-44.0 if long else -64.0) + sin(angle) * 3.0, 2, 2), Color("ffe3a1"))


## O manto do Vulto é escuro: sem este reforço, as pregas somem quando a noite multiplica tudo.
func _moonlit() -> Color:
	if archetype != "vulto" or not sky.is_valid():
		return Color.WHITE
	var night: Color = sky.call()
	return Color(1.0 + MOONLIGHT * (1.0 / night.r - 1.0), 1.0 + MOONLIGHT * (1.0 / night.g - 1.0), 1.0 + MOONLIGHT * (1.0 / night.b - 1.0))


## O Vulto avisa com o arco da foice; o Chacal, com a faixa por onde vai saltar.
func _warning_shape() -> PackedVector2Array:
	var shape := PackedVector2Array()
	if archetype == "chacal":
		var side := _attack_direction.orthogonal() * 11.0
		for corner: Vector2 in [side * .6, _attack_direction * 70.0 + side, _attack_direction * 78.0, _attack_direction * 70.0 - side, -side * .6]:
			shape.append(Vector2(corner.x, corner.y * .70))
		return shape
	for step in range(21):
		var corner := Vector2.from_angle(_attack_direction.angle() - 1.2 + step * .12) * _normal_reach
		shape.append(Vector2(corner.x, corner.y * .70))
	return shape


func _warning_tint() -> Color:
	var progress: float = 1.0 if state == State.STRIKE else 1.0 - state_timer / _windup_length
	return Color(.92, .38, .25, .2 + progress * .45)


func _draw_warning() -> void:
	var tint := _warning_tint()
	var area := _warning_shape()
	area.append(Vector2.ZERO)
	draw_colored_polygon(area, Color(tint, tint.a * .2))


## Olhos, brasas e o fio de luar, por cima da noite. `canvas` está na origem do mundo.
func draw_glow(canvas: CanvasItem, dark: float) -> void:
	var pose := _pose()
	var power: float = dark * (.22 if _covered else 1.0) * (1.0 - pose[1] * .7 if pose[0] == State.DEAD else 1.0)
	# Senu na frente tapa quase todo o brilho.
	if is_instance_valid(target):
		var ahead: Vector2 = target.global_position - global_position
		if ahead.y > 0.0 and ahead.y < 44.0 and absf(ahead.x) < 16.0:
			power *= .4
	var args := [archetype, pose[0], _distance_walked, _animation_moving, _visual_facing, pose[1], _time + _breath_phase, _hurt_visual / .17, _art_variant()]
	View3D2D.draw_glow(canvas, global_position, power, args)
	if _covered or not settled():
		return
	if health < max_health:
		canvas.draw_rect(Rect2(global_position.x - 11.5, global_position.y + (-48.0 if archetype == "chacal" else -68.0), 23.0 * health / max_health, 3), Color(.6, .36, .26, dark))
	# O aviso do golpe não pode sumir no escuro; e antes dele os olhos acendem.
	if state == State.WINDUP or state == State.STRIKE:
		var outline := _warning_shape()
		for index in range(outline.size()):
			outline[index] += global_position
		canvas.draw_polyline(outline, Color(_warning_tint(), _warning_tint().a * .9), 1.0)
	if state == State.WINDUP:
		View3D2D.draw_glow(canvas, global_position, power * _animation_progress(), args)


## Atrás de uma casa ou parede alta o brilho não pode atravessar. Muretas e a beira da água não contam.
func _behind_something() -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, 8), global_position + Vector2(0, 70), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var body: Node = hit["collider"]
	while body != null and body != self:
		if body.is_in_group("world_obstacles"):
			return true
		body = body.get_parent()
	return false
