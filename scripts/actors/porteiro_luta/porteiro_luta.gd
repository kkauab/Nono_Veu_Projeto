extends "res://scripts/actors/nameless_gatekeeper.gd"
## Luta nova do Porteiro (28/12/2026): ronda, corre, recua, salta e emenda golpes.
## Encontro, cenas, música, save e recompensas continuam os de nameless_gatekeeper.gd / gatekeeper_encounter.gd.
## Regras: escolhe o golpe primeiro e se posiciona para ele; a mira acompanha o Senu e só trava no brilho da lança;
## o corpo anda exatamente o que a animação anda (raiz do atlas), então os pés não deslizam.
## Voltar à luta anterior: `-- --luta-porteiro-antiga`.
const Vista := preload("res://scripts/actors/porteiro_luta/vista.gd")
const Chao := preload("res://scripts/actors/porteiro_luta/chao.gd")
const Eco := preload("res://scripts/actors/porteiro_luta/eco.gd")
const Lanca := preload("res://scripts/actors/porteiro_luta/lanca.gd")
const Guarita := preload("res://scripts/actors/porteiro_luta/guarita.gd")
const TUNING := "res://resources/bosses/porteiro_luta.json"
const CENTRE := Vector2(-6, 23)
const BY_HEADING := ["anda", "cerca_d", "ronda_d", "ronda_d", "recua", "ronda_e", "ronda_e", "cerca_e"]
const HEADING_FIX := [0, 1, 2, 2, 4, 6, 6, 7]
## IDs da luta anterior aceitos em start_attack (ferramentas e testes).
const FORMER := {"charge": "investida", "sweep": "combo", "register": "registro", "bell": "sino", "warning": "advertencia",
	"echo_charge": "investida", "names": "nomes", "chains": "correntes", "last_name": "ultimo_nome"}
const ECHOABLE := ["combo", "registro", "estoca", "investida", "salto"]

var cfg: Dictionary = {}
var golpe := ""
var stage := ""
var ground: Chao
var rng := RandomNumberGenerator.new()
var poise := 0.0
var spear: Node2D
var fence: Node2D
var echo: Node2D
var _g: Dictionary = {}
var _clip := "guarda"
var _former := ""            # clipe do atlas anterior em uso (sino, advertência, nomes, último nome)
var _ct := 0.0
var _dir := 1
var _aim := Vector2.RIGHT
var _phase_walk := 0.0
var _height := 0.0
var _hold := 0.0
var _done: Dictionary = {}
var _locked: Dictionary = {}
var _queue: Array[String] = []
var _string := 0
var _stop_second := false
var _opening := 0.0
var _resting := false
var _circle := 1.0
var _circle_left := 1.2
var _intent := ""
var _patience := 0.0
var _last := ""
var _used: Dictionary = {}
var _turn_wait := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _travel := 0.0
var _pulled := false
var _names: Array[Dictionary] = []
var _name_at := 0.0
var _jolt := 0.0
var _jolt_way := Vector2.ZERO
var _poise_rest := 0.0
var _down := ""
var _hits_taken: Array[float] = []
var _since_contact := 9.0
var _echo_wait := 4.0
var _record: Array[Dictionary] = []
var _record_hits: Array[Dictionary] = []
var _record_time := 0.0
var _away := 0.0
var _stroke := 0
var _blade_was := false
var _step_half := 0


static func former(tree: SceneTree) -> bool:
	return "--luta-porteiro-antiga" in OS.get_cmdline_user_args() or tree.has_meta("nono_luta_porteiro_antiga") \
		or not Arte3D2D.on("porteiro") or not Vista.ready()


func _ready() -> void:
	super._ready()
	rng.randomize()
	cfg = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	max_health = int(cfg["vida"])
	health = max_health
	performance.visible = false
	ground = Chao.new()
	ground.name = "MarcasDaLuta"
	add_child(ground)


# ------------------------------------------------------------- ciclo do encontro
func start_fight() -> void:
	super.start_fight()
	performance.visible = false
	_fresh()
	_begin_circling(.7)


func resume_phase_two() -> void:
	super.resume_phase_two()
	performance.visible = false
	_fresh()
	_begin_circling(.6)


func reset_enemy() -> void:
	_clean()
	super.reset_enemy()
	performance.visible = false
	poise = 0.0
	_cooldowns.clear()
	_used.clear()
	_last = ""


func set_loaded_defeat() -> void:
	_clean()
	super.set_loaded_defeat()


func _fresh() -> void:
	poise = 0.0
	_queue.clear()
	_echo_wait = 3.0
	_hits_taken.clear()
	if is_instance_valid(target):
		_aim = _to_target().normalized()
		_dir = Vista.index_of(_aim)
	_pose("guarda")


func _cancel_combat() -> void:
	_clean()
	super._cancel_combat()


## Tira de cena tudo o que o golpe soltou (marcas, eco, lança no ar, corrente, nomes).
func _clean() -> void:
	if _height > 0.0:
		_height = 0.0
		if _spot_free(_to):
			global_position = _to
	collision_mask = 1 | 2 | 4
	if mode not in [Mode.DEAD, Mode.DEFEAT]:
		collision_layer = 4
	golpe = ""
	stage = ""
	_queue.clear()
	_done.clear()
	_names.clear()
	_forget_record()
	freeze = 0.0
	if ground != null:
		ground.clear()
		ground.chain = []
	for loose in [spear, fence, echo]:
		if is_instance_valid(loose):
			loose.queue_free()
	spear = null
	fence = null
	echo = null


