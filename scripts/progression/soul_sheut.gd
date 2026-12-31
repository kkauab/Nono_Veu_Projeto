extends Node
## Sheut, a Sombra (fase 6, entrega 2; docs/CATACUMBAS.md). A mesma sombra que guarda o que Senu
## perde ao morrer (death_shade.gd) agora obedece.
##
## V solta a sombra por até 5 s: o corpo fica ajoelhado e apagado, a sombra corre com as mesmas
## teclas, passa grades (grupo `sheut_bars`) e a beira da água funda e do poço (`crypt_brinks`),
## não passa parede nem vazio e não se afasta mais de 12 tiles do corpo. Ela só aciona peças do
## grupo `sheut_targets`. Se a peça responde, o efeito vale na hora e começa a promessa: em 12 s o
## corpo precisa fazer a mesma coisa. Cumprida, fica; desfeita, Senu volta ao ponto de partida e
## só então a peça desfaz. Falhar não tira vida: o custo é o tempo e a recarga.
##
## Na luta das Irmãs do Eco, e perto de inimigo acordado depois da vitória, V vira um lançamento:
## a sombra corre 120 px para a marca da mira (sem mouse, para onde Senu olha) e prende-se por 3 s
## aos pés do primeiro inimigo que cruza (meta `sheut_mark_until`). Ela não fere; o próximo golpe do corpo rende +50% e gasta a marca.
##
## Nada aqui grava. A peça cumpre pelo caminho normal (collected), que só vai ao disco numa torre,
## e a torre recusa meditar com uma promessa aberta.
##
## Contrato das peças (Node2D no grupo `sheut_targets`):
##   sheut_kind() -> String        "lever": E da sombra a até 43 px; "plate": a sombra pisa
##   promise_open(game) -> bool    efeito provisório agora; false = nada prometido, sem custo
##   promise_kept(game) -> bool    perguntado a cada quadro da promessa: true quando o corpo cumpriu
##                                 (e a peça já registrou o ID pelo caminho normal)
##   promise_undo(game)            desfaz o efeito provisório (chamado depois do teleporte)
##   opcionais: sheut_radius() -> float (placa; padrão 14 px de chão), sheut_sound() -> String
## Placas perguntam `Sheut.weighs(game, centro, raio)`: só pesam enquanto há alguém em cima.

signal shadow_released(start: Vector2)
signal shadow_ended(reason: String)
signal promise_started(piece: Node2D)
signal promise_kept(piece: Node2D)
signal promise_broken(piece: Node2D)
signal shadow_cast()
signal enemy_marked(enemy: Node2D)

