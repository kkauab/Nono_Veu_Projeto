extends Node2D
## Lança Lançada: voa reta, crava onde parar e volta puxada pela corrente. Fere na ida e na volta.
## A volta faz uma curva que passa por onde o Senu estava. Antes de soltar, a lança treme, brilha e range no chão;
## a curva trava `trava_volta` antes do puxão e não corrige mais. Pilar ou muro no caminho encolhe a curva.
const Vista := preload("res://scripts/actors/porteiro_luta/vista.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const HIGH := 7.0
var boss: Node2D
var rules: Dictionary = {}
var aim := Vector2.RIGHT
var stage := "ida"
var travelled := 0.0
var wait := 0.0
var hurt := {}
var warned := false
var locked := false
var bend := Vector2.ZERO  # desvio da curva, na métrica do chão
var origin := Vector2.ZERO
var along := 0.0


func setup(owner_boss: Node2D, golpe: Dictionary, direction: Vector2) -> void:
	boss = owner_boss
	rules = golpe
	aim = direction
	name = "LancaDoPorteiro"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	global_position = boss.global_position + Data.ground(aim * 26)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not is_instance_valid(boss.target):
		queue_free()
		return
	if not bool(boss.target.controls_enabled):
		return
	var before := global_position
	match stage:
		"ida":
			var step := float(rules["voo"]) * delta
			var next := global_position + Data.ground(aim * step)
			var wall: Dictionary = boss._sight(global_position, global_position + Data.ground(aim * (step + 26)))
			travelled += step
			if wall.is_empty() and boss._valid_ground(next) and travelled < float(rules["alcance"]):
				global_position = next
			else:
				stage = "cravada"
				wait = float(rules["parada"])
				if is_instance_valid(boss.performance.feedback):
					boss.performance.feedback.ground_impact(global_position + Data.ground(aim * 22), .8, aim, boss.get_instance_id())
			_hurt(before, 0)
		"cravada":
			wait -= delta
			if not warned and wait <= float(rules["aviso_volta"]):
				warned = true
				boss.ground.book("brilho", global_position + Data.ground(-aim * 20) + Vector2(0, -HIGH), 0, true)
				boss._sound(boss.AttackPlayer.CHAIN, -8)
			if not locked and wait <= float(rules["trava_volta"]):
				locked = true
				_choose_curve()
			if wait <= 0:
				stage = "volta"
				boss._sound(boss.AttackPlayer.CHAIN, -3)
		"volta":
			var home: Vector2 = Data.metric(boss.global_position)
			var step := float(rules["volta"]) * delta
			if Data.metric(global_position).distance_to(home) <= step + 16 or along >= 1.0:
				queue_free()
				return
			along = minf(1.0, along + step / maxf(24.0, _slope(home, along).length()))
			global_position = Data.ground(_curve(home, along))
			var moved := Data.metric(global_position - before)
			if moved.length() > .1:
				# A corrente puxa pelo cabo: o cabo vai na frente e a ponta vem arrastada.
				aim = Vector2.from_angle(rotate_toward(aim.angle(), (-moved).angle(), 14.0 * delta))
			_hurt(before, 1)
	queue_redraw()


## Curva de volta: sai de onde a lança cravou, passa por onde o Senu está agora e termina na mão do Porteiro.
func _choose_curve() -> void:
	origin = Data.metric(global_position)
	bend = Vector2.ZERO
	var home: Vector2 = Data.metric(boss.global_position)
	var way := home - origin
	if way.length() < 40:
		return
	var there: Vector2 = Data.metric(boss.target.global_position) - origin
	var side := way.orthogonal().normalized()
	var at := clampf(there.dot(way) / way.length_squared(), .25, .75)
	var most := float(rules["curva"])
	var wanted := side * clampf(there.dot(side), -most, most) / (2.0 * at * (1.0 - at))
	for share: float in [1.0, .66, .33]:
		bend = wanted * share
		if _clear(home):
			return
	bend = Vector2.ZERO


func _clear(home: Vector2) -> bool:
	var last := origin
	for i in range(1, 11):
		var next := _curve(home, i / 10.0)
		if not boss._sight(Data.ground(last), Data.ground(next)).is_empty():
			return false
		last = next
	return true


func _curve(home: Vector2, k: float) -> Vector2:
	return origin.lerp(home, k) + bend * 2.0 * k * (1.0 - k)


func _slope(home: Vector2, k: float) -> Vector2:
	return home - origin + bend * (2.0 - 4.0 * k)


func _hurt(before: Vector2, pass_index: int) -> void:
	if hurt.has(pass_index):
		return
	var point: Vector2 = Data.metric(boss.target.global_position)
	var head := Data.metric(global_position) + aim * (24 if pass_index == 0 else 18)
	var tail := Data.metric(before) - aim * (10 if pass_index == 0 else 24)
	if Geometry2D.get_closest_point_to_segment(point, tail, head).distance_to(point) > 15:
		return
	hurt[pass_index] = true
	boss._since_contact = 0.0
	var touch: Dictionary = rules["toques"][pass_index]
	var result: int = boss.target.receive_attack(int(touch["dano"]), global_position, null, true)
	if result in [SenuPlayer.AttackResult.PARRIED, SenuPlayer.AttackResult.PERFECT_PARRY]:
		hurt[1] = true
		if stage == "ida":
			stage = "cravada"
			wait = .2
		boss.spear_parried()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1.6, .4))
	draw_circle(Vector2.ZERO, 8, Color(0, 0, 0, .22))
	draw_set_transform(Vector2.ZERO)
	var low := HIGH if stage != "cravada" else -4.0
	if is_instance_valid(boss):
		boss.ground.links(self, boss.global_position - global_position + Vector2(0, -22), Data.ground(-aim * 34) + Vector2(0, -low), .9, 6.0 if stage == "volta" else 12.0)
	var ways: int = Vista.clip("lanca")["direcoes"].size()
	var shake := Vector2(1 if Engine.get_physics_frames() % 4 < 2 else -1, 0) if warned and stage == "cravada" else Vector2.ZERO
	Vista.draw(self, "lanca", posmod(roundi(aim.angle() / TAU * ways), ways), 0, Vector2(0, -low) + shake)
