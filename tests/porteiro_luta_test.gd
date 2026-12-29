extends SceneTree
## Luta nova do Porteiro (scripts/actors/porteiro_luta/, docs/LUTA_PORTEIRO.md): pés presos ao chão, toques, brechas,
## combos, desequilíbrio, fase 2, limpeza e a volta à luta anterior.
## Uso: godot --headless --path . --fixed-fps 60 -s res://tests/porteiro_luta_test.gd -- --qa
const Former := preload("res://scripts/actors/nameless_gatekeeper.gd")
const Fight := preload("res://scripts/actors/porteiro_luta/porteiro_luta.gd")
const Vista := preload("res://scripts/actors/porteiro_luta/vista.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const HOME := Vector2(-6, 23)
const DT := 1.0 / 60.0
var failures: Array[String] = []
var checks := 0
var game: Node2D
var boss: Fight
var senu: SenuPlayer
var results: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	_atlas()
	game = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	check(game.boss is Fight and game.boss is Former, "A campanha usa a luta nova e ela continua sendo o Porteiro do encontro")
	boss = game.boss
	senu = game.player
	for id in ["seal_bells", "seal_water", "seal_stars"]:
		game.store.data["flags"][id] = true
	game.store.collect("gatekeeper_intro_seen", 0)
	game.refresh_seals()
	game.hud.show_overlay("")
	await physics_frame  # daqui em diante tudo roda neste quadro: só o relógio do teste anda
	senu.attack_resolved.connect(func(_who: Node, result: int) -> void: results.append(result))
	boss.rng.seed = 7
	boss.start_fight()
	check(boss.mode == Former.Mode.RECOVERY and boss.encounter_active, "A luta começa rondando")
	_feet()
	_every_attack()
	_combo_damage()
	_aim()
	_pillar()
	_poise()
	_variety()
	_spear_return()
	_second_phase()
	_cleanup()
	set_meta("nono_luta_porteiro_antiga", true)
	check(Fight.former(self), "A luta anterior continua disponível")
	print("PORTEIRO LUTA CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(1 if not failures.is_empty() else 0)


func _atlas() -> void:
	check(Vista.ready(), "Atlas da luta nova carregado")
	for part in Vista.data()["partes"]:
		check(int(part["altura"]) <= 4096, "Parte %s com até 4096 px" % part["arquivo"])
	for name: String in Vista.data()["clipes"]:
		var info := Vista.clip(name)
		for direction: String in info["direcoes"]:
			check(info["direcoes"][direction].size() == info["ticks"].size(), "%s vista %s completo" % [name, direction])


func _place(distance: float, angle := 0.0) -> void:
	boss.global_position = PortLayout.iso(HOME)
	senu.reset_at(boss.global_position + Data.ground(Vector2.from_angle(angle) * distance))
	senu.invulnerability_timer = 0
	senu.health = senu.max_health
	boss._drop_attack()
	boss.poise = 0
	boss._cooldowns.clear()
	boss._hits_taken.clear()
	boss._last = ""
	boss._echo_wait = 99
	boss._begin_circling(9)
	results.clear()


func _step(seconds: float, until := Callable()) -> float:
	var t := 0.0
	while t < seconds:
		boss._physics_process(DT)
		for loose in [boss.spear, boss.echo, boss.fence]:
			if is_instance_valid(loose) and not loose.is_queued_for_deletion():
				loose._physics_process(DT)
		boss.ground._process(DT)
		t += DT
		if until.is_valid() and until.call():
			break
	return t


## O corpo anda exatamente o que a passada anda, e na direção para a qual o clipe foi feito.
func _feet() -> void:
	for name: String in ["anda", "ronda_d", "ronda_e", "cerca_d", "cerca_e", "recua", "corre"]:
		_place(90)
		boss._dir = 0
		var info := Vista.clip(name)
		var way := Vector2.from_angle(deg_to_rad(float(info["viagem"])))
		var before := boss.global_position
		boss._phase_walk = 0
		for i in 20:
			boss._stride(name, way, 60, DT)
		var moved := Data.metric(boss.global_position - before)
		check(absf(moved.length() - boss._phase_walk * float(info["passada"])) < .05, "%s: a passada acompanha a distância" % name)
	for turn in 16:
		_place(82, turn * TAU / 16)
		for i in 12:
			boss._turn_to(boss._sticky(boss._to_target(), boss._dir), .1)
		var before := boss.global_position
		boss._pace_step(Vector2.from_angle(turn * .7), DT)
		var moved := Data.metric(boss.global_position - before)
		if moved.length() < .1:
			continue
		var expected := boss._dir * PI / 4 + deg_to_rad(float(Vista.clip(boss._clip)["viagem"]))
		check(absf(angle_difference(moved.angle(), expected)) < .02, "Ronda: o corpo vai para onde os pés apontam (%d)" % turn)
	_place(60)
	boss.start_attack("combo")
	boss._stop_second = false
	var start := boss.global_position
	senu.global_position += Vector2(200, 0)
	_step(1.0, func() -> bool: return boss._ct >= Vista.event("combo", "contato_3"))
	check(absf(Data.metric(boss.global_position - start).length() - Vista.root_at("combo", boss._ct)) < 1.0, "Combo: o corpo anda a raiz da animação")


## Cada golpe pega um Senu parado, avisa antes e termina abrindo uma brecha ou emendando outro.
func _every_attack() -> void:
	for id: String in ["combo", "investida", "salto", "registro", "cabo", "lanca", "sino", "advertencia"]:
		var data: Dictionary = boss.cfg["golpes"][id]
		_place({"combo": 45.0, "investida": 130.0, "salto": 110.0, "registro": 40.0, "cabo": 28.0, "lanca": 120.0, "sino": 60.0, "advertencia": 45.0}[id])
		check(boss.start_attack(id), "%s começa" % id)
		var warning := _step(4, func() -> bool: return not results.is_empty())
		check(results.has(SenuPlayer.AttackResult.HIT), "%s acerta quem fica parado" % id)
		check(warning >= (.3 if id == "cabo" else .5), "%s avisa antes (%.2f s)" % [id, warning])
		check(senu.max_health - senu.health <= int(data["toques"][0]["dano"]), "%s tira o dano combinado" % id)
		senu.global_position = boss.global_position + Vector2(150, 0)
		_step(6, func() -> bool: return boss.mode == Former.Mode.RECOVERY)
		check(boss.mode == Former.Mode.RECOVERY, "%s termina e ele volta a rondar" % id)
		check(boss._spot_free(boss.global_position, 6), "%s deixa o Porteiro em chão livre" % id)


## Regra de justiça: o combo inteiro, sem a pausa de invulnerabilidade, não mata o Senu com a vida cheia.
func _combo_damage() -> void:
	for id: String in ["combo", "registro"]:
		var total := 0
		for touch: Dictionary in boss.cfg["golpes"][id]["toques"]:
			total += int(touch["dano"])
		check(total < 60, "%s inteiro tira menos de 60 de vida" % id)
	for pace: String in ["fase_1", "fase_2", "desespero"]:
		check(float(boss.cfg["brecha"][pace][0]) >= 1.0, "Brecha de 1 s ou mais em %s" % pace)
	check(boss.max_health == 720, "A vida continua em 720")


## A mira acompanha até o brilho e depois não corrige.
func _aim() -> void:
	_place(45)
	boss.start_attack("advertencia")
	boss._hold = 0
	_step(.4)
	senu.global_position = boss.global_position + Data.ground(Vector2.from_angle(1.0) * 45)
	_step(3, func() -> bool: return boss._locked.has("contato"))
	check(absf(angle_difference(boss._aim.angle(), 1.0)) < .1, "A mira acompanha o Senu na preparação")
	senu.global_position = boss.global_position + Data.ground(Vector2.from_angle(-2.0) * 45)
	_step(.5)
	check(absf(angle_difference(boss._aim.angle(), 1.0)) < .1 and results.is_empty(), "Depois do brilho ele não corrige: sair de lado evita")


func _pillar() -> void:
	_place(120)
	var pillar := PortLayout.iso(Vector2(-11, 29))
	var way := Data.metric(pillar - PortLayout.iso(HOME)).normalized()
	boss.global_position = pillar - Data.ground(way * 150)
	senu.reset_at(pillar - Data.ground(way * 34))
	boss.start_attack("investida")
	_step(.6)
	senu.global_position = boss.global_position + Data.ground(way * 200)
	senu.invulnerability_timer = 9
	_step(2, func() -> bool: return boss.stage == "presa")
	check(boss.stage == "presa", "A lança prende no pilar")
	var stuck := _step(4, func() -> bool: return boss.mode != Former.Mode.ATTACK)
	check(stuck > 1.6, "Presa: brecha grande (%.2f s)" % stuck)


func _poise() -> void:
	_place(45)
	boss.health = boss.max_health
	boss.start_attack("registro")
	_step(.2)
	boss.receive_hit(14, senu.global_position)
	check(boss.mode == Former.Mode.ATTACK, "Um acerto dá tranco sem interromper o Porteiro")
	boss.on_parried(false)
	check(boss.mode == Former.Mode.STAGGER, "Aparar interrompe o golpe")
	_step(3, func() -> bool: return boss.mode == Former.Mode.RECOVERY)
	boss.poise = float(boss.cfg["postura"]["maximo"]) - 1
	boss.receive_hit(14, senu.global_position)
	check(boss.mode == Former.Mode.STAGGER and boss._down == "quebra", "Bater bastante derruba de joelhos")
	var down := _step(5, func() -> bool: return boss.mode == Former.Mode.RECOVERY)
	check(down > 1.6 and down < 3.0, "De joelhos por cerca de 2 s (%.2f)" % down)


func _variety() -> void:
	_place(90)
	var seen := {}
	var last := ""
	for i in 60:
		boss._cooldowns.clear()
		boss._begin_circling(0)
		boss._intent = ""
		boss._choose()
		check(boss._intent != last, "Não repete o mesmo golpe em seguida")
		check(int(boss.cfg["golpes"][boss._intent]["fase"]) == 1, "Fase 1 só usa golpes da fase 1")
		last = boss._intent
		boss._last = last
		seen[last] = true
	check(seen.size() >= 6, "Varia os golpes: %s" % str(seen.keys()))


## A volta da lança procura quem saiu da linha, avisa antes e dá para esquivar.
func _spear_return() -> void:
	for case: Array in [[0.0, 0.0, false], [0.0, 55.0, false], [PI, 55.0, false], [PI, -55.0, false], [0.0, -55.0, true]]:
		var side: float = case[1]
		var pillar: bool = case[2]  # pedra entre a lança e o Senu: a volta não o alcança
		for escape: bool in ([false] if pillar else [false, true]):
			_place(120, case[0])
			var base := senu.global_position
			boss.start_attack("lanca")
			_step(3, func() -> bool: return is_instance_valid(boss.spear))
			var spear: Node2D = boss.spear
			var aside := Data.ground(boss._aim.orthogonal())
			senu.global_position = base + aside * 90
			_step(3, func() -> bool: return spear.stage == "cravada")
			senu.global_position = base + aside * side
			senu.invulnerability_timer = 0
			var warned := _step(2, func() -> bool: return spear.stage == "volta")
			check(spear.warned and spear.locked and warned > .4, "A volta avisa antes (%d)" % side)
			if escape:
				senu.global_position += aside * (45.0 if side <= 0 else -45.0)
			senu.health = senu.max_health
			senu.invulnerability_timer = 0
			_step(3, func() -> bool: return not is_instance_valid(boss.spear) or boss.spear.is_queued_for_deletion())
			var safe := escape or pillar
			check((senu.health < senu.max_health) != safe, "A volta %s (%d)" % ["poupa quem sai da curva ou se protege" if safe else "fere quem fica", side])
			check(boss.spear == null or not is_instance_valid(boss.spear) or boss.spear.is_queued_for_deletion(), "A lança volta para a mão (%d)" % side)


func _second_phase() -> void:
	_place(60)
	boss.health = boss.max_health / 2 + 3
	boss.receive_hit(20, senu.global_position)
	check(boss.mode == Former.Mode.TRANSITION and boss.health == 360, "Metade da vida: a cena da fase 2 continua igual")
	boss.resume_phase_two()
	check(boss.phase == 2 and boss.mode == Former.Mode.RECOVERY, "Fase 2 começa rondando")
	for id: String in ["correntes", "nomes", "ultimo_nome"]:
		_place(80 if id == "correntes" else 70)
		check(boss.start_attack(id), "%s começa" % id)
		if id == "correntes":
			_step(2, func() -> bool: return boss._pulled)
			_step(.7)
			check(boss._to_target().length() < 60, "A corrente puxa o Senu para perto")
		elif id == "nomes":
			_step(3, func() -> bool: return boss.stage == "crava")
			check(boss._names.size() >= 4, "Deixa nomes por onde passa")
			senu.global_position = boss._names[2]["at"]
			senu.invulnerability_timer = 0
			results.clear()
			_step(3, func() -> bool: return not results.is_empty())
			check(results.has(SenuPlayer.AttackResult.HIT), "Os nomes estouram")
		else:
			_step(3, func() -> bool: return boss.stage == "crava")
			check(boss.global_position.distance_to(PortLayout.iso(HOME)) < 24, "O Último Nome vem do centro")
		_step(5, func() -> bool: return boss.mode == Former.Mode.RECOVERY)
	_place(45)
	boss._echo_wait = 0
	boss.start_attack("combo")
	boss._stop_second = true
	_step(3, func() -> bool: return is_instance_valid(boss.echo))
	check(is_instance_valid(boss.echo), "O eco repete o combo")
	if is_instance_valid(boss.echo):
		var from: Vector2 = boss.echo.hits[0]["at"]
		boss._since_contact = 9
		var echo := boss.echo
		var hits: int = echo._next
		var waited := _step(4, func() -> bool: return not is_instance_valid(echo) or echo._next > hits)
		check(waited > .7 and is_instance_valid(echo) and echo.global_position.distance_to(from) < 14, "O eco bate no mesmo lugar, depois (%.2f s)" % waited)
	_place(80, PI)
	boss.global_position += Vector2(120, 0)
	senu.global_position = boss.global_position + Vector2(60, 30)
	var angles: Array = []
	var last_area := INF
	for turn in 3:
		boss._drop_attack()
		boss._begin_circling(9)
		boss._last = "combo"
		boss._choose()
		if turn > 0:
			check(boss._intent == "guarita", "Entre um golpe e outro ele lança a corrente %d" % (turn + 1))
		senu.invulnerability_timer = 0
		check(boss.start_attack("guarita"), "Fechar a Guarita começa (%d)" % (turn + 1))
		_step(1.4)
		check(is_instance_valid(boss.fence) and boss.fence.chains.size() == turn + 1 and not boss.fence.closing(), "A corrente %d fecha" % (turn + 1))
		var area: float = Fight.Guarita._area(boss.fence.field)
		check(area < last_area * .85, "O campo diminui a cada corrente (%d)" % (turn + 1))
		last_area = area
		var angle: float = boss.fence.chains.back()["angle"]
		check(angles.all(func(other: float) -> bool: return Fight.Guarita._between(other, angle) >= 37), "Cada corrente tem a sua diagonal")
		angles.append(angle)
		check(boss.fence.holds(boss.global_position) and boss.fence.holds(senu.global_position), "Os dois ficam no mesmo campo")
	check(last_area > Fight.Guarita._area(Fight.Guarita.arena()) * .1 and Fight.Guarita._narrowest(boss.fence.field) >= 205, "Sobra espaço para lutar")
	check(not boss.fence.wants_more(), "São no máximo três correntes")
	_step(9)
	check(not is_instance_valid(boss.fence) or boss.fence.is_queued_for_deletion(), "As correntes se abrem sozinhas")
	boss.fence = null
	# Diagonais sorteadas: do mesmo lugar, cada fechamento sai diferente do anterior.
	var seen := {}
	for fight in 12:
		_place(70)
		boss.global_position += Vector2(120, 0)
		senu.global_position = boss.global_position + Vector2(60, 30)
		var before: Array = Fight.Guarita.previous.duplicate()
		var cut: Dictionary = Fight.Guarita.pick(boss)
		check(not cut.is_empty() and Fight.Guarita._between(before[0], cut["angle"]) >= 27, "A diagonal muda a cada luta (%d)" % fight)
		seen[roundi(rad_to_deg(cut["angle"]))] = true
		Fight.Guarita.previous = [cut["angle"]]
	check(seen.size() >= 4, "As diagonais variam bastante")
	Fight.Guarita.previous = []
	Fight.Guarita._recall()
	check(Fight.Guarita.previous.size() == 3, "As diagonais ficam lembradas ao fechar o jogo")
	# Quem escapa por fora não trava a luta.
	_place(70)
	boss.global_position += Vector2(120, 0)
	senu.global_position = boss.global_position + Vector2(60, 30)
	boss.start_attack("guarita")
	_step(1.4)
	senu.global_position = PortLayout.iso(Vector2(5, 23))
	_step(1.6)
	check(not is_instance_valid(boss.fence) or boss.fence.is_queued_for_deletion(), "Fora do campo, as correntes se abrem")


func _cleanup() -> void:
	_place(120)
	boss.start_attack("lanca")
	_step(1.0)
	check(is_instance_valid(boss.spear), "A lança voa")
	boss.reset_enemy()
	check(boss.mode == Former.Mode.DORMANT and boss.phase == 1 and boss.health == 720 and boss.spear == null, "Recomeçar limpa tudo")
	check(boss.ground.marks.is_empty() and boss.ground.names.is_empty() and boss.collision_layer == 4, "Sem marcas soltas no chão")
	boss.start_fight()
	boss.phase = 2
	boss.receive_hit(9999, senu.global_position)
	check(boss.mode == Former.Mode.DEFEAT, "A derrota segue o encontro de sempre")
	boss.confirm_defeat()
	check(boss.mode == Former.Mode.DEAD and boss.dead, "Derrota confirmada")
