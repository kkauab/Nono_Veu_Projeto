extends VeilEnemy
## Base dos inimigos da Casa da Vida (docs/CASA_DA_VIDA.md, seção 4). Vida, morte, empurrão e parada
## de impacto são os de enemy.gd; muda o resto:
## - anda por uma grade própria, refeita quando uma estante sai do lugar;
## - só acorda se enxergar Senu, e a estante e a coluna tapam o olhar;
## - cada tipo decide o que faz em `_think`, com os tempos dele;
## - a folha 3D+2D é a de assets/sprites/casa_vida_personagens_v1/.

const Plan = preload("res://scripts/world/life_house_layout.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const GROUP := "life_house_enemies"
const SIGHT_GAP := .2
## Quanto tempo sem ver Senu até desistir e voltar ao posto.
const FORGET := 5.0
const OBSTACLE_REACH := 2

static var _grid: AStar2D
static var _grid_ids := {}
static var _grid_key := 0

var sight := 190.0
var alert := false
var _sight_clock := 0.0
var _sees := false
var _unseen := 0.0
var _stagger_length := .7
var _backwards := false
## Aparece do nada (o Escriba que o nome errado acorda): de 0 a 1; antes de 1 não age.
var _arrival := 1.0


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	set_meta("owns_attack_audio", true)
	detection_radius = sight
	_sight_clock = fposmod(position.x * .01, SIGHT_GAP)


func _physics_process(delta: float) -> void:
	if freeze > 0.0:
		var held := minf(freeze, delta)
		freeze -= held
		delta -= held
		if delta <= .00001:
			return
	var before := state
	_time += delta
	_hurt_visual = maxf(0.0, _hurt_visual - delta)
	state_timer = maxf(0.0, state_timer - delta)
	_path_refresh -= delta
	_arrival = minf(1.0, _arrival + delta / .7)
	velocity = Vector2.ZERO
	_animation_moving = false
	_backwards = false
	if dead:
		queue_redraw()
		if state_timer <= 0.0:
			queue_free()
		return
	if not is_instance_valid(target) or bool(target.get("dead")) or _arrival < 1.0:
		if state != State.WAIT:
			_give_up()
		queue_redraw()
		return
	var offset := _metric(target.global_position - global_position)
	_look(delta, offset.length())
	match state:
		State.WAIT:
			if alert:
				state = State.CHASE
				_woke()
			else:
				_rest(delta)
		State.STAGGER:
			if state_timer <= 0.0:
				state = State.CHASE
				_recovered()
		_:
			_think(delta, offset, offset.length())
	_knockback = _knockback.move_toward(Vector2.ZERO, 280.0 * delta)
	var walking := not velocity.is_zero_approx()
	velocity += _knockback
	if not velocity.is_zero_approx():
		var at := global_position
		move_and_slide()
		var travel := _metric(global_position - at)
		# Só o passo que andou de verdade gira o clipe: parado contra a parede, o pé não patina.
		if walking and _hurt_visual <= 0.0 and travel.length() > .05:
			_distance_walked += travel.length()
			_animation_moving = true
			_visual_facing = facing if _backwards else travel.normalized()
	if _animated() or state != State.WAIT or before != State.WAIT or _hurt_visual > 0.0:
		queue_redraw()


# ---------------------------------------------------------------- o que cada tipo muda

func _think(_delta: float, _offset: Vector2, _distance: float) -> void:
	pass


## Acabou de notar Senu.
func _woke() -> void:
	pass


## Passou o atordoamento.
func _recovered() -> void:
	pass


## Sem Senu à vista: volta ao posto, se saiu dele.
func _rest(_delta: float) -> void:
	if global_position.distance_to(_spawn_position) > 12.0:
		_walk(_route_to(_spawn_position), move_speed * .7)


## O desenho muda neste quadro mesmo em repouso? Dez vezes por segundo bastam.
func _animated() -> bool:
	return int(_time * 10.0) != int((_time - get_physics_process_delta_time()) * 10.0)


# ---------------------------------------------------------------- olhar e passo

func _look(delta: float, distance: float) -> void:
	_sight_clock -= delta
	if _sight_clock <= 0.0:
		_sight_clock = SIGHT_GAP
		_sees = distance <= (sight if state == State.WAIT else sight * 1.6) and clear_line(global_position, target.global_position)
	_unseen = 0.0 if _sees else _unseen + delta
	if _sees:
		alert = true
	elif _unseen > FORGET and state == State.CHASE:
		_give_up()


func _give_up() -> void:
	alert = false
	state = State.WAIT
	state_timer = 0.0
	queue_redraw()


## Nada sólido entre dois pontos do chão.
func clear_line(from: Vector2, to: Vector2) -> bool:
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, 1)).is_empty()


