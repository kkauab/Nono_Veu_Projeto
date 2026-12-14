extends SceneTree
## Verificações do laboratório Senu 3D+2D v1 (manifesto, eventos, buffer, combo, cancelamento e hitstop local).
## godot --headless --path . --script res://tests/senu_3d2d_v1_test.gd
const Senu := preload("res://scripts/art/senu_3d2d_v1/senu_3d2d.gd")
const Alvo := preload("res://scripts/art/senu_3d2d_v1/alvo.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func ok(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FALHOU: ", label)


func _run() -> void:
	_manifest()
	await _combo()
	await _buffer_expires()
	await _dodge_cancel()
	await _heavy_hitstop()
	await _power()
	print("SENU_3D2D_V1 %d verificações, %d falhas" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _manifest() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1.json"))
	var atlas: Texture2D = load("res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1.png")
	var size := atlas.get_size()
	ok(data["fps"] == 24, "24 qps")
	for name in ["repouso", "corrida", "partida", "parada", "golpe_1", "golpe_2", "golpe_3", "pesado", "esquiva", "poder"]:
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
				ok(row[0] >= 0 and row[1] >= 0 and row[0] + row[2] <= size.x and row[1] + row[3] <= size.y, "%s/%s região no atlas" % [name, d])
				ok(row[5] + row[3] <= 40 and row[5] < -20, "%s/%s pivô nos pés" % [name, d])
		var ev: Dictionary = clip["eventos"]
		ok(ev.has("fim") and float(ev["fim"]) <= float(clip["duracao"]), name + " fim")
		if name.begins_with("golpe") or name == "pesado":
			for key in ["antecipacao", "corte", "contato", "janela_cancelar", "janela_combo"]:
				ok(ev.has(key), "%s tem %s" % [name, key])
			ok(float(ev["antecipacao"]) < float(ev["corte"]) and float(ev["corte"]) < float(ev["contato"]), name + " antecipação < corte < contato")
			ok(float(ev["contato"]) < float(ev["janela_cancelar"]), name + " cancelar só depois do contato")
			ok(float(ev["janela_combo"]) < float(ev["fim"]), name + " janela de combo antes do fim")
			# Poses de leitura seguram mais que as passagens rápidas.
			var ticks: Array = clip["ticks"]
			var times := 0.0
			var hold_contact := 0
			var hold_cut := 0
			for i in ticks.size():
				if absf(times - float(ev["corte"])) < 0.001: hold_cut = ticks[i]
				if absf(times - float(ev["contato"])) < 0.001: hold_contact = ticks[i]
				times += float(ticks[i]) / 24.0
			ok(hold_cut == 1 and hold_contact >= 2, name + " corte passa em 1 tick e contato segura")
	ok(data["clipes"]["repouso"]["ticks"].size() >= 8 and data["clipes"]["repouso"]["ticks"].size() <= 12, "repouso 8-12 quadros")


func _make() -> Array:
	var root_node := Node2D.new()
	root.add_child(root_node)
	var target := Alvo.new()
	target.position = Vector2(330, 200)
	root_node.add_child(target)
	var senu := Senu.new()
	senu.position = Vector2(300, 200)
	senu.direction = 0
	senu.targets = [target]
	senu.effects_layer = root_node
	root_node.add_child(senu)
	await process_frame
	senu.set_process(false)
	target.set_process(false)
	return [root_node, senu, target]


func _step(senu: Node, target: Node, seconds: float, log: Array = []) -> void:
	var n := roundi(seconds / DT)
	for i in n:
		senu._process(DT)
		target._process(DT)
		if log.is_empty() or log[-1] != senu.clip:
			log.append(senu.clip)


func _combo() -> void:
	var made: Array = await _make()
	var senu = made[1]
	var target = made[2]
	var log: Array = []
	senu.press("ataque")
	_step(senu, target, 0.05, log)
	ok(senu.clip == "golpe_1", "ataque inicia golpe_1")
	var contact: float = senu.sheet.event_time("golpe_1", "contato")
	_step(senu, target, contact - senu.t + DT * 0.5, log)
	ok(target.hits == 1, "golpe_1 acerta o alvo no evento contato")
	ok(absf(senu.freeze - 4.0 / 60.0) < 0.02, "hitstop leve 4 quadros no atacante")
	ok(absf(target.freeze - 4.0 / 60.0) < 0.02, "hitstop leve no alvo")
	ok(Engine.time_scale == 1.0, "hitstop não mexe em Engine.time_scale")
	# Aperta durante o hitstop/contato: o buffer (140 ms) leva ao golpe_2 quando a janela abrir.
	senu.press("ataque")
	_step(senu, target, 0.30, log)
	ok("golpe_2" in log, "ataque na janela de combo encadeia golpe_2")
	_step(senu, target, senu.sheet.event_time("golpe_2", "janela_combo") - senu.t, log)
	senu.press("ataque")
	_step(senu, target, 0.10, log)
	ok("golpe_3" in log, "golpe_2 encadeia golpe_3")
	ok(target.hits >= 2, "golpe_2 também acerta")
	made[0].free()


func _buffer_expires() -> void:
	var made: Array = await _make()
	var senu = made[1]
	var target = made[2]
	var log: Array = []
	senu.press("ataque")
	_step(senu, target, 0.02, log)
	senu.press("ataque")  # cedo demais: expira antes da janela de combo
	_step(senu, target, 1.2, log)
	ok(not ("golpe_2" in log), "entrada antes da janela expira em 140 ms")
	ok(senu.clip == "repouso", "golpe termina em repouso")
	made[0].free()


func _dodge_cancel() -> void:
	var made: Array = await _make()
	var senu = made[1]
	var target = made[2]
	senu.press("ataque")
	_step(senu, target, 0.05)
	senu.press("esquiva")
	_step(senu, target, 0.12)
	ok(senu.clip == "golpe_1", "esquiva não corta antes do contato")
	var cancel: float = senu.sheet.event_time("golpe_1", "janela_cancelar")
	_step(senu, target, cancel - senu.t + 0.06)
	senu.press("esquiva")
	_step(senu, target, DT * 2)
	ok(senu.clip == "esquiva", "esquiva cancela a recuperação depois do contato")
	var before: Vector2 = senu.position
	_step(senu, target, 0.15)
	ok(senu.position.distance_to(before) > 10.0, "esquiva desloca o Senu")
	made[0].free()


func _heavy_hitstop() -> void:
	var made: Array = await _make()
	var senu = made[1]
	var target = made[2]
	senu.press("pesado")
	_step(senu, target, 0.03)
	ok(senu.clip == "pesado", "F inicia golpe pesado")
	_step(senu, target, senu.sheet.event_time("pesado", "contato") - senu.t + DT * 0.5)
	ok(target.hits == 1, "pesado acerta")
	ok(absf(senu.freeze - 7.0 / 60.0) < 0.02, "hitstop pesado 7 quadros")
	var t_before: float = senu.t
	_step(senu, target, 3.0 / 60.0)
	ok(senu.t == t_before, "animação parada durante o hitstop")
	made[0].free()


func _power() -> void:
	var made: Array = await _make()
	var senu = made[1]
	var target = made[2]
	var ev: Dictionary = senu.sheet.clips["poder"]["eventos"]
	for key in ["carga", "antecipacao", "corte", "contato", "onda", "janela_cancelar", "fim"]:
		ok(ev.has(key), "poder tem " + key)
	ok(float(ev["carga"]) < float(ev["antecipacao"]) and float(ev["antecipacao"]) < float(ev["corte"]) and float(ev["corte"]) < float(ev["contato"]), "poder: carga < antecipação < corte < contato")
	ok(float(ev["contato"]) >= 0.5, "poder tem antecipação longa e legível")
	senu.press("poder")
	_step(senu, target, 0.03)
	ok(senu.clip == "poder", "Q inicia o poder")
	_step(senu, target, senu.sheet.event_time("poder", "contato") - senu.t + DT * 0.5)
	ok(target.hits == 1, "poder acerta")
	ok(absf(senu.freeze - 8.0 / 60.0) < 0.02, "hitstop do poder 8 quadros")
	var fired: Array = senu._fired_log.filter(func(e): return e[0] == "poder").map(func(e): return e[1])
	ok("carga" in fired and "onda" in fired, "poder dispara carga e onda")
	_step(senu, target, 2.0)
	ok(senu.clip == "repouso", "poder volta ao repouso")
	made[0].free()