func _exit_tree() -> void:
	for loose in [spear, fence, echo]:
		if is_instance_valid(loose):
			loose.queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	if bool(target.get("dead")):
		if encounter_active:
			reset_enemy()
		return
	if freeze > 0.0:
		var held := minf(freeze, delta)
		freeze -= held
		delta -= held
		ground.freeze = freeze
		if delta <= .00001:
			return
	ground.freeze = 0.0
	_time += delta
	_path_refresh -= delta
	_breath_left -= delta
	if _breath_left <= 0 and mode not in [Mode.DORMANT, Mode.DEAD, Mode.DEFEAT]:
		_breath_left = 3.4 if phase == 2 else 6.0
		var pool = Sfx.pool_for(self)
		if pool != null:
			pool.play_stream(BREATH, global_position, -22, .85, "Vozes", self)
	_hurt_visual = maxf(0, _hurt_visual - delta)
	_jolt = maxf(0, _jolt - delta)
	if mode in [Mode.DORMANT, Mode.INTRO, Mode.TRANSITION, Mode.DEFEAT, Mode.DEAD]:
		return
	if not bool(target.get("controls_enabled")):
		return
	for id in _cooldowns:
		_cooldowns[id] = maxf(0, float(_cooldowns[id]) - delta)
	_since_contact += delta
	_echo_wait = maxf(0, _echo_wait - delta)
	_poise_rest = maxf(0, _poise_rest - delta)
	if _poise_rest <= 0:
		poise = maxf(0, poise - float(cfg["postura"]["esfria"]) * delta)
	_tick_names(delta)
	_away = _away + delta if PortLayout.room_at(target.global_position) != "b1" else 0.0
	if _away > .5 and mode != Mode.ATTACK:
		reset_enemy()
		return
	match mode:
		Mode.RECOVERY: _circling(delta)
		Mode.APPROACH: _positioning(delta)
		Mode.ATTACK: _attacking(delta)
		Mode.STAGGER: _fallen(delta)
	_trace_blade()
	queue_redraw()


# ------------------------------------------------------------- medidas
func _to_target() -> Vector2:
	return _metric(target.global_position - global_position)


func desperate() -> bool:
	return phase == 2 and health <= max_health * float(cfg["ritmo"]["desespero_vida"])


func _pace() -> String:
	return "desespero" if desperate() else ("fase_2" if phase == 2 else "fase_1")


func _rate() -> float:
	return float(cfg["ritmo"][_pace()]) * float(_g.get("ritmo", 1.0))


func _walk_speed(kind: String) -> float:
	return float(cfg["andar"][kind]) * (float(cfg["andar"]["fase_2"]) if phase == 2 else 1.0)


func _spot_free(at: Vector2, radius := 11.0) -> bool:
	if not _valid_ground(at) or (is_instance_valid(fence) and not fence.holds(at)):
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	query.shape = shape
	query.transform = Transform2D(0, at)
	query.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _sight(from: Vector2, to: Vector2) -> Dictionary:
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, 1))


func _pose(name: String) -> void:
	if _clip != name or _former != "":
		_ct = 0.0
	_clip = name
	_former = ""


# ------------------------------------------------------------- andar
## Vira passo a passo pelas oito vistas, sem saltar de uma para a oposta.
func _turn_to(wanted: int, delta: float, seconds := .05) -> void:
	_turn_wait = maxf(0, _turn_wait - delta)
	var gap := posmod(wanted - _dir + 4, 8) - 4
	if gap == 0 or _turn_wait > 0:
		return
	_dir = posmod(_dir + signi(gap), 8)
	_turn_wait = seconds


## Índice da vista com folga, para não piscar entre duas na divisa.
func _sticky(vector: Vector2, current: int) -> int:
	return current if absf(angle_difference(vector.angle(), current * PI / 4.0)) < deg_to_rad(31) else Vista.index_of(vector)


## Passo encarando o Senu: a direção do passo cai em uma das oito, a mesma da animação. Devolve quanto andou.
func _pace_step(heading: Vector2, delta: float) -> float:
	_turn_to(_sticky(_to_target(), _dir), delta)
	var relative := posmod(Vista.index_of(heading) - _dir, 8)
	relative = HEADING_FIX[relative]
	var name: String = BY_HEADING[relative]
	var way := Vector2.from_angle(posmod(_dir + relative, 8) * PI / 4.0)
	return _stride(name, way, _walk_speed(name.get_slice("_", 0)), delta)


func _run_step(heading: Vector2, speed: float, delta: float) -> float:
	_turn_to(_sticky(heading, _dir), delta, .03)
	return _stride("corre", heading, speed, delta)


func _stride(name: String, way: Vector2, speed: float, delta: float) -> float:
	_pose(name)
	var before := global_position
	_safe_move(AttackData.ground(way * speed * delta))
	var moved := _metric(global_position - before).length()
	velocity = (global_position - before) / maxf(delta, .0001)
	_phase_walk += moved / float(Vista.clip(name)["passada"])
	_distance_walked += moved
	var half := floori(_phase_walk * 2.0)
	if half != _step_half:
		_step_half = half
		var pool = Sfx.pool_for(self)
		if pool != null:
			pool.play_stream(FOOT, global_position, -12.0 if name == "corre" else -16.0, .9, "SFX", self)
		if name == "corre" and is_instance_valid(performance.feedback):
			performance.feedback.ground_dust(global_position, 2, get_instance_id())
	if moved < speed * delta * .2:
		_pose("guarda")
		_ct += delta
	return moved


func _begin_circling(seconds: float) -> void:
	mode = Mode.RECOVERY
	state = State.RECOVER
	_gap = seconds
	_intent = ""
	golpe = ""
	_g = {}
	_circle = 1.0 if rng.randf() < .5 else -1.0


## Ronda: cerca o Senu de lado, sem parar de encarar, e troca de sentido.
func _circling(delta: float) -> void:
	state = State.RECOVER
	_gap -= delta
	var to := _to_target()
	facing = to.normalized()
	_react_to_pressure()
	if mode == Mode.ATTACK:
		return
	if _gap <= 0:
		_choose()
		return
	_circle_left -= delta
	if _circle_left <= 0:
		_circle_left = rng.randf_range(1.0, 2.2)
		_circle = -_circle
	var want := float(cfg["andar"]["distancia_ronda"])
	if to.length() > want + 74:
		_run_step(_route(), _walk_speed("corre") * .9, delta)
		return
	var pull := clampf((to.length() - want) / 34.0, -1, 1)
	var heading := (to.normalized().orthogonal() * _circle * (1.0 - absf(pull) * .55) + to.normalized() * pull).normalized()
	if _pace_step(heading, delta) < .1:
		_circle = -_circle
		_circle_left = rng.randf_range(.8, 1.6)