const Souls = preload("res://scripts/progression/soul_abilities.gd")
const SenuView = preload("res://scripts/actors/senu_3d2d_view.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const LifePlan = preload("res://scripts/world/life_house_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Sisters = preload("res://scripts/world/sisters_link.gd")
const SCRIPT_PATH := "res://scripts/progression/soul_sheut.gd"

const ID := "sheut"
const ACTION := "soul_shadow"
const TARGETS := "sheut_targets"
const BARS := "sheut_bars"
const BRINKS := "crypt_brinks"
const PHASE_SECONDS := 5.0
const PROMISE_SECONDS := 12.0
const WARN_SECONDS := 3.0
const RETURN_SECONDS := .25
const COOLDOWN := 2.0
const COOLDOWN_CANCEL := 1.0
const LEASH_TILES := 12.0
const ENEMY_REACH := 155.0
const RADIUS := 6.0
const CAST_REACH := 120.0
const CAST_SECONDS := .35
const CAST_LOCK := .25
const CAST_WIDTH := 18.0
const CAST_COOLDOWN := 6.0
const MARK := "sheut_mark_until"
const MARK_SECONDS := 3.0
const MARK_SCALE := 1.5
## O mesmo alcance do E do corpo (port_demo._physics_process).
const REACH := 43.0
const PLATE_RADIUS := 14.0
const ISO_Y := .70
const TONE := Color(.18, .12, .30, .75)
const VIOLET := Color("8a7fb8")
const GOLD := Color("dcc28c")
const NOTE := Color("c9bde8")
const BROKEN := Color("d9ad8a")
const BODY_TINT := Color(.60, .58, .72)
const WAITING := "A sombra ainda espera o corpo."
const FIRST_PROMISE := "A sombra prometeu. O corpo cumpre."
const FIRST_FLAG := "sheut_prometeu"
const FIRST_FAIL :="O corpo precisa fazer o que a sombra fez."
const SILENT := "-"
const SHADER := "shader_type canvas_item;\nuniform vec4 tone : source_color = vec4(.18, .12, .30, .75);\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tfloat l = dot(c.rgb, vec3(.3, .59, .11));\n\tvec3 dark = vec3(.03, .015, .06);\n\tCOLOR = vec4(mix(dark, tone.rgb * 2.0, clamp(l * 1.2, 0., 1.)), c.a * tone.a);\n}\n"

enum State { IDLE, SHADOW, PROMISE, CAST }

var game: Node
var state := State.IDLE
var phase_left := 0.0
var promise_left := 0.0
var cooldown := 0.0
## Pés do corpo quando a sombra saiu: para onde a promessa desfeita devolve Senu.
var start := Vector2.ZERO
var target: Node2D
var shadow: ShadowBody
## Plano B (a sombra que repete): posição e ação da sombra, 10 vezes por segundo.
var trace: Array = []
var _saved_controls := true
var _saved_tint := Color.WHITE
var _camera: Camera2D
var _camera_base := Vector2.ZERO
var _health := 0
var _clock := 0.0
var _trace_clock := 0.0
var _on_plates := {}
var _focus: Node2D
var _cast_time := 0.0
var _cast_from := Vector2.ZERO
var _cast_step := Vector2.ZERO
var _cast_held := false
var _marked: Node2D
var _mark_until := 0.0
var _mark_shadow: MarkShadow
var _ring: FootRing
var _tether: Tether
static var _shader: Shader


# ---------------------------------------------------------------- interface (estática)

## port_demo._ready, depois de Senu existir.
static func install(game) -> Node:
	var node: Node = load(SCRIPT_PATH).new()
	node.name = "Sheut"
	node.game = game
	game.add_child(node)
	game.set_meta("sheut_node", node)
	return node


static func of(game) -> Node:
	var node: Variant = game.get_meta("sheut_node", null) if is_instance_valid(game) else null
	return node as Node if is_instance_valid(node) else null


## A sombra anda: o E e o resto do quadro do corpo ficam com ela.
static func capturing(game) -> bool:
	var node := of(game)
	return node != null and node.state == State.SHADOW


## Há uma promessa aberta (a torre e a escada do limiar recusam).
static func promising(game) -> bool:
	var node := of(game)
	return node != null and node.state == State.PROMISE


## Para a torre e a escada: recusa com o texto da promessa e devolve true; sem promessa, false.
static func refuses(game) -> bool:
	if not promising(game):
		return false
	if game.hud != null:
		game.hud.toast(WAITING, NOTE, 3.0)
	return true


## port_demo._on_player_died, antes da sombra da morte.
static func on_death(game) -> void:
	var node := of(game)
	if node != null:
		node.body_died()


## Solta a sombra (a tecla V chama isto). false se não começou.
static func release(game) -> bool:
	var node := of(game)
	return node != null and node.try_release()


## O golpe do corpo gasta a marca (player._damage_enemy). `eclipse` é o dano já com a marca da
## árvore: as duas não somam, vale a maior.
static func spend_mark(amount: int, eclipse: int, body: Node) -> int:
	if amount <= 0 or not body.has_meta(MARK):
		return eclipse
	body.remove_meta(MARK)
	return maxi(eclipse, roundi(amount * MARK_SCALE))


## O corpo, ou a sombra solta, está a até `radius` px de chão de `center`.
static func weighs(game, center: Vector2, radius: float) -> bool:
	var feet: Array = []
	var player: Node2D = game.player
	if is_instance_valid(player) and not bool(player.get("dead")) and not game.respawning:
		feet.append(player.global_position)
	var node := of(game)
	if node != null and node.state == State.SHADOW and is_instance_valid(node.shadow):
		feet.append(node.shadow.global_position)
	for at: Vector2 in feet:
		var offset := at - center
		if Vector2(offset.x, offset.y / ISO_Y).length() <= radius:
			return true
	return false


## Entrega a alma (o pedestal da Câmara da Sombra chama isto). true só na primeira vez.
static func grant(game) -> bool:
	if not Souls.grant(game.store.data, ID):
		return false
	game.store.collect("cata_sheut", 0)
	if game.hud != null:
		game.hud.toast("Alma · Sheut, a Sombra · V solta a sombra", GOLD, 6.0)
	return true


# ---------------------------------------------------------------- estados

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ring = FootRing.new()
	_ring.sheut = self
	_ring.name = "SheutAnel"
	_ring.show_behind_parent = true
	game.player.add_child(_ring)
	_tether = Tether.new()
	_tether.sheut = self
	_tether.name = "SheutFio"
	_tether.z_index = 2
	game.world_stage.add_child(_tether)


## Motivo para não começar agora: "" pode; SILENT não diz nada.
func refusal() -> String:
	var player: Node2D = game.player
	if not Souls.has(game.store.data, ID):
		return SILENT
	if player == null or bool(player.get("dead")) or not bool(player.get("controls_enabled")) or game.respawning \
			or game.house_busy or game.opening_active or game.get_tree().paused or is_instance_valid(game.get("tower_item")):
		return SILENT
	if game.at_sea or game.sea_busy or bool(game.get_meta("swimming", false)):
		return "SHEUT · aqui não"
	if state == State.PROMISE:
		return "SHEUT · a sombra espera o corpo"
	if state != State.IDLE or cooldown > 0.0:
		return "SHEUT · a sombra ainda volta"
	if _watched() and not _casts():
		return "SHEUT · olhos demais"
	return ""


## Um inimigo acordado perto do corpo.
func _watched() -> bool:
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		if enemy is VeilEnemy and not enemy.dead and enemy.state != VeilEnemy.State.WAIT and enemy.state != VeilEnemy.State.DEAD \
				and enemy.global_position.distance_to(game.player.global_position) <= ENEMY_REACH:
			return true
	return false


## V agora é o lançamento: sempre na luta das Irmãs; depois da vitória, com inimigo acordado perto.
func _casts() -> bool:
	return Sisters.active(game) or (Sisters.won(game) and _watched())


func try_release() -> bool:
	if _casts():
		return try_cast()
	var why := refusal()
	if why != "":
		if why != SILENT:
			game.player.combat_feedback.emit(why, NOTE)
		return false
	var player: SenuPlayer = game.player
	start = player.global_position
	player.cancel_actions()
	_saved_controls = player.controls_enabled
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	player.play_gesture("meditar", PHASE_SECONDS + 1.0)
	_saved_tint = player.self_modulate
	player.self_modulate = BODY_TINT
	_health = player.health
	_camera = player.get_node_or_null("IsometricCamera")
	if _camera != null:
		_camera_base = _camera.position
	shadow = ShadowBody.new()
	shadow.name = "SombraSolta"
	shadow.sheut = self
	shadow.position = start
	game.actors.add_child(shadow)
	for group in [BARS, BRINKS]:
		for node in game.get_tree().get_nodes_in_group(group):
			for body in [node] + node.get_children():
				if body is PhysicsBody2D:
					shadow.add_collision_exception_with(body)
	for item in game.get_tree().get_nodes_in_group("interactables"):
		item.highlighted = false
	game.nearest = null
	state = State.SHADOW
	_ring.set_process(true)
	_tether.set_process(true)
	phase_left = PHASE_SECONDS
	trace = []
	_trace_clock = 0.0
	_on_plates = {}
	_record("solta")
	_sound(player, "power_shadow")
	player.combat_feedback.emit("SHEUT", NOTE)
	shadow_released.emit(start)
	return true


func try_cast() -> bool:
	var why := refusal()
	if why != "":
		if why != SILENT:
			game.player.combat_feedback.emit(why, NOTE)
		return false
	var player: SenuPlayer = game.player
	if player._dodge_timer > 0.0:
		return false
	player.cancel_actions()
	player.controls_enabled = false
	_cast_held = true
	_cast_time = 0.0
	start = player.global_position
	_cast_from = start
	# Como J e K: para a marca da mira se o mouse manda, senão para onde Senu olha.
	var heading: Vector2 = player._aim_direction(false).normalized()
	if heading == Vector2.ZERO: heading = Vector2.RIGHT
	player.facing = heading
	_cast_step = Vector2(heading.x, heading.y * ISO_Y) * CAST_REACH * _clear_share(heading)
	shadow = ShadowBody.new()
	shadow.name = "SombraLancada"
	shadow.sheut = self
	shadow.position = start
	shadow.heading = heading
	shadow.speed = CAST_REACH / CAST_SECONDS
	game.actors.add_child(shadow)
	shadow.get_node("Pes").disabled = true
	state = State.CAST
	cooldown = CAST_COOLDOWN
	_sound(player, "power_shadow", 1.25)
	shadow_cast.emit()
	return true


## Quanto do lançamento cabe até a primeira parede (0 a 1). Grades e beiras não seguram a sombra.
func _clear_share(heading: Vector2) -> float:
	var full := Vector2(heading.x, heading.y * ISO_Y) * CAST_REACH
	var query := PhysicsRayQueryParameters2D.create(start, start + full, 1)
	var skip: Array[RID] = [game.player.get_rid()]
	for group in [BARS, BRINKS]:
		for node in game.get_tree().get_nodes_in_group(group):
			for body in [node] + node.get_children():
				if body is CollisionObject2D:
					skip.append(body.get_rid())
	query.exclude = skip
	var hit: Dictionary = game.player.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	return clampf((start.distance_to(hit["position"]) - RADIUS) / maxf(full.length(), 1.0), 0.0, 1.0)


func _tick_cast(delta: float) -> void:
	var before := _cast_time
	_cast_time = minf(CAST_SECONDS, _cast_time + delta)
	if _cast_time >= CAST_LOCK:
		_free_body()
	var from := _cast_from + _cast_step * (before / CAST_SECONDS)
	var to := _cast_from + _cast_step * (_cast_time / CAST_SECONDS)
	shadow.global_position = to
	shadow.distance += CAST_REACH * delta / CAST_SECONDS
	shadow.get_node("Figura").queue_redraw()
	# Só o grupo `enemies` tem corpo: pelo eco das Irmãs a sombra passa sem nada acontecer.
	var best: Node2D = null
	var nearest := INF
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		if not enemy is Node2D or bool(enemy.get("dead")) or not enemy.has_method("receive_hit"):
			continue
		if _metric(Geometry2D.get_closest_point_to_segment(enemy.global_position, from, to) - enemy.global_position) > CAST_WIDTH:
			continue
		var away := _metric(enemy.global_position - _cast_from)
		if away < nearest:
			nearest = away
			best = enemy
	if best != null:
		_mark(best)
		_end_cast(false)
	elif _cast_time >= CAST_SECONDS:
		_end_cast(true)


static func _metric(offset: Vector2) -> float:
	return Vector2(offset.x, offset.y / ISO_Y).length()


func _mark(enemy: Node2D) -> void:
	clear_mark()
	_marked = enemy
	_mark_until = _clock + MARK_SECONDS
	enemy.set_meta(MARK, _mark_until)
	_mark_shadow = MarkShadow.new()
	_mark_shadow.name = "SombraPresa"
	_mark_shadow.sheut = self
	_mark_shadow.show_behind_parent = true
	enemy.add_child(_mark_shadow)
	_sound(enemy, "parry", .72)
	game.player.combat_feedback.emit("SOMBRA PRESA", NOTE)
	enemy_marked.emit(enemy)


## A marca acaba pelo tempo, pelo golpe, pela morte de um dos dois ou porque a luta a cancelou.
func clear_mark() -> void:
	if is_instance_valid(_marked) and _marked.has_meta(MARK):
		_marked.remove_meta(MARK)
	_marked = null
	if is_instance_valid(_mark_shadow):
		_mark_shadow.let_go()
	_mark_shadow = null


func _tick_mark() -> void:
	if not is_instance_valid(_marked):
		_marked = null
		_mark_shadow = null
	elif not _marked.has_meta(MARK) or _clock >= _mark_until or bool(_marked.get("dead")):
		clear_mark()


func _end_cast(home: bool) -> void:
	# Preso ao alvo antes dos 0,25 s, o corpo ainda cumpre o resto da trava.
	if home:
		_free_body()
	if is_instance_valid(shadow):
		if home:
			shadow.fly_home(game.player)
		else:
			shadow.queue_free()
	shadow = null
	state = State.IDLE


## Devolve o corpo depois de CAST_LOCK. Morto no meio do lançamento também: quem está morto não age,
## e ninguém mais lembraria de devolver o controle ao renascer.
func _free_body() -> void:
	if _cast_held:
		game.player.controls_enabled = true
	_cast_held = false


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_clock += delta
	if game == null or not is_instance_valid(game.player):
		return
	if _marked != null:
		_tick_mark()
	if _cast_held and state != State.CAST:
		_cast_time += delta
		if _cast_time >= CAST_LOCK:
			_free_body()
	match state:
		State.CAST:
			_tick_cast(delta)
		State.SHADOW:
			_tick_shadow(delta)
		State.PROMISE:
			_tick_promise(delta)
			if state == State.PROMISE and Input.is_action_just_pressed(ACTION):
				try_release()
		_:
			if InputMap.has_action(ACTION) and Input.is_action_just_pressed(ACTION):
				try_release()


func _tick_shadow(delta: float) -> void:
	var player: SenuPlayer = game.player
	if player.dead or player.health < _health:
		# Dano na fase: tudo volta, não há efeito a desfazer.
		_end_shadow("dano", COOLDOWN_CANCEL)
		return
	_health = player.health
	phase_left -= delta
	if phase_left <= 0.0 or Input.is_action_just_pressed(ACTION):
		_end_shadow("tempo" if phase_left <= 0.0 else "tecla", COOLDOWN_CANCEL)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	shadow.step(delta, input, player.move_speed * player.sprint_multiplier)
	if _camera != null:
		_camera.position = _camera_base + ((shadow.global_position - player.global_position) * .5).round()
	_trace_clock += delta
	if _trace_clock >= .1:
		_trace_clock = fmod(_trace_clock, .1)
		_record("")
	# E só vale para a sombra; o aviso de interação a segue.
	var focus := _lever_near(shadow.global_position)
	if focus != _focus:
		if is_instance_valid(_focus) and "highlighted" in _focus:
			_focus.highlighted = false
		_focus = focus
	if focus != null and "highlighted" in focus:
		focus.highlighted = true
	game.nearest = focus if focus is PortInteractable else null
	if focus != null and Input.is_action_just_pressed("interact"):
		_touch(focus)
		if state != State.SHADOW:
			return
	for piece in game.get_tree().get_nodes_in_group(TARGETS):
		if not _kind(piece, "plate"):
			continue
		var radius: float = piece.sheut_radius() if piece.has_method("sheut_radius") else PLATE_RADIUS
		var offset: Vector2 = shadow.global_position - piece.global_position
		var on := Vector2(offset.x, offset.y / ISO_Y).length() <= radius
		var key := piece.get_instance_id()
		if on and not _on_plates.has(key):
			_on_plates[key] = true
			_touch(piece)
			if state != State.SHADOW:
				return
		elif not on:
			_on_plates.erase(key)


func _lever_near(at: Vector2) -> Node2D:
	var best: Node2D = null
	var distance := REACH
	for piece in game.get_tree().get_nodes_in_group(TARGETS):
		if not _kind(piece, "lever") or ("active" in piece and not piece.active):
			continue
		var candidate: float = at.distance_to(piece.global_position)
		if candidate < distance:
			distance = candidate
			best = piece
	return best


static func _kind(piece: Node, kind: String) -> bool:
	return piece is Node2D and piece.has_method("sheut_kind") and str(piece.sheut_kind()) == kind


func _touch(piece: Node2D) -> void:
	_record("%s:%s" % [piece.sheut_kind(), str(piece.get("item_id")) if "item_id" in piece else str(piece.name)])
	if not piece.promise_open(game):
		return
	var bank: String = piece.sheut_sound() if piece.has_method("sheut_sound") else ("door_open" if _kind(piece, "lever") else "parry")
	_sound(piece, bank)
	_end_shadow("promessa", 0.0)
	state = State.PROMISE
	target = piece
	promise_left = PROMISE_SECONDS
	# Só na primeira promessa da jornada: a regra toma o lugar do aviso SHEUT.
	var flags: Dictionary = game.store.data["flags"]
	if not flags.get(FIRST_FLAG, false):
		flags[FIRST_FLAG] = true
		if game.hud != null:
			game.hud.toast(FIRST_PROMISE, GOLD, 4.0)
	promise_started.emit(piece)


## Fim da fase da sombra: o corpo volta a mandar na hora; a sombra volta a ele num traço curto.
func _end_shadow(reason: String, recharge: float) -> void:
	var player: SenuPlayer = game.player
	if not player.controls_enabled:
		player.controls_enabled = _saved_controls
	player.self_modulate = _saved_tint
	if player.gesture == "meditar":
		player.gesture = ""
	if _camera != null:
		_camera.position = _camera_base
	if is_instance_valid(_focus) and "highlighted" in _focus:
		_focus.highlighted = false
	_focus = null
	game.nearest = null
	if is_instance_valid(shadow):
		shadow.fly_home(player)
	shadow = null
	state = State.IDLE
	cooldown = recharge
	shadow_ended.emit(reason)


func _tick_promise(delta: float) -> void:
	if not is_instance_valid(target):
		state = State.IDLE
		target = null
		cooldown = COOLDOWN
		return
	if target.promise_kept(game):
		var piece := target
		target = null
		state = State.IDLE
		cooldown = COOLDOWN
		_sound(game.player, "beggar_blessing")
		game.player.combat_feedback.emit("PROMESSA CUMPRIDA", GOLD)
		promise_kept.emit(piece)
		return
	promise_left = maxf(0.0, promise_left - delta)
	# Numa escada, morrendo ou já morto, espera o mundo assentar antes de devolver o corpo.
	if promise_left <= 0.0 and not (game.house_busy or game.respawning or game.player.dead):
		_break()


## O tempo acabou: ações do corpo, ponto de partida, câmera e só então a peça desfaz.
func _break() -> void:
	var player: SenuPlayer = game.player
	player.cancel_actions()
	player.gesture = ""
	player.global_position = start
	player.velocity = Vector2.ZERO
	if _camera != null:
		_camera.position = _camera_base
		_camera.reset_smoothing()
	var piece := target
	target = null
	state = State.IDLE
	cooldown = COOLDOWN
	piece.promise_undo(game)
	_sound(player, "power_shadow", .6)
	_sound(player, "dodge")
	player.combat_feedback.emit("A PROMESSA SE DESFEZ", BROKEN)
	if not game.has_meta("sheut_failed_once"):
		game.set_meta("sheut_failed_once", true)
		get_tree().create_timer(1.5).timeout.connect(func():
			if is_instance_valid(game) and game.hud != null:
				game.hud.toast(FIRST_FAIL, NOTE, 5.0))
	promise_broken.emit(piece)


func body_died() -> void:
	clear_mark()
	if state == State.CAST:
		_end_cast(true)
	elif state == State.SHADOW:
		_end_shadow("morte", COOLDOWN_CANCEL)
	elif state == State.PROMISE:
		# Sem teleporte (Senu já volta à torre); o que ele perde fica no ponto de partida, fora
		# de qualquer área que só a promessa abriu.
		game.set_meta("shade_last_ground", start)
		var piece := target
		target = null
		state = State.IDLE
		cooldown = COOLDOWN
		if is_instance_valid(piece):
			piece.promise_undo(game)
			promise_broken.emit(piece)


func _record(action: String) -> void:
	var at: Vector2 = shadow.global_position if is_instance_valid(shadow) else start
	trace.append({"t": snappedf(PHASE_SECONDS - phase_left, .01), "p": at, "a": action})


static func _sound(at: Node2D, bank: String, pitch := 1.0) -> void:
	if Sfx.has_bank(bank) and is_instance_valid(at):
		Sfx.play(at, bank, at.global_position, 0.0, pitch)


static func shadow_material() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("tone", TONE)
	return mat


# ---------------------------------------------------------------- a sombra

## Sem camada (ninguém a vê nem esbarra nela); máscara 1: paredes e peças sólidas.
class ShadowBody extends CharacterBody2D:
	var sheut: Node
	var heading := Vector2.DOWN
	var distance := 0.0
	var speed := 0.0
	var fade := 1.0
	var flying := false
	var _figure: Node2D

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 1
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var shape := CircleShape2D.new()
		shape.radius = RADIUS
		var collider := CollisionShape2D.new()
		collider.name = "Pes"
		collider.shape = shape
		add_child(collider)
		_figure = ShadowFigure.new()
		_figure.body = self
		_figure.name = "Figura"
		if Arte3D2D.on("senu") and SenuView.available():
			_figure.material = sheut.shadow_material()
		add_child(_figure)

	## A fórmula do jogador; presa a 12 tiles do corpo, desliza na borda; nunca entra no vazio.
	func step(delta: float, input: Vector2, run_speed: float) -> void:
		var origin: Vector2 = sheut.start
		var before := global_position
		if input.length_squared() > .01:
			heading = input.normalized()
		var wanted := before + Vector2(input.x, input.y * ISO_Y) * run_speed * delta
		var tiles := (Layout.unproject(wanted) - Layout.unproject(origin)).length()
		if tiles > LEASH_TILES:
			wanted = origin + (wanted - origin) * (LEASH_TILES / tiles)
		velocity = (wanted - before) / maxf(delta, .0001)
		move_and_slide()
		if not _ground(global_position):
			var slide := global_position - before
			global_position = before
			for axis in [Vector2(slide.x, 0), Vector2(0, slide.y)]:
				if _ground(before + axis):
					global_position = before + axis
					break
		var moved := global_position - before
		var metric := Vector2(moved.x, moved.y / ISO_Y).length()
		distance += metric
		speed = metric / maxf(delta, .0001)
		_figure.queue_redraw()

	## Nas Catacumbas e na Casa da Vida, só o chão desenhado (água funda e poço contam; o vazio, não).
	func _ground(at: Vector2) -> bool:
		var tile := Layout.unproject(at)
		var house := LifePlan.has_point(tile)
		var ground: Variant = sheut.game.get_meta("life_house_ground" if house else "catacombs_ground", null)
		if not is_instance_valid(ground) or not (house or Plan.has_point(tile)):
			return true
		return ground.tiles.has(Vector2i(tile.round()))

	## Volta ao corpo num traço de RETURN_SECONDS, já sem colisão, e some.
	func fly_home(body: Node2D) -> void:
		flying = true
		speed = 0.0
		get_node("Pes").set_deferred("disabled", true)
		var tween := create_tween()
		tween.tween_method(func(t: float):
			if is_instance_valid(body):
				global_position = global_position.lerp(body.global_position, t)
			fade = 1.0 - t * t
			_figure.queue_redraw(), 0.0, 1.0, RETURN_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(queue_free)


## Senu inteiro passado pelo tom violeta quase preto: corrida pela distância, repouso parado.
class ShadowFigure extends Node2D:
	var body: ShadowBody

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var fade := body.fade
		# Sombra de contato nos pés, como a do corpo (senu_3d2d_view.draw).
		var foot := Color(.03, .01, .06, .5 * fade)
		draw_rect(Rect2(-8, -1, 17, 3), foot)
		draw_rect(Rect2(-6, 2, 13, 1), foot)
		if material != null:
			var group := "espada"
			var player: Node = body.sheut.game.player
			var weapon: Resource = player.call("equipped_weapon") if is_instance_valid(player) else null
			if weapon != null and SenuView.SETS.has(str(weapon.get("category"))):
				group = str(weapon.get("category"))
			var moving := body.speed > 8.0 and not body.flying
			var clip := "corrida" if moving else "repouso"
			var time: float = fposmod(body.sheut._clock, 2.0)
			if moving:
				time = fposmod(body.distance, SenuView.STRIDE["corrida"]) / SenuView.STRIDE["corrida"] * SenuView.clip_duration(group, clip)
			if SenuView.draw_clip(self, group, clip, time, SenuView.direction_of(body.heading), Vector2.ZERO, Color(1, 1, 1, fade)):
				return
		var tone := Color(TONE, TONE.a * fade)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(-6, -22), Vector2(-3, -30), Vector2(3, -30), Vector2(6, -22), Vector2(5, 0)]), tone)
		draw_circle(Vector2(0, -34), 4.0, tone)


