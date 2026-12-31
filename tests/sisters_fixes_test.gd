extends "res://tests/sisters_test.gd"
## Os defeitos que as duas revisões da luta acharam, um teste para cada um.
## Mesmo uso de sisters_test.gd: -- --qa [--parte=lacre,borda] (ver `groups`).

const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const AimMark = preload("res://scripts/world/aim_mark.gd")
const Signs = preload("res://scripts/actors/sister_signs.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const Life = preload("res://scripts/world/catacombs_life.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const SOUNDS := ["aviso", "linho", "cortejo", "po", "pranto", "coro", "nome", "eco", "troca", "dano", "atravessa", "queda"]


## O mundo da bancada, com o relógio da irmã parado.
var bench: Node


func _init() -> void:
	groups = ["bancada,longe", "lacre,licao", "aviso,saida,legenda", "paga,sons,lance"]


func _data() -> void:
	pass


## As medidas à mão dividem um mundo só: carregar o Porto leva mais que cada uma delas.
func _bancada() -> void:
	for part in ["sinais", "cores", "defesa", "cripta", "coberto", "meio", "barra", "borda", "repete"]:
		var had := checks
		await call("_" + part)
		_check(checks > had, part + ": quebrou antes da primeira verificação")


func _bench() -> void:
	if is_instance_valid(bench) and bench == world:
		return
	await _open("bancada", [Encounter.SEEN])
	await _to_fight()
	_by_hand()
	bench = world


func _tower(id: String) -> Node2D:
	for item in get_nodes_in_group("interactables"):
		if str(item.get("item_id")) == id:
			return item
	return null


func _rest_at(id: String) -> bool:
	var tower := _tower(id)
	hero.reset_at(tower.global_position + Vector2(20, 10))
	hero.controls_enabled = true
	await _wait(.3)
	var ok: bool = world.activate(tower)
	world.hud.show_overlay("")
	paused = false
	await _wait(.4)
	return ok


# ---------------------------------------------------------------- 1: o lacre é das Duas Vozes

func _lacre() -> void:
	# Sem `cata_tumba_livre`, que é a marca dos saves de antes do lacre.
	var road := [Plan.ID_E2, Plan.ID_SHEUT, Plan.ID_SHORTCUT]
	extra_save = {"checkpoint": "lament_rest", "souls": ["sheut"], "collected": road}
	await _open("lacre", [])
	var seal: Node = fight._seal()
	for tower in ["lament_rest", "hub"]:
		_check(await _rest_at(tower), tower + ": a torre atende")
		_check(not seal.opened and not seal.get_node("Barrier").disabled, tower + ": meditar não abre o lacre")
	_place(Vector2(4, 28.9))
	for action in ["move_down", "move_left"]:
		Input.action_press(action)
	await _wait(2.5)
	for action in ["move_down", "move_left"]:
		Input.action_release(action)
	_check(fight.local_of(hero.global_position).y < 31.0 and fight.state == Encounter.State.DORMANT, "andando, Senu para no lacre")
	# Preso lá dentro sem o enigma, a luta que se desfaz abre só o que ela fechou.
	_place(Vector2(4, 38))
	await _until(func(): return fight.state == Encounter.State.INTRO, 1.0)
	fight.renew()
	_check(not seal.opened and fight.west.opened, "a luta desfeita só abre a corda que ela atou")
	await _open("", [], world.store.path)
	_check(not fight._seal().opened, "e o save recarregado continua lacrado")
	# Quem já venceu sem o enigma entra e sai.
	extra_save["defeated"] = [Encounter.WON]
	extra_save["collected"] = road + [Encounter.SEEN, Encounter.NOUS]
	await _open("vencida", [])
	await _wait(.2)
	_check(not Plan.ID_VOICES in world.store.data["collected"] and _doors(true), "vencedor sem as Duas Vozes acha as duas passagens abertas")
	await _rest_at("lament_rest")
	_check(_doors(true), "e meditar não o tranca")
	_check(Plan.objective(world.store.data["collected"], world.store.data["defeated"]) == "As vozes se calaram. A palavra da última porta não está aqui embaixo.", "o objetivo diz para onde ir")
	extra_save = {}


# ---------------------------------------------------------------- 2: nenhum canto cala as Irmãs

func _borda() -> void:
	await _bench()
	var spots := [Vector2(-1.5, 47)]
	for x in range(-3, 13, 2):
		for y in range(34, 49, 2):
			spots.append(Vector2(x, y))
	for half in [1, 2]:
		var worst := 0.0
		var where := Vector2.ZERO
		var tried := 0
		for spot: Vector2 in spots:
			var at := Layout.iso(Plan.at(spot))
			if not sister.signs.on_floor(at):
				continue
			tried += 1
			_drive(half, "", at, sister.arena)
			sister._rest(0.0)
			var from: float = sister.clock
			var last := from
			var gap := 0.0
			while sister.clock - from < 24.0:
				sister._physics_process(TICK)
				for beat in sister.beats:
					var since: float = sister.clock - beat["at"]
					if beat["hurts"] and since >= 0.0 and since <= beat["active"] and Data.contains_point(beat, at - beat["origin"], beat["aim"], since, Sister.SENU_RADIUS):
						gap = maxf(gap, sister.clock - last)
						last = sister.clock
			gap = maxf(gap, sister.clock - last)
			if gap > worst:
				worst = gap
				where = spot
		_say("borda, metade %d: %d pontos, maior silêncio %.1f s em %s" % [half, tried, worst, where])
		_check(tried > 30 and worst <= 8.0, "metade %d: em 8 s sempre há golpe que acerta ali" % half)


# ---------------------------------------------------------------- 7 e 9: o que se vê

func _sinais() -> void:
	await _bench()
	var covers := [sister.get_node_or_null("SenuPorTras"), sister.echo.get_node_or_null("SenuPorTras")]
	_check(not null in covers, "as duas figuras sabem mostrar Senu por trás")
	for cover in covers:
		var her: Node2D = cover.get_parent()
		hero.global_position = her.global_position + Vector2(0, -14)
		cover._process(TICK)
		_check(cover.visible, "Senu atrás ganha contorno")
		hero.global_position = her.global_position + Vector2(0, 14)
		cover._process(TICK)
		_check(not cover.visible, "Senu na frente, não")
	_check(sister.signs.z_index < hero.z_index, "o sinal fica no chão, por baixo de Senu")
	for path in ["res://scripts/actors/crypt_enemy.gd", "res://scripts/actors/sister_echo.gd"]:
		var code := FileAccess.get_file_as_string(path)
		var pattern := RegEx.create_from_string("[a-z0-9]+ [a-z_]+[(][^)]*sampler2D")
		_check(pattern.search(code) == null, path.get_file() + ": nenhuma função de shader recebe a textura do nó")


## As cores da defesa entre si e contra o que mais acende no chão, para quem vê todas as cores e para
## quem não vê. Onde a cor não chega, a forma separa: o dourado nunca é círculo, e o violeta é sempre
## um círculo grande de traço duplo.
func _cores() -> void:
	await _bench()
	var others := {"o Selo aceso": Color("9a86e0"), "a mira": AimMark.GOLD, "a mira em brasa": AimMark.EMBER, "a sombra presa": Sheut.NOTE}
	_check(Defense.DODGE.get_luminance() > others["o Selo aceso"].get_luminance() + .15, "o violeta do aviso é mais claro que o Selo aceso")
	var by_shape := []
	for eyes: String in EYES:
		var gap := _gap_seen(eyes, Defense.PARRY, Defense.DODGE)
		_say("%s, dourado e violeta: distância %.2f" % [eyes, gap])
		_check(gap > .2, "%s: dourado e violeta não se confundem" % eyes)
		for what: String in others:
			for tone: Array in [["dourado", Defense.PARRY], ["violeta", Defense.DODGE]]:
				gap = _gap_seen(eyes, tone[1], others[what])
				_say("%s, %s e %s: distância %.2f" % [eyes, tone[0], what, gap])
				if gap <= .2:
					by_shape.append("%s/%s/%s" % [eyes, tone[0], what])
	_say("separados só pela forma: %s" % [by_shape])
	for id: String in sister.table["order"]:
		var def := Data.definition(id, Sister.TABLE)
		var shape: Dictionary = def["shape"]
		var round_one: bool = shape["kind"] in ["disc", "ring"]
		_check(round_one != Defense.can_parry(def["parry"]), "%s: o que se apara não é círculo, e o que só se desvia é" % id)
		if round_one:
			_check(float(shape.get("radius", shape.get("reach", 0))) >= 30.0, id + ": círculo maior que a mira e que a sombra presa")


## A mesma regra nos outros mortos das Catacumbas: tudo ali se apara, então todo aviso é dourado, seja
## qual for a cor do corpo.
func _cripta() -> void:
	await _bench()
	var Crypt: GDScript = load("res://scripts/actors/crypt_enemy.gd")
	_check(Color(Crypt.ECHO_RIM, 1.0) == Defense.PARRY, "o eco do golpe tem fio dourado")
	var dead := get_nodes_in_group("crypt_enemies")
	var wrong := []
	for enemy: Node2D in dead:
		if not Color(enemy.warning_tone() * enemy.modulate, 1.0).is_equal_approx(Defense.PARRY):
			wrong.append(enemy.enemy_id)
		hero.invulnerability_timer = 0.0
		hero.attack_timer = 0.0
		hero.parry_timer = hero.parry_window
		hero.facing = Vector2.LEFT
		var whole: int = hero.health
		hero.receive_hit(9, hero.global_position + Vector2(-20, 0))
		if hero.health != whole or hero.parry_timer > 0.0:
			wrong.append(enemy.enemy_id + " (aparo)")
	hero.invulnerability_timer = 9999.0
	_say("cripta: %d mortos, fora da regra: %s" % [dead.size(), wrong])
	_check(dead.size() > 5 and wrong.is_empty(), "todo morto daqui avisa em dourado e se apara")


## Matrizes de Machado (2009), severidade completa.
const EYES := {
	"visão comum": [1, 0, 0, 0, 1, 0, 0, 0, 1],
	"deuteranopia": [.367322, .860646, -.227968, .280085, .672501, .047413, -.011820, .042940, .968881],
	"tritanopia": [1.255528, -.076749, -.178779, -.078411, .930809, .147602, .004733, .691367, .303900],
}


func _gap_seen(eyes: String, one: Color, other: Color) -> float:
	var seen: Array[Vector3] = []
	for tone: Color in [one, other]:
		var c := tone.srgb_to_linear()
		var m: Array = EYES[eyes]
		var out := Color(clampf(m[0] * c.r + m[1] * c.g + m[2] * c.b, 0, 1), clampf(m[3] * c.r + m[4] * c.g + m[5] * c.b, 0, 1), clampf(m[6] * c.r + m[7] * c.g + m[8] * c.b, 0, 1)).linear_to_srgb()
		seen.append(Vector3(out.r, out.g, out.b))
	return seen[0].distance_to(seen[1])


## A regra: a cor do sinal é a defesa que funciona. Cada golpe é aparado de verdade, da irmã e do eco.
func _defesa() -> void:
	await _bench()
	var results := []
	var hear := func(attacker: Node, result: int): results.append([attacker, result])
	hero.attack_resolved.connect(hear)
	var spot := sister.into_arena(sister.arena + Vector2(40, 0))
	var tried := 0
	for id: String in sister.table["order"]:
		var def := Data.definition(id, Sister.TABLE)
		var gold := Defense.can_parry(def["parry"])
		for half in range(int(def["phase"]), 3):
			for real: bool in ([true, false] if half == 1 else [true]):
				var name_of := "%s, metade %d, %s" % [id, half, "a verdadeira" if real else "o eco"]
				results.clear()
				_drive(half, id, spot, sister.arena)
				var seen := _defend(real, gold)
				var by: Node = sister if real else sister.echo
				var got: Array = results.filter(func(entry): return entry[0] == by).map(func(entry): return entry[1])
				# O `nome` inteiro gasta um contato só; no `coro`, cada batida é um.
				var due: int = def["beats"].size() if id == "coro" else 1
				var right: Array = [SenuPlayer.AttackResult.PARRIED, SenuPlayer.AttackResult.PERFECT_PARRY] if gold else [SenuPlayer.AttackResult.HIT]
				_check(got.size() == due and got.all(func(result): return result in right), "%s: %s (%s)" % [name_of, "apara-se" if gold else "não se apara", got])
				_check(seen["signs"] == [Defense.PARRY if gold else Defense.DODGE], name_of + ": todo sinal na cor da defesa")
				_check(seen["twice"] == [not gold], name_of + ": o traço duplo é só do que se desvia")
				_check(seen["glints"] == [Defense.PARRY if gold else Defense.DODGE], name_of + ": o brilho do corpo também")
				_check(seen["late"] <= Echo.Glint.SECONDS + TICK, "%s: o brilho é do começo do preparo (até %.2f s)" % [name_of, seen["late"]])
				# A verdadeira aparada se desequilibra, e o golpe do eco nem chega a aparecer.
				if half == 1 and not real:
					_check(seen["thick"] == [2.0, 1.0], name_of + ": o sinal do eco, que fere depois, é o mais fraco")
				tried += 1
	# No `cortejo` ela passa por Senu: encará-la tem de bastar, esteja ele perto ou longe.
	for half in [1, 2]:
		for real: bool in ([true, false] if half == 1 else [true]):
			var kept := []
			var far := [25, 40, 55, 70, 85, 100]
			for away: int in far:
				results.clear()
				_drive(half, "cortejo", sister.arena + Data.ground(Vector2(away, 0)), sister.arena)
				_defend(real, true)
				var by: Node = sister if real else sister.echo
				var got: Array = results.filter(func(entry): return entry[0] == by)
				if got.size() == 1 and got[0][1] != SenuPlayer.AttackResult.HIT:
					kept.append(away)
			_say("cortejo, metade %d, %s: aparado a %s px, de %s" % [half, "a verdadeira" if real else "o eco", kept, far])
			_check(kept == far, "cortejo, metade %d: quem encara e apara a tempo apara a qualquer distância" % half)
	hero.attack_resolved.disconnect(hear)
	hero.invulnerability_timer = 9999.0
	hero.health = hero.max_health
	_say("defesa: %d casos aparados de verdade" % tried)
	_check(tried == 14, "os seis golpes, nas metades em que existem, da irmã e do eco que fere")


## Leva o golpe até o fim com Senu dentro de cada sinal. O dourado é aparado no aperto, com a espera de
## um aparo ao outro; no violeta o aparo fica aberto o tempo todo, e mesmo assim não pega.
func _defend(real: bool, gold: bool) -> Dictionary:
	var out := {"signs": [], "twice": [], "glints": [], "thick": [0.0, 0.0], "late": 0.0}
	var her: Node2D = sister if real else sister.echo
	var pressed := {}
	hero.health = hero.max_health
	hero.parry_timer = 0.0
	hero.parry_cooldown_remaining = 0.0
	hero.attack_timer = 0.0
	for index in 600:
		if sister.mode != Sister.Mode.ATTACK:
			break
		var a: Dictionary = sister._attack
		hero.invulnerability_timer = 0.0
		for beat in sister.beats:
			if beat["hurts"] and beat["real"] != real and sister.clock >= beat["at"] - .05 and sister.clock <= beat["at"] + beat["active"]:
				hero.invulnerability_timer = 1.0
			if beat["hurts"] and beat["real"] == real and sister.clock >= beat["at"] - .08 and not pressed.has(beat["at"]):
				pressed[beat["at"]] = true
				# As três batidas do `coro` cobrem lados diferentes; os outros golpes já vêm a Senu parado.
				if beat["id"] == "coro":
					hero.global_position = beat["origin"] + Data.ground(beat["aim"]) * 34.0
				if gold:
					_press_parry(her)
		if not gold and hero.parry_timer <= .05:
			hero.parry_timer = 0.0
			hero.parry_cooldown_remaining = 0.0
			_press_parry(her)
		sister.health = LIFE
		sister._physics_process(TICK)
		hero.health = hero.max_health
		hero.parry_timer = maxf(0.0, hero.parry_timer - TICK)
		hero.parry_cooldown_remaining = maxf(0.0, hero.parry_cooldown_remaining - TICK)
		hero.attack_timer = 0.0
		for beat in sister.beats:
			var look := Signs.look_of(beat)
			for pair: Array in [["signs", "tone"], ["twice", "twice"]]:
				if not look[pair[1]] in out[pair[0]]:
					out[pair[0]].append(look[pair[1]])
			if beat["hurts"]:
				out["thick"][0 if beat["real"] else 1] = look["thick"]
		var glint: Echo.Glint = her.glint
		if glint.lit():
			if not glint.tone() in out["glints"]:
				out["glints"].append(glint.tone())
			out["late"] = maxf(out["late"], sister.clock - a["start" if real else "echo_start"])
	_check(not sister.glint.lit() and not sister.echo.glint.lit(), "acabado o golpe, nenhum brilho fica")
	return out


func _press_parry(her: Node2D) -> void:
	_check(hero.try_parry(), "o aparo sai a tempo")
	hero.facing = Data.metric(her.global_position - hero.global_position).normalized()


## Senu atrás de uma irmã: ela fica rala só no recorte dele.
func _coberto() -> void:
	await _bench()
	for her: Node2D in [sister, sister.echo]:
		var look := her.figure.material as ShaderMaterial
		hero.global_position = her.global_position + Vector2(0, -14)
		await process_frame
		await process_frame
		var box: Variant = look.get_shader_parameter("under_box")
		_check(her.figure.under and look.get_shader_parameter("under_on") == 1.0, "%s: rala sobre Senu" % her.name)
		var where := her.global_position + Vector2(box.x, box.y) if box is Vector4 else Vector2.INF
		_check(Rect2(where, Vector2(box.z, box.w)).grow(2).has_point(hero.global_position + Vector2(0, -20)), "%s: no lugar dele" % her.name)
		hero.global_position = her.global_position + Vector2(0, 14)
		await process_frame
		await process_frame
		_check(not her.figure.under and look.get_shader_parameter("under_on") == 0.0, "%s: inteira quando ele sai de trás" % her.name)


## A barra clareia com um sinal ou Senu por baixo, e volta.
func _barra() -> void:
	await _bench()
	var hud = world.hud
	var corner: Vector2 = world.world_to_ui(Vector2.ZERO)
	var zoom: Vector2 = world.world_to_ui(Vector2.ONE) - corner
	var under: Vector2 = (hud._offset + Vector2(480, 443) * hud._factor - corner) / zoom
	var far := under + Vector2(0, -900)
	for case: Array in [["nada", far, far, false], ["Senu", under + Vector2(0, 20), far, true], ["um sinal", far, under, true]]:
		_drive(1, "po", case[1], sister.arena)
		for beat in sister.beats:
			beat["origin"] = case[2]
			beat["show"] = -1.0
		hud._bar_alpha = 1.0
		hud._bar_hold = 0.0
		for index in 30:
			hud._tick_bar(TICK)
		_check(is_equal_approx(hud._bar_alpha, hud.BAR_FAINT if case[3] else 1.0), "barra com %s por baixo: %.2f" % [case[0], hud._bar_alpha])
	sister.beats.clear()
	hero.global_position = far
	for index in 60:
		hud._tick_bar(TICK)
	_check(hud._bar_alpha == 1.0, "sem nada por baixo, a barra volta")


## As falas da entrada, com Senu em volta das duas: nenhuma cobre cabeça.
func _legenda() -> void:
	await _open("legenda", [Encounter.SEEN])
	await _to_fight()
	_by_hand()
	fight.set_physics_process(false)
	var tried := 0
	var bad := []
	for line: Array in Encounter.Lines.INTRO:
		fight.speaking = line[0]
		fight._caption.text = line[1]
		for step in 48:
			var way: Vector2 = Vector2.from_angle(step * TAU / 12.0) * [16.0, 45.0, 80.0, 130.0][step / 12]
			hero.global_position = sister.global_position + Data.ground(way)
			fight._place_caption()
			tried += 1
			for head: Rect2 in fight.heads():
				if head.intersects(fight._caption.get_rect()):
					bad.append([line[1], way])
	_say("legenda: %d lugares, %d sobre uma cabeça %s" % [tried, bad.size(), bad.slice(0, 2)])
	_check(tried > 100 and bad.is_empty(), "a legenda não cobre cabeça nenhuma")


# ---------------------------------------------------------------- 3: meio eco

## O número do shader é o que se vê: a verdadeira em preparo bem mais sólida que o eco.
func _solidez() -> void:
	var code: String = load("res://scripts/actors/sister_echo.gd").SHADER
	var found := RegEx.create_from_string("c[.]a = mix[(]([.0-9]+), 1[.]0 - ([.0-9]+) [*] veil, solid[)]").search(code)
	_check(found != null, "a opacidade das duas está no shader")
	if found != null:
		var echo := float(found.get_string(1))
		var real := 1.0 - float(found.get_string(2))
		_say("em preparo: a verdadeira %.0f%%, o eco %.0f%%" % [real * 100.0, echo * 100.0])
		_check(real >= .8 and echo <= .45, "a verdadeira em preparo é claramente mais sólida que o eco")


func _meio() -> void:
	await _bench()
	_solidez()
	var spot := sister.into_arena(sister.arena + Vector2(40, 0))
	for half in [1, 2]:
		_drive(half, "linho", spot, sister.arena)
		var lost := []
		for moment in ["preparo", "contato", "exausta", "marcada", "marca gasta"]:
			if moment == "contato":
				while sister.clock < sister._attack["contact"] + .02:
					sister._physics_process(TICK)
			elif moment == "exausta":
				while sister.clock < sister._attack["contact"] + .6:
					sister._physics_process(TICK)
			elif moment == "marcada":
				sister._cancel_attack()
				sister.start_attack("linho")
				sister.set_meta("sheut_mark_until", 1.0e9 + half)
				sister._physics_process(TICK)
			elif moment == "marca gasta":
				var until: float = sister.clock + float(sister.table["firm"]) + .05
				sister.remove_meta("sheut_mark_until")
				while sister.clock < until:
					sister._physics_process(TICK)
				sister._cancel_attack()
				sister.start_attack("linho")
			sister.health = LIFE
			sister._physics_process(TICK)
			_check((sister.figure.veil > 0.0) == sister.half_there(), "%s, metade %d: o corpo mostra se está meio eco" % [moment, half])
			sister.receive_hit(100, hero.global_position)
			lost.append(LIFE - sister.health)
		_say("meio eco, metade %d: 100 de golpe tiram %s" % [half, lost])
		_check(lost == [50, 100, 100, 100, 50], "metade %d: metade no preparo, tudo depois do contato e com a marca" % half)
	sister._cancel_attack()
	sister.start_attack("linho")
	sister.on_parried(true)
	sister.health = LIFE
	sister.receive_hit(100, hero.global_position)
	_check(sister.mode == Sister.Mode.STAGGER and sister.health == LIFE - 100, "desequilibrada, recebe tudo")


# ---------------------------------------------------------------- 4 e 5: a lição da 2ª metade e a morte

func _licao() -> void:
	await _open("licao", [Encounter.SEEN])
	await _to_fight()
	await _wait(.2)
	hero.invulnerability_timer = 0.0
	hero.receive_attack(9999, sister.global_position, sister, false)
	await _wait(.1)
	_check(hero.dead and world.hud.message == Encounter.DEATH_WORDS[0], "1ª metade: %s" % world.hud.message)
	await _until(func(): return not world.respawning and not hero.dead, 5.0)
	await _to_fight()
	hero.invulnerability_timer = 99.0
	sister.receive_hit(9999, hero.global_position)
	await _until(func(): return fight.state == Encounter.State.FIGHT, 12.0)
	var pause := await _until(func(): return sister.mode == Sister.Mode.ATTACK, 3.0)
	var lead: float = sister._attack["lead"]
	_say("2ª metade: %.2f s de pausa, aviso de %.2f s" % [pause, lead])
	_check(pause >= 1.1 and pause < 1.5 and sister._attack["id"] == "linho" and is_equal_approx(lead, 1.2), "1,2 s de pausa e um linho de aviso longo")
	hero.health = 5
	hero.invulnerability_timer = 0.0
	hero.global_position = sister._attack["to"] + Vector2(12, 6)
	# Senu não sai do lugar: o golpe tem de acertar e deixá-lo de pé.
	await _until(func(): return hero.health < 5 or sister.mode == Sister.Mode.FIGHT, 6.0)
	_check(hero.health == 1 and not hero.dead, "o golpe-lição acerta e não mata (vida %d)" % hero.health)
	hero.invulnerability_timer = 99.0
	await _until(func(): return sister.mode == Sister.Mode.FIGHT, 4.0)
	await _until(func(): return sister.mode == Sister.Mode.ATTACK, 4.0)
	_check(is_equal_approx(sister._attack["lead"], .7), "do segundo em diante o aviso é o de sempre")
	hero.invulnerability_timer = 0.0
	hero.receive_attack(9999, sister.global_position, sister, false)
	await _wait(.1)
	_check(hero.dead and world.hud.message == Encounter.DEATH_WORDS[1], "2ª metade: %s" % world.hud.message)


# ---------------------------------------------------------------- 6: o aviso do Sheut

func _aviso() -> void:
	extra_save = {"souls": ["sheut"]}
	await _open("aviso", [Encounter.SEEN, Plan.ID_SHEUT])
	await _to_fight()
	hero.invulnerability_timer = 99.0
	var notice: Control = fight._notice
	await _until(func(): return fight.time >= 5.8, 7.0)
	_check(not notice.showing(), "antes de 6 s, nada")
	await _wait(.5)
	_check(notice.showing() and notice.key == "V", "aos 6 s vem o aviso do V")
	world.hud.toast("OUTRO AVISO", Color.WHITE, 1.0)
	await _wait(.3)
	_check(notice.showing() and world.hud.message == "OUTRO AVISO", "outro aviso não o corta")
	var sheut: Node = Sheut.of(world)
	sheut.cooldown = .5
	_check(not notice.showing(), "com a sombra recarregando, some")
	await _wait(.7)
	_check(notice.showing(), "e volta com ela")
	# Em cada quadro de quatro segundos de luta: nem sinal que fere, nem Senu, por baixo dele.
	var frames := 0
	var over := 0
	for index in 240:
		await physics_frame
		if notice.showing():
			frames += 1
			var area: Rect2 = notice.area()
			if sister.signs.touches(area, true) or area.intersects(Rect2(hero.global_position + Vector2(-12, -58), Vector2(24, 58))):
				over += 1
	_say("aviso do V: %d de %d quadros sobre um sinal ou Senu" % [over, frames])
	_check(frames > 60 and over <= frames * .1, "não cobre o sinal nem Senu")
	sister.global_position = sister.into_arena(hero.global_position + Vector2(50, 0))
	sheut._mark(sister)
	await _wait(.1)
	_check(world.store.data["flags"].get(Encounter.HINT_FLAG, false) and not notice.showing(), "prendeu a sombra: o aviso some")
	sheut.cooldown = 0.0
	await _wait(.1)
	_check(sheut.refusal() == "" and not notice.showing(), "e não volta")
	_check(world._persist_progress(), "a torre grava")
	await _open("", [], world.store.path)
	await _to_fight()
	hero.invulnerability_timer = 99.0
	await _until(func(): return fight.time >= 6.6, 8.0)
	_check(_fighting() and not fight._notice.showing(), "quem já sabe não vê de novo")
	extra_save = {}


# ---------------------------------------------------------------- 10: nenhum golpe domina

func _repete() -> void:
	await _bench()
	# Quem luta: colado, a meia distância ou indo e vindo. À parte, quem fica a luta toda longe, fora
	# da área delas: só dois golpes da 1ª metade chegam lá, e a borda segura vale mais que a variedade.
	for ways: Array in [[30.0], [90.0], [30.0, 90.0, 200.0], [200.0]]:
		var worst := 0.0
		var what := ""
		for luta in 6:
			sister._used.clear()
			sister._last = ""
			var count := {}
			for half in [1, 2]:
				_drive(half, "", sister.arena, sister.arena)
				var done := 0
				while done < 12:
					hero.global_position = sister.global_position + Data.ground(Vector2.from_angle(luta) * ways[done % ways.size()])
					sister._senu_was = Vector2.INF
					var was: int = sister._serial
					sister._physics_process(TICK)
					if sister._serial != was:
						done += 1
						count[sister._attack["id"]] = int(count.get(sister._attack["id"], 0)) + 1
			for id: String in count:
				if count[id] / 24.0 > worst:
					worst = count[id] / 24.0
					what = id
		_say("6 lutas de 24 golpes a %s px: o mais repetido chega a %.0f%% (%s)" % [ways, worst * 100.0, what])
		_check(worst <= (.5 if ways == [200.0] else .35), "nenhum golpe passa de 35%% numa luta (a %s px)" % [ways])


# ---------------------------------------------------------------- 12: entrada, paga e legenda

func _paga() -> void:
	await _open("paga", [Encounter.SEEN])
	await _to_fight()
	hero.invulnerability_timer = 99.0
	_check(not sister.struck, "a barra espera o primeiro golpe")
	await _until(func(): return sister.mode == Sister.Mode.ATTACK and sister.clock > sister._attack["contact"], 4.0)
	_check(sister.struck, "e aparece com ele")
	sister.receive_hit(9999, hero.global_position)
	await _until(func(): return sister.half == 2 and _fighting(), 12.0)
	await _until(func(): return sister.mode == Sister.Mode.ATTACK, 3.0)
	var nous := int(world.store.data["fragments"])
	var xp := int(world.store.data.get("xp", 0))
	sister.receive_hit(9999, hero.global_position)
	var early := false
	var hidden := false
	var clock := 0.0
	while fight._owed and clock < 20.0:
		await physics_frame
		clock += TICK
		if fight._owed:
			early = early or int(world.store.data["fragments"]) != nous or int(world.store.data.get("xp", 0)) != xp
		if fight.speaking != "" and not hidden:
			hidden = true
			_check(fight._layer.visible, "a fala aparece")
			world.hud.show_overlay("pause")
			await process_frame
			await process_frame
			_check(not fight._layer.visible, "com o caderno aberto, a legenda some")
			world.hud.show_overlay("")
			paused = false
			await process_frame
			await process_frame
			_check(fight._layer.visible, "e volta quando ele fecha")
	_check(hidden and not early and clock > 3.0, "nem Nous nem XP antes da última fala (%.1f s)" % clock)
	_check(int(world.store.data["fragments"]) == nous + 2, "2 Nous depois dela")
	# Enquanto o aviso da paga está na tela, nada de experiência nem de nível no lugar dele.
	var paid: String = world.hud.message
	var held := 0.0
	while world.hud.message == paid and world.hud.message_time > 0.0 and held < 6.0:
		early = early or int(world.store.data.get("xp", 0)) != xp
		await physics_frame
		held += TICK
	_say("aviso da paga: %.1f s na tela" % held)
	_check(not early, "o XP espera por ele")
	_check(paid.contains("+2 Nous") and held >= Encounter.PAID_SECONDS - .3, "o aviso da paga fica o tempo inteiro")
	# Vem em vários orbes, um depois do outro.
	var whole := xp + int(Encounter.Economy.reward_for(Encounter.WON, "irmas", false)["xp"])
	await _until(func(): return int(world.store.data.get("xp", 0)) >= whole, 5.0)
	_check(int(world.store.data.get("xp", 0)) == whole, "e depois dele vem o XP, inteiro")


## Quem sai antes da última fala recebe na hora, e só uma vez.
func _saida() -> void:
	await _open("paga_saida", [Encounter.SEEN])
	await _to_fight()
	hero.invulnerability_timer = 99.0
	sister.receive_hit(9999, hero.global_position)
	await _until(func(): return sister.half == 2 and _fighting(), 12.0)
	sister.receive_hit(9999, hero.global_position)
	await _wait(1.2)
	var nous := int(world.store.data["fragments"])
	_place(Vector2(4, 28.5))
	await _wait(.2)
	_check(int(world.store.data["fragments"]) == nous + 2, "sair da sala paga na hora")
	await _until(func(): return fight.state == Encounter.State.DONE, 18.0)
	_check(int(world.store.data["fragments"]) == nous + 2, "e não paga duas vezes")


# ---------------------------------------------------------------- 11: os sons

func _sons() -> void:
	await _open("sons", [Encounter.SEEN])
	await _to_fight()
	for sound: String in SOUNDS:
		_check(ResourceLoader.exists(Sister.CRIES % sound) and load(Sister.CRIES % sound) is AudioStream, sound + ": o arquivo carrega")
		_check(Sister.cry(sister, sound, sister.global_position, 0.0, 1.0), sound + ": toca")
	_check(not Sister.cry(sister, "nao_existe", sister.global_position, 0.0, 1.0), "sem arquivo, quem chama toca o som de antes")
	_check(Sister._tone("tabes") < 1.0 and Sister._tone("sebat") > 1.0, "Tabes grave, Sebat aguda")
	var pool: Node = Sfx.pool_for(sister)
	hero.invulnerability_timer = 99.0
	sister._cancel_attack()
	sister._rest(9.0)
	for index in 6:
		sister._hurt_visual = 0.0
		sister.receive_hit(1, hero.global_position)
	var hurt := _voices(pool, "dano").map(func(voice): return voice.pitch_scale)
	_check(hurt.size() >= 6 and hurt.max() - hurt.min() > .005 and hurt.min() >= .82 and hurt.max() <= 1.06, "o dano varia de altura (%s)" % [hurt])
	sister.receive_hit(9999, hero.global_position)
	await physics_frame
	var swap := _voices(pool, "troca")
	_check(swap.any(func(voice): return voice.playing and voice.pitch_scale == 1.0 and voice.volume_db == 0.0), "a troca toca em altura 1,0 e a 0 dB")


func _voices(pool: Node, sound: String) -> Array:
	return pool._positional.filter(func(voice): return voice.stream != null and voice.stream.resource_path == Sister.CRIES % sound)


# ---------------------------------------------------------------- 14: morrer lançando a sombra, e o custo

func _lance() -> void:
	extra_save = {"souls": ["sheut"]}
	await _open("lance", [Encounter.SEEN, Plan.ID_SHEUT])
	await _to_fight()
	_check(Sheut.release(world) and not hero.controls_enabled, "o lançamento prende o corpo um instante")
	hero.invulnerability_timer = 0.0
	hero.receive_attack(9999, sister.global_position, sister, false)
	_check(hero.dead, "e Senu cai no meio dele")
	await _until(func(): return not world.respawning and not hero.dead, 5.0)
	await physics_frame
	var from: Vector2 = hero.global_position
	Input.action_press("move_right")
	await _wait(.5)
	Input.action_release("move_right")
	_check(hero.controls_enabled and hero.global_position.distance_to(from) > 15.0, "ao renascer, ele anda")
	extra_save = {}


func _longe() -> void:
	await _open("longe", [])
	hero.reset_at(Layout.iso(Layout.MARKERS["hub_spawn"]))
	# No primeiro segundo o encontro ainda procura a sombra de uma morte antiga.
	await _wait(1.6)
	var clock: float = fight.time
	await _wait(.5)
	_check(fight.time == clock, "do Porto, o encontro nem conta o tempo")
	_check(not sister.is_physics_processing() and not sister.signs.is_processing(), "nem a irmã nem o chão dela trabalham")
	var life: Node = Life.of(world)
	# Tempo em µs muda com a carga da máquina. A conta é por comparação: levas curtas do encontro
	# alternadas com levas de um trabalho fixo, e de cada um vale a mais rápida.
	var jobs := [fight._physics_process.bind(0.0), life._process.bind(0.0)]
	var idle := jobs.map(_weigh)
	# O mesmo trabalho com Senu dentro das Catacumbas, sem a saída que o poupa: é o custo a pegar.
	hero.global_position = Layout.iso(Plan.at(Vector2(4, 28)))
	life._process(0.0)
	var busy := jobs.map(_weigh)
	for index in 2:
		var title: String = [fight.name, life.name][index]
		_say("custo, %s: no Porto %.2f vezes o trabalho fixo, na sala %.2f" % [title, idle[index], busy[index]])
		_check(idle[index] < COST_LIMIT, "%s: custo desprezível no Porto" % title)
		_check(busy[index] > COST_LIMIT, "%s: a medida pega o custo cheio" % title)


## Vezes o trabalho fixo (_fixed).
const COST_LIMIT := 3.0

func _weigh(work: Callable) -> float:
	var best := [INF, INF]
	for batch in 300:
		for pick in 2:
			var job: Callable = [work, _fixed][pick]
			var began := Time.get_ticks_usec()
			for index in 50:
				job.call()
			best[pick] = minf(best[pick], Time.get_ticks_usec() - began)
	return best[0] / maxf(best[1], 1.0)


func _fixed() -> float:
	var sum := 0.0
	for index in 20:
		sum += sqrt(float(index))
	return sum