func _route() -> Vector2:
	if _sight(global_position, target.global_position).is_empty():
		return _to_target().normalized()
	return _approach_direction()


# ------------------------------------------------------------- escolha
func _choose() -> void:
	# Começou a fechar a guarita: entre um golpe e outro, lança a próxima corrente.
	if _last != "guarita" and is_instance_valid(fence) and fence.wants_more() and not Guarita.pick(self).is_empty():
		_intent = "guarita"
		mode = Mode.APPROACH
		state = State.CHASE
		_patience = 2.4
		return
	var distance := _to_target().length()
	var pool: Array = []
	var total := 0.0
	for id: String in cfg["golpes"]:
		var data: Dictionary = cfg["golpes"][id]
		if int(data["fase"]) > phase or float(_cooldowns.get(id, 0)) > 0 or id == _last:
			continue
		if id in ["passo_atras", "cabo"] and distance > float(data["max"]):
			continue
		if id == "guarita" and (is_instance_valid(fence) or Guarita.pick(self).is_empty()):
			continue
		var weight := float(data["peso"])
		if distance < float(data["min"]) or distance > float(data["max"]):
			weight *= .45
		if int(data["fase"]) == 2 and not _used.has(id):
			weight *= 3.0
		pool.append([id, weight])
		total += weight
	if pool.is_empty():
		_gap = .3
		return
	var roll := rng.randf() * total
	for entry: Array in pool:
		roll -= float(entry[1])
		if roll <= 0:
			_intent = entry[0]
			break
	if _intent.is_empty():
		_intent = pool.back()[0]
	mode = Mode.APPROACH
	state = State.CHASE
	_patience = 2.4


## Já escolheu o golpe: vai para a distância dele, correndo se precisar.
func _positioning(delta: float) -> void:
	state = State.CHASE
	_patience -= delta
	var to := _to_target()
	var distance := to.length()
	facing = to.normalized()
	var data: Dictionary = cfg["golpes"][_intent]
	var nearest := float(data["min"])
	var farthest := float(data["max"])
	_react_to_pressure()
	if mode == Mode.ATTACK:
		return
	if distance >= nearest and distance <= farthest and _sight(global_position, target.global_position).is_empty():
		start_attack(_intent)
		return
	if _patience <= 0:
		_begin_circling(.05)
		return
	if distance < nearest:
		if float(_cooldowns.get("passo_atras", 0)) <= 0 and distance < 50 and _patience < 2.2:
			var after := _intent
			start_attack("passo_atras")
			_queue.append(after)
			return
		if _pace_step(-to.normalized(), delta) < .1:
			_pace_step(to.normalized().orthogonal() * _circle, delta)
		return
	if distance > farthest + 18:
		_run_step(_route(), _walk_speed("corre"), delta)
	else:
		_pace_step(_route(), delta)


## Apanhou muito de perto: salta para trás. Senu nas costas: cabo da lança.
func _react_to_pressure() -> void:
	_hits_taken = _hits_taken.filter(func(at: float) -> bool: return _time - at < 2.2)
	var to := _to_target()
	if to.length() > 44:
		return
	var behind := absf(angle_difference(to.angle(), _dir * PI / 4.0)) > deg_to_rad(100)
	if behind and float(_cooldowns.get("cabo", 0)) <= 0:
		start_attack("cabo")
	elif _hits_taken.size() >= 3:
		# Três acertos seguidos: ou sai de perto, ou responde na hora.
		_hits_taken.clear()
		if float(_cooldowns.get("passo_atras", 0)) <= 0 and rng.randf() < .55:
			start_attack("passo_atras")
		else:
			start_attack("combo" if _last != "combo" else "registro")


func select_attack(_distance: float) -> String:
	_intent = ""
	_choose()
	return _intent


# ------------------------------------------------------------- golpes
func start_attack(id: String) -> bool:
	id = FORMER.get(id, id)
	if mode not in [Mode.APPROACH, Mode.RECOVERY] or not cfg["golpes"].has(id):
		return false
	if int(cfg["golpes"][id]["fase"]) > phase and int(cfg["golpes"][id]["fase"]) != 9:
		return false
	_string = 0
	_queue.clear()
	_forget_record()
	if is_inside_tree():
		Sfx.play(self, "enemy_windup", global_position, -5, .8)
	if phase == 2 and _attack_count % 4 == 0:
		play_vocal("effort")
	_begin(id)
	return true


func _begin(id: String) -> void:
	golpe = id
	_attack_id = id
	_g = cfg["golpes"][id]
	mode = Mode.ATTACK
	state = State.WINDUP
	stage = "golpe"
	_attack_count += 1
	_string += 1
	_last = id
	_used[id] = true
	_cooldowns[id] = float(_g["recarga"])
	_done.clear()
	_locked.clear()
	_hold = 0.0
	_resting = false
	_pulled = false
	_travel = 0.0
	_ct = 0.0
	_former = ""
	velocity = Vector2.ZERO
	_aim = _to_target().normalized()
	if _aim.is_zero_approx():
		_aim = Vector2.from_angle(_dir * PI / 4.0)
	collision_mask = 1 | 2 | 4
	match id:
		"combo":
			_clip = "combo"
			_stop_second = rng.randf() < float(_g["para_no_segundo"])
		"investida": _clip = "prepara"
		"passo_atras": _clip = "pulo_atras"
		"lanca": _clip = "arremesso"
		"nomes":
			stage = "corrida"
			_clip = "corre"
			_plan_names()
		"ultimo_nome":
			stage = "centro"
			_clip = "salto"
		"sino", "advertencia", "guarita":
			_old_clip(str(_g["antigo"]))
			if id == "advertencia":
				var waits: Array = _g["segura"]
				_hold = float(waits[rng.randi() % waits.size()])
			elif id == "guarita":
				var cut := Guarita.pick(self)
				if not is_instance_valid(fence) or fence.is_queued_for_deletion():
					fence = Guarita.new()
					fence.setup(self, cfg["guarita"])
					get_parent().add_child(fence)
				fence.add_chain(cut)
		_: _clip = id
	attack_started.emit(id)


