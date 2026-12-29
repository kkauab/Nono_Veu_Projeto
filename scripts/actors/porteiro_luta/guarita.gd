extends Node2D
## Fechar a Guarita: até três correntes em diagonais diferentes, uma por vez, vão encolhendo a arena.
## Cada corrente corta o campo que sobrou e nunca separa o Senu do Porteiro. Depois da última, todas se abrem juntas.
## As diagonais são sorteadas: mudam a cada luta e não repetem as do fechamento anterior.
## A conta é toda na métrica do chão (gatekeeper_attack_data.gd). Os pilares não mudam.
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const ARENA := Rect2(-12, 16, 13, 15)
const APART := 38.0  # diferença mínima, em graus, entre as correntes do mesmo fechamento
const FRESH := 28.0  # e em relação à mesma corrente do fechamento anterior
static var previous: Array = []  # ângulos das últimas correntes; vale entre uma luta e outra
const MEMORY := "user://correntes_do_porteiro.cfg"  # guarda também ao fechar o jogo; não é o save
var boss: Node2D
var rules: Dictionary = {}
var field := PackedVector2Array()  # campo que sobrou dentro das correntes fechadas
var chains: Array[Dictionary] = []  # a, b, angle, clock, late, solid, root
var left := 0.0
var _apart := 0.0


static func arena() -> PackedVector2Array:
	var out := PackedVector2Array()
	for tile: Vector2 in [ARENA.position, Vector2(ARENA.end.x, ARENA.position.y), ARENA.end, Vector2(ARENA.position.x, ARENA.end.y)]:
		out.append(Data.metric(PortLayout.iso(tile)))
	return out


## Sorteia um corte entre os que cabem agora, ou {} se não houver nenhum.
static func pick(boss_node: Node2D) -> Dictionary:
	if not is_instance_valid(boss_node.target):
		return {}
	var tuning: Dictionary = boss_node.cfg["guarita"]
	var one: Vector2 = Data.metric(boss_node.global_position)
	var two: Vector2 = Data.metric(boss_node.target.global_position)
	var now := arena()
	var angles: Array = []
	if is_instance_valid(boss_node.fence):
		if not boss_node.fence.wants_more():
			return {}
		now = boss_node.fence.field
		angles = boss_node.fence.chains.map(func(chain: Dictionary) -> float: return chain["angle"])
	var turn := angles.size()
	if previous.is_empty():
		_recall()
	var goal := _area(arena()) * float(tuning["campo"][turn])
	var middle := _middle(now)
	# Um corte por ângulo, o mais perto do tamanho pedido; depois sorteia o ângulo.
	var fresh: Array = []
	var others: Array = []
	for step in 24:
		var angle := PI * step / 24.0
		if angles.any(func(other: float) -> bool: return _between(other, angle) < APART):
			continue
		var way := Vector2.from_angle(angle)
		var best := {}
		var best_score := goal * .25
		for offset in range(-300, 301, 30):
			var at := middle + way.orthogonal() * offset
			var first := way.cross(one - at)
			var second := way.cross(two - at)
			if signf(first) != signf(second) or minf(absf(first), absf(second)) < float(tuning["folga"]):
				continue
			var cut := _cut(now, at, way, signf(first))
			var score := absf(_area(cut["field"]) - goal)
			if score >= best_score or cut["ends"].size() != 2 or _narrowest(cut["field"]) < float(tuning["largura"]):
				continue
			best_score = score
			best = {"a": cut["ends"][0], "b": cut["ends"][1], "angle": angle, "field": cut["field"]}
		if best.is_empty():
			continue
		# De preferência inclinada na tela e diferente da mesma corrente da vez anterior.
		var level := Data.ground(way).angle()
		var slanted := minf(_between(level, 0), _between(level, PI / 2)) >= 12.0
		var repeated := turn < previous.size() and _between(previous[turn], angle) < FRESH
		(fresh if slanted and not repeated else others).append(best)
	var pool := fresh if not fresh.is_empty() else others
	return {} if pool.is_empty() else pool[boss_node.rng.randi() % pool.size()]


static func _recall() -> void:
	var file := ConfigFile.new()
	if file.load(MEMORY) != OK:
		return
	var kept: Variant = file.get_value("correntes", "angulos", [])
	if kept is Array:
		previous = kept.filter(func(angle: Variant) -> bool: return angle is float).slice(0, 3)


## Ângulo entre duas retas, em graus (0 a 90).
static func _between(a: float, b: float) -> float:
	return rad_to_deg(absf(angle_difference(a * 2.0, b * 2.0))) * .5


static func _cut(shape: PackedVector2Array, at: Vector2, way: Vector2, side: float) -> Dictionary:
	var kept := PackedVector2Array()
	var ends: Array[Vector2] = []
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var da := way.cross(a - at) * side
		var db := way.cross(b - at) * side
		if da >= 0:
			kept.append(a)
		if (da >= 0) != (db >= 0):
			var cross := a.lerp(b, da / (da - db))
			kept.append(cross)
			ends.append(cross)
	return {"field": kept, "ends": ends}


static func _area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return absf(sum) * .5