## Anda nessa direção (métrica); se há uma quina no caminho, tenta contorná-la. Diz se conseguiu.
func _walk(way: Vector2, speed: float) -> bool:
	if way.is_zero_approx():
		return false
	var step := get_physics_process_delta_time()
	for turn: float in [0.0, .9, -.9, 1.5, -1.5]:
		var trial := way.rotated(turn)
		var push := Vector2(trial.x, trial.y * .70) * speed
		if not test_move(global_transform, push * step * 4.0):
			velocity = push
			return true
	return false


func _route_direction() -> Vector2:
	return _route_to(target.global_position)


func _route_to(goal: Vector2) -> Vector2:
	_ensure_grid(self)
	if _path_refresh <= 0.0:
		_path_refresh = .35 + float(get_instance_id() % 7) * .035
		var from := _grid_point(global_position)
		var to := _grid_point(goal)
		_path = _grid.get_point_path(from, to) if from >= 0 and to >= 0 else PackedVector2Array()
		if _path.size() > 1:
			_path.remove_at(0)
	while _path.size() > 1 and global_position.distance_to(_path[0]) < 9.0:
		_path.remove_at(0)
	var next := _path[0] if not _path.is_empty() else goal
	if _path.size() <= 1 and clear_line(global_position, goal):
		next = goal
	return _metric(next - global_position).normalized()


## A grade dos tiles que se pisam. As estantes dos enigmas andam: a chave é onde cada uma está.
static func _ensure_grid(owner: Node2D) -> void:
	var solid := []
	var key := [owner.get_world_2d().get_instance_id()]
	for prop in owner.get_tree().get_nodes_in_group("world_obstacles"):
		if prop is Node2D and prop.has_method("blocks_ground_point") and Plan.has_point(PortLayout.unproject(prop.global_position)):
			solid.append(prop)
			key.append(Vector2i(PortLayout.unproject(prop.global_position).round()))
	if _grid != null and _grid_key == hash(key):
		return
	_grid = AStar2D.new()
	_grid_key = hash(key)
	_grid_ids = {}
	var near := {}
	for prop: Node2D in solid:
		var center := Vector2i(PortLayout.unproject(prop.global_position).round())
		for y in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
			for x in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
				near.get_or_add(center + Vector2i(x, y), []).append(prop)
	for tile: Vector2i in Plan.tiles():
		var point := PortLayout.iso(Vector2(tile))
		if _clear(point, near):
			_grid_ids[tile] = _grid_ids.size()
			_grid.add_point(_grid_ids[tile], point)
	for tile: Vector2i in _grid_ids:
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if _grid_ids.has(tile + side):
				var a := _grid.get_point_position(_grid_ids[tile])
				var b := _grid.get_point_position(_grid_ids[tile + side])
				if _clear(a.lerp(b, .25), near) and _clear(a.lerp(b, .5), near) and _clear(a.lerp(b, .75), near):
					_grid.connect_points(_grid_ids[tile], _grid_ids[tile + side])


