extends SceneTree
## Verificações do Porteiro Sem Nome 3D+2D (laboratório): manifesto, tempos de contato iguais ao jogo,
## efeitos da Chave-Lança, golpe/esquiva, troca de fase, stagger e derrota.
## godot --headless --path . --script res://tests/porteiro_3d2d_test.gd
const Porteiro := preload("res://scripts/art/personagens_3d2d/porteiro_3d2d.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const DT := 1.0 / 60.0
const CLIPS := ["idle", "idle_desperate", "walk", "settle", "charge", "sweep", "register", "bell", "warning", "echo_charge",
	"names", "chains", "last_name", "hurt", "stagger", "transition", "intro", "defeat", "dead"]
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
	_manifest()
	_effects()
	await _hit_and_dodge()
	await _phase_stagger_defeat()
	print("PORTEIRO_3D2D %d verificações, %d falhas" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _manifest() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.json"))
	var atlas: Texture2D = load("res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.png")
	var size := atlas.get_size()
	ok(data["fps"] == 24, "24 qps")
	ok(int(data["verificacao_manto"]["erros"]) == 0, "manto: 0 erros de camada")
	for name in CLIPS:
		ok(data["clipes"].has(name), "clipe " + name)
		if not data["clipes"].has(name):
			continue
		var clip: Dictionary = data["clipes"][name]
		var count: int = (clip["ticks"] as Array).size()
		var total := 0
		for tick in clip["ticks"]:
			ok(int(tick) >= 1, "%s ticks >= 1" % name)
			total += int(tick)
		ok(absf(total / 24.0 - float(clip["duracao"])) < 0.002, name + " duração = soma dos ticks")
		ok((clip["direcoes"] as Dictionary).size() == 8, name + " oito direções")
		for d in clip["direcoes"]:
			ok((clip["direcoes"][d] as Array).size() == count, "%s/%s quadros" % [name, d])
			for row: Array in clip["direcoes"][d]:
				ok(row[0] >= 0 and row[1] >= 0 and row[0] + row[2] <= size.x and row[1] + row[3] <= size.y, "%s/%s região" % [name, d])
				# Pivô nos pés dentro do quadro: a figura cobre o pivô na horizontal e sobe acima dele; a lança pode
				# descer abaixo dos pés na estocada (célula 256², pés em 128,160 → até 96 px abaixo).
				ok(row[4] < 0 and row[4] + row[2] > 0 and row[5] < -10 and row[5] + row[3] <= 96, "%s/%s pivô nos pés" % [name, d])
	for id: String in Data.load_data()["order"]:
		var clip: Dictionary = data["clipes"][id]
		var def := Data.definition(id)
		var contact := float(clip["eventos"]["contato"])
		ok(absf(contact - Data.contact_time(def)) <= 1.0 / 24.0 + 0.001, "%s contato no tempo do jogo (%.3f × %.3f)" % [id, contact, Data.contact_time(def)])
		ok(absf(float(clip["duracao"]) - Data.duration(def)) <= 1.0 / 24.0 + 0.001, id + " duração do jogo")
		for key in ["pegada", "antecipacao", "corte", "contato", "recuperacao", "fim"]:
			ok(clip["eventos"].has(key), "%s tem %s" % [id, key])


func _effects() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/porteiro_3d2d_v1/efeitos/efeitos.json"))
	for name in ["rastro", "brilho", "sino_onda", "nomes_zona", "corrente", "impacto"]:
		ok(meta.has(name), "efeito " + name)
		ok(ResourceLoader.exists("res://assets/sprites/porteiro_3d2d_v1/efeitos/" + str(meta[name]["arquivo"])), "arquivo " + name)
	for id: String in Data.load_data()["order"]:
		for d in 8:
			ok(("%s:%d" % [id, d]) in meta["rastro"]["linhas"], "rastro %s:%d" % [id, d])
			ok(meta["brilho"]["posicoes"].has("%s:%d" % [id, d]), "brilho %s:%d" % [id, d])


func _make(target_offset: Vector2) -> Array:
	var holder := Node2D.new()
	root.add_child(holder)
	var dummy := Dummy.new()
	dummy.position = Vector2(300, 200) + target_offset
	holder.add_child(dummy)
	var boss := Porteiro.new()
	boss.position = Vector2(300, 200)
	boss.target = dummy
	boss.effects_layer = holder
	holder.add_child(boss)
	await process_frame
	boss.set_process(false)
	return [holder, boss, dummy]


func _step(boss: Node, seconds: float) -> void:
	for i in roundi(seconds / DT):
		boss._process(DT)


func _hit_and_dodge() -> void:
	var made: Array = await _make(Vector2(30, 0))
	var boss = made[1]
	var dummy = made[2]
	var hits: Array = []
	var dodges: Array = []
	boss.player_hit.connect(func(id: String, amount: int) -> void: hits.append([id, amount, boss.t]))
	boss.player_dodged.connect(func(id: String) -> void: dodges.append(id))
	_step(boss, boss.sheet.duration("intro") + 0.1)
	ok(boss.clip == "idle", "intro termina em repouso")
	boss.forced_attack = "sweep"
	boss._gap = 0.0
	_step(boss, DT * 2)
	ok(boss.clip == "sweep", "golpe forçado começa")
	var contact: float = boss.sheet.event_time("sweep", "contato")
	_step(boss, contact - boss.t - DT)
	ok(hits.is_empty(), "sem dano antes do contato")
	_step(boss, 0.1)
	ok(hits.size() == 1 and hits[0][0] == "sweep" and hits[0][1] == 26, "Varredura acerta no contato com o dano do jogo")
	_step(boss, 2.0)
	ok(boss.clip in ["idle", "settle", "walk"] or boss.clip in Data.load_data()["order"], "volta ao ciclo de luta")
	# esquiva: o Senu em esquiva no contato não leva dano
	boss.forced_attack = "register"
	boss._gap = 0.0
	while boss.clip != "register":
		_step(boss, DT)
	dummy.clip = "esquiva"
	dummy.t = 0.1
	_step(boss, boss.sheet.event_time("register", "contato") - boss.t + 0.05)
	ok(dodges.has("register"), "esquiva evita o Golpe do Registro")
	ok(hits.size() == 1, "esquiva não conta dano")
	made[0].free()


func _phase_stagger_defeat() -> void:
	var made: Array = await _make(Vector2(26, 0))
	var boss = made[1]
	var dummy = made[2]
	_step(boss, boss.sheet.duration("intro") + 0.1)
	boss.take_hit(20, dummy.position, 0.0)
	ok(boss.health == boss.max_health - 20, "dano reduz a vida")
	ok(boss.clip == "hurt", "dano leve em repouso toca hurt")
	_step(boss, 0.5)
	boss.take_hit(boss.health - boss.max_health / 2 + 1, dummy.position, 0.0)
	_step(boss, 1.0)
	ok(boss.clip == "transition" or boss.phase == 2, "metade da vida -> troca de fase")
	_step(boss, boss.sheet.duration("transition") + 0.2)
	ok(boss.phase == 2, "fase 2 depois da transição")
	# stagger: pesado durante a antecipação da Última Advertência
	boss.forced_attack = "warning"
	boss._gap = 0.0
	while boss.clip != "warning":
		_step(boss, DT)
	_step(boss, 0.3)
	dummy.clip = "pesado"
	boss.take_hit(10, dummy.position, 0.0)
	ok(boss.clip == "stagger", "pesado na antecipação quebra a Última Advertência")
	_step(boss, boss.sheet.duration("stagger") + 0.1)
	boss.take_hit(9999, dummy.position, 0.0)
	ok(boss.clip == "defeat", "vida zero -> derrota")
	_step(boss, boss.sheet.duration("defeat") + 0.1)
	ok(boss.clip == "dead", "derrota termina caído")
	made[0].free()