## A sombra de Senu deitada no chão, presa pelos pés aos pés do marcado, com um anel violeta que se
## fecha nos 3 s. Filha do inimigo, atrás dele: segue o passo sem cobrir o golpe que ele anuncia.
class MarkShadow extends Node2D:
	const LOOSE_SECONDS := .2
	var sheut: Node
	var loose := -1.0
	var _lying: Node2D

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_lying = LyingShadow.new()
		_lying.mark = self
		_lying.scale = Vector2(1, -.62)
		_lying.skew = -.62
		if Arte3D2D.on("senu") and SenuView.available():
			_lying.material = sheut.shadow_material()
		add_child(_lying)

	func let_go() -> void:
		loose = 0.0

	func fade() -> float:
		return 1.0 if loose < 0.0 else clampf(1.0 - loose / LOOSE_SECONDS, 0.0, 1.0)

	func _process(delta: float) -> void:
		if loose >= 0.0:
			loose += delta
			if loose >= LOOSE_SECONDS:
				queue_free()
		queue_redraw()
		_lying.queue_redraw()

	func _draw() -> void:
		var left := clampf((float(sheut._mark_until) - float(sheut._clock)) / MARK_SECONDS, 0.0, 1.0)
		var alpha := .95 * fade()
		var sweep := TAU * left
		draw_set_transform(Vector2(0, 1), 0.0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 20.0, -PI * .5, -PI * .5 + sweep, 36, Color(0, 0, 0, alpha * .6), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 20.0, 0, TAU, 36, Color(NOTE, alpha * .3), 1.0)
		draw_arc(Vector2.ZERO, 20.0, -PI * .5, -PI * .5 + sweep, 36, Color(NOTE, alpha), 2.0)
		draw_set_transform(Vector2.ZERO)