static func _clear(point: Vector2, near: Dictionary) -> bool:
	return not near.get(Vector2i(PortLayout.unproject(point).round()), []).any(func(prop): return prop.blocks_ground_point(point, 8.5))


static func _grid_point(at: Vector2) -> int:
	var tile := Vector2i(PortLayout.unproject(at).round())
	var closest := -1
	var reach := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			var beside := tile + Vector2i(x, y)
			if _grid_ids.has(beside):
				var distance := at.distance_squared_to(PortLayout.iso(Vector2(beside)))
				if distance < reach:
					reach = distance
					closest = _grid_ids[beside]
	return closest


# ---------------------------------------------------------------- dano, posto

func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if dead:
		return
	super.receive_hit(amount, from_position, stagger)
	_stagger_length = Tempo.stagger()
	alert = true


func reset_enemy() -> void:
	super.reset_enemy()
	alert = false
	_sees = false
	_unseen = 0.0


## Senu saiu da Casa: volta ao posto com a vida que tinha. Curar é papel das torres.
func go_home() -> void:
	if dead:
		return
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	_path.clear()
	_sees = false
	_give_up()


# ---------------------------------------------------------------- desenho

func _animation_progress() -> float:
	if state == State.STAGGER:
		return clampf(1.0 - state_timer / _stagger_length, 0.0, 1.0)
	if state == State.DEAD:
		return clampf(1.0 - state_timer / _death_length(), 0.0, 1.0)
	return super._animation_progress()


## Quanto dura a queda. Quem muda isto põe o mesmo em `state_timer` ao morrer.
func _death_length() -> float:
	return .45


## [clipe, segundo] do quadro de agora.
func _cel_now(sheet) -> Array:
	if state == State.CHASE and _animation_moving and _backwards and sheet.has_clip("recuar"):
		var stride: float = sheet.data["passada"]
		return ["recuar", fposmod(_distance_walked, stride) / stride * sheet.duration("recuar")]
	return View3D2D.clip_for(sheet, state, _distance_walked, _animation_moving, _animation_progress(), _hurt_visual / .17, _time + _breath_phase)


func _draw() -> void:
	var sheet = View3D2D.sheet(archetype)
	if sheet == null:
		super._draw()
		return
	var shown := _arrival * (minf(1.0, state_timer / .45) if dead else 1.0)
	var shadow := PackedVector2Array()
	for step in 20:
		shadow.append(Vector2.from_angle(TAU * step / 20.0) * Vector2(11, 4))
	draw_colored_polygon(shadow, Color(.01, .015, .025, .42 * shown))
	_draw_ground()
	if state in [State.WINDUP, State.STRIKE]:
		_draw_warning()
	var pick := _cel_now(sheet)
	var cel: Array = sheet.cel(pick[0], View3D2D.direction_of(_visual_facing), sheet.frame_index(pick[0], pick[1]))
	var region: Rect2 = cel[0]
	draw_texture_rect_region(sheet.atlas, Rect2(cel[1] - Vector2(0, View3D2D.SOLE_LIFT), region.size), region, Color(Color("fff0cb") if _hurt_visual > 0.0 else Color.WHITE, shown))
	_draw_over()
	if health < max_health and not dead and _shows_health():
		draw_rect(Rect2(-11.5, -62, 23, 3), Color("302b36"))
		draw_rect(Rect2(-11.5, -62, 23.0 * health / max_health, 3), Color("d39e82"))
	if state == State.STAGGER:
		for star in 3:
			var angle := _time * 4.0 + star * TAU / 3.0
			draw_rect(Rect2(Vector2(cos(angle) * 10.0, -58.0 + sin(angle) * 3.0).round(), Vector2(2, 2)), Color("ffe3a1"))


func _shows_health() -> bool:
	return true


## Por baixo e por cima da figura.
func _draw_ground() -> void:
	pass


func _draw_over() -> void:
	pass