func _old_clip(id: String) -> void:
	_former = id
	_ct = 0.0


## Instante do toque `em` no relógio do clipe em uso.
func _moment(em: String) -> float:
	if _former != "":
		return AttackData.contact_time(AttackData.definition(_former))
	return Vista.event(_clip, em)


func _clip_length() -> float:
	return AttackData.duration(AttackData.definition(_former)) if _former != "" else Vista.duration(_clip)


func _attacking(delta: float) -> void:
	if _resting and _clip == "guarda" and _former == "":
		_rest(delta)
		return
	match golpe:
		"investida": _charge(delta)
		"salto": _leap(delta)
		"passo_atras": _backstep(delta)
		"lanca": _throw(delta)
		"nomes": _forgotten_names(delta)
		"ultimo_nome": _last_name(delta)
		"correntes": _chains(delta)
		_: _strike(delta)
	if mode == Mode.ATTACK:
		facing = _aim
		_note_frame(delta)


## Adianta o relógio e move o corpo pela raiz da animação.
func _advance(delta: float) -> float:
	var before := _ct
	var step := delta * _rate()
	if _hold > 0 and _former != "" and _ct + step >= _moment("contato") - .34:
		_hold -= delta
		_ct = maxf(_ct, _moment("contato") - .34)
		return before
	_ct += step
	if _former == "":
		var root := Vista.root_at(_clip, _ct) - Vista.root_at(_clip, before)
		if absf(root) > .001:
			_safe_move(AttackData.ground(_aim * root))
	return before


func _crossed(before: float, at: float) -> bool:
	return at >= 0 and before < at and _ct >= at


## A mira segue o Senu até `trava` antes do contato; aí a lança brilha e ele não corrige mais.
func _track(key: String, contact: float, delta: float, combo := false) -> void:
	if _locked.has(key):
		return
	if _ct >= contact - float(cfg["mira"]["trava"]) * _rate():
		_locked[key] = true
		_glint()
		return
	_aim_at_target(delta, float(cfg["mira"]["giro_no_combo" if combo else "giro"]))


func _aim_at_target(delta: float, degrees: float) -> void:
	var to := _to_target()
	if to.length() < 4:
		return
	var turn := clampf(angle_difference(_aim.angle(), to.angle()), -deg_to_rad(degrees) * delta, deg_to_rad(degrees) * delta)
	_aim = _aim.rotated(turn).normalized()
	_turn_to(_sticky(_aim, _dir), delta, .03)


func _glint() -> void:
	var at := Vector2.ZERO
	if _former == "":
		at = Vista.tip(_clip, _dir, _ct) - Vector2(0, _height)
	else:
		var spot: Array = Chao._meta["brilho"]["posicoes"].get("%s:%d" % [_former, _dir], [0, -60])
		at = Vector2(spot[0], spot[1])
	ground.book("brilho", global_position + at, 0, true)


func _strike(delta: float) -> void:
	var before := _advance(delta)
	var touches: Array = _g["toques"]
	for i in touches.size():
		var touch: Dictionary = touches[i]
		if golpe == "combo" and _stop_second and i == 2:
			break
		var wave: bool = str(touch["em"]) == "onda"
		var at := _moment(str(touch["em"]))
		var since := (_ct - at) / _rate()
		var key := str(touch["em"])
		if since < 0:
			if not _locked.has(key):
				_warn_area(touch, (at - _ct) / _rate() + maxf(0, _hold), key)
				_track(key, at, delta, i > 0)
				if touch["forma"].get("kind", "") == "disc":
					ground.move_mark(key, global_position, _aim)
			break
		if _crossed(before, at):
			_landed(touch)
		var window := float(touch["forma"].get("wave_seconds", .1))
		if since <= window:
			_touch(key, touch, since)
			if not wave:
				break
	if golpe == "guarita" and _crossed(before, _moment("contato")):
		_sound(AttackPlayer.CHAIN, -6)
		if is_instance_valid(performance.feedback):
			performance.feedback.shake(.3)
	if golpe == "combo" and _stop_second and _clip == "combo" and _ct >= Vista.event("combo", "ligacao"):
		_clip = "combo_fim2"
		_ct = 0.0
		_end_of_strike()
		return
	var finish := _moment("contato") + .4 if _former != "" else Vista.event(_clip, "recuperacao")
	if _crossed(before, finish):
		_end_of_strike()
		if mode != Mode.ATTACK or not _resting:
			return
	_drain_opening(delta)
	if _ct >= _clip_length():
		_rest(delta)


## Marca no chão só para golpe de área (círculo ou onda).
func _warn_area(touch: Dictionary, seconds: float, key: String) -> void:
	if _done.has("aviso_" + key) or touch["forma"].get("kind", "") not in ["disc", "ring"]:
		return
	if seconds > 1.3 and golpe != "ultimo_nome":
		return
	_done["aviso_" + key] = true
	ground.warn(touch["forma"], global_position, _aim, seconds, false, key)


