extends Node2D
## Senu 3D+2D v1 — ator do laboratório.
## Quadros renderizados no Blender (sem deformação em tempo real) + camada 2D de efeitos.
## O tempo do gameplay vem dos eventos do manifesto: contato, janela_combo, janela_cancelar, fim.

signal event_fired(clip: String, event: String)
signal hit_landed(clip: String, target: Node)

const Sheet := preload("res://scripts/art/senu_3d2d_v1/senu_sheet.gd")
const Flipbook := preload("res://scripts/art/senu_3d2d_v1/flipbook.gd")
const FX_DIR := "res://assets/sprites/senu_3d2d_v1/efeitos/"

const ISO_Y := 0.70
const RUN_SPEED := 118.0
const DODGE_SPEED := 205.0
const BUFFER_SECONDS := 0.14
# Hitstop por golpe em quadros de 60 Hz (leve 3-4, pesado 6-8), só no atacante e no alvo.
const HITSTOP := {"golpe_1": 4, "golpe_2": 4, "golpe_3": 5, "pesado": 7, "poder": 8}
const LUNGE := {"golpe_1": 7.0, "golpe_2": 5.0, "golpe_3": 12.0, "pesado": 9.0, "poder": 14.0}
const REACH := {"golpe_1": 34.0, "golpe_2": 34.0, "golpe_3": 36.0, "pesado": 42.0, "poder": 48.0}
const DAMAGE := {"golpe_1": 10, "golpe_2": 11, "golpe_3": 18, "pesado": 26, "poder": 34}
const ATTACKS := ["golpe_1", "golpe_2", "golpe_3", "pesado", "poder"]
# Golpes que acertam em volta (o poder crava no chão e solta uma onda de choque).
const AROUND := ["pesado", "poder"]
const LOCOMOTION := ["repouso", "partida", "corrida", "parada"]

var sheet := Sheet.new()
## "khopesh" (atlas principal) ou "lanca" (Chave-Lança lendária: atlas senu_3d2d_v1_lanca, mesmos clipes/eventos).
var weapon := "khopesh"
const LANCA_ATLAS := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1_lanca.png"
const LANCA_MANIFEST := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1_lanca.json"
# Chave-Lança: alcance maior e golpes mais pesados (key_spear_moves.json: 58/66 de alcance, pesado ×1,7, onda 78).
const LANCA_REACH := {"golpe_1": 50.0, "golpe_2": 50.0, "golpe_3": 54.0, "pesado": 58.0, "poder": 78.0}
const LANCA_DAMAGE := {"golpe_1": 14, "golpe_2": 14, "golpe_3": 20, "pesado": 36, "poder": 24}
var _sheets := {}
var clip := "repouso"
var t := 0.0
var direction := 2
var freeze := 0.0
var move_input := Vector2.ZERO
var targets: Array[Node] = []
var bounds := Rect2(0, 0, 640, 360)
var effects_layer: Node2D
var _buffer_action := ""
var _buffer_age := 99.0
var _dodge_dir := Vector2.RIGHT
var _hit_this_clip := false
var _step_frame := -1
var _fired_log: Array = []
var sprite: Sprite2D
var _fx := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite = Sprite2D.new()
	sprite.texture = sheet.atlas
	sprite.centered = false
	sprite.region_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FX_DIR + "efeitos.json"))
	for name in ["smear", "smear_atras", "smear_lanca", "poeira_passo", "poeira_parada", "faisca", "poder_carga", "poder_onda"]:
		if not meta.has(name):
			continue
		var info: Dictionary = meta[name]
		_fx[name] = {"tex": load(FX_DIR + info["arquivo"]), "cell": Vector2i(info["celula"][0], info["celula"][1]),
			"pivot": Vector2i(info["pivo"][0], info["pivo"][1]), "ticks": info["ticks"], "rows": info.get("linhas", [])}
	_show()


## Entrada: "ataque", "pesado", "poder" ou "esquiva". Fica guardada por 140 ms.
func press(action: String) -> void:
	_buffer_action = action
	_buffer_age = 0.0


func _take(action: String) -> bool:
	if _buffer_action == action and _buffer_age <= BUFFER_SECONDS:
		_buffer_action = ""
		_buffer_age = 99.0
		return true
	return false


