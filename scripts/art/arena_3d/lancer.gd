extends "res://scripts/actors/enemy.gd"
## Local sparring profile. The campaign guard states and Senu's damage contract are reused.
signal exchange(message: String, tint: Color)
const Rig = preload("res://scripts/art/arena_3d/rig.gd")
const Outfit = preload("res://scripts/art/arena_3d/lancer_outfit.gd")
const Moves = preload("res://scripts/actors/key_spear_moves.gd")
const THRUST := 0
const SWEEP := 1
const REACH := [59.0, 53.0]
const HALF_ARC := [PI * .16, PI * .37]
const DAMAGE := [17, 22]
const AMBER := Color("e9bc76")
var stage: Node3D
var view: Node2D
var fall_elapsed := 0.0

func _ready() -> void:
	archetype = "lancer"
	detection_radius = 220.0
	super._ready()
	view = Rig.new()
	view.stage = stage
	add_child(view)
	view.set_weapon(2)
	Outfit.new().build(view.model, view.skeleton)
	view.pose_at("spear_idle", 0, 3)

func _physics_process(delta: float) -> void:
	if dead:
		fall_elapsed = minf(1.2, fall_elapsed + delta)
	else:
		super._physics_process(delta)
		if state == State.STRIKE and not _strike_applied:
			_strike_applied = true
			_apply_strike()
	_sample_pose()
	if not dead and (state == State.WINDUP or state == State.STRIKE):
		var progress := _animation_progress() if state == State.WINDUP else 1.0
		stage.show_warning(global_position, _attack_direction.angle(), REACH[attack_pattern],
			HALF_ARC[attack_pattern], progress, state == State.STRIKE, attack_pattern == SWEEP)
	else:
		stage.warning.hide()

func _begin_windup() -> void:
	if not _obstacle_to_target().is_empty():
		var aim := _route_direction()
		velocity = Vector2(aim.x, aim.y * SenuPlayer.ISO_Y) * move_speed
		return
	super._begin_windup()
	attack_pattern = THRUST if _attack_count % 2 == 1 else SWEEP
	_windup_length = .86 if attack_pattern == THRUST else 1.13
	state_timer = _windup_length

func _obstacle_to_target() -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray)

func _route_direction() -> Vector2:
	var toward := _metric(target.global_position - global_position).normalized()
	var obstacle := _obstacle_to_target()
	if obstacle.is_empty():
		return toward
	var normal := _metric(obstacle.normal).normalized()
	var tangent := normal.orthogonal()
	if tangent.dot(toward) < 0:
		tangent = -tangent
	return (tangent + normal * .22).normalized()

func _apply_strike() -> void:
	var offset := _metric(target.global_position - global_position)
	var in_range: bool = offset.length() <= REACH[attack_pattern]
	var in_arc: bool = offset.length() < 7.0 or offset.normalized().dot(_attack_direction) >= cos(HALF_ARC[attack_pattern])
	if not in_range or not in_arc:
		exchange.emit("Senu saiu do alcance.", Color("9dc8ae"))
		return
	if not _obstacle_to_target().is_empty():
		exchange.emit("O cenário bloqueou a lança.", Color("b3baa0"))
		return
	var result: int = target.receive_attack(DAMAGE[attack_pattern], global_position, self)
	if result == SenuPlayer.AttackResult.HIT and not target.dead:
		exchange.emit("A lança acertou Senu · %d PV" % DAMAGE[attack_pattern], Color("ef9b79"))
	elif result == SenuPlayer.AttackResult.EVADED:
		exchange.emit("Esquiva no tempo certo.", Color("9dc8ae"))

func on_parried(precise: bool) -> void:
	receive_hit(0, target.global_position, true)
	exchange.emit("Aparo perfeito · contra-ataque agora" if precise else "Aparo · contra-ataque agora", AMBER)

func receive_hit(amount: int, origin: Vector2, stagger := false) -> void:
	if dead:
		return
	super.receive_hit(amount, origin, stagger)
	if amount > 0:
		exchange.emit("Lanceiro vencido · R para repetir" if dead else "Lanceiro sofreu %d de dano." % amount, AMBER)

func reset_enemy() -> void:
	super.reset_enemy()
	fall_elapsed = 0.0
	facing = Vector2(-1, 1).normalized()
	_visual_facing = facing

func phase_text() -> String:
	match state:
		State.WINDUP: return "PREPARA ESTOCADA" if attack_pattern == THRUST else "PREPARA VARRIDA"
		State.STRIKE: return "ESTOCADA" if attack_pattern == THRUST else "VARRIDA"
		State.RECOVER: return "RECUPERAÇÃO"
		State.STAGGER: return "DESEQUILIBRADO"
		State.DEAD: return "VENCIDO"
		State.CHASE: return "APROXIMANDO"
	return "DE GUARDA"

func _sample_pose() -> void:
	var action := "spear_idle"
	var time := fposmod(_time, 1.0)
	var aim := _visual_facing
	view.sweep_turn = 0.0
	if state in [State.WINDUP, State.STRIKE] or (state == State.RECOVER and _recovery_length > .40):
		action = "spear_light"
		var contact := Moves.contact_time("light")
		var duration := Moves.duration("light")
		var strike_end := lerpf(contact, duration, .42)
		var progress := _animation_progress()
		match state:
			State.WINDUP:
				time = lerpf(0, contact, progress)
				if attack_pattern == SWEEP:
					# Turn away to load the hips, then accelerate through centre at contact.
					view.sweep_turn = -1.27 * smoothstep(0.0, .67, progress) * (1.0 - smoothstep(.77, 1.0, progress))
					time = lerpf(0, contact * .50, smoothstep(0.0, .77, progress))
					time = lerpf(time, contact, smoothstep(.77, 1.0, progress))
			State.STRIKE:
				time = lerpf(contact, strike_end, progress)
				if attack_pattern == SWEEP:
					view.sweep_turn = 1.15 * smoothstep(0.0, .56, progress)
			State.RECOVER:
				time = lerpf(strike_end, duration, progress)
				if attack_pattern == SWEEP:
					view.sweep_turn = 1.15 * (1.0 - smoothstep(0.0, .79, progress))
		aim = _attack_direction
	elif _animation_moving:
		action = "spear_walk"
		time = fposmod(_distance_walked / float(view.specification.stride_px.walk), 1.0)
	if _hurt_visual > 0 and state not in [State.WINDUP, State.STRIKE]:
		action = "hurt"
		time = .30 * (1.0 - _hurt_visual / .17)
	if state == State.STAGGER:
		action = "hurt"
		time = minf(.3, .92 - state_timer)
	if dead:
		action = "death"
		time = fall_elapsed
	var heading := aim.angle()
	var direction := roundi(heading / (PI / 4.0))
	view.heading_offset = direction * PI / 4.0 - heading
	view.pose_at(action, time, direction)

func _draw() -> void:
	pass