func _landed(touch: Dictionary) -> void:
	state = State.STRIKE
	_since_contact = 0.0
	var shape: Dictionary = touch["forma"]
	var at := global_position + (AttackData.orient(AttackData.vector(shape["offset"]), _aim) if shape.has("offset") else AttackData.ground(_aim * 34))
	Sfx.play(self, "swing_enemy", global_position, 1, .82)
	if ECHOABLE.has(golpe):
		_record_hits.append({"t": _record_time, "forma": shape, "at": global_position, "aim": _aim, "dano": int(touch["dano"])})
	match str(shape.get("kind", "")):
		"disc":
			ground.book("impacto", at, 1 if float(shape["radius"]) > 40 else 0)
			if is_instance_valid(performance.feedback):
				performance.feedback.ground_impact(at, clampf(float(shape["radius"]) / 24.0, .9, 2.0), _aim, get_instance_id())
		"ring":
			ground.wave(shape, global_position)
			_sound(AttackPlayer.BELL, -8)
			if is_instance_valid(performance.feedback):
				performance.feedback.ground_dust(global_position, 8, get_instance_id())
		_:
			if is_instance_valid(performance.feedback):
				performance.feedback.ground_dust(at, 3, get_instance_id())


func _sound(stream: AudioStream, volume: float) -> void:
	var pool = Sfx.pool_for(self)
	if pool != null:
		pool.play_stream(stream, global_position, volume, .85, "SFX", self)


## Testa um toque do golpe atual contra o Senu. Esquiva e aparo gastam o toque.
func _touch(key: String, touch: Dictionary, since: float) -> int:
	if _done.has(key):
		return -1
	var result := touch_area(touch["forma"], int(touch["dano"]), bool(touch["aparo"]), global_position, _aim, since, self)
	if result >= 0:
		_done[key] = true
		if result == SenuPlayer.AttackResult.HIT and _g.has("empurra") and not target.dead:
			target._knockback = (target.global_position - global_position).normalized() * float(_g["empurra"])
	return result


## Área comum ao Porteiro, ao eco e aos nomes. -1 = não pegou; senão, SenuPlayer.AttackResult.
func touch_area(shape: Dictionary, damage: int, parry: bool, at: Vector2, aim: Vector2, since: float, attacker: Node = null) -> int:
	if not is_instance_valid(target) or bool(target.get("dead")):
		return -1
	if not AttackData.contains_point({"shape": shape}, target.global_position - at, aim, since, 6):
		return -1
	if not _sight(at, target.global_position).is_empty():
		return -1
	return target.receive_attack(damage, at, attacker, parry)


## O golpe acabou: emenda outro ou abre a brecha.
func _end_of_strike() -> void:
	state = State.RECOVER
	var next := _follow_up()
	if next != "":
		_begin(next)
		return
	_queue.clear()
	var span: Array = cfg["brecha"][_pace()]
	_opening = rng.randf_range(float(span[0]), float(span[1]))
	_resting = true
	_call_echo()


func _follow_up() -> String:
	if not _queue.is_empty():
		var queued: String = _queue.pop_front()
		if queued != golpe and int(cfg["golpes"][queued]["fase"]) != 0:
			return queued
	if _string >= (3 if phase == 2 else 2):
		return ""
	var distance := _to_target().length()
	var roll := rng.randf()
	match golpe:
		"passo_atras":
			if distance <= 125 and roll < .6:
				return "estoca"
			for id: String in ["investida", "lanca", "salto"]:
				if distance > 62 and float(_cooldowns.get(id, 0)) <= 0 and rng.randf() < .6:
					return id
		"investida":
			if distance < 72 and roll < (.7 if phase == 2 else .5):
				return "combo"
		"salto":
			if distance < 62 and roll < (.65 if phase == 2 else .4):
				return "combo"
		"combo":
			if _stop_second and distance < 40 and roll < .4:
				return "cabo"
			if phase == 2 and distance > 70 and roll < .3 and float(_cooldowns.get("salto", 0)) <= 0:
				return "salto"
		"cabo":
			if phase == 2 and distance < 90 and roll < .45:
				return "estoca"
		"estoca", "registro":
			if distance < 62 and roll < (.45 if phase == 2 else .2):
				return "combo"
		"correntes":
			if _pulled:
				return "registro" if roll < .5 else "combo"
	return ""


## Fim da animação: segura a guarda até a brecha acabar e volta a rondar.
func _rest(delta: float) -> void:
	if not _resting:
		_end_of_strike()
		if golpe == "" or not _resting:
			return
	_opening -= delta
	facing = _aim
	if _former != "" or not Vista.clip(_clip)["loop"]:
		_pose("guarda")
	_ct += delta
	if _opening <= 0:
		_begin_circling(rng.randf_range(.5, 1.3) if phase == 1 else rng.randf_range(.25, .8))


## Conta a brecha desde o fim do golpe, e não desde o fim da animação.
func _drain_opening(delta: float) -> void:
	if _resting and _ct < _clip_length():
		_opening -= delta


func _charge(delta: float) -> void:
	var touch: Dictionary = _g["toques"][0]
	match stage:
		"golpe":
			_travel += delta * _rate()
			_ct = minf(_travel, Vista.duration("prepara") - .001)
			var warning := float(_g["aviso"])
			if not _locked.has("corrida"):
				if _travel >= warning - float(cfg["mira"]["trava"]):
					_locked["corrida"] = true
					_glint()
				else:
					_aim_at_target(delta, float(cfg["mira"]["giro"]))
			if _travel >= warning:
				stage = "corrida"
				state = State.STRIKE
				_travel = 0.0
				_phase_walk = 0.0
				collision_mask = 1
				Sfx.play(self, "swing_enemy", global_position, 2, .7)
				_record_hits.append({"t": _record_time, "forma": touch["forma"], "at": global_position, "aim": _aim, "dano": int(touch["dano"]), "segue": true})
		"corrida":
			_since_contact = 0.0
			_aim_at_target(delta, 26.0)
			var tip := global_position + AttackData.ground(_aim * 46)
			var wall := _sight(global_position, tip)
			var speed := float(_g["velocidade"]) * float(cfg["ritmo"][_pace()])
			var moved := _run_step(_aim, speed, delta)
			_travel += moved
			_touch("corrida", touch, 0)
			if mode != Mode.ATTACK:
				return
			if not wall.is_empty() and _is_stone(wall["collider"]):
				_get_stuck(wall["position"])
			elif _to_target().dot(_aim) < -44 or _travel >= float(_g["alcance"]) or moved < speed * delta * .3 or _done.has("corrida") or not wall.is_empty():
				stage = "freia"
				_clip = "freia"
				_former = ""
				_ct = 0.0
		"freia":
			var before := _advance(delta)
			if _ct < .2:
				_touch("corrida", touch, 0)
			if mode != Mode.ATTACK:
				return
			if _crossed(before, Vista.event("freia", "recuperacao")):
				collision_mask = 1 | 2 | 4
				_end_of_strike()
				if mode != Mode.ATTACK or golpe != "investida":
					return
			_drain_opening(delta)
			if _ct >= _clip_length():
				_rest(delta)
		"presa":
			_advance(delta)
			if _ct >= _clip_length():
				_begin_circling(.4)