func _process(delta: float) -> void:
	if freeze > 0.0:
		# Hitstop local: só o Senu (e o alvo) param; o resto do jogo segue.
		# O buffer de entrada também espera: apertar no impacto não se perde.
		freeze = maxf(0.0, freeze - delta)
		return
	_buffer_age += delta
	var before := t
	t += delta
	for event in sheet.events_between(clip, before, t):
		_on_event(event)
	_think()
	_move(delta)
	_show()


func play(name: String) -> void:
	clip = name
	t = 0.0
	_hit_this_clip = false
	_step_frame = -1
	for event in sheet.events_between(clip, -1.0, 0.0):
		_on_event(event)


func _passed(event: String) -> bool:
	var at := sheet.event_time(clip, event)
	return at >= 0.0 and t >= at


func _ended() -> bool:
	return not sheet.is_loop(clip) and t >= sheet.duration(clip)


func _aim_from_input() -> void:
	if move_input.length_squared() > 0.01:
		direction = posmod(roundi(move_input.angle() / (PI / 4.0)), 8)


func _start_attack(name: String) -> void:
	_aim_from_input()
	play(name)


func _start_dodge() -> void:
	_aim_from_input()
	_dodge_dir = Vector2.from_angle(direction * PI / 4.0)
	play("esquiva")


func _think() -> void:
	var moving := move_input.length_squared() > 0.01
	if clip in LOCOMOTION:
		var free := clip != "parada" or _passed("janela_cancelar")
		if free or clip == "parada":
			if _take("esquiva"):
				_start_dodge(); return
			if _take("ataque"):
				_start_attack("golpe_1"); return
			if _take("pesado"):
				_start_attack("pesado"); return
			if _take("poder"):
				_start_attack("poder"); return
		if moving:
			_aim_from_input()
			if clip == "repouso" or (clip == "parada" and free):
				play("partida")
			elif clip == "partida" and _passed("fim"):
				play("corrida")
		else:
			if clip in ["corrida", "partida"]:
				play("parada")
			elif clip == "parada" and _ended():
				play("repouso")
		return
	if clip in ATTACKS:
		if _passed("janela_cancelar") and _take("esquiva"):
			_start_dodge(); return
		if _passed("janela_combo") and not _ended():
			if _take("ataque"):
				var next := "golpe_1"
				if clip == "golpe_1":
					next = "golpe_2"
				elif clip == "golpe_2":
					next = "golpe_3"
				_start_attack(next); return
			if _take("pesado"):
				_start_attack("pesado"); return
			if _take("poder"):
				_start_attack("poder"); return
		if _passed("fim"):
			if _take("ataque"):
				_start_attack("golpe_1"); return
			if moving:
				_aim_from_input(); play("partida"); return
		if _ended():
			play("repouso")
		return
	if clip == "esquiva":
		if _passed("janela_cancelar"):
			if _take("ataque"):
				_start_attack("golpe_1"); return
			if _take("pesado"):
				_start_attack("pesado"); return
			if _take("poder"):
				_start_attack("poder"); return
			if _take("esquiva"):
				_start_dodge(); return
		if _passed("fim") and moving:
			_aim_from_input(); play("partida"); return
		if _ended():
			play("repouso")


func _move(delta: float) -> void:
	var velocity := Vector2.ZERO
	var facing := Vector2.from_angle(direction * PI / 4.0)
	match clip:
		"corrida":
			velocity = move_input.normalized() * RUN_SPEED
		"partida":
			velocity = move_input.normalized() * RUN_SPEED * clampf(0.35 + t / sheet.duration("partida"), 0.0, 1.0)
		"parada":
			velocity = facing * RUN_SPEED * maxf(0.0, 0.55 - t * 2.4)
		"esquiva":
			var end := sheet.event_time("esquiva", "janela_cancelar")
			if t < end:
				velocity = _dodge_dir * DODGE_SPEED * (1.0 - 0.6 * t / end)
		_:
			if clip in ATTACKS:
				var a := sheet.event_time(clip, "antecipacao")
				var c := sheet.event_time(clip, "contato")
				if t > a and t <= c and not _target_close(facing):
					velocity = facing * LUNGE[clip] / maxf(0.01, c - a)
	velocity.y *= ISO_Y
	position = (position + velocity * delta).clamp(bounds.position, bounds.end)


