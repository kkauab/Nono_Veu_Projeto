extends SceneTree
## As Irmãs do Eco: portas, entrada, golpes das duas metades, troca, queda e save.
## Sem --parte, este processo faz um grupo e abre outros dois ao lado, cada um com o seu save.
## Uma parte ou mais: -- --qa --parte=golpes,cortejo (portas, saidas, golpes, cortejo, eco, fim).

const SaveStore = preload("res://scripts/save/save_store.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Puzzles = preload("res://scripts/world/catacombs_puzzles.gd")
const Encounter = preload("res://scripts/world/sisters_encounter.gd")
const Sister = preload("res://scripts/actors/echo_sisters.gd")
const Echo = preload("res://scripts/actors/sister_echo.gd")
const Data = preload("res://scripts/actors/gatekeeper_attack_data.gd")
const TICK := 1.0 / 60.0
const SEED := 7
## Vida das duas metades (resources/bosses/echo_sisters_attacks.json).
const LIFE := 2700
const GROUPS := ["portas,golpes,cortejo", "saidas,eco", "fim"]

var checks := 0
var failures := 0
var session_dir := ""
var world: Node
var hero: SenuPlayer
var fight: Node
var sister: Sister
var told: Array[String] = []
## sisters_fixes_test.gd e sisters_path_test.gd herdam este apoio e trocam os grupos.
var groups: Array = GROUPS
var extra_save := {}
var report := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		_say("FALHOU: " + what)


func _say(line: String) -> void:
	told.append(line)
	print(line)


func _finish(status: String) -> void:
	if report != "":
		var file := FileAccess.open(report, FileAccess.WRITE)
		file.store_string(JSON.stringify({"status": status, "checks": checks, "failures": failures, "lines": told}))
		file.close()
	print("%s status=%s checks=%d failures=%d" % [get_script().resource_path.get_file().get_basename().to_upper(), status, checks, failures])
	quit(0 if failures == 0 and status == "ok" else 1)


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("Use -- --qa")
		quit(2)
		return
	session_dir = "user://qa/irmas_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	create_timer(220.0).timeout.connect(func(): _finish("tempo"))
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parte="):
			only = arg.trim_prefix("--parte=")
		if arg.begins_with("--relato="):
			report = arg.trim_prefix("--relato=")
	var helpers := {}
	if only == "":
		only = groups[0]
		for group: String in groups.slice(1):
			var path := ProjectSettings.globalize_path("%s/%s.json" % [session_dir, group.replace(",", "_")])
			helpers[path] = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--script", get_script().resource_path, "--", "--qa", "--parte=" + group, "--relato=" + path])
	if report == "":
		_data()
	for part in only.split(","):
		var before := Time.get_ticks_msec()
		var had := checks
		await call("_" + part)
		_check(checks > had, part + ": quebrou antes da primeira verificação")
		_say("%s: %.0f s, %d verificações, %d falhas até aqui" % [part, (Time.get_ticks_msec() - before) / 1000.0, checks - had, failures])
	for path: String in helpers:
		while OS.is_process_running(helpers[path]):
			await create_timer(.2).timeout
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if not got is Dictionary or got["status"] != "ok":
			_check(false, "o grupo %s acabou sem relato" % path.get_file())
		if got is Dictionary:
			checks += int(got["checks"])
			failures += int(got["failures"])
			print("
".join(PackedStringArray(got["lines"])))
	_finish("ok")


# ---------------------------------------------------------------- apoio

func _open(label: String, collected: Array, path := "") -> void:
	if is_instance_valid(world):
		world.queue_free()
		await process_frame
		await process_frame
	if path == "":
		path = "%s/%s.json" % [session_dir, label]
		var data := SaveStore.fresh_data()
		data["flags"]["boss"] = true
		data["flags"]["complete"] = true
		data["checkpoint"] = "well_rest"
		data["collected"] = [Plan.ID_E2, Plan.ID_TUMB_FREE] + collected
		data.merge(extra_save, true)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
	world = load("res://scenes/boot/main.tscn").instantiate()
	world.qa_save_path = path
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	world.store.path = path
	hero = world.player
	fight = Encounter.node(world)
	sister = fight.sister
	# Mesma luta em toda rodada.
	seed(SEED)
	if sister != null:
		sister.rng.seed = SEED


func _place(local: Vector2) -> void:
	hero.reset_at(Layout.iso(Plan.at(local)))
	hero.controls_enabled = true


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _until(done: Callable, limit: float) -> float:
	var spent := 0.0
	while not done.call() and spent < limit:
		await physics_frame
		spent += TICK
	return spent


func _doors(opened: bool) -> bool:
	for gate in [Puzzles.parts(world)["tomb_seal"], fight.west]:
		if gate.opened != opened or gate.get_node("Barrier").disabled != opened:
			return false
	return true


func _fighting() -> bool:
	return fight.state == Encounter.State.FIGHT


## Da sala vazia à luta, na revanche (3 s em vez de 12).
func _to_fight(at := Vector2(4.4, 43)) -> void:
	_place(at)
	await _until(_fighting, 4.0)


func _metric(from: Vector2, to: Vector2) -> float:
	return Data.metric(to - from).length()


## Daqui em diante o relógio dela anda à mão: rápido, sem ferir ninguém e sem depender do quadro.
func _by_hand() -> void:
	for node in [sister, hero, fight]:
		node.set_physics_process(false)
	hero.invulnerability_timer = 9999.0


func _drive(half: int, id: String, senu: Vector2, from: Vector2) -> void:
	hero.global_position = senu
	sister.global_position = from
	sister.echo.global_position = sister.place_around(senu, 70.0, .3)
	sister.half = half
	# O teste põe Senu de um lado para o outro: o salto não é passo e não entra na previsão.
	sister._pace = Vector2.ZERO
	sister._turn = 0.0
	sister._senu_was = Vector2.INF
	sister.cooldowns.clear()
	sister._rest(0.0)
	sister._cancel_attack()
	if id != "":
		sister.start_attack(id)


# ---------------------------------------------------------------- dados

func _data() -> void:
	var table: Dictionary = Data.load_data(Sister.TABLE)
	_check(int(table["health"]) == LIFE and int(table["swap_health"]) == LIFE / 2, "%d de vida, metade para cada irmã" % LIFE)
	for id: String in table["order"]:
		var def := Data.definition(id, Sister.TABLE)
		var steps: Array = def.get("beats", [0.0])
		for index in steps.size():
			var event := Echo.sheet().event_time(id, _event(index))
			var hit := Data.contact_time(def) + float(steps[index])
			_check(event > 0.0 and absf(event - hit) <= .05, "%s: a folha marca o contato %d perto do da tabela" % [id, index + 1])
			_check(Echo.frame_at(id, hit) == _hit_frame(id, index) and Echo.frame_at(id, hit - TICK) != _hit_frame(id, index), "%s: o quadro do contato %d começa no tique do dano" % [id, index + 1])
		_check(int(def["echo_damage"]) < int(def["damage"]), id + ": o eco fere menos")
		if int(def["phase"]) == 1:
			# O corpo e o eco acertam cada um uma vez; 135 é a vida cheia no nível 8.
			_check(3 * (int(def["damage"]) + int(def["echo_damage"])) < 135, id + ": três erros seguidos, com o eco, não matam quem está inteiro")
	_check(Data.load_data()["attacks"].size() == 9, "a tabela do Porteiro continua a dele")
	for clip in ["idle", "walk", "exausta", "stagger", "hurt", "intro", "transition", "defeat", "dead"] + table["order"]:
		_check(Echo.sheet().has_clip(clip) and Echo.sheet().clips[clip]["direcoes"].size() in [1, 8], clip + ": está na folha")


func _event(index: int) -> String:
	return "contato" if index == 0 else "contato_%d" % (index + 1)


func _hit_frame(id: String, index: int) -> int:
	return Echo.sheet().frame_index(id, Echo.sheet().event_time(id, _event(index)) + .001)


# ---------------------------------------------------------------- portas e entrada

func _portas() -> void:
	await _open("portas", [])
	_check(sister != null and sister.is_in_group("echo_sisters") and not sister.is_boss and sister.archetype == "irmas", "o corpo da verdadeira segue o contrato")
	_check(sister.echo.is_in_group("sister_echo") and not sister.echo.is_in_group("enemies"), "o eco fica fora dos inimigos")
	_check(not sister.is_in_group("enemies") and not Encounter.active(world) and not Encounter.won(world), "parada, ela não é alvo")
	_check(_doors(true), "as duas passagens começam abertas")
	# O teste segura o relógio do encontro para perguntar sem começar a luta.
	fight.set_physics_process(false)
	for spot in [Vector2(4, 28), Vector2(4, 33), Vector2(4, 36), Vector2(-3.2, 41), Vector2(-7, 41)]:
		_place(spot)
		_check(not fight._may_start(), "não fecha com Senu em %s" % spot)
	_place(Vector2(4, 38))
	_check(fight._may_start(), "fecha com Senu dentro da sala")
	hero.controls_enabled = false
	_check(not fight._may_start(), "não fecha sem o controle de Senu")
	hero.controls_enabled = true
	hero.dead = true
	_check(not fight._may_start(), "não fecha com Senu morto")
	hero.dead = false
	var sheut: Node = fight.Sheut.of(world)
	_check(sheut != null, "o Sheut existe neste save")
	if sheut != null:
		for name in ["SHADOW", "PROMISE"]:
			sheut.state = sheut.State[name]
			_check(not fight._may_start(), "não fecha com o Sheut em " + name)
		sheut.state = sheut.State.IDLE
	fight.set_physics_process(true)
	var spent := await _until(func(): return fight.state == Encounter.State.INTRO, 1.0)
	_check(spent < .1, "o gatilho responde na hora")
	await physics_frame
	await physics_frame
	_check(_doors(false), "as duas passagens fecham juntas")
	_check(Encounter.active(world) and Encounter.boss(world) == sister, "luta em curso, com a verdadeira à mão")
	_check(hero.controls_enabled, "no primeiro segundo Senu ainda anda")
	var first := [-1.0]
	var seen := {}
	sister.contact.connect(func(_id, real): if real: first[0] = 1.0)
	var clock := 0.0
	var locked := 0.0
	while first[0] < 0.0 and clock < 15.0:
		await physics_frame
		clock += TICK
		locked += 0.0 if hero.controls_enabled else TICK
		if fight.speaking != "":
			seen[fight._caption.text] = fight.speaking
	print("entrada: 1º contato em %.2f s, controle preso %.2f s, falas %d" % [clock, locked, seen.size()])
	_check(absf(clock - 12.3) < .35, "primeiro contato perto de 12,3 s")
	_check(seen.size() == 4, "quatro falas na entrada")
	_check(absf(locked - 9.3) < .4 and hero.controls_enabled, "controle preso só durante a subida e as falas")
	_check(Encounter.SEEN in world.store.data["collected"], "a primeira visita fica anotada")
	_place(Vector2(4, 28.5))
	spent = await _until(func(): return fight.state == Encounter.State.DORMANT, 2.0)
	await physics_frame
	await physics_frame
	_check(spent < 1.0 and _doors(true) and sister.health == LIFE, "fugir desfaz a luta e abre as portas (%.2f s)" % spent)
	first[0] = -1.0
	_place(Vector2(4, 38))
	clock = await _until(func(): return first[0] > 0.0, 5.0)
	_check(absf(clock - 3.0) < .25, "revanche: primeiro contato em 3 s (%.2f)" % clock)


# ---------------------------------------------------------------- toda saída abre

func _saidas() -> void:
	await _open("saidas", [Encounter.SEEN])
	for scene in ["entrada", "luta", "golpe", "desequilíbrio", "troca", "troca feita"]:
		world.store.data["coins"] = 30
		_place(Vector2(4.4, 43))
		hero.heal_full()
		await _until(func(): return fight.state == Encounter.State.INTRO, 1.0)
		if scene != "entrada":
			await _until(_fighting, 4.0)
		if scene in ["golpe", "desequilíbrio"]:
			await _until(func(): return sister.mode == Sister.Mode.ATTACK, 2.0)
		if scene == "desequilíbrio":
			sister.on_parried(true)
			_check(sister.mode == Sister.Mode.STAGGER and sister.beats.is_empty(), "aparar o linho a desequilibra e cala o eco")
		if scene.begins_with("troca"):
			sister.receive_hit(9999, hero.global_position)
			await _wait(.3 if scene == "troca" else 1.4)
			_check(fight.state == Encounter.State.SWAP and sister.who == ("tabes" if scene == "troca" else "sebat"), scene + ": no meio dela")
		hero.invulnerability_timer = 0.0
		hero.health = 1
		hero.receive_attack(500, hero.global_position + Vector2(10, 0), null, false)
		_check(hero.dead, scene + ": Senu cai")
		await _until(func(): return fight.state == Encounter.State.DORMANT, 1.0)
		await _wait(.1)
		_check(_doors(true) and not Encounter.active(world), scene + ": as portas abrem com a morte")
		_check(sister.health == LIFE and sister.half == 1 and sister.who == "tabes" and not sister.visible and sister.beats.is_empty(), scene + ": elas voltam ao começo")
		sister.receive_hit(9999, hero.global_position)
		_check(sister.health == LIFE and not Encounter.won(world), scene + ": um golpe atrasado não vence depois da morte")
		var shade: Node2D = load("res://scripts/world/death_shade.gd").node(world)
		_check(shade != null, scene + ": a sombra de Senu ficou")
		if shade != null:
			_check(fight.local_of(shade.position).distance_to(Plan.PUZZLE["tomb_ashore"]) < .1, scene + ": a sombra espera na frente do lacre")
		await _until(func(): return not world.respawning and not hero.dead, 4.0)
		await physics_frame
		_check(hero.controls_enabled, scene + ": o controle volta")
	await _to_fight()
	fight.set_physics_process(false)
	world._renew_enemies()
	await physics_frame
	await physics_frame
	_check(_doors(true) and fight.state == Encounter.State.DORMANT and not sister.is_in_group("enemies"), "renovar numa torre desfaz a luta")


# ---------------------------------------------------------------- golpes, com o relógio à mão

## Anda até o golpe acabar e devolve os contatos vistos.
func _play_out() -> Array:
	var seen := {}
	var ticks := 0
	while sister.mode == Sister.Mode.ATTACK and ticks < 900:
		for beat in sister.beats:
			if beat["landed"]:
				seen["%s/%d" % [beat["group"], roundi(beat["at"] * 600.0)]] = beat
		sister._physics_process(TICK)
		ticks += 1
	return seen.values()


func _golpes() -> void:
	await _open("golpes", [Encounter.SEEN])
	await _to_fight()
	_by_hand()
	var center := sister.arena
	var order: Array = sister.table["order"]
	# 1ª metade: com Senu parado, o par nunca aperta mais que 0,75 s.
	var closest := 9.0
	for id: String in ["linho", "cortejo", "po", "pranto"]:
		var pairs := 0
		for spot in 24:
			var senu: Vector2 = sister.into_arena(center + Data.ground(Vector2.from_angle(spot * 1.7) * (spot % 6) * 26.0))
			var from: Vector2 = sister.place_around(senu, [34.0, 58.0, 100.0, 140.0][spot % 4], spot * .9)
			_drive(1, id, senu, from)
			var hits := {}
			while sister.mode == Sister.Mode.ATTACK:
				for beat in sister.beats:
					var since: float = sister.clock - beat["at"]
					if beat["hurts"] and since >= 0.0 and since <= beat["active"] and not hits.has(beat["real"]) \
							and Data.contains_point(beat, senu - beat["origin"], beat["aim"], since, Sister.SENU_RADIUS):
						hits[beat["real"]] = sister.clock
				sister._physics_process(TICK)
			_check(hits.has(false), id + ": o eco acha quem fica parado")
			if hits.size() == 2:
				pairs += 1
				closest = minf(closest, hits[false] - hits[true])
		_check(pairs > 0, id + ": o par existe (%d de 24)" % pairs)
	print("menor distância entre os dois contatos: %.2f s" % closest)
	_check(closest >= .75, "o eco vem ao menos 0,75 s depois")
	# 2ª metade: o contorno é o molde exato do golpe, 0,70 s antes, e não fere.
	for id: String in order:
		for spot in 6:
			var senu: Vector2 = sister.into_arena(center + Data.ground(Vector2.from_angle(spot * 2.1) * spot * 22.0))
			_drive(2, id, senu, sister.place_around(senu, 60.0, spot * 1.3))
			var beats := _play_out()
			var real := beats.filter(func(beat): return beat["real"])
			var mold := beats.filter(func(beat): return not beat["real"])
			_check(real.size() == mold.size() and not real.is_empty(), "%s: um aviso por golpe (%d e %d)" % [id, mold.size(), real.size()])
			_check(mold.all(func(beat): return not beat["hurts"]), id + ": o eco de antes não fere")
			for beat in real:
				var twin := mold.filter(func(other): return other["origin"] == beat["origin"] and other["aim"] == beat["aim"] and other["shape"] == beat["shape"])
				_check(not twin.is_empty() and absf(beat["at"] - twin[0]["at"] - .7) < .001, id + ": mesmo lugar, mesma forma, 0,70 s depois")
				_check(beat["at"] - beat["show"] >= .6, id + ": o sinal cheio fica à vista")
	_quadros(center)
	# Sorteio: 200 golpes com Senu andando pela sala inteira.
	var far := 0.0
	var before := ""
	var count := {}
	for half in [1, 2]:
		_drive(half, "", center, sister.into_arena(center + Vector2(60, 0)))
		var done := 0
		var ticks := 0
		var goal := center
		var repeated := false
		while done < 100 and ticks < 60000:
			if ticks % 90 == 0:
				goal = Layout.iso(Plan.at(Vector2(sister.rng.randf_range(-2, 12), sister.rng.randf_range(35, 48))))
			hero.global_position = hero.global_position.move_toward(goal, 1.6)
			var was: int = sister._serial
			sister._physics_process(TICK)
			ticks += 1
			if sister._serial != was:
				done += 1
				var now: String = sister._attack["id"]
				repeated = repeated or now == before
				before = now
				count[now] = int(count.get(now, 0)) + 1
				_check(half == 2 or int(sister._attack["def"]["phase"]) == 1, "a 1ª metade só usa os quatro golpes dela")
			for body in [sister, sister.echo]:
				far = maxf(far, _metric(sister.arena, body.global_position))
		_check(done == 100, "cem golpes na metade %d (%d ticks)" % [half, ticks])
		_check(not repeated, "nunca o mesmo golpe duas vezes seguidas")
	print("200 golpes: %s; mais longe do centro: %.0f px" % [count, far])
	_check(far <= Sister.ARENA_RADIUS + .5, "ninguém sai do Selo")
	_check(count.size() == 6, "os seis golpes aparecem")


## O que está na tela em cada contato, e quanto a tinta cobre a verdadeira ou Senu na 2ª metade.
func _quadros(center: Vector2) -> void:
	var landed := []
	var note := func(id: String, real: bool): landed.append([id, real])
	sister.contact.connect(note)
	for half in [1, 2]:
		for id: String in sister.table["order"]:
			if int(Data.definition(id, Sister.TABLE)["phase"]) > half:
				continue
			var hits := {true: 0, false: 0}
			var both := 0
			var ticks := 0
			for spot in 8:
				var senu := center + Data.ground(Vector2.from_angle(spot * PI / 4.0) * 40.0)
				_drive(half, id, senu, sister.place_around(senu, 60.0, spot * 1.3))
				hits = {true: 0, false: 0}
				var before := {true: -1, false: -1}
				while sister.mode == Sister.Mode.ATTACK:
					landed.clear()
					sister._physics_process(TICK)
					if sister.mode != Sister.Mode.ATTACK:
						break
					for real: bool in [true, false]:
						var body: Echo.Figure = sister.figure if real else sister.echo.figure
						var now := Echo.frame_at(body.clip, body.time) if body.clip == id else -1
						if [id, real] in landed and (half == 2 or id != "nome"):
							var want := _hit_frame(id, hits[real])
							_check(now == want and before[real] != want, "%s, metade %d, %s: contato %d no quadro dele" % [id, half, "verdadeira" if real else "eco", hits[real] + 1])
							hits[real] += 1
							if real and half == 2:
								_check(not sister.echo.figure.visible, id + ": no golpe da verdadeira a tinta já escorreu")
						before[real] = now
					if half == 2:
						ticks += 1
						if sister.echo.figure.gone < .5 and sister._covered(sister.echo.global_position, sister.global_position) > .5:
							both += 1
			if half == 2:
				_say("%s: as duas se cobrem em %d de %d tiques" % [id, both, ticks])
				_check(both <= ticks * .04, id + ": as duas não viram uma mancha só")
	sister.contact.disconnect(note)


## O `cortejo` fere quem fica ou recua reto; sair de lado ou esquivar para o lado escapa.
func _cortejo() -> void:
	await _open("cortejo", [Encounter.SEEN])
	await _to_fight()
	_by_hand()
	var ways := {"parado": [0.0, 0.0], "recua andando": [80.0, 0.0], "recua correndo": [136.0, 0.0], "avança": [-80.0, 0.0]}
	for half in [1, 2]:
		for way: String in ways:
			var hits := [0, 0]
			var runs := 0
			for spot in 24:
				var senu: Vector2 = sister.arena + Data.ground(Vector2.from_angle(spot * 1.7) * (spot % 4) * 18.0)
				_drive(half, "cortejo", senu, sister.place_around(senu, 66.0 + (spot % 5) * 14.0, spot * .9))
				runs += 1
				while sister.mode == Sister.Mode.ATTACK and sister.clock < sister._attack["contact"] + .2:
					var a: Dictionary = sister._attack
					# Senu lê o golpe quando a linha trava; quem recua já vinha recuando.
					var off := Data.metric(hero.global_position - (a["to"] if half == 1 else a["echo_place"])).normalized()
					var step: Vector2 = off * ways[way][0] + (off.orthogonal() * ways[way][1] if a["locked"] else Vector2.ZERO)
					var goal := hero.global_position + Data.ground(step) * TICK
					if sister.signs.on_floor(goal):
						hero.global_position = goal
					sister._physics_process(TICK)
					for beat in sister.beats:
						if beat["real"] and beat["landed"] and sister.clock - beat["at"] < TICK:
							var off_line: Vector2 = hero.global_position - beat["origin"]
							hits[0] += 1 if Data.contains_point(beat, off_line, beat["aim"], 0.0, Sister.SENU_RADIUS) else 0
							var old: Dictionary = {"shape": {"kind": "line", "reach": 120, "width": 14}}
							hits[1] += 1 if Data.contains_point(old, off_line, beat["aim"], 0.0, Sister.SENU_RADIUS) else 0
				sister._cancel_attack()
			_say("cortejo, metade %d, %s: acerta %d de %d (linha de 120: %d)" % [half, way, hits[0], runs, hits[1]])
			if way == "recua correndo" and half == 2:
				# O aviso vem 1,25 s antes: quem corre desde o começo tem direito de escapar.
				pass
			else:
				_check(hits[0] >= runs * .9, "cortejo: %s é punido" % way)
	sister.rng.seed = 11
	for half in [1, 2]:
		for speed: float in [80.0, 136.0]:
			var plain := _round(half, speed, false)
			var dodged := _round(half, speed, true)
			_say("cortejo, metade %d, dando voltas a %d: acerta %d de 80; com esquiva, %d" % [half, speed, plain, dodged])
			_check(plain >= 20 and plain <= 48, "cortejo: dar voltas sem esquivar leva de 25 a 60%% (%d de 80, metade %d, passo %d)" % [plain, half, speed])
			_check(dodged <= 4, "cortejo: a esquiva escapa (%d de 80, metade %d, passo %d)" % [dodged, half, speed])


## 80 cortejos contra quem dá voltas na verdadeira, de 60 a 100 px, já embalado. Com `dodge`, ele
## sai de lado da linha com a esquiva (187,5 px/s por 0,32 s), já no fim do aviso. Só geometria.
func _round(half: int, speed: float, dodge: bool) -> int:
	var hits := 0
	for spot in 80:
		var hub: Vector2 = sister.arena + Data.ground(Vector2.from_angle(spot * 1.7) * (spot % 4) * 14.0)
		var turn := 1.0 if spot % 2 == 0 else -1.0
		_drive(half, "", sister.place_around(hub, 62.0 + (spot % 5) * 9.0, spot * .9), hub)
		sister.mode = Sister.Mode.FIGHT
		for step in 90:
			_circle(hub, speed * turn)
			sister._read_senu(TICK)
		sister.start_attack("cortejo")
		var hit := false
		while sister.mode == Sister.Mode.ATTACK and sister.clock < sister._attack["contact"] + .2:
			var left: float = sister._attack["contact"] - sister.clock
			if not dodge or left > .34:
				_circle(hub, speed * turn)
			elif left > .02:
				var line: Vector2 = sister._attack["aim"].normalized().orthogonal()
				var off := line.dot(Data.metric(hero.global_position - sister._attack["to"]))
				hero.global_position += Data.ground(line * (187.5 if off >= 0.0 else -187.5)) * TICK
			sister._physics_process(TICK)
			for beat in sister.beats:
				var since: float = sister.clock - beat["at"]
				if beat["real"] and since >= 0.0 and since <= beat["active"]:
					hit = hit or Data.contains_point(beat, hero.global_position - beat["origin"], beat["aim"], since, Sister.SENU_RADIUS)
		hits += 1 if hit else 0
		sister._cancel_attack()
	return hits


## Em oito direções, como no teclado.
func _circle(hub: Vector2, pace: float) -> void:
	var out := Data.metric(hero.global_position - hub)
	var way := out.normalized().orthogonal() * signf(pace)
	if out.length() > 100.0:
		way -= out.normalized() * .8
	elif out.length() < 60.0:
		way += out.normalized() * .8
	way = Data.metric(Vector2.from_angle(snappedf(Data.ground(way).angle(), PI / 4.0))).normalized()
	var goal := hero.global_position + Data.ground(way * absf(pace)) * TICK
	if sister.signs.on_floor(goal):
		hero.global_position = goal


# ---------------------------------------------------------------- o eco não é ninguém

func _eco() -> void:
	await _open("eco", [Encounter.SEEN])
	await _to_fight()
	sister.set_physics_process(false)
	hero.heal_full()
	var full: int = sister.health
	sister.global_position = sister.into_arena(hero.global_position + Data.ground(Vector2(120, 0)))
	sister.echo.global_position = hero.global_position + Vector2(-24, 0)
	hero.facing = Vector2.LEFT
	await _press("attack")
	_check(hero._hit_delay > 0.0 or hero.attack_timer > 0.0, "Senu golpeia")
	await _wait(.6)
	_check(sister.health == full, "a lâmina atravessa o eco")
	await _press("weapon_power")
	await _wait(.8)
	_check(sister.health == full and not sister.echo.has_node("GlyphStatus"), "Q e o selo não acham o eco")
	_check(not sister.echo.has_method("receive_hit"), "o eco não recebe golpe")
	# Aparar o eco só anula o golpe dele, mesmo com a verdadeira ao lado.
	sister.global_position = hero.global_position + Vector2(-30, 4)
	sister.start_attack("linho")
	var beat: Dictionary = sister.beats[0].duplicate()
	beat["real"] = false
	beat["origin"] = sister.echo.global_position
	beat["aim"] = Vector2.RIGHT
	beat["at"] = sister.clock
	beat["group"] = "teste"
	hero.invulnerability_timer = 0.0
	hero.facing = Vector2.LEFT
	hero.parry_timer = .2
	var whole: int = hero.health
	sister._strike(beat)
	_check(hero.parry_timer == 0.0 and hero.health == whole, "o golpe do eco pode ser aparado")
	_check(sister.health == full and sister.mode == Sister.Mode.ATTACK, "e a verdadeira nem sente")
	# A marca do Sheut: um golpe só, e só nela.
	sister._cancel_attack()
	sister._rest(9.0)
	sister.global_position = hero.global_position + Vector2(-26, 0)
	hero.invulnerability_timer = 99.0
	var losses := []
	for marked in [false, true, false]:
		if marked:
			sister.set_meta("sheut_mark_until", 1.0e9)
		await _wait(1.3)
		hero.facing = Vector2.LEFT
		var health: int = sister.health
		await _press("attack")
		await _wait(.5)
		losses.append(health - sister.health)
	print("dano sem marca, com marca e depois: %s" % [losses])
	_check(losses[0] > 0 and losses[1] == roundi(losses[0] * 1.5) and losses[2] == losses[0], "a marca vale um golpe, metade a mais")


func _press(action: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await physics_frame
		await physics_frame


# ---------------------------------------------------------------- troca, queda e save

func _fim() -> void:
	await _open("fim", [Encounter.SEEN])
	await _to_fight()
	await _until(func(): return sister.mode == Sister.Mode.ATTACK, 2.0)
	var halves := [0]
	sister.half_reached.connect(func(): halves[0] += 1)
	var tabes := sister.global_position
	var sebat := sister.echo.global_position
	sister.receive_hit(9999, hero.global_position)
	_check(sister.health == LIFE / 2 and sister.beats.is_empty() and fight.state == Encounter.State.SWAP, "um golpe enorme para na metade e abre a troca")
	hero.invulnerability_timer = 0.0
	var whole: int = hero.health
	await _wait(.6)
	sister.receive_hit(9999, hero.global_position)
	_check(sister.health == LIFE / 2, "durante a troca ela não perde vida")
	await _until(func(): return sister.who == "sebat", 2.0)
	_check(sister.phase == 2 and sister.echo.who == "tabes", "a real passa a ser Sebat")
	_check(sister.global_position.distance_to(sebat) < 1.0 and sister.echo.global_position.distance_to(tabes) < 1.0, "na tela cada irmã fica onde estava")
	await _until(_fighting, 8.0)
	_check(sister.half == 2 and halves[0] == 1 and hero.health == whole, "a troca acontece uma vez e não fere")
	await _until(func(): return sister.mode == Sister.Mode.ATTACK, 2.0)
	_check(sister._attack["id"] == "linho", "a 2ª metade abre com o linho")
	# Ela cai primeiro, com o golpe a um tique de acertar.
	hero.global_position = sister.global_position + Vector2(20, 10)
	await _until(func(): return sister.beats.any(func(beat): return beat["real"] and beat["at"] - sister.clock < .04), 4.0)
	hero.health = 1
	hero.invulnerability_timer = 0.0
	var nous := int(world.store.data["fragments"])
	sister.receive_hit(9999, hero.global_position)
	_check(sister.dead and sister.beats.is_empty() and not Encounter.active(world), "a queda desarma o golpe")
	await _wait(1.0)
	_check(not hero.dead and hero.health >= 1, "quem vence no último instante vive (vida %d)" % hero.health)
	_check(_doors(true), "as portas abrem em menos de 1 s")
	_check(Encounter.won(world) and int(world.store.data["fragments"]) == nous, "a vitória entra no estado; os Nous esperam a última fala")
	_check(not sister.is_in_group("enemies") and hero.controls_enabled, "Senu fica livre")
	hero.heal_full()
	await _until(func(): return int(world.store.data["fragments"]) > nous, 16.0)
	_check(int(world.store.data["fragments"]) == nous + 2 and fight.speaking == "" and fight._queue.is_empty(), "2 Nous depois da última fala")
	await process_frame
	var xp := int(world.store.data.get("xp", 0))
	var coins := int(world.store.data["coins"])
	for drop in world.actors.get_children():
		if drop.get("collector") != null and drop.get("kind") == "coin":
			coins += int(drop.value)
	_check(coins >= 60, "60 óbolos no chão ou no bolso (%d; XP %d)" % [coins, xp])
	await _until(func(): return fight.state == Encounter.State.DONE, 16.0)
	await process_frame
	await process_frame
	_check(fight.state == Encounter.State.DONE and get_nodes_in_group("echo_sisters").is_empty() and get_nodes_in_group("sister_echo").is_empty(), "os corpos se vão")
	_check(fight._caption.visible == false, "nenhuma fala sobra na tela")
	world._renew_enemies()
	await physics_frame
	_place(Vector2(4, 41))
	await _wait(.3)
	_check(get_nodes_in_group("echo_sisters").is_empty() and _doors(true) and Encounter.boss(world) == null, "meditar não as traz de volta")
	_check(world._persist_progress(), "a torre grava")
	var path: String = world.store.path
	nous = int(world.store.data["fragments"])
	await _open("", [], path)
	_check(Encounter.won(world) and fight.state == Encounter.State.DONE and get_nodes_in_group("echo_sisters").is_empty(), "a vitória volta do disco")
	_check(not world.store.collect(Encounter.NOUS, 2) and int(world.store.data["fragments"]) == nous, "o Nous é um só")
	_check(int(world.store.data["version"]) == 1, "o save continua na versão 1")
