extends VeilEnemy
## A verdadeira das Irmãs do Eco: golpes, eco, vida e chão. Quando a luta começa, para ou acaba é
## com scripts/world/sisters_encounter.gd; os números, com resources/bosses/echo_sisters_attacks.json.
##
## Tudo corre num relógio só (`clock`), que para no congelamento do acerto. Um golpe vira uma lista
## de contatos (`beats`), e tanto o desenho no chão quanto o dano leem dela: o que se vê é o que fere.
## 1ª metade: o eco fere depois da verdadeira. 2ª: ele faz o golpe inteiro antes, só em contorno.

const Data = preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Echo = preload("res://scripts/actors/sister_echo.gd")
const Signs = preload("res://scripts/actors/sister_signs.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const BREATH = preload("res://assets/audio/sfx/gatekeeper_breath.wav")
const BELL = preload("res://assets/audio/sfx/gatekeeper_bell.wav")
const TABLE := "res://resources/bosses/echo_sisters_attacks.json"
## Os sons delas (tools/audio/build_sisters.py). Sem o arquivo, toca o som emprestado de antes.
const CRIES := "res://assets/audio/bosses/irmas/irmas_%s.wav"
const SENU_RADIUS := 6.0
const ARENA_RADIUS := 150.0
## Deslize da verdadeira no começo da preparação e avanço do `cortejo` em volta do contato.
const GLIDE := .35
## 2ª metade: o deslize termina este tanto antes do contato, quando a tinta já saiu do lugar.
const SETTLE := .33
## Dado o aviso, o eco espera MELT_AFTER e escorre em MELT; volta em GATHER, ao lado dela.
const MELT_AFTER := .06
const MELT := .16
const GATHER := .3
## Distância em que o eco acompanha a verdadeira (px métricos).
const BESIDE := 64.0
## Entre o fim do golpe e o cansaço, e na volta: os braços caem em vez de trocar de lugar num quadro.
const SAG := .11
const SAG_POSE := 1.1
## Folga da soma dos tiques, a mesma da folha: o dano e o desenho do contato caem juntos.
const EVEN := .0001
const RUSH := Vector2(-.10, .05)
const ECHO_SPEED := 260.0
const STAGGER := 1.29
const STAGGER_PRECISE := 1.7
const PRINT_GAP := 14.9
const SHEUT_MARK := "sheut_mark_until"
## Passo mais largo que ela sabe prever (px métricos por segundo): o de Senu correndo.
const PACE := 136.0
## Quantas vezes seguidas ela só anda antes de ter de golpear.
const WALKS := 2

enum Mode { DORMANT, RISING, FIGHT, ATTACK, STAGGER, HELD, DOWN }

signal half_reached
signal fallen
signal attack_started(id: String)
signal contact(id: String, real: bool)

var hit_radius := 18.0
var mode: Mode = Mode.DORMANT
var half := 1
## A metade como o HUD e sisters_link.gd a leem: 2 quando a real já é Sebat.
var phase: int:
	get: return 2 if who == "sebat" else 1
## Já saiu um golpe nesta luta: a barra do HUD espera por ele.
var struck: bool:
	get: return not _used.is_empty()
var who := "tabes"
var echo: Echo
var signs: Signs
var figure: Echo.Figure
var glint: Echo.Glint
var arena := Vector2.ZERO
var clock := 0.0
var beats: Array[Dictionary] = []
var cooldowns := {}
var rng := RandomNumberGenerator.new()
var table: Dictionary
## O encontro pede o primeiro golpe pelo nome.
var opening := ""

var _attack := {}
var _last := ""
## Quantas vezes cada golpe já saiu nesta luta.
var _used := {}
var _walks := 0
## O golpe que ensina a regra da 2ª metade: aviso mais longo, e não mata.
var _lesson := false
## Até quando a sombra de Senu a segura inteira, e a marca que já contou.
var _firm_until := 0.0
var _mark_seen := 0.0
## O passo de Senu, amaciado: o `cortejo` corta o caminho de quem não para.
var _pace := Vector2.ZERO
var _turn := 0.0
var _senu_was := Vector2.INF
var _serial := 0
var _spent := {}
var _gap := 0.0
var _walk_left := 0.0
var _echo_busy := false
var _beside_angle := 0.0
var _narration := ["idle", 0.0]
var _printed := 0.0
var _swing := -1.0
var _facing_to := Vector2.DOWN


func _ready() -> void:
	archetype = "irmas"
	super._ready()
	table = Data.load_data(TABLE)
	max_health = int(table["health"])
	health = max_health
	collision_mask = 1
	set_meta("owns_attack_audio", true)
	add_to_group("echo_sisters")
	rng.randomize()
	figure = Echo.Figure.new()
	figure.who = who
	add_child(figure)
	add_child(Echo.Cover.new())
	glint = Echo.Glint.new()
	add_child(glint)
	echo = Echo.new()
	get_parent().add_child.call_deferred(echo)
	reset_enemy()


# ---------------------------------------------------------------- pedidos do encontro

func reset_enemy() -> void:
	_cancel_attack()
	mode = Mode.DORMANT
	state = State.WAIT
	half = 1
	who = "tabes"
	health = max_health
	dead = false
	freeze = 0.0
	opening = ""
	_last = ""
	_gap = 0.0
	_hurt_visual = 0.0
	_used.clear()
	_walks = 0
	_lesson = false
	_pace = Vector2.ZERO
	_turn = 0.0
	_senu_was = Vector2.INF
	cooldowns.clear()
	move_speed = float(table["speed"][0])
	_clear_status()
	_enlist(false)
	visible = false
	if is_instance_valid(echo):
		echo.who = "sebat"
		echo.visible = false
		if echo.figure != null:
			echo.figure.set_gone(0.0)
	if is_instance_valid(signs):
		signs.wipe()
	_dress(1.0)
	if figure != null:
		figure.set_veil(0.0)
	# Parada, ela não gasta quadro nenhum.
	set_physics_process(false)


## Sobem do chão nos dois pontos; ainda sem corpo.
func rise(at: Vector2, echo_at: Vector2) -> void:
	set_physics_process(true)
	mode = Mode.RISING
	global_position = at
	echo.global_position = echo_at
	visible = true
	echo.visible = true
	figure.modulate.a = 0.0
	echo.figure.modulate.a = 0.0
	facing = _toward(at, target.global_position)
	perform("intro")


func start_fight(first := "") -> void:
	set_physics_process(true)
	mode = Mode.FIGHT
	state = State.CHASE
	opening = first
	figure.modulate.a = 1.0
	echo.figure.modulate.a = 1.0
	_gap = 0.0
	_enlist(true)


## Clipe sem golpe (subida, troca, queda), contado a partir de agora.
func perform(clip: String) -> void:
	_narration = [clip, clock]


## Metade da luta: a sombra já correu. Os nós trocam de lugar e de cor, e na tela cada irmã fica
## onde estava; só muda qual delas é real.
func trade_places() -> void:
	var here := global_position
	global_position = echo.global_position
	echo.global_position = here
	var name_now := who
	who = echo.who
	echo.who = name_now
	facing = _toward(global_position, echo.global_position)
	_dress(1.0)
	_printed = 0.0


func start_second_half() -> void:
	half = 2
	move_speed = float(table["speed"][1])
	cooldowns.clear()
	_last = ""
	start_fight("linho")
	# A regra acaba de se inverter: um respiro, e o primeiro golpe só a mostra.
	_gap = float(table["second_pause"])
	_lesson = true


## A mistura entre tinta e corpo na troca (0 a 1).
func blend(solid: float) -> void:
	figure.solid = solid
	echo.figure.solid = 1.0 - solid


func _dress(solid: float) -> void:
	if figure != null:
		figure.who = who
		figure.solid = solid
	if is_instance_valid(echo) and echo.figure != null:
		echo.figure.who = echo.who
		echo.figure.solid = 1.0 - solid


## Só com a luta de pé ela é um corpo: antes e depois a lâmina, a mira e o Sheut não a acham.
func _enlist(value: bool) -> void:
	collision_layer = 4 if value else 0
	if value:
		add_to_group("enemies")
	else:
		remove_from_group("enemies")


func _clear_status() -> void:
	var status := get_node_or_null("GlyphStatus")
	if status != null:
		# Pode ser o próprio tique da queimadura que chamou: só esvazia, ele some sozinho.
		status._restore_speed()
		status.burn_left = 0
		status.slow_left = 0.0
	if has_meta(SHEUT_MARK):
		remove_meta(SHEUT_MARK)
	_firm_until = 0.0


# ---------------------------------------------------------------- relógio

func _physics_process(delta: float) -> void:
	if freeze > 0.0:
		var held := minf(freeze, delta)
		freeze -= held
		delta -= held
		if delta <= .00001:
			return
	if mode == Mode.DORMANT or not is_instance_valid(target) or not is_instance_valid(echo):
		return
	clock += delta
	_hurt_visual = maxf(0.0, _hurt_visual - delta)
	_read_senu(delta)
	var soft := half_there()
	figure.set_flash((.4 if soft else .85) if _hurt_visual > .12 else 0.0)
	# Vem aos poucos com o aviso e some de uma vez no contato.
	figure.set_veil(move_toward(figure.veil, 1.0, delta / .12) if soft else 0.0)
	if mode in [Mode.FIGHT, Mode.ATTACK, Mode.STAGGER] and not bool(target.get("dead")):
		for id in cooldowns:
			cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
		_facing_to = _toward(global_position, target.global_position)
		var before := global_position
		_animation_moving = false
		match mode:
			Mode.FIGHT:
				_decide(delta)
			Mode.ATTACK:
				_advance()
			Mode.STAGGER:
				state = State.STAGGER
				_gap -= delta
				if _gap <= 0.0:
					_rest(.25)
		_tread(before)
		_move_echo(delta)
		_cut_through_echo()
		# Quem passa por dentro de Senu no deslize não o empurra.
		if mode != Mode.HELD and mode != Mode.DOWN:
			collision_layer = 4 if _gap_to_senu() > 13.0 else 0
	_melt_echo(delta)
	_show()
	if is_instance_valid(signs):
		signs.queue_redraw()


## "Meio eco": do aviso ao contato ela ainda não está inteira ali, e a lâmina só tira metade. A
## sombra de Senu presa nela (Sheut) a segura inteira enquanto dura a marca, mesmo já gasta.
func half_there() -> bool:
	return mode == Mode.ATTACK and clock < _attack["contact"] - EVEN and clock >= _firm_until


func _read_senu(delta: float) -> void:
	if has_meta(SHEUT_MARK) and float(get_meta(SHEUT_MARK)) != _mark_seen:
		_mark_seen = float(get_meta(SHEUT_MARK))
		_firm_until = clock + float(table["firm"])
	if _senu_was != Vector2.INF:
		var step := (Data.metric(target.global_position - _senu_was) / delta).limit_length(PACE)
		var was := _pace
		_pace = _pace.lerp(step, 1.0 - exp(-delta / .12))
		var turning := clampf(was.angle_to(_pace) / delta, -4.0, 4.0) if minf(was.length(), _pace.length()) > 30.0 else 0.0
		_turn = lerpf(_turn, turning, 1.0 - exp(-delta / .6))
	_senu_was = target.global_position


func _toward(from: Vector2, to: Vector2) -> Vector2:
	var way := Data.metric(to - from)
	return way.normalized() if way.length() > .5 else Vector2.DOWN


func _gap_to_senu() -> float:
	return Data.metric(target.global_position - global_position).length()


func in_arena(point: Vector2) -> bool:
	return Data.metric(point - arena).length() <= ARENA_RADIUS


func into_arena(point: Vector2) -> Vector2:
	return arena + Data.ground(Data.metric(point - arena).limit_length(ARENA_RADIUS - .5))


## Lugar a `far` px de `center`, no ângulo pedido ou, girando de 30 em 30 graus, no primeiro que
## couber na arena. Com Senu longe demais do Selo, o ponto da arena mais perto dele.
func place_around(center: Vector2, far: float, angle: float) -> Vector2:
	for turn in 7:
		for side: int in [1, -1]:
			var spot := center + Data.ground(Vector2.from_angle(angle + side * turn * PI / 6.0) * far)
			if in_arena(spot):
				return spot
	return into_arena(center)


func _rest(seconds: float) -> void:
	mode = Mode.FIGHT
	state = State.RECOVER
	_gap = seconds
	_walk_left = 0.0


func _decide(delta: float) -> void:
	facing = _facing_to
	_gap -= delta
	if _gap > 0.0:
		return
	if opening != "":
		var first := opening
		opening = ""
		start_attack(first, true)
		return
	state = State.CHASE
	if _walk_left <= 0.0:
		var gap := _gap_to_senu()
		var pick := choose(gap)
		if pick != "":
			_walks = 0
			start_attack(pick, pick == "linho" and gap > float(table["ranges"]["near"]))
			return
		_walks += 1
		_walk_left = .8
	_walk_left -= delta
	if _gap_to_senu() < float(table["ranges"]["near"]) - 10.0:
		_walk_left = 0.0
		return
	var slow := move_speed
	global_position = into_arena(global_position + Data.ground(_facing_to) * slow * delta)
	_animation_moving = true


## O golpe `id` pode acertar Senu de onde os dois estão? A sala é maior que o Selo, e ele anda nela
## toda; `po`, `cortejo` e `nome` vão até ele em qualquer canto.
func reaches(id: String, distance: float) -> bool:
	var out := Data.metric(target.global_position - into_arena(target.global_position)).length()
	match id:
		"linho":
			if half == 1:
				return distance <= float(table["ranges"]["near"]) or (distance <= 170.0 and out <= 30.0)
			return out <= 56.0
		"coro":
			return out <= 56.0
		"pranto":
			return (distance if half == 1 else out) <= 124.0
	return true


## Sorteio com pesos por distância, sem repetir o último; "" quer dizer andar até Senu. Nenhum
## golpe passa de `share` da luta enquanto outro puder sair no lugar dele.
func choose(distance: float) -> String:
	var band := "near" if distance <= float(table["ranges"]["near"]) else ("mid" if distance <= float(table["ranges"]["mid"]) else "far")
	var pool := {}
	var total := 0.0
	var worn := {}
	var done := 0
	for count: int in _used.values():
		done += count
	for id: String in table["order"]:
		var def := Data.definition(id, TABLE)
		var weight := float(def["weights"][band])
		if weight <= 0.0 or int(def["phase"]) > half or id == _last or float(cooldowns.get(id, 0.0)) > 0.0 or not reaches(id, distance):
			continue
		var times := int(_used.get(id, 0))
		if times > 0 and times + 1 > float(table["share"]) * (done + 1):
			worn[id] = times
			continue
		# O que ainda não foi visto nesta luta aparece mais cedo.
		pool[id] = weight * (1.0 if times > 0 else 2.0)
		total += pool[id]
	if band == "far" and _walks < WALKS and in_arena(global_position + Data.ground(_toward(global_position, target.global_position) * 10.0)):
		pool[""] = 2.0
		total += 2.0
	if pool.is_empty() and not worn.is_empty():
		return worn.keys().reduce(func(best, id): return id if worn[id] < worn[best] else best)
	var draw := rng.randf() * total
	for id: String in pool:
		draw -= pool[id]
		if draw <= 0.0:
			return id
	return ""


# ---------------------------------------------------------------- golpe

func start_attack(id: String, slide := false) -> void:
	var def := Data.definition(id, TABLE)
	var prep := Data.contact_time(def)
	var lead := float(table["lesson_lead" if _lesson else "echo_lead"]) if half == 2 else 0.0
	var hit := clock + lead + prep
	var echo_at := clock + prep if half == 2 else hit + float(def.get("echo_delay", table["echo_delay"]))
	var last_beat := float(def.get("beats", [0.0]).back())
	_serial += 1
	_attack = {
		"id": id, "def": def, "prep": prep, "lead": lead, "lesson": _lesson, "start": clock + lead, "contact": hit, "ends": hit + last_beat + float(def["recovery"][half - 1]),
		"lock": (echo_at if half == 2 else hit) - float(table["lock"]), "locked": false, "aim": _facing_to, "slide": slide and half == 1,
		"glide": clock if half == 1 else hit - SETTLE - GLIDE, "gone_until": hit + last_beat + .35,
		"from": global_position, "to": global_position, "rush": [],
		"echo_start": echo_at - prep, "echo_at": echo_at, "echo_lock": echo_at - float(table["lock"]), "echo_locked": false,
		"echo_place": echo.global_position, "echo_aim": _facing_to, "echo_rush": [], "echo_live": true,
		# 2ª metade: a tinta dá a volta em Senu, para o golpe vir de um lado novo.
		"side": _new_side(def),
		# Segundos de previsão: às vezes nenhum, às vezes o tempo certo da trava ao contato.
		"ahead": maxf(0.0, rng.randf_range(def["ahead"][half - 1][0], def["ahead"][half - 1][1])) * (float(table["lock"]) + lead) if def.has("ahead") else 0.0,
	}
	_lesson = false
	_last = id
	_used[id] = int(_used.get(id, 0)) + 1
	if float(def["cooldown"]) > 0.0:
		cooldowns[id] = float(def["cooldown"])
	beats.clear()
	mode = Mode.ATTACK
	state = State.WINDUP
	attack_started.emit(id)
	_voice(half == 1)
	_advance()


func _cancel_attack() -> void:
	beats.clear()
	_attack = {}
	_echo_busy = false


func _advance() -> void:
	var a := _attack
	if half == 1:
		if not a["locked"]:
			_aim_first(a)
		if a["echo_live"] and not a["echo_locked"] and clock >= a["echo_start"]:
			_aim_echo_after(a)
	elif not a["locked"]:
		_aim_echo_before(a)
	_carry(a)
	if half == 2 and not a.has("spoke") and clock >= a["start"]:
		a["spoke"] = true
		_voice(true)
	facing = _turned(a, a["aim"], a["contact"])
	state = State.WINDUP if clock < a["contact"] else (State.STRIKE if clock < a["contact"] + .15 else State.RECOVER)
	for beat in beats.duplicate():
		if clock >= beat["at"] - EVEN and not beat["landed"]:
			beat["landed"] = true
			_land(beat)
		_strike(beat)
		if mode != Mode.ATTACK or bool(target.get("dead")):
			return
	beats = beats.filter(func(beat): return clock < beat["until"])
	if clock >= a["ends"]:
		_cancel_attack()
		_rest(float(table["gap"][half - 1]))


## No `coro` o corpo vira para o setor seguinte enquanto ergue os braços, e chega antes da batida.
func _turned(a: Dictionary, aim: Vector2, first: float) -> Vector2:
	if a["id"] != "coro":
		return aim
	var turn := 0.0
	for index in range(1, a["def"]["beats"].size()):
		var since: float = clock - first - float(a["def"]["beats"][index])
		turn = lerpf(turn, deg_to_rad(float(a["def"]["turns"][index])), smoothstep(-.45, -.15, since))
	return aim.rotated(turn)


## O lado de Senu para onde a tinta vai na 2ª metade: sorteado, mas sem começar nem acabar em cima
## da verdadeira, que ainda espera no lugar dela.
func _new_side(def: Dictionary) -> float:
	var senu := target.global_position
	var from := _toward(senu, global_position).angle()
	var place := float(def["place"])
	var first := rng.randi() % 5
	var best := INF
	var out := from
	for index in 5:
		var angle: float = from + deg_to_rad([70.0, 180.0, -120.0, 120.0, -70.0][(first + index) % 5])
		if place < 60.0:
			angle = _off_senu(angle)
		var spot := place_around(senu, place, angle)
		var cost := _covered(spot, global_position)
		if def["shape"]["kind"] == "line":
			cost += _covered(into_arena(senu - Data.ground(_toward(senu, spot) * (float(def["beyond"][half - 1]) - 20.0))), global_position)
		if cost < best - .05:
			best = cost
			out = angle
	return out


## Colada em Senu e logo abaixo dele, a figura o esconderia: quem ficaria ali vai para o lado.
func _off_senu(angle: float) -> float:
	var off := angle_difference(PI * .5, angle)
	return PI * .5 + (1.0 if off >= 0.0 else -1.0) * maxf(absf(off), deg_to_rad(50.0))


## 1ª metade, a verdadeira: mira até a trava; quem abre a luta desliza até o alcance.
func _aim_first(a: Dictionary) -> void:
	if a["slide"]:
		var way := Data.metric(target.global_position - a["from"])
		a["to"] = into_arena(a["from"] + Data.ground(way.normalized() * clampf(way.length() - 46.0, 0.0, 130.0)))
	a["aim"] = _toward(a["to"], _senu_ahead(a))
	a["locked"] = clock >= a["lock"]
	beats = beats.filter(func(beat): return not beat["real"])
	beats.append_array(_beats_of(a, a["to"], a["aim"], a["contact"], a["start"], true, true))


## Onde Senu estará, se não mudar o passo: a linha do `cortejo` trava ali, à vista dele. Parar, virar
## ou esquivar escapa; seguir andando sem olhar, nem sempre.
func _senu_ahead(a: Dictionary) -> Vector2:
	# Quem dá voltas é esperado na volta: o passo segue em arco, não em reta.
	var half_turn: float = _turn * a["ahead"] * .5
	var share := sin(half_turn) / half_turn if absf(half_turn) > .01 else 1.0
	return target.global_position + Data.ground((_pace * a["ahead"] * share).rotated(half_turn + _turn * .12))


## 1ª metade, o eco: o mesmo golpe, depois, vindo do outro lado de Senu.
func _aim_echo_after(a: Dictionary) -> void:
	var senu := target.global_position
	var beyond := _toward(a["to"], senu).angle()
	var place: Vector2
	match a["id"]:
		"cortejo":
			place = senu + Data.ground(Vector2.from_angle(beyond + PI / 2.0) * 60.0)
			if not in_arena(place):
				place = place_around(senu, 60.0, beyond - PI / 2.0)
		"pranto":
			place = place_around(senu, 62.0, beyond)
		_:
			place = place_around(senu, 40.0, _off_senu(beyond))
	a["echo_place"] = place
	a["echo_aim"] = _toward(place, senu)
	a["echo_locked"] = clock >= a["echo_lock"]
	beats = beats.filter(func(beat): return beat["real"])
	beats.append_array(_beats_of(a, place, a["echo_aim"], a["echo_at"], a["contact"], true, false))


## 2ª metade: o eco escolhe o lugar e a direção; na trava, a verdadeira herda os dois.
func _aim_echo_before(a: Dictionary) -> void:
	var place := place_around(target.global_position, float(a["def"]["place"]), a["side"])
	a["echo_place"] = place
	a["echo_aim"] = _toward(place, _senu_ahead(a))
	a["locked"] = clock >= a["lock"]
	beats = _beats_of(a, place, a["echo_aim"], a["echo_at"], a["lock"] if a["def"].has("signal") else a["echo_start"], false, false)
	if a["locked"]:
		a["echo_locked"] = true
		a["to"] = place
		a["aim"] = a["echo_aim"]
		for beat in beats.duplicate():
			var real: Dictionary = beat.duplicate()
			real["real"] = true
			real["hurts"] = true
			real["who"] = who
			real["damage"] = int(a["def"]["damage"])
			real["at"] = beat["at"] + a["lead"]
			real["show"] = maxf(a["start"], real["at"] - .79)
			real["until"] = real["at"] + real["active"] + .15
			real["landed"] = false
			beats.append(real)


## Os contatos de um golpe. `hurts`: sinal cheio, que fere; senão é só aviso, em contorno.
func _beats_of(a: Dictionary, origin: Vector2, aim: Vector2, at: float, show: float, hurts: bool, real: bool) -> Array[Dictionary]:
	var def: Dictionary = a["def"]
	var shape: Dictionary = def["shape"].duplicate()
	if def.has("radius"):
		shape["radius"] = def["radius"][half - 1]
	if def.has("width"):
		shape["width"] = def["width"][half - 1]
	var out: Array[Dictionary] = []
	var steps: Array = def.get("beats", [0.0])
	for index in steps.size():
		var spot := origin
		var way := aim
		var turn := index
		match a["id"]:
			"po":
				spot = target.global_position
			"cortejo":
				# A linha passa de Senu: recuar reto não basta, é preciso sair de lado.
				shape["reach"] = _line_reach(def, origin, aim)
			"coro":
				way = aim.rotated(deg_to_rad(float(def["turns"][index])))
			"nome":
				# A tinta escreve da direita para a esquerda; o apagar vem da esquerda.
				turn = steps.size() - 1 - index
				spot = target.global_position + Vector2((index - 2) * float(def["spacing"]), 0)
				if signs != null and not signs.on_floor(spot):
					continue
		var hit := at + float(steps[index])
		out.append({
			"id": a["id"], "real": real, "hurts": hurts, "who": who if real else echo.who, "origin": spot, "aim": way, "shape": shape,
			"at": hit, "active": float(def["active"]), "show": (maxf(show, hit - .79) if index > 0 else show) if hurts else show + turn * float(def.get("signal", 0.0)),
			"until": hit + float(def["active"]) + .15 if hurts else hit + a["lead"],
			"damage": int(def["damage" if real else "echo_damage"]), "parry": str(def["parry"]),
			"group": "%d/%s/%s" % [_serial, real, 0 if a["id"] == "nome" else index], "landed": false,
		})
	return out


func _line_reach(def: Dictionary, origin: Vector2, aim: Vector2) -> float:
	var far := Data.metric(target.global_position - origin).length() + float(def["beyond"][half - 1])
	while signs != null and far > 60.0 and not signs.on_floor(origin + Data.ground(aim) * far):
		far -= 6.0
	return far


## O corpo da verdadeira no golpe: o deslize do começo e o avanço do `cortejo`.
func _carry(a: Dictionary) -> void:
	if clock >= a["glide"] and a["from"] != a["to"]:
		global_position = (a["from"] as Vector2).lerp(a["to"], smoothstep(0.0, GLIDE, clock - a["glide"]))
	if a["id"] != "cortejo" or clock < a["contact"] + RUSH.x:
		return
	if a["rush"].is_empty():
		a["from"] = a["to"]
		a["rush"] = [a["to"], _rush_end(a["to"], a["aim"], true)]
	global_position = (a["rush"][0] as Vector2).lerp(a["rush"][1], clampf(inverse_lerp(RUSH.x, RUSH.y, clock - a["contact"]), 0.0, 1.0))


## Fim do avanço: um passo antes da ponta da linha travada, dentro da arena e nunca em cima de Senu.
func _rush_end(from: Vector2, aim: Vector2, real: bool) -> Vector2:
	var far := 100.0
	for beat in beats:
		if beat["real"] == real:
			far = minf(130.0, float(beat["shape"]["reach"]) - 20.0)
	var senu := Data.metric(target.global_position - from).rotated(-aim.angle())
	if absf(senu.y) < 16.0 and absf(far - senu.x) < 20.0:
		far = senu.x - 20.0
	while far > 0.0 and not in_arena(from + Data.ground(aim) * far):
		far -= 4.0
	return from + Data.ground(aim) * maxf(far, 0.0)


func _strike(beat: Dictionary) -> void:
	if not beat["hurts"] or _spent.has(beat["group"]):
		return
	var since: float = clock - beat["at"]
	if since < 0.0 and since >= -EVEN:
		since = 0.0
	if since < 0.0 or since > beat["active"]:
		return
	if not Data.contains_point(beat, target.global_position - beat["origin"], beat["aim"], since, SENU_RADIUS):
		return
	# Esquivar ou aparar também gasta o contato: a invencibilidade não vence no meio dele.
	_spent[beat["group"]] = true
	var by: Node2D = self if beat["real"] else echo
	_echo_busy = not beat["real"]
	var harm: int = beat["damage"]
	if _attack["lesson"]:
		harm = clampi(int(target.get("health")) - 1, 0, harm)
	# A lâmina do `cortejo` vem do começo da linha: no contato o corpo já pode ter passado por Senu, e
	# quem o encarou apararia de costas.
	var from: Vector2 = beat["origin"] if beat["shape"]["kind"] == "line" else by.global_position
	target.receive_attack(harm, from, by, Defense.can_parry(beat["parry"]))
	_echo_busy = false


func on_parried(precise: bool) -> void:
	if mode != Mode.ATTACK:
		return
	var kind := str(_attack["def"]["parry"])
	var rushing: bool = _attack["id"] == "cortejo"
	receive_hit(5, target.global_position)
	if mode != Mode.ATTACK or not kind.ends_with("stagger"):
		return
	if rushing and _gap_to_senu() > 30.0:
		# Lâmina com lâmina: o avanço aparado termina à distância de um golpe.
		global_position = into_arena(target.global_position + Data.ground(_toward(target.global_position, global_position)) * 28.0)
	_cancel_attack()
	mode = Mode.STAGGER
	state = State.STAGGER
	_gap = STAGGER_PRECISE if precise and kind == "perfect_stagger" else STAGGER
	perform("stagger")


## Só na luta, e só com Senu vivo: se ele caiu antes, a vitória não vem depois. Combo e golpe pesado
## não a interrompem; quem a desequilibra é o aparo.
func receive_hit(amount: int, _from_position: Vector2, _stagger: bool = false) -> void:
	if dead or _echo_busy or not mode in [Mode.FIGHT, Mode.ATTACK, Mode.STAGGER] or bool(target.get("dead")):
		return
	var least := int(table["swap_health"]) if half == 1 else 0
	var soft := half_there()
	if soft:
		amount = ceili(amount * float(table["half_there"]))
	health = maxi(least, health - maxi(0, amount))
	if _hurt_visual <= 0.0:
		# Inteira, carne e pano; meio eco, a lâmina quase passa, no tom mais alto do pano.
		cry(self, "atravessa" if soft else "dano", global_position, 0.0, clampf(_tone(who) * (1.12 if soft else randf_range(.94, 1.06)), .83, 1.19))
	_hurt_visual = .17
	if health > least:
		return
	_cancel_attack()
	_clear_status()
	if is_instance_valid(signs):
		signs.settle()
	if half == 1:
		mode = Mode.HELD
		state = State.STAGGER
		perform("idle")
		half_reached.emit()
		return
	dead = true
	mode = Mode.DOWN
	state = State.DEAD
	collision_layer = 0
	_enlist.call_deferred(false)
	perform("defeat")
	defeated.emit(enemy_id, false)
	fallen.emit()


# ---------------------------------------------------------------- o eco

func _move_echo(delta: float) -> void:
	var goal: Vector2
	var hurry := ECHO_SPEED
	var a := _attack
	if _echo_melts():
		# Escorre onde deu o aviso; sumida, vai esperar ao lado dela.
		if echo.figure.gone >= 1.0:
			echo.global_position = _beside(global_position)
		return
	if mode == Mode.ATTACK and clock >= a["echo_start"] and clock < a["echo_at"] + .3:
		goal = a["echo_place"]
		hurry = maxf(hurry, Data.metric(goal - echo.global_position).length() / maxf(.06, a["echo_lock"] - clock))
		if a["id"] == "cortejo" and clock >= a["echo_at"] + RUSH.x:
			if a["echo_rush"].is_empty():
				a["echo_rush"] = [goal, _rush_end(goal, a["echo_aim"], false)]
			echo.global_position = (a["echo_rush"][0] as Vector2).lerp(a["echo_rush"][1], clampf(inverse_lerp(RUSH.x, RUSH.y, clock - a["echo_at"]), 0.0, 1.0))
			return
	else:
		# Sem golpe, vem atrás dela, ao lado, para as duas não virarem uma mancha só.
		goal = _beside(global_position)
		hurry = 110.0
	var way := Data.metric(goal - echo.global_position)
	echo.global_position = into_arena(echo.global_position + Data.ground(way.limit_length(hurry * delta)))


## 2ª metade: do fim do aviso ao fim do golpe só a verdadeira está ali; o contorno segue no chão.
func _echo_melts() -> bool:
	return mode == Mode.ATTACK and half == 2 and clock >= _attack["echo_at"] + MELT_AFTER and clock < _attack["gone_until"]


func _melt_echo(delta: float) -> void:
	var out := _echo_melts()
	echo.figure.set_gone(move_toward(echo.figure.gone, 1.0 if out else 0.0, delta / (MELT if out else GATHER)))


## Lugar ao lado de `center` em que a tinta não cobre nem ela nem Senu; só muda quando o de agora
## deixa de servir.
func _beside(center: Vector2) -> Vector2:
	var best := INF
	var out := center
	for turn in 8:
		var steps := ceilf(turn / 2.0) * (1.0 if turn % 2 == 0 else -1.0)
		var angle := _beside_angle + steps * PI / 4.0
		var spot := center + Data.ground(Vector2.from_angle(angle) * BESIDE)
		var cost := turn * .01 + (0.0 if in_arena(spot) else 4.0) + _covered(spot, global_position) + _covered(spot, target.global_position)
		if cost < best:
			best = cost
			out = spot
			if turn > 0 and cost < .1:
				_beside_angle = angle
		if best < .1:
			break
	return into_arena(out)


## Quanto duas figuras se cobrem na tela (0 a 1), pelos pés.
func _covered(one: Vector2, other: Vector2) -> float:
	var off := (one - other).abs()
	return maxf(0.0, 1.0 - off.x / 34.0) if off.y < 52.0 else 0.0


## A lâmina passa por dentro da tinta: som de pano, nenhum número.
func _cut_through_echo() -> void:
	var swing := float(target.get("_hit_delay"))
	if echo.figure.visible and _swing > 0.0 and swing <= 0.0 and float(target.get("attack_timer")) > 0.0:
		var way := Data.metric(echo.global_position - target.global_position)
		var aim: Vector2 = target.get("_attack_direction")
		if way.length() <= float(target.get("_attack_range")) + 11.0 and aim.dot(way.normalized()) >= cos(float(target.get("_attack_arc")) * .5):
			if not cry(self, "atravessa", echo.global_position, 0.0, _tone(echo.who)):
				Sfx.play(echo, "swing_dagger", echo.global_position, -6.0, .55)
	_swing = swing


# ---------------------------------------------------------------- som e figura

## Tabes grave, Sebat aguda, com os mesmos arquivos.
static func _tone(name_of: String) -> float:
	return .88 if name_of == "tabes" else 1.12


## Um som próprio delas, a 0 dB (o volume já está no arquivo); false se o arquivo não existe, e quem chama toca o emprestado.
static func cry(from: Node, sound: String, at: Vector2, db: float, pitch: float) -> bool:
	var path := CRIES % sound
	var pool: Node = Sfx.pool_for(from)
	if pool == null or not ResourceLoader.exists(path):
		return false
	pool.play_stream(load(path), at, db, pitch, "SFX", from)
	return true


func _voice(real: bool) -> void:
	var at := global_position if real else echo.global_position
	if cry(self, "aviso", at, 0.0 if real else -7.0, _tone(who if real else echo.who)):
		return
	Sfx.play(self, "enemy_windup", at, 1.0 if real else -7.0, _tone(who if real else echo.who))
	var pool: Node = Sfx.pool_for(self)
	if _attack["id"] == "pranto" and pool != null:
		pool.play_stream(BREATH, at, -12.0 if real else -20.0, 1.3 * _tone(who if real else echo.who), "Vozes", self)


func _land(beat: Dictionary) -> void:
	contact.emit(beat["id"], beat["real"])
	var body: Node2D = self if beat["real"] else echo
	var loud := 0.0 if beat["real"] else -5.0
	var tone := _tone(beat["who"])
	var fx: Node = target.get("_fx")
	var spot: Vector2 = beat["origin"] if beat["id"] in ["po", "nome"] else body.global_position
	# O contato do eco é oco e baixo: na 2ª metade, é ele que dá o compasso do golpe que vem.
	var own := cry(self, beat["id"], spot, 0.0, tone) if beat["real"] else cry(self, "eco", spot, 0.0, tone)
	if not beat["hurts"]:
		return
	if own:
		match beat["id"]:
			"cortejo":
				fx.ground_dust(body.global_position, 6, get_instance_id())
			"po", "nome":
				fx.ground_dust(spot, 8 if beat["id"] == "po" else 5, get_instance_id())
				fx.shake(.12)
			"pranto":
				fx.shake(.18)
		return
	match beat["id"]:
		"linho":
			Sfx.play(self, "swing_enemy", body.global_position, loud, tone)
		"cortejo":
			Sfx.play(self, "swing_heavy", body.global_position, loud, tone)
			fx.ground_dust(body.global_position, 6, get_instance_id())
		"po", "nome":
			Sfx.play(self, "hit_heavy", beat["origin"], loud - 5.0, .8 * tone)
			fx.ground_dust(beat["origin"], 8 if beat["id"] == "po" else 5, get_instance_id())
			fx.shake(.12)
		"pranto", "coro":
			var pool: Node = Sfx.pool_for(self)
			if pool != null:
				pool.play_stream(BELL, body.global_position, loud - 10.0, 1.5 * tone, "SFX", self)
			if beat["id"] == "pranto":
				fx.shake(.18)


## Passada e pegadas pela distância andada; a tinta não deixa rastro.
func _tread(before: Vector2) -> void:
	var step := Data.metric(global_position - before).length()
	if step < .02:
		return
	if _animation_moving:
		_distance_walked += step
	_printed += step
	if _printed >= PRINT_GAP and is_instance_valid(signs):
		_printed = fmod(_printed, PRINT_GAP)
		signs.print_foot(global_position, Data.metric(global_position - before).normalized(), who)


func _show() -> void:
	var a := _attack
	var clip := "walk" if _animation_moving else "idle"
	var at := _distance_walked / Echo.stride() * Echo.length("walk") if _animation_moving else clock
	var echo_clip := "idle"
	var echo_at := clock + .8
	var echo_aim := _facing_to
	match mode:
		Mode.ATTACK:
			var length := Echo.length(a["id"])
			if clock >= a["start"]:
				at = clock - a["start"]
				clip = a["id"]
				if at >= length:
					clip = "exausta"
					at -= length + SAG
					if at < 0.0 or clock > a["ends"] - SAG:
						clip = "stagger"
						at = SAG_POSE
			if clock >= a["echo_start"] and clock < a["echo_start"] + length:
				echo_clip = a["id"]
				echo_at = clock - a["echo_start"]
				echo_aim = _turned(a, a["echo_aim"], a["echo_at"])
		Mode.STAGGER, Mode.RISING, Mode.HELD, Mode.DOWN:
			clip = _narration[0]
			at = clock - _narration[1]
			if clip in ["intro", "transition"] and at >= Echo.length(clip):
				clip = "idle"
			if mode != Mode.STAGGER:
				echo_clip = clip
				echo_at = at
				echo_aim = _toward(echo.global_position, global_position if mode == Mode.HELD else target.global_position)
	if _hurt_visual > 0.0 and clip in ["idle", "exausta"]:
		clip = "hurt"
		at = .17 - _hurt_visual
	figure.show_clip(clip, at, facing)
	echo.figure.show_clip(echo_clip, echo_at, echo_aim)
	var parry := str(a["def"]["parry"]) if mode == Mode.ATTACK else ""
	glint.light(clock - a["start"] if parry != "" else -1.0, parry)
	echo.glint.light(clock - a["echo_start"] if parry != "" else -1.0, parry)
	queue_redraw()


## No corpo, só a sombra no chão: quem tem sombra é real.
func _draw() -> void:
	if figure == null:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
	draw_circle(Vector2.ZERO, 16.0, Color(.01, .02, .04, .6 * figure.solid * figure.modulate.a))
	draw_set_transform(Vector2.ZERO)
