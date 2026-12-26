extends VeilEnemy
## Inimigo das Catacumbas do Eco (docs/CATACUMBAS.md): os tipos de sempre, num chão que não está
## na navegação dos tiles do Porto. Duas diferenças:
## - anda por uma grade própria, montada uma vez com as peças sólidas daqui;
## - só acorda se enxergar Senu: numa cripta, parede é parede.

const Plan = preload("res://scripts/world/catacombs_layout.gd")
const SIGHT := 155.0
const SIGHT_GAP := .2
## Até quantos tiles do centro uma peça sólida ainda pode barrar um passo.
const OBSTACLE_REACH := 2
## Os mortos daqui são um pouco mais duros que os do Porto.
const HEALTH_SCALE := 1.2
const WATER := Color(.13, .29, .33, .82)
const FOAM := Color(.66, .86, .86, .42)

static var _grid: AStar2D
static var _grid_ids := {}
static var _grid_world := 0

var _sight_clock := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("crypt_enemies")
	max_health = roundi(max_health * HEALTH_SCALE)
	health = max_health
	detection_radius = 0.0
	_sight_clock = fposmod(position.x * .01, SIGHT_GAP)
	# Pó de cripta: a mesma figura, um tom mais fria.
	modulate = Color(.86, .90, 1.0)


func _physics_process(delta: float) -> void:
	_sight_clock -= delta
	if state != State.WAIT:
		detection_radius = SIGHT
	elif _sight_clock <= 0.0:
		_sight_clock = SIGHT_GAP
		detection_radius = SIGHT if _sees_target() else 0.0
	super._physics_process(delta)


func _draw() -> void:
	super._draw()
	if not dead and Plan.is_shallow(PortLayout.unproject(global_position)):
		wade(self)


## Os pés dentro da água rasa: a lâmina cobre a sola e a sombra e deixa uma linha de espuma.
static func wade(canvas: CanvasItem) -> void:
	var pool := PackedVector2Array()
	for step in range(16):
		pool.append(Vector2(0, 3) + Vector2.from_angle(step * TAU / 16.0) * Vector2(12, 4.5))
	# O tom frio da figura não vale para a água em volta dela.
	var own := canvas.modulate
	canvas.draw_colored_polygon(pool, Color(WATER.r / own.r, WATER.g / own.g, WATER.b / own.b, WATER.a))
	for side in [-1, 1]:
		canvas.draw_line(Vector2(side * 9, 0), Vector2(side * 4, -1), FOAM, 1)
		canvas.draw_line(Vector2(side * 14, 4), Vector2(side * 11, 6), Color(FOAM, .25), 1)


func reset_enemy() -> void:
	super.reset_enemy()
	detection_radius = 0.0


## Senu saiu das Catacumbas: volta ao posto, com a vida que tinha. Curar é papel das torres.
func go_home() -> void:
	if dead:
		return
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	state = State.WAIT
	state_timer = 0.0
	_combo_left = 0
	detection_radius = 0.0
	_path.clear()
	queue_redraw()


## O olhar passa por cima da água funda e do poço; o caminho reto (`walking`), não.
func _sees_target(walking := false) -> bool:
	if not is_instance_valid(target) or _metric(target.global_position - global_position).length() > SIGHT:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	if not walking:
		var over: Array[RID] = []
		for brink: StaticBody2D in get_tree().get_nodes_in_group("crypt_brinks"):
			over.append(brink.get_rid())
		query.exclude = over
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _route_direction() -> Vector2:
	_ensure_grid(self)
	if _path_refresh <= 0:
		_path_refresh = .35 + float(get_instance_id() % 7) * .035
		var from := _grid_point(global_position)
		var to := _grid_point(target.global_position)
		_path = _grid.get_point_path(from, to) if from >= 0 and to >= 0 else PackedVector2Array()
		# O primeiro ponto é o tile onde ele já está.
		if _path.size() > 1:
			_path.remove_at(0)
	while _path.size() > 1 and global_position.distance_to(_path[0]) < 9:
		_path.remove_at(0)
	var goal := _path[0] if not _path.is_empty() else target.global_position
	if _metric(target.global_position - global_position).length() < 65 and _sees_target(true):
		goal = target.global_position
	return _metric(goal - global_position).normalized()


static func _ensure_grid(owner: Node2D) -> void:
	var world := owner.get_world_2d().get_instance_id()
	if _grid != null and _grid_world == world:
		return
	_grid = AStar2D.new()
	_grid_world = world
	_grid_ids = {}
	# Cada peça sólida entra na lista dos tiles à volta dela: ninguém compara com o mapa todo.
	var obstacles := {}
	for prop in owner.get_tree().get_nodes_in_group("world_obstacles"):
		if not prop is Node2D or not prop.has_method("blocks_ground_point"):
			continue
		var at := PortLayout.unproject(prop.global_position)
		if not Plan.has_point(at):
			continue
		var center := Vector2i(at.round())
		for y in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
			for x in range(-OBSTACLE_REACH, OBSTACLE_REACH + 1):
				var near := center + Vector2i(x, y)
				if not obstacles.has(near):
					obstacles[near] = []
				obstacles[near].append(prop)
	var ground := Plan.tiles()
	for tile: Vector2i in ground:
		if not Plan.walkable(ground[tile]):
			continue
		var point := PortLayout.iso(Vector2(tile))
		if not _clear(point, obstacles):
			continue
		_grid_ids[tile] = _grid_ids.size()
		_grid.add_point(_grid_ids[tile], point)
	for tile: Vector2i in _grid_ids:
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not _grid_ids.has(tile + direction):
				continue
			var a := _grid.get_point_position(_grid_ids[tile])
			var b := _grid.get_point_position(_grid_ids[tile + direction])
			if _clear(a.lerp(b, .25), obstacles) and _clear(a.lerp(b, .5), obstacles) and _clear(a.lerp(b, .75), obstacles):
				_grid.connect_points(_grid_ids[tile], _grid_ids[tile + direction])


static func _clear(point: Vector2, obstacles: Dictionary) -> bool:
	for prop: Node2D in obstacles.get(Vector2i(PortLayout.unproject(point).round()), []):
		if prop.blocks_ground_point(point, 8.5):
			return false
	return true


## O nó mais perto do pé; -1 fora do chão.
static func _grid_point(at: Vector2) -> int:
	var tile := Vector2i(PortLayout.unproject(at).round())
	var closest := -1
	var reach := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near := tile + Vector2i(x, y)
			if _grid_ids.has(near):
				var distance := at.distance_squared_to(PortLayout.iso(Vector2(near)))
				if distance < reach:
					reach = distance
					closest = _grid_ids[near]
	return closest
