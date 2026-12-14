extends SceneTree
## Ritmo ágil dos inimigos comuns (scripts/actors/enemy_tempo.gd) no VeilEnemy da campanha:
## preparação curta, velocidade, combo do guarda, investida do corredor, recuo do lanceiro e atordoamento.
## godot --headless --path . -s res://tests/enemy_tempo_test.gd -- --qa
const Tempo := preload("res://scripts/actors/enemy_tempo.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures: Array[String] = []


class Target extends Node2D:
	var hits := 0
	var dead := false
	func receive_hit(_amount: int, _from: Vector2) -> void:
		hits += 1


func _initialize() -> void:
	_run.call_deferred()


func ok(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FALHOU: ", label)


func _spawn(kind: String, gap: float) -> Array:
	var holder := Node2D.new()
	root.add_child(holder)
	var target := Target.new()
	target.position = Vector2(400 + gap, 300)
	holder.add_child(target)
	var e := VeilEnemy.new()
	e.archetype = kind
	e.enemy_id = "tempo_" + kind
	e.position = Vector2(400, 300)
	e.target = target
	holder.add_child(e)
	return [holder, e, target]


func _step(e: VeilEnemy, seconds: float) -> void:
	for i in roundi(seconds / DT):
		e._physics_process(DT)


func _run() -> void:
	await process_frame
	for kind in ["guard", "runner", "lancer", "keeper"]:
		var tempo: Dictionary = Tempo.of(kind)
		var made := _spawn(kind, 20.0)
		var e: VeilEnemy = made[1]
		var target: Target = made[2]
		await process_frame
		ok(is_equal_approx(e.move_speed, float(tempo["speed"])), "%s velocidade %.0f" % [kind, e.move_speed])
		e.state = VeilEnemy.State.CHASE
		e._physics_process(DT)
		ok(e.state == VeilEnemy.State.WINDUP, kind + " ataca no alcance")
		ok(is_equal_approx(e._windup_length, float(tempo["windup"])), "%s preparação %.2f s" % [kind, e._windup_length])
		_step(e, float(tempo["windup"]) - 0.05)
		ok(target.hits == 0, kind + " sem dano antes do contato")
		var elapsed := float(tempo["windup"]) - 0.05
		while e.state != VeilEnemy.State.CHASE and elapsed < 4.0:
			e._physics_process(DT)
			elapsed += DT
		var expected := 1 + int(tempo.get("combo", 0))
		ok(target.hits == expected, "%s acerta %d vez(es) por ataque (%d)" % [kind, expected, target.hits])
		var full := float(tempo["windup"]) + float(tempo["strike"]) + float(tempo["recover"])
		if tempo.has("combo"):
			full += (float(tempo["combo_windup"]) + float(tempo["strike"])) * int(tempo["combo"])
		ok(absf(elapsed - full) < 0.1, "%s ciclo de ataque %.2f s (esperado %.2f)" % [kind, elapsed, full])
		e.receive_hit(1, target.position, true)
		ok(e.state == VeilEnemy.State.STAGGER and is_equal_approx(e.state_timer, Tempo.STAGGER), kind + " atordoamento curto")
		made[0].free()
		await process_frame
	# Investida do corredor: começa no limite do alcance e fecha a distância antes do contato.
	var r := _spawn("runner", 31.0)
	await process_frame
	var runner: VeilEnemy = r[1]
	runner.state = VeilEnemy.State.CHASE
	var before: float = runner.position.x
	for i in roundi(float(Tempo.of("runner")["windup"]) / DT):
		runner._physics_process(DT)
		if "--debug" in OS.get_cmdline_user_args():
			print(runner.state, " ", runner.state_timer, " ", runner.position, " ", runner.velocity)
	ok(runner.position.x > before + 4.0, "corredor investe (%.1f px)" % (runner.position.x - before))
	r[0].free()
	# Recuo do lanceiro com Senu colado.
	var l := _spawn("lancer", 8.0)
	await process_frame
	var lancer: VeilEnemy = l[1]
	lancer.state = VeilEnemy.State.RECOVER
	lancer.state_timer = 0.4
	before = lancer.position.x
	_step(lancer, 0.3)
	ok(lancer.position.x < before - 4.0, "lanceiro recua (%.1f px)" % (before - lancer.position.x))
	l[0].free()
	print("ENEMY_TEMPO %d verificações, %d falhas" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
