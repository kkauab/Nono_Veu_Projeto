extends SceneTree
## Verificações dos inimigos do porto 3D+2D (laboratório): manifesto, contato no tempo do jogo, manto,
## perseguição/golpe, esquiva, atordoamento por pesado e morte.
## godot --headless --path . --script res://tests/inimigos_porto_3d2d_test.gd
const Inimigo := preload("res://scripts/art/personagens_3d2d/inimigo_porto_3d2d.gd")
const DT := 1.0 / 60.0
const KINDS := ["guard", "runner", "lancer", "keeper"]
const Tempo := preload("res://scripts/actors/enemy_tempo.gd")
var checks := 0
var failures: Array[String] = []


class Dummy extends Node2D:
	var clip := "repouso"
	var t := 0.0


func _initialize() -> void:
	_run.call_deferred()


func ok(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FALHOU: ", label)


func _run() -> void:
	for kind in KINDS:
		_manifest(kind)
		await _behaviour(kind)
	print("INIMIGOS_PORTO_3D2D %d verificações, %d falhas" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _manifest(kind: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/porto_3d2d_v1/%s.json" % kind))
	var atlas: Texture2D = load("res://assets/sprites/porto_3d2d_v1/%s.png" % kind)
	var size := atlas.get_size()
	ok(data["fps"] == 24, kind + " 24 qps")
	ok(int(data["verificacao_manto"].get("erros", 0)) == 0, kind + " manto 0 erros")
	for name in ["idle", "walk", "attack", "hurt", "stagger", "death"]:
		ok(data["clipes"].has(name), "%s clipe %s" % [kind, name])
		if not data["clipes"].has(name):
			continue
		var clip: Dictionary = data["clipes"][name]
		var total := 0
		for tick in clip["ticks"]:
			total += int(tick)
		ok(absf(total / 24.0 - float(clip["duracao"])) < 0.002, "%s/%s duração" % [kind, name])
		ok((clip["direcoes"] as Dictionary).size() == 8, "%s/%s 8 direções" % [kind, name])
		for d in clip["direcoes"]:
			ok((clip["direcoes"][d] as Array).size() == (clip["ticks"] as Array).size(), "%s/%s/%s quadros" % [kind, name, d])
			for row: Array in clip["direcoes"][d]:
				ok(row[0] + row[2] <= size.x and row[1] + row[3] <= size.y, "%s/%s região" % [kind, name])
				ok(row[4] < 0 and row[4] + row[2] > 0 and row[5] < -10 and row[5] + row[3] <= 84, "%s/%s pivô nos pés" % [kind, name])
	var ev: Dictionary = data["clipes"]["attack"]["eventos"]
	var tempo: Dictionary = Tempo.of(kind)
	ok(absf(float(ev["contato"]) - float(tempo["windup"])) <= 1.0 / 24.0 + 0.001, "%s contato no fim da preparação do jogo (%.3f)" % [kind, float(ev["contato"])])
	ok(float(ev["antecipacao"]) < float(ev["contato"]) and float(ev["contato"]) < float(ev["recuperacao"]), kind + " ordem dos eventos")
	ok(absf(float(data["clipes"]["attack"]["duracao"]) - (float(tempo["windup"]) + float(tempo["strike"]) + float(tempo["recover"]))) <= 1.0 / 24.0 + 0.001, kind + " duração do golpe = jogo")
	ok(absf(float(data["clipes"]["stagger"]["duracao"]) - Tempo.STAGGER) <= 1.0 / 24.0 + 0.001, kind + " atordoamento = jogo")
	ok(float(tempo["windup"]) <= 0.55 and float(tempo["recover"]) <= 0.50, kind + " ritmo ágil (preparação ≤ 0,55 s, recuperação ≤ 0,50 s)")


func _behaviour(kind: String) -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var dummy := Dummy.new()
	dummy.position = Vector2(300, 200)
	holder.add_child(dummy)
	var e := Inimigo.new()
	e.kind = kind
	e.position = Vector2(200, 200)
	e.target = dummy
	holder.add_child(e)
	await process_frame
	e.set_process(false)
	var hits: Array = []
	var dodges: Array = []
	e.player_hit.connect(func(k: String, amount: int) -> void: hits.append([amount, e.t]))
	e.player_dodged.connect(func(k: String) -> void: dodges.append(k))
	var walked := false
	for i in 600:
		e._process(DT)
		walked = walked or e.clip == "walk"
		if e.clip == "attack":
			break
	ok(walked, kind + " persegue andando")
	ok(e.clip == "attack", kind + " começa o golpe ao chegar no alcance")
	ok(e.direction == 0, kind + " encara o alvo")
	var start_x := e.position.x
	var contact: float = e.sheet.event_time("attack", "contato")
	for i in roundi((contact - DT) / DT) - 1:
		e._process(DT)
	ok(hits.is_empty(), kind + " sem dano antes do contato")
	for i in 6:
		e._process(DT)
	ok(hits.size() == 1 and hits[0][0] == Inimigo.STATS[kind]["damage"], kind + " dano do jogo no contato")
	if kind == "runner":
		ok(e.position.x > start_x + 6.0, "runner investe antes do contato (%.1f px)" % (e.position.x - start_x))
	while e.clip == "attack":
		e._process(DT)
	var combo := 1 + int(Tempo.of(kind).get("combo", 0))
	ok(hits.size() == combo, "%s acerta %d vez(es) no ataque (%d)" % [kind, combo, hits.size()])
	var hits_before := hits.size()
	# esquiva
	e._cooldown = 0.0
	e.attack_now()
	dummy.clip = "esquiva"
	dummy.t = 0.1
	for i in roundi((contact + 0.1) / DT):
		e._process(DT)
	while e.clip == "attack":
		e._process(DT)
	ok(dodges.size() >= 1 and hits.size() == hits_before, kind + " esquiva evita o dano")
	dummy.clip = "repouso"
	# dano leve, pesado atordoa, morte
	e.take_hit(5, dummy.position, 0.0)
	ok(e.clip == "hurt" and e.health == e.max_health - 5, kind + " dano leve -> hurt")
	for i in 30:
		e._process(DT)
	dummy.clip = "pesado"
	e.take_hit(5, dummy.position, 0.0)
	ok(e.clip == "stagger", kind + " pesado atordoa")
	e.take_hit(9999, dummy.position, 0.0)
	ok(e.clip == "death", kind + " vida zero -> morte")
	for i in roundi((e.sheet.duration("death") + 0.1) / DT):
		e._process(DT)
	ok(e.dead, kind + " termina caído")
	holder.free()