## Pilar, muro, braseiro ou estátua. Jarro, lenha e a corrente da guarita só fazem ele frear.
func _is_stone(node: Node) -> bool:
	for i in 3:
		if node == null:
			return false
		if str(node.get("kind")) in ["pillar", "torch", "statue", "wall"]:
			return true
		node = node.get_parent()
	return false


## A lança prende na pedra: a melhor brecha da investida. O pilar não quebra.
func _get_stuck(at: Vector2) -> void:
	stage = "presa"
	state = State.RECOVER
	_clip = "presa"
	_former = ""
	_ct = 0.0
	collision_mask = 1 | 2 | 4
	_forget_record()
	_sound(AttackPlayer.CHAIN, -4)
	if is_instance_valid(performance.feedback):
		performance.feedback.ground_impact(at, 1.4, _aim, get_instance_id())
		performance.feedback.shake(.45, _aim)


## Voo entre dois pontos do chão; a altura só muda o desenho.
func _fly(before: float) -> void:
	var up := Vista.event("salto", "decola")
	var down := Vista.event("salto", "contato")
	if _ct <= up:
		return
	if before <= up:
		_from = global_position
		collision_layer = 0
	var k := clampf((_ct - up) / (down - up), 0, 1)
	global_position = _from.lerp(_to, k)
	_height = sin(k * PI) * float(cfg["golpes"]["salto"]["altura"])
	if k >= 1:
		_height = 0.0
		collision_layer = 4


func _landing(wanted: Vector2) -> Vector2:
	for i in 12:
		var at := wanted.lerp(global_position, i / 12.0)
		if _spot_free(at):
			return at
	return global_position


func _leap(delta: float) -> void:
	var touch: Dictionary = _g["toques"][0]
	var before := _ct
	_ct += delta * _rate()
	var up := Vista.event("salto", "decola")
	var down := Vista.event("salto", "contato")
	if _ct < up:
		_aim_at_target(delta, float(cfg["mira"]["giro"]))
	if _crossed(before, up):
		_glint()
		_aim = _to_target().normalized() if _to_target().length() > 4 else _aim
		_dir = Vista.index_of(_aim)
		var reach := minf(_to_target().length(), float(_g["max"])) - 30.0
		_to = _landing(global_position + AttackData.ground(_aim * maxf(0, reach)))
		ground.warn(touch["forma"], _to, _aim, (down - _ct) / _rate())
	if before < down:
		_fly(before)
	if _crossed(before, down):
		global_position = _to
		_landed(touch)
	if _ct >= down and (_ct - down) / _rate() <= .1:
		_touch("contato", touch, 0)
		if mode != Mode.ATTACK:
			return
	if _crossed(before, Vista.event("salto", "recuperacao")):
		_end_of_strike()
		if golpe != "salto":
			return
	_drain_opening(delta)
	if _ct >= _clip_length():
		_rest(delta)


func _backstep(delta: float) -> void:
	var before := _ct
	_ct += delta * _rate()
	var up := Vista.event("pulo_atras", "decola")
	var down := Vista.event("pulo_atras", "pousa")
	var step := clampf((minf(_ct, down) - maxf(before, up)) / (down - up), 0, 1)
	if step > 0:
		_safe_move(AttackData.ground(-_aim * float(_g["recuo"]) * step))
	var k := clampf((_ct - up) / (down - up), 0, 1)
	_height = sin(k * PI) * 9.0
	if _crossed(before, down):
		_height = 0.0
		if is_instance_valid(performance.feedback):
			performance.feedback.ground_dust(global_position, 5, get_instance_id())
	if _ct >= down:
		_aim_at_target(delta, 300)
	if _ct >= _clip_length():
		_height = 0.0
		var next := _follow_up()
		if next != "":
			_begin(next)
		else:
			_begin_circling(rng.randf_range(.3, .7))


func _throw(delta: float) -> void:
	match stage:
		"golpe":
			var before := _advance(delta)
			var release := Vista.event("arremesso", "solta")
			if _ct < release:
				_track("ida", release, delta)
			if _crossed(before, release):
				state = State.STRIKE
				_since_contact = 0.0
				Sfx.play(self, "swing_enemy", global_position, 2, 1.1)
				spear = Lanca.new()
				spear.setup(self, _g, _aim)
				get_parent().add_child(spear)
			if _ct >= _clip_length():
				stage = "desarmado"
				_pose("desarmado")
		"desarmado":
			state = State.RECOVER
			_ct += delta
			_aim_at_target(delta, 120)
			if not is_instance_valid(spear) or spear.is_queued_for_deletion():
				stage = "pega"
				_clip = "pega"
				_ct = 0.0
				_sound(AttackPlayer.CHAIN, -10)
		"pega":
			_advance(delta)
			if _ct >= _clip_length():
				_queue.clear()
				_begin_circling(rng.randf_range(.5, .9))


