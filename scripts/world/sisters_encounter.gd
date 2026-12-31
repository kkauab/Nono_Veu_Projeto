extends Node
## O encontro com as Irmãs do Eco na Tumba: gatilho, portas, entrada, troca, queda e volta ao começo.
## Os golpes são de scripts/actors/echo_sisters.gd; as chamas, o Selo aceso, o choro e as trilhas de
## pegadas, de catacombs_life.gd. O resto do jogo pergunta por sisters_link.gd.
## Toda saída (morte, fuga, vitória, torre) passa por _reset() ou _finish(): as duas abrem as portas
## e devolvem o controle.

const Sister = preload("res://scripts/actors/echo_sisters.gd")
const Signs = preload("res://scripts/actors/sister_signs.gd")
const Lines = preload("res://resources/dialogue/sisters_dialogue.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Life = preload("res://scripts/world/catacombs_life.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const SheutHint = preload("res://scripts/ui/sheut_hint.gd")
const TITLE = preload("res://assets/fonts/letra_titulo.tres")
const WON := "irmas_do_eco"
const SEEN := "cata_irmas_vistas"
const NOUS := "nous_cata_irmas"
## Coordenadas locais das Catacumbas (Plan.at).
const CENTER := Vector2(4.4, 41)
const WEST_ROPE := [Vector2(-4.5, 42.5), Vector2(-4.5, 39.5)]
## A sala com o corredor do norte até o lacre: fora dela por ESCAPE segundos, a luta se desfaz.
const ROOM := Rect2(-4.5, 30.5, 17.5, 18.5)
const TRIGGER := Vector2(-2.5, 36.5)
const ESCAPE := .5
const SEAL_GLOW := .3
## Distância entre as duas: na troca e na queda.
const APART := 80.0
const BESIDE := 56.0
## Segundos desde o gatilho.
const RISE_AT := 1.0
const LOCK_AT := 1.2
const TALK_AT := 3.4
const LINE := 1.775
const AFTER_TALK := 1.0
const REMATCH_RISE := .2
const REMATCH_FIGHT := 2.21
## Segundos desde a metade da vida.
const SHADOW_RUNS := Vector2(.5, 1.08)
const SWAP_TALK := 1.3
const SWAP_LINE := 1.5
const SWAP_END := 2.21
## Segundos desde a queda.
const KNEES := .83
const FALL_TALK := 1.9
const LINEN_STAYS := .9
## A morte diz a regra da metade em que Senu caiu.
const DEATH_WORDS := ["O eco repete o golpe.", "O eco avisa. A outra fere."]
## O que a sombra faz aqui, dito sobre a verdadeira (scripts/ui/sheut_hint.gd) sempre que a tecla
## responde, até a sombra prendê-la uma vez.
const HINT_AT := 6.0
const HINT_FLAG := "sheut_prendeu_irma"
## O aviso da paga fica este tempo na tela; a experiência, e o nível que vier dela, espera por ele.
const PAID_SECONDS := 4.0
## Cabeças que a legenda não cobre, a partir dos pés (px do mundo).
const HEAD := Rect2(-18, -90, 36, 40)
const SENU_HEAD := Rect2(-15, -66, 30, 32)
## Além disto (px do mundo) a Tumba nem está na tela, e o encontro não faz conta nenhuma.
const NEAR := 900.0

enum State { DORMANT, INTRO, FIGHT, SWAP, FALL, DONE }

var game: Node
var state: State = State.DORMANT
var sister: Sister
var signs: Signs
var west: PortGate
## Segundos no estado de agora.
var time := 0.0
## Nome da irmã que fala agora, para testes e fotos.
var speaking := ""

var _first := false
var _locked := false
var _shade_due := 0.0
var _out := 0.0
var _swap_told := false
var _queue: Array = []
var _line_left := 0.0
var _go := -1.0
var _caption: Label
var _layer: CanvasLayer
var _voice: Node
var _glows: Array = []
## As portas que a luta fechou: só essas ela abre de volta.
var _tied: Array = []
var _hinted := false
## Nous, experiência e óbolos esperam a última fala.
var _owed := false
var _xp_due := -1.0
var _grave := Vector2.ZERO
var _notice: SheutHint
var _arena := Vector2.ZERO
var _echo_from := Vector2.ZERO
var _echo_to := Vector2.ZERO


static func node(game_node) -> Node:
	if not is_instance_valid(game_node) or not game_node.has_meta("sisters_encounter"):
		return null
	var found: Variant = game_node.get_meta("sisters_encounter")
	return found if is_instance_valid(found) else null


## Luta em curso, da corda reatada até a queda ou a fuga.
static func active(game_node) -> bool:
	var found: Variant = node(game_node)
	return found != null and found.state in [State.INTRO, State.FIGHT, State.SWAP]


static func won(game_node) -> bool:
	return is_instance_valid(game_node) and WON in game_node.store.data["defeated"]


## A verdadeira, ou null.
static func boss(game_node) -> Node2D:
	var found: Variant = node(game_node)
	return found.sister if found != null and is_instance_valid(found.sister) else null


static func build(game_node) -> Node:
	var made: Node = load("res://scripts/world/sisters_encounter.gd").new()
	made.name = "IrmasDoEco"
	made.game = game_node
	game_node.set_meta("sisters_encounter", made)
	game_node.add_child(made)
	return made


func _ready() -> void:
	west = load("res://scripts/world/catacombs_puzzles.gd").parts(game).get("tomb_west")
	_layer = CanvasLayer.new()
	_layer.layer = 8
	add_child(_layer)
	_caption = Label.new()
	_caption.add_theme_font_override("font", TITLE)
	_caption.add_theme_color_override("font_outline_color", Color(.03, .03, .06, .92))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.visible = false
	_layer.add_child(_caption)
	_arena = Layout.iso(Plan.at(CENTER))
	var lid := CaptionLid.new()
	lid.encounter = self
	_layer.add_child(lid)
	if won(game):
		state = State.DONE
		return
	_raise_bodies()


func _raise_bodies() -> void:
	signs = Signs.new()
	signs.name = "SinaisDasIrmas"
	game.world_stage.add_child(signs)
	sister = Sister.new()
	sister.name = "IrmaVerdadeira"
	sister.enemy_id = WON
	sister.signs = signs
	signs.sister = sister
	sister.arena = _arena
	sister.position = sister.arena
	sister.defeated.connect(Callable(game, "_on_enemy_defeated"))
	sister.half_reached.connect(_on_half)
	sister.fallen.connect(_on_fallen)
	game.actors.add_child(sister)


## Senu nasce depois das peças: a ligação espera por ele.
func _bind() -> bool:
	if not is_instance_valid(game.player):
		return false
	if not game.player.died.is_connected(_on_senu_died):
		game.player.died.connect(_on_senu_died)
		var sheut: Node = Sheut.of(game)
		if sheut != null:
			sheut.enemy_marked.connect(_on_marked)
		_shade_due = 1.0
		_notice = SheutHint.new()
		_layer.add_child(_notice)
		_notice.setup(game.hud)
		_notice.encounter = self
		for glow in get_tree().get_nodes_in_group("bairro3d_tick"):
			if glow is Bairros3D.Glow and Plan.in_room(Layout.unproject(glow.get_parent().position), "cata_tumba"):
				_glows.append([glow, glow.position])
	if is_instance_valid(sister) and sister.target == null:
		sister.target = game.player
	return true


func local_of(at: Vector2) -> Vector2:
	return Layout.unproject(at) - Vector2(Plan.ORIGIN)


func _physics_process(delta: float) -> void:
	if not _bind():
		return
	if _xp_due > 0.0:
		_xp_due -= delta
		if _xp_due <= 0.0:
			_pay_xp()
	if state in [State.DORMANT, State.DONE] and _shade_due <= 0.0 and game.player.global_position.distance_squared_to(_arena) > NEAR * NEAR:
		return
	time += delta
	if _shade_due > 0.0:
		_shade_due -= delta
		_send_shade_ashore()
	_speak(delta)
	match state:
		State.DORMANT:
			if _may_start():
				_start()
		State.INTRO:
			_intro()
		State.FIGHT:
			_hint()
		State.SWAP:
			_swap()
		State.FALL:
			_fall()
	if state in [State.INTRO, State.FIGHT, State.SWAP]:
		_out = 0.0 if ROOM.has_point(local_of(game.player.global_position)) else _out + delta
		if _out > ESCAPE:
			_reset()
	_lean_flames(delta)


# ---------------------------------------------------------------- começo

## A porta só fecha com Senu inteiro aqui dentro: vivo, com o controle e sem a sombra solta.
func _may_start() -> bool:
	var hero: SenuPlayer = game.player
	if hero.dead or game.respawning or not hero.controls_enabled or sister.mode != Sister.Mode.DORMANT or not is_instance_valid(sister.echo):
		return false
	var local := local_of(hero.global_position)
	return local.x >= TRIGGER.x and local.y >= TRIGGER.y and Plan.in_room(Plan.at(local), "cata_tumba") \
		and not Sheut.capturing(game) and not Sheut.promising(game)


func _enter(next: State) -> void:
	state = next
	time = 0.0
	_go = -1.0
	_out = 0.0


func _start() -> void:
	_enter(State.INTRO)
	_first = not SEEN in game.store.data["collected"]
	_queue = Lines.INTRO.duplicate() if _first else []
	_hinted = false
	_tied = [_seal(), west].filter(func(gate): return gate.opened)
	for gate in _tied:
		gate.tie_shut()
		Sfx.play(self, "door_open", gate.global_position, -3.0, 1.5)


func _seal() -> PortGate:
	return load("res://scripts/world/catacombs_puzzles.gd").parts(game)["tomb_seal"]


## O lacre é das Duas Vozes: a luta só o abre se foi ela que o fechou, ou se a vitória já vale.
func _open_doors() -> void:
	var free := _tied.duplicate()
	if Plan.tomb_open(game.store.data["collected"], game.store.data["defeated"]):
		free.append(_seal())
	_tied.clear()
	for gate in free:
		if is_instance_valid(gate) and not gate.opened:
			gate.open()


func _intro() -> void:
	var rise_at := RISE_AT if _first else REMATCH_RISE
	if sister.mode == Sister.Mode.DORMANT and time >= rise_at:
		var spots := Life.trail_ends()
		sister.rise(spots[0], spots[1])
		Sfx.play(self, "power_shadow", spots[0], -6.0, .8)
	_fade_bodies(clampf((time - rise_at) / .8, 0.0, 1.0))
	if not _first:
		if time >= REMATCH_FIGHT:
			_begin_fight()
		return
	if _go < 0.0:
		_lock(time >= LOCK_AT)
		if time >= TALK_AT:
			if Input.is_action_just_pressed("dodge") and _line_left > .1 and _line_left < LINE - .15:
				_line_left = .001
			if _queue.is_empty() and _line_left <= 0.0:
				_go = time
		return
	# Um instante depois da última fala, para o Espaço que a passou não virar esquiva.
	if time >= _go + .1:
		_lock(false)
	if time >= _go + AFTER_TALK:
		_begin_fight()


func _begin_fight() -> void:
	_lock(false)
	_fade_bodies(1.0)
	game.store.collect(SEEN, 0)
	_enter(State.FIGHT)
	sister.start_fight("linho")
	# Mais aceso que isto, o desenho violeta do Selo se confunde com os sinais de Sebat.
	var life := Life.of(game)
	if life != null:
		life.glow_seal(SEAL_GLOW, 2.0)


func _lock(value: bool) -> void:
	if value:
		if not _locked:
			game.player.cancel_actions()
		_locked = true
		game.player.controls_enabled = false
	elif _locked:
		_locked = false
		game.player.controls_enabled = true


func _fade_bodies(alpha: float) -> void:
	for body in [sister, sister.echo]:
		if is_instance_valid(body) and body.figure != null:
			body.figure.modulate.a = alpha


## Na primeira vez, a sombra de Senu ganha aqui um uso que ele não conhece.
func _hint() -> void:
	_hinted = _hinted or time >= HINT_AT


## O aviso do V some enquanto a sombra não responde, e de vez quando ela prende a verdadeira.
func hinting() -> bool:
	if not _hinted or state != State.FIGHT or HINT_FLAG in game.store.data["flags"]:
		return false
	var sheut: Node = Sheut.of(game)
	return sheut != null and sheut.refusal() == ""


func _on_marked(enemy: Node2D) -> void:
	if enemy != sister:
		return
	game.store.data["flags"][HINT_FLAG] = true


# ---------------------------------------------------------------- troca e queda

func _on_half() -> void:
	_enter(State.SWAP)
	_queue = [] if _swap_told else Lines.SWAP.duplicate()
	sister.perform("transition")
	_part(APART)
	sister.facing = (_echo_to - sister.global_position).normalized()
	game.player._fx.shake(.25)
	if not Sister.cry(self, "troca", sister.global_position, 0.0, 1.0):
		Sfx.play(self, "power_shadow", sister.global_position, 0.0, .9)


## O eco abre espaço ao lado dela, longe de Senu: uma por cima da outra não se lê.
func _part(gap: float) -> void:
	_echo_from = sister.echo.global_position
	_echo_to = _echo_from
	var between: Vector2 = Sister.Data.metric(_echo_from - sister.global_position)
	if between.length() < gap or gap < APART:
		var away: Vector2 = Sister.Data.metric(sister.global_position - game.player.global_position)
		var angle := away.angle() if away.length() > 1.0 else -PI * .5
		_echo_to = sister.place_around(sister.global_position, gap, angle + (PI * .5 if away.cross(between) >= 0.0 else -PI * .5))


func _swap() -> void:
	if sister.who != "sebat" and time < SHADOW_RUNS.x:
		sister.echo.global_position = _echo_from.lerp(_echo_to, smoothstep(0.0, SHADOW_RUNS.x, time))
	if sister.who != "sebat":
		if time >= SHADOW_RUNS.x:
			signs.runner = [sister.global_position, sister.echo.global_position, smoothstep(SHADOW_RUNS.x, SHADOW_RUNS.y, time)]
		sister.blend(lerpf(1.0, .5, clampf(inverse_lerp(SHADOW_RUNS.y - .14, SHADOW_RUNS.y, time), 0.0, 1.0)))
		if time >= SHADOW_RUNS.y:
			sister.trade_places()
			sister.blend(.5)
			signs.settle()
			Sfx.play(self, "parry", sister.global_position, -6.0, .7)
	else:
		sister.blend(lerpf(.5, 1.0, clampf(inverse_lerp(SHADOW_RUNS.y, SHADOW_RUNS.y + .14, time), 0.0, 1.0)))
	if _go < 0.0:
		if time >= SWAP_END and _queue.is_empty() and _line_left <= 0.0:
			_go = time
	elif time >= _go + (.4 if _swap_told else 1.0):
		_swap_told = true
		sister.blend(1.0)
		_enter(State.FIGHT)
		sister.start_second_half()


func _on_fallen() -> void:
	_enter(State.FALL)
	_queue = Lines.FALL.duplicate()
	_part(BESIDE)
	_owed = true
	game.player._fx.shake(.3)
	Sister.cry(self, "queda", sister.global_position, 0.0, 1.0)


## A paga vem quando elas se calam. Se Senu sai, cai ou medita antes disso, vem na hora, até ele.
func _pay() -> void:
	if not _owed:
		return
	_owed = false
	if game.store.collect(NOUS, 2):
		game.hud.toast("AS IRMÃS SE CALARAM · +2 Nous", Color("dfc38c"), PAID_SECONDS)
	_grave = sister.position if is_instance_valid(sister) else game.player.position
	for piece in Economy.coin_pieces(Economy.reward_for(WON, "irmas", false)["coins"]):
		game._spawn_loot("coin", piece, _paid_at())
	_xp_due = PAID_SECONDS


func _pay_xp() -> void:
	_xp_due = -1.0
	for piece in Economy.xp_pieces(Economy.reward_for(WON, "irmas", false)["xp"]):
		game._spawn_loot("xp", piece, _paid_at())


## Onde ela caiu, ou junto de Senu, se ele já saiu da sala.
func _paid_at() -> Vector2:
	return _grave if ROOM.has_point(local_of(game.player.position)) else game.player.position


## Ela se ajoelha, o eco cai ao lado, e as portas se abrem antes da primeira fala.
func _fall() -> void:
	if not is_instance_valid(sister) or not is_instance_valid(sister.echo):
		_pay()
		_enter(State.DONE)
		return
	if not ROOM.has_point(local_of(game.player.global_position)):
		_pay()
	sister.echo.global_position = _echo_from.lerp(_echo_to, smoothstep(KNEES * .5, FALL_TALK, time))
	if time >= KNEES:
		_open_doors()
	if _go < 0.0:
		if time >= FALL_TALK and _queue.is_empty() and _line_left <= 0.0:
			_go = time
			sister.perform("dead")
			_pay()
		return
	# O corpo some dentro do linho, e as fitas ficam um instante no chão antes de ir também.
	_fade_bodies(1.0 - clampf((time - _go - LINEN_STAYS) / 1.2, 0.0, 1.0))
	if time >= _go + LINEN_STAYS + 1.2:
		sister.echo.queue_free()
		sister.queue_free()
		signs.queue_free()
		_enter(State.DONE)


# ---------------------------------------------------------------- volta ao começo

func _on_senu_died() -> void:
	_shade_due = 3.0
	_pay()
	if _xp_due > 0.0:
		_pay_xp()
	if state in [State.INTRO, State.FIGHT, State.SWAP]:
		if state != State.INTRO:
			game.hud.toast(DEATH_WORDS[sister.half - 1], Color("dfb5b0"), 3.0)
		_reset()


## Morte, fuga ou torre: portas abertas, controle de volta e as Irmãs como no começo.
func _reset() -> void:
	_open_doors()
	if game.player.dead:
		_locked = false
	_lock(false)
	_queue.clear()
	_hush()
	_enter(State.DORMANT)
	if is_instance_valid(sister):
		sister.reset_enemy()


## Uma torre renovou os inimigos. Vencidas, elas não voltam.
func renew() -> void:
	_pay()
	if _xp_due > 0.0:
		_pay_xp()
	if state in [State.DORMANT, State.INTRO, State.FIGHT, State.SWAP]:
		_reset()


## Quem morreu aqui dentro acharia a própria sombra atrás da luta: ela espera na frente do lacre.
## Só a figura muda de lugar; o registro continua igual.
func _send_shade_ashore() -> void:
	if won(game) or not SEEN in game.store.data["collected"]:
		return
	var shade := DeathShade.node(game)
	if shade != null and ROOM.has_point(local_of(shade.position)):
		shade.position = Layout.iso(Plan.at(Plan.PUZZLE["tomb_ashore"]))


# ---------------------------------------------------------------- falas e chamas

## Uma fala por vez, acima de quem fala, sem parar o jogo.
func _speak(delta: float) -> void:
	if _line_left > 0.0:
		_line_left -= delta
		if _line_left <= 0.0 and _queue.is_empty():
			_hush()
	var starts := {State.INTRO: TALK_AT, State.SWAP: SWAP_TALK, State.FALL: FALL_TALK}
	if _line_left <= 0.0 and not _queue.is_empty() and starts.has(state) and time >= starts[state]:
		var line: Array = _queue.pop_front()
		speaking = line[0]
		_line_left = SWAP_LINE if state == State.SWAP else LINE
		_caption.text = line[1]
		_caption.add_theme_color_override("font_color", Lines.TONES[speaking])
		_caption.visible = true
		if speaking != "senu":
			if _voice == null:
				_voice = VeilDialogueBabble.new()
				add_child(_voice)
			_voice.say(Lines.NAMES[speaking], line[1])
	if _caption.visible:
		_place_caption()


func _hush() -> void:
	speaking = ""
	_line_left = 0.0
	_caption.visible = false
	if _voice != null:
		_voice.hush()


func _place_caption() -> void:
	var body: Node2D = game.player
	if speaking != "senu" and is_instance_valid(sister):
		body = sister if sister.who == speaking else sister.echo
	var factor := maxf(.5, float(game.hud.get("_factor")))
	_caption.add_theme_font_size_override("font_size", roundi(19 * factor))
	_caption.add_theme_constant_override("outline_size", roundi(7 * factor))
	_caption.reset_size()
	var top := body.global_position + Vector2(0, HEAD.position.y if speaking != "senu" else SENU_HEAD.position.y)
	var point: Vector2 = game.world_to_ui(top)
	_caption.position = _clear_of(point - Vector2(_caption.size.x * .5, _caption.size.y), _caption.size, heads())


## A cabeça de Senu e a das duas irmãs, nas medidas da tela.
func heads() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for body in [game.player, sister, sister.echo if is_instance_valid(sister) else null]:
		if is_instance_valid(body):
			var head := SENU_HEAD if body == game.player else HEAD
			var corner: Vector2 = game.world_to_ui(body.global_position + head.position)
			out.append(Rect2(corner, game.world_to_ui(body.global_position + head.end) - corner))
	return out


## O lugar mais perto do pedido em que a legenda não cobre cabeça nenhuma: acima delas ou ao lado.
func _clear_of(wish: Vector2, box: Vector2, avoid: Array[Rect2]) -> Vector2:
	var low := Vector2(16, 16)
	var high: Vector2 = (game.hud.size - box - low).max(low)
	var across := [wish.x]
	var down := [wish.y]
	for head in avoid:
		across.append_array([head.position.x - box.x - 4.0, head.end.x + 4.0])
		down.append(head.position.y - box.y - 1.0)
	var best := wish.clamp(low, high)
	var least := INF
	for x: float in across:
		for y: float in down:
			var spot := Vector2(x, y).clamp(low, high).round()
			var cost := spot.distance_to(wish)
			for head in avoid:
				cost += head.intersection(Rect2(spot, box)).get_area() * 100.0
			if cost < least:
				least = cost
				best = spot
	return best


## As chamas da sala pendem para a que é real.
func _lean_flames(delta: float) -> void:
	var on := state in [State.FIGHT, State.SWAP]
	for entry in _glows:
		var glow: Node2D = entry[0]
		if not is_instance_valid(glow):
			continue
		var goal: Vector2 = entry[1]
		if on:
			goal += (sister.global_position - glow.global_position).normalized() * Vector2(8, 4)
		glow.position = glow.position.move_toward(goal, delta * 14.0)


## Com o jogo parado o encontro não roda, mas a legenda ficaria por cima do caderno ou do mapa.
class CaptionLid extends Node:
	var encounter: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		(get_parent() as CanvasLayer).visible = str(encounter.game.hud.overlay) == "" and not get_tree().paused