class LyingShadow extends Node2D:
	var mark: MarkShadow

	func _draw() -> void:
		var fade := mark.fade()
		if material != null and SenuView.draw_clip(self, "espada", "repouso", fposmod(float(mark.sheut._clock), 2.0), SenuView.direction_of(Vector2.DOWN), Vector2.ZERO, Color(1, 1, 1, fade)):
			return
		var tone := Color(TONE, TONE.a * fade)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(-6, -22), Vector2(-3, -30), Vector2(3, -30), Vector2(6, -22), Vector2(5, 0)]), tone)
		draw_circle(Vector2(0, -34), 4.0, tone)


# ---------------------------------------------------------------- fio e anel

## Anel achatado nos pés do corpo (atrás do sprite): violeta na fase, dourado na promessa.
## O arco aceso é o tempo que resta; nos últimos 3 s da promessa pisca mais rápido.
class FootRing extends Node2D:
	var sheut: Node

	func _process(_delta: float) -> void:
		queue_redraw()
		# Parado, apaga uma vez e dorme até a próxima sombra (try_release acorda).
		if sheut.state == State.IDLE or sheut.state == State.CAST:
			set_process(false)

	func _draw() -> void:
		if sheut.state == State.IDLE or sheut.state == State.CAST:
			return
		var promise: bool = sheut.state == State.PROMISE
		var left: float = sheut.promise_left / PROMISE_SECONDS if promise else sheut.phase_left / PHASE_SECONDS
		var color := GOLD if promise else NOTE
		var alpha := .85
		var warn: bool = promise and sheut.promise_left <= WARN_SECONDS
		if warn:
			# Três piscadas por segundo, num anel pequeno: chama atenção sem clarão.
			alpha = .35 + .6 * float(fmod(sheut._clock, .34) < .2)
		elif promise:
			alpha = .65 + .2 * sin(sheut._clock * 4.0)
		var radius := 15.0 + 7.0 * left if promise else 17.0
		var sweep := TAU * clampf(left, 0.0, 1.0)
		# Um traço escuro logo abaixo separa o anel do chão escuro sem clarão.
		draw_set_transform(Vector2(0, 1), 0.0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, radius, -PI * .5, -PI * .5 + sweep, 32, Color(0, 0, 0, alpha * .55), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(color, alpha * (.8 if warn else .3)), 1.0)
		draw_arc(Vector2.ZERO, radius, -PI * .5, -PI * .5 + sweep, 32, Color(color, alpha), 1.0)
		draw_set_transform(Vector2.ZERO)