func _chains(delta: float) -> void:
	var touch: Dictionary = _g["toques"][0]
	var before := _advance(delta)
	var contact := Vista.event("correntes", "contato")
	var pull := Vista.event("correntes", "puxa")
	if _ct < contact:
		_track("contato", contact, delta)
	if _crossed(before, contact):
		_since_contact = 0.0
		state = State.STRIKE
		_sound(AttackPlayer.CHAIN, -4)
	var since := (_ct - contact) / _rate()
	var hand := global_position + Vista.tip(_clip, _dir, _ct) * .82
	var reach := float(touch["forma"]["reach"])
	if since >= 0 and since <= .14:
		var shape: Dictionary = touch["forma"].duplicate()
		shape["reach"] = reach * clampf(since / .1, .1, 1)
		if not _done.has("contato"):
			var result := touch_area(shape, int(touch["dano"]), true, global_position, _aim, 0, self)
			if mode != Mode.ATTACK:
				return
			if result >= 0:
				_done["contato"] = true
				_pulled = result == SenuPlayer.AttackResult.HIT and not bool(target.dead)
	if since >= 0 and _ct < pull + .3:
		var end := hand.lerp(global_position + AttackData.ground(_aim * reach) + Vector2(0, -12), clampf(since / .1, 0, 1))
		if _pulled:
			end = target.global_position + Vector2(0, -14)
		elif _ct > pull:
			end = end.lerp(hand, clampf((_ct - pull) / .25, 0, 1))
		ground.chain = [hand, end]
	else:
		ground.chain = []
	if _pulled and _ct >= pull and _ct < pull + .3:
		var gap := _to_target().length() - float(_g["puxa_ate"])
		if gap > 0:
			target.move_and_collide((global_position - target.global_position).normalized() * minf(gap, 380 * delta))
	if _crossed(before, Vista.event("correntes", "recuperacao")):
		_end_of_strike()
		if golpe != "correntes":
			ground.chain = []
			return
	_drain_opening(delta)
	if _ct >= _clip_length():
		ground.chain = []
		_rest(delta)


## Corre cruzando a arena e deixa nomes acesos por onde passa.
func _plan_names() -> void:
	var to := _to_target()
	var side := to.normalized().orthogonal() * (22.0 if rng.randf() < .5 else -22.0)
	_aim = (to + side).normalized()
	_name_at = 0.0


func _forgotten_names(delta: float) -> void:
	if stage == "corrida":
		var moved := _run_step(_aim, float(_g["corrida"]), delta)
		_travel += moved
		if _travel >= _name_at:
			_name_at += float(_g["espaco"])
			_names.append(ground.add_name(global_position))
		if moved < .3 and _names.size() < 4 and _turn_away_from_wall():
			return
		if _names.size() >= int(_g["quantos"]) or moved < .3:
			stage = "crava"
			_old_clip(str(_g["antigo"]))
			_aim = _to_target().normalized()
			_dir = Vista.index_of(_aim)
		return
	var before := _advance(delta)
	var contact := _moment("contato")
	if _ct < contact:
		_track("nome", contact, delta)
	if _crossed(before, contact):
		ground.book("impacto", global_position + AttackData.ground(_aim * 30))
		_sound(AttackPlayer.BELL, -12)
		for i in _names.size():
			_names[i]["blast"] = float(_names[i]["t"]) + .5 + i * float(_g["intervalo"])
	if _crossed(before, contact + .35):
		_end_of_strike()
		if golpe != "nomes":
			return
	_drain_opening(delta)
	if _ct >= _clip_length():
		_rest(delta)


func _turn_away_from_wall() -> bool:
	for turn in [1.0, -1.0, 1.8, -1.8, 2.6]:
		var way := _aim.rotated(turn)
		if _spot_free(global_position + AttackData.ground(way * 40)):
			_aim = way
			return true
	return false


func _tick_names(_delta: float) -> void:
	for entry in _names:
		if float(entry["blast"]) < 0 or float(entry["t"]) < float(entry["blast"]) or entry.has("done"):
			continue
		entry["done"] = true
		var touch: Dictionary = cfg["golpes"]["nomes"]["toques"][0]
		if is_instance_valid(performance.feedback):
			performance.feedback.ground_impact(entry["at"], .75, Vector2.UP, get_instance_id())
		ground.book("impacto", entry["at"])
		touch_area(touch["forma"], int(touch["dano"]), false, entry["at"], Vector2.RIGHT, 0)
	if not _names.is_empty() and _names.all(func(entry: Dictionary) -> bool: return entry.has("done")):
		_names.clear()


func _last_name(delta: float) -> void:
	if stage == "centro":
		var before := _ct
		_ct += delta * _rate()
		if _crossed(before, Vista.event("salto", "decola")):
			_to = _landing(fence.middle() if is_instance_valid(fence) and fence.closed() else PortLayout.iso(CENTRE))
			_aim = _metric(_to - global_position).normalized() if global_position.distance_to(_to) > 8 else _aim
			_dir = Vista.index_of(_aim)
		_fly(before)
		if _ct >= Vista.event("salto", "contato"):
			global_position = _to
			if is_instance_valid(performance.feedback):
				performance.feedback.ground_dust(global_position, 10, get_instance_id())
				performance.feedback.shake(.25)
			stage = "crava"
			_old_clip(str(_g["antigo"]))
			play_vocal("effort")
			_aim = _to_target().normalized()
			_dir = Vista.index_of(_aim)
		return
	_strike(delta)


# ------------------------------------------------------------- desequilíbrio
func on_parried(precise: bool) -> void:
	if mode != Mode.ATTACK:
		return
	var parried := golpe
	receive_hit(5, target.global_position, false)
	if mode in [Mode.TRANSITION, Mode.DEFEAT, Mode.DEAD, Mode.STAGGER]:
		return
	_add_poise(float(cfg["postura"]["aparo_perfeito" if precise else "aparo"]))
	if mode == Mode.STAGGER:
		return
	_stagger(1.5 if parried == "advertencia" else ((2.1 if precise else .9) if parried == "ultimo_nome" else .8))


## Lança aparada no ar: volta sem ferir e pesa no desequilíbrio.
func spear_parried() -> void:
	_add_poise(float(cfg["postura"]["aparo"]))