func _target_close(facing: Vector2) -> bool:
	# O avanço do golpe para antes de atravessar o alvo.
	for target in targets:
		if is_instance_valid(target):
			var to: Vector2 = target.global_position - global_position
			to.y /= ISO_Y
			if to.length() < 22.0 and to.dot(facing) > 0.0:
				return true
	return false


func _on_event(event: String) -> void:
	_fired_log.append([clip, event])
	event_fired.emit(clip, event)
	match event:
		"corte":
			if clip in ATTACKS:
				# Arco dividido pela profundidade real da lâmina: a parte atrás do tronco fica sob o Senu.
				if weapon == "lanca" and _fx.has("smear_lanca"):
					_spawn("smear_lanca", _fx["smear_lanca"]["rows"].find("%s:%d" % [clip, direction]), position, direction in [5, 6, 7])
					return
				var row: int = _fx["smear"]["rows"].find("%s:%d" % [clip, direction])
				_spawn("smear", row, position, false)
				if _fx.has("smear_atras"):
					_spawn("smear_atras", row, position, true)
		"contato":
			_resolve_hit()
		"poeira":
			_spawn("poeira_parada", 0, position + Vector2(0, 1), true)
		"carga":
			_spawn("poder_carga", 0, position, false)
		"onda":
			_spawn("poder_onda", 0, position + Vector2(0, 1), true)


func _resolve_hit() -> void:
	if _hit_this_clip:
		return
	var facing := Vector2.from_angle(direction * PI / 4.0)
	for target in targets:
		if not is_instance_valid(target):
			continue
		var to: Vector2 = target.global_position - global_position
		to.y /= ISO_Y
		var arc_ok: bool = clip in AROUND or to.normalized().dot(facing) > 0.15
		if to.length() <= (LANCA_REACH if weapon == "lanca" else REACH)[clip] and arc_ok:
			_hit_this_clip = true
			var stop := float(HITSTOP[clip]) / 60.0
			freeze = stop
			target.take_hit((LANCA_DAMAGE if weapon == "lanca" else DAMAGE)[clip], global_position, stop)
			_spawn("faisca", 0, target.global_position + Vector2(0, -22), false, target)
			hit_landed.emit(clip, target)


func _spawn(kind: String, row: int, at: Vector2, behind: bool, freezer: Node = null) -> void:
	if row < 0 or not effects_layer:
		return
	var info: Dictionary = _fx[kind]
	var fb := Flipbook.new()
	fb.setup(info["tex"], info["cell"], info["pivot"], row, info["ticks"], freezer if freezer else self)
	fb.position = at
	fb.z_index = -1 if behind else 1
	effects_layer.add_child(fb)


func _show() -> void:
	var index := sheet.frame_index(clip, t)
	if clip == "corrida" and index != _step_frame:
		_step_frame = index
		if index == 0 or index == 5:  # apoios do ciclo
			_spawn("poeira_passo", 0, position + Vector2(0, 1), true)
	var info: Array = sheet.cel(clip, direction, index)
	sprite.region_rect = info[0]
	sprite.offset = info[1]
	queue_redraw()


func _draw() -> void:
	# Sombra de contato em pixels, fixa no pivô dos pés.
	var shade := Color(0.02, 0.03, 0.03, 0.34)
	draw_rect(Rect2(-8, -1, 17, 3), shade)
	draw_rect(Rect2(-6, 2, 13, 1), shade)


## Troca a arma do Senu do laboratório: só troca o atlas (os clipes têm os mesmos nomes, tempos e eventos).
func equip(name: String) -> void:
	if name == weapon:
		return
	if not _sheets.has("khopesh"):
		_sheets["khopesh"] = sheet
	if not _sheets.has(name):
		_sheets[name] = Sheet.new(LANCA_ATLAS, LANCA_MANIFEST)
	weapon = name
	sheet = _sheets[name]
	sprite.texture = sheet.atlas
	cancel_all()


func cancel_all() -> void:
	freeze = 0.0
	_buffer_action = ""
	play("repouso")