static func _middle(shape: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in shape:
		sum += point
	return sum / maxf(1, shape.size())


## Menor largura do campo: evita sobrar um corredor sem espaço para lutar.
static func _narrowest(shape: PackedVector2Array) -> float:
	var out := INF
	for i in shape.size():
		var way := (shape[(i + 1) % shape.size()] - shape[i])
		if way.length() < 2:
			continue
		var far := 0.0
		for point in shape:
			far = maxf(far, absf(way.normalized().cross(point - shape[i])))
		out = minf(out, far)
	return out


func setup(owner_boss: Node2D, tuning: Dictionary) -> void:
	boss = owner_boss
	rules = tuning
	field = arena()
	name = "CorrenteDaGuarita"
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func closed() -> bool:
	return chains.any(func(chain: Dictionary) -> bool: return chain["solid"] != null)


func closing() -> bool:
	return chains.any(func(chain: Dictionary) -> bool: return chain["solid"] == null)


func wants_more() -> bool:
	return chains.size() < int(rules["correntes"]) and closed() and not closing() and left > 1.0


## Um ponto do chão está dentro do campo que sobrou?
func holds(at: Vector2) -> bool:
	return not closed() or Geometry2D.is_point_in_polygon(Data.metric(at), field)


func middle() -> Vector2:
	return Data.ground(_middle(field))


func add_chain(cut: Dictionary) -> void:
	if cut.is_empty():
		return
	var chain := {"a": Data.ground(cut["a"]), "b": Data.ground(cut["b"]), "angle": cut["angle"], "field": cut["field"], "clock": 0.0, "late": 0.0, "solid": null}
	var root := Node2D.new()
	root.y_sort_enabled = true
	add_child(root)
	chain["root"] = root
	chains.append(chain)
	var pieces := maxi(4, roundi(chain["a"].distance_to(chain["b"]) / 34.0))
	for i in pieces:
		var piece := Node2D.new()
		piece.position = chain["a"].lerp(chain["b"], (i + .5) / pieces)
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.draw.connect(_draw_piece.bind(piece, chain, float(i) / pieces, float(i + 1) / pieces))
		root.add_child(piece)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.encounter_active or not is_instance_valid(boss.target):
		queue_free()
		return
	if not bool(boss.target.controls_enabled):
		return
	for chain: Dictionary in chains.duplicate():
		if chain["solid"] == null:
			_rise(chain, delta)
	if closed():
		_touch()
		left -= delta
		# Se alguém escapar por fora, abre tudo: a luta nunca trava.
		_apart = 0.0 if holds(boss.global_position) and holds(boss.target.global_position) else _apart + delta
		if _apart > 1.0:
			left = minf(left, .4)
		if left <= .4:
			_redraw()
		if left <= 0:
			queue_free()
	elif chains.is_empty():
		queue_free()


func _rise(chain: Dictionary, delta: float) -> void:
	chain["clock"] = float(chain["clock"]) + delta
	for piece: Node2D in chain["root"].get_children():
		piece.queue_redraw()
	if float(chain["clock"]) < float(rules["aviso"]):
		return
	if _same_side(chain):
		_close(chain)
		return
	chain["late"] = float(chain["late"]) + delta
	if float(chain["late"]) > 1.5:
		chain["root"].queue_free()
		chains.erase(chain)


func _same_side(chain: Dictionary) -> bool:
	var a: Vector2 = Data.metric(chain["a"])
	var way: Vector2 = (Data.metric(chain["b"]) - a).normalized()
	for who: Vector2 in [Data.metric(boss.global_position), Data.metric(boss.target.global_position)]:
		if absf(way.cross(who - a)) < 16 or not Geometry2D.is_point_in_polygon(who, chain["field"]):
			return false
	return true


func _touch() -> void:
	if float(boss.target.invulnerability_timer) > 0.0:
		return
	var point: Vector2 = Data.metric(boss.target.global_position)
	for chain in chains:
		if chain["solid"] == null:
			continue
		var near := Geometry2D.get_closest_point_to_segment(point, Data.metric(chain["a"]), Data.metric(chain["b"]))
		if near.distance_to(point) < 13:
			boss.target.receive_attack(int(rules["dano"]), Data.ground(near), null, false)
			return


func _close(chain: Dictionary) -> void:
	var solid := StaticBody2D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.add_to_group("cerca_do_porteiro")
	var shape := CollisionShape2D.new()
	var line := SegmentShape2D.new()
	line.a = chain["a"]
	line.b = chain["b"]
	shape.shape = line
	solid.add_child(shape)
	add_child(solid)
	chain["solid"] = solid
	field = chain["field"]
	if previous.size() < chains.size():
		previous.append(0.0)
	previous[chains.size() - 1] = chain["angle"]
	var file := ConfigFile.new()
	file.set_value("correntes", "angulos", previous)
	file.save(MEMORY)
	left = float(rules["segundos"]) if chains.size() >= int(rules["correntes"]) else float(rules["espera"])
	boss._sound(boss.AttackPlayer.CHAIN, -4)


func _redraw() -> void:
	for chain in chains:
		for piece: Node2D in chain["root"].get_children():
			piece.queue_redraw()


func _draw_piece(piece: Node2D, chain: Dictionary, from: float, to: float) -> void:
	var firm: bool = chain["solid"] != null
	var rise := clampf(float(chain["clock"]) / float(rules["aviso"]), 0, 1)
	var fade := clampf(left / .4, 0, 1) if firm else .35 + .4 * rise
	var a: Vector2 = chain["a"].lerp(chain["b"], from) - piece.position
	var b: Vector2 = chain["a"].lerp(chain["b"], to) - piece.position
	piece.draw_line(a, b, Color(0, 0, 0, .25 * fade), 2.0)
	if not firm:
		piece.draw_line(a, b, Color("c7a263", .3 + .5 * rise), 1.0)
	# Sobe do chão até a altura da cintura e pende um pouco no meio.
	for row: float in [9.0, 20.0]:
		var high := row * rise
		var up := func(k: float) -> Vector2: return Vector2(0, -high + sin(k * PI) * 5.0 * rise)
		boss.ground.links(piece, a + up.call(from), b + up.call(to), fade, 0.0)