func _add_poise(amount: float) -> void:
	if mode == Mode.STAGGER:
		return
	poise += amount
	_poise_rest = float(cfg["postura"]["espera"])
	if poise >= float(cfg["postura"]["maximo"]):
		poise = 0.0
		_break_guard()


func _drop_attack() -> void:
	if _height > 0.0:
		_height = 0.0
		if _spot_free(_to):
			global_position = _to
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	golpe = ""
	_queue.clear()
	ground.chain = []
	ground.clear()
	_names.clear()
	_forget_record()
	if is_instance_valid(spear):
		spear.queue_free()
	spear = null


## Cai de joelhos por cerca de 2 segundos.
func _break_guard() -> void:
	_drop_attack()
	mode = Mode.STAGGER
	state = State.STAGGER
	_down = "quebra"
	_pose("quebra")
	_ct = 0.0
	_gap = float(cfg["postura"]["joelhos"])
	Sfx.play(self, "parry", global_position, 0, .7)
	if is_instance_valid(performance.feedback):
		performance.feedback.shake(.4)
		performance.feedback.ground_dust(global_position, 8, get_instance_id())


func _stagger(seconds: float) -> void:
	_drop_attack()
	super._stagger(seconds)
	performance.visible = false
	_down = "tonto"
	narrative_clip = "stagger"


func _fallen(delta: float) -> void:
	state = State.STAGGER
	_ct += delta
	narrative_elapsed += delta
	if _down == "quebra" and _ct >= _clip_length():
		_down = "joelho"
		_pose("joelho")
	elif _down == "levanta" and _ct >= _clip_length():
		_begin_circling(.35)
	elif _down in ["joelho", "tonto"]:
		_gap -= delta
		if _gap <= 0:
			if _down == "tonto":
				_begin_circling(.4)
				_pose("guarda")
			else:
				_down = "levanta"
				_pose("levanta")


## Acerto do Senu: clarão e tranco, sem parar o Porteiro.
func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if mode in [Mode.DORMANT, Mode.INTRO, Mode.TRANSITION, Mode.DEFEAT, Mode.DEAD] or amount <= 0:
		return
	super.receive_hit(amount, from_position, false)
	if mode in [Mode.TRANSITION, Mode.DEFEAT, Mode.DEAD]:
		return
	_jolt = .1
	_jolt_way = (global_position - from_position).normalized()
	_hits_taken.append(_time)
	_add_poise(amount * float(cfg["postura"]["por_dano"]) + (float(cfg["postura"]["golpe_forte"]) if stagger else 0.0))


# ------------------------------------------------------------- eco (fase 2)
func _forget_record() -> void:
	_record.clear()
	_record_hits.clear()
	_record_time = 0.0


## Guarda cada quadro do combo para o eco refazer o mesmo caminho.
func _note_frame(delta: float) -> void:
	if phase != 2 or _resting:
		return
	if golpe not in ECHOABLE and golpe != "passo_atras":
		_forget_record()
		return
	if _former != "":
		return
	_record_time += delta
	_record.append({"t": _record_time, "clip": _clip, "frame": _frame(), "dir": _dir, "at": global_position, "alto": _height, "ct": _ct})


func _call_echo() -> void:
	if phase != 2 or _echo_wait > 0 or _record_hits.is_empty() or is_instance_valid(echo):
		return
	_echo_wait = float(cfg["eco"]["recarga"])
	echo = Eco.new()
	echo.setup(self, _record.duplicate(), _record_hits.duplicate(), cfg["eco"])
	get_parent().add_child(echo)
	_forget_record()


## Falta quanto para o próximo contato do Porteiro? O eco espera para nunca acertar junto.
func contact_near(margin: float) -> bool:
	if _since_contact < margin:
		return true
	if mode != Mode.ATTACK or _resting or _g.is_empty():
		return false
	if golpe == "investida":
		return stage == "corrida" or (stage == "golpe" and _travel > float(_g["aviso"]) - margin)
	for touch: Dictionary in _g["toques"]:
		var at := _moment("contato" if str(touch["em"]) in ["onda", "nome", "ida"] else str(touch["em"]))
		if at >= 0 and at > _ct and (at - _ct) / _rate() < margin:
			return true
	return false


# ------------------------------------------------------------- desenho
func _frame() -> int:
	var info := Vista.clip(_clip)
	if info.has("passada"):
		return posmod(floori(_phase_walk * info["ticks"].size()), info["ticks"].size())
	return Vista.frame_at(_clip, _ct)


func _trace_blade() -> void:
	var blade: Array = []
	if mode == Mode.ATTACK and _former == "" and not Vista.clip(_clip).get("rastro", {}).is_empty():
		blade = Vista.blade(_clip, _dir, _ct)
	if blade.is_empty():
		_blade_was = false
		return
	if not _blade_was:
		_stroke += 1
	_blade_was = true
	var lift := global_position - Vector2(0, _height)
	ground.add_blade(lift + blade[0], lift + blade[1], _stroke)


func _draw() -> void:
	var narrative: bool = mode in [Mode.DORMANT, Mode.INTRO, Mode.TRANSITION, Mode.DEFEAT, Mode.DEAD]
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, .36))
	draw_circle(Vector2.ZERO, 10 - _height * .06, Color(0, 0, 0, .3))
	draw_set_transform(Vector2.ZERO)
	if narrative:
		GateView.draw_live(self, narrative_clip, "down_right", narrative_elapsed)
		return
	var shift := (_jolt_way * (2.0 if _jolt > .05 else 1.0)).round() if _jolt > 0 else Vector2.ZERO
	shift.y -= roundf(_height)
	if (mode == Mode.STAGGER and _down == "tonto") or (_former != "" and mode == Mode.ATTACK):
		draw_set_transform(shift)
		var name := "stagger" if mode == Mode.STAGGER else _former
		GateView.draw_live(self, name, ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"][_dir], narrative_elapsed if mode == Mode.STAGGER else _ct)
		draw_set_transform(Vector2.ZERO)
		return
	Vista.draw(self, _clip, _dir, _frame(), shift)