## Na fase, um fio violeta do corpo à sombra, mais vivo perto do limite de 12 tiles. Na promessa,
## um fio dourado da peça ao corpo, com uma conta de luz que corre do corpo para a peça.
class Tether extends Node2D:
	var sheut: Node

	func _process(_delta: float) -> void:
		# Rente ao chão na promessa (abaixo dos atores e acima das placas); no ar na fase.
		z_index = -11 if sheut.state == State.PROMISE else 2
		queue_redraw()
		if sheut.state == State.IDLE or sheut.state == State.CAST:
			set_process(false)

	func _draw() -> void:
		var game: Node = sheut.game
		if sheut.state == State.IDLE or sheut.state == State.CAST or not is_instance_valid(game.player):
			return
		var body: Vector2 = to_local(game.player.global_position) + Vector2(0, -12)
		if sheut.state == State.SHADOW:
			if not is_instance_valid(sheut.shadow):
				return
			var tip: Vector2 = to_local(sheut.shadow.global_position) + Vector2(0, -12)
			var stretch: float = (Layout.unproject(sheut.shadow.global_position) - Layout.unproject(sheut.start)).length() / LEASH_TILES
			_line(body, tip, 0.0, Color(NOTE, .45 + .5 * stretch * stretch), 2, -1.0, 1)
			return
		if not is_instance_valid(sheut.target):
			return
		# Na promessa o fio corre pelo chão, dos pés à base da peça: passa atrás das peças altas
		# em vez de cortar a tela por cima delas.
		body = to_local(game.player.global_position)
		var piece: Vector2 = to_local(sheut.target.global_position)
		var alpha := .92
		if sheut.promise_left <= WARN_SECONDS:
			alpha = .3 + .65 * float(fmod(sheut._clock, .34) < .2)
		# A conta sai do corpo (t = 1) e corre para a peça (t = 0). Fio de 2 px, em ouro de verdade
		# mesmo sob a luz fria das Catacumbas. Mais inclinado que o piso, um traço reto parece um
		# poste em pé: então o fio dobra uma vez nos eixos do chão, pelo canto mais ao fundo.
		var bead := 1.0 - fposmod(sheut._clock * .9, 1.0)
		var color := _unlit(Color(GOLD, alpha))
		var gap := body - piece
		if absf(gap.y) <= absf(gap.x) * .5:
			_line(piece, body, 0.0, color, 1, bead, 2)
			return
		var a := Layout.unproject(game.player.global_position)
		var b := Layout.unproject(sheut.target.global_position)
		var corners := [to_local(Layout.iso(Vector2(a.x, b.y))), to_local(Layout.iso(Vector2(b.x, a.y)))]
		var corner: Vector2 = corners[0] if corners[0].y < corners[1].y else corners[1]
		var first := piece.distance_to(corner)
		var split := first / maxf(first + corner.distance_to(body), .001)
		_line(piece, corner, 0.0, color, 1, bead / split if bead < split else -1.0, 2)
		_line(corner, body, 0.0, color, 1, (bead - split) / (1.0 - split) if bead >= split else -1.0, 2)

	## A luz do lugar (CanvasModulate de ambient_audio.gd) multiplica as cores do mundo e deixava o
	## ouro cinza: a cor sai dividida por ela, e a tela mostra o tom pedido.
	func _unlit(color: Color) -> Color:
		var light: Variant = sheut.game.world_stage.get_node_or_null("SectorLight")
		if not light is CanvasModulate:
			return color
		var tint: Color = light.color
		return Color(color.r / maxf(tint.r, .2), color.g / maxf(tint.g, .2), color.b / maxf(tint.b, .2), color.a)

	## Pontos de `size` px a cada `gap` px numa curva que cede `sag` px, com uma linha escura
	## embaixo; `bead` (0 a 1) acende uma conta um pixel maior que o fio.
	func _line(from: Vector2, to: Vector2, sag: float, color: Color, gap: int, bead: float, size := 1) -> void:
		var length := from.distance_to(to)
		var count := maxi(2, int(length / gap))
		var under := Color(0, 0, 0, color.a * .5)
		var dot := Vector2.ONE * size
		for index in range(count + 1):
			var t := float(index) / count
			var at := (from.lerp(to, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))).floor()
			draw_rect(Rect2(at + Vector2(0, size), Vector2(size, 1)), under)
		for index in range(count + 1):
			var t := float(index) / count
			var at := (from.lerp(to, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))).floor()
			draw_rect(Rect2(at, dot), color)
		if bead >= 0.0:
			var spot := (from.lerp(to, bead) + Vector2(0, sag * 4.0 * bead * (1.0 - bead))).floor()
			var glint := Color("fff0c4")
			if size > 1:
				glint = _unlit(glint)
			draw_rect(Rect2(spot - Vector2.ONE, dot + Vector2.ONE), Color(glint, color.a))