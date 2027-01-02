extends RefCounted
## Senu 3D+2D na campanha (chave "senu" de scripts/core/arte_3d2d.gd; `--senu-antigo` volta ao sprite antigo).
## Só apresentação: lê o estado do SenuPlayer (player.gd) e escolhe clipe, quadro e direção nos atlas
## assets/sprites/senu_3d2d_v1/. Dano, alcance, tempos e colisão continuam em player.gd.
##
## Tempo dos golpes: o manifesto marca `contato` e `fim`; o jogo marca o golpe pelo `_hit_delay` (quando o dano
## acontece) e pelo `attack_timer` (quando Senu volta a agir). O quadro de contato do clipe cai exatamente no
## instante do dano: [0, contato do jogo] -> [0, contato do clipe] e [contato, fim do jogo] -> [contato, fim do clipe].

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const Flipbook := preload("res://scripts/art/senu_3d2d_v1/flipbook.gd")
const DIR := "res://assets/sprites/senu_3d2d_v1/"
const FX_DIR := DIR + "efeitos/"
## Atlas por arma, na ordem de procura do clipe.
const SETS := {
	"espada": ["senu_3d2d_v1", "senu_3d2d_v1_comum", "senu_3d2d_v1_totem_comum", "senu_3d2d_v1_passos_comum"],
	"leve": ["senu_3d2d_v1_adagas", "senu_3d2d_v1_totem_adagas", "senu_3d2d_v1_passos_adagas"],
	"pesada": ["senu_3d2d_v1_lanca", "senu_3d2d_v1_lanca_comum", "senu_3d2d_v1_totem_lanca", "senu_3d2d_v1_passos_lanca"],
	"mar": ["senu_3d2d_v1_mar"],
}
## Passada do glb (assets/models/senu_quaternius_v12/provenance.json): px de chão por ciclo do clipe.
const STRIDE := {"andar": 36.5, "corrida": 79.6}
## Olhando para a mira, o passo depende do lado para onde ele anda, em oitavos de volta a partir do olhar.
const STEPS := ["andar", "passo_frente_direita", "passo_direita", "passo_costas_direita", "passo_costas",
	"passo_costas_esquerda", "passo_esquerda", "passo_frente_esquerda"]
## Folga antes de trocar de direção: o mouse na divisa entre duas vistas não faz o corpo tremer.
const TURN_SLACK := PI / 8.0 + .10
const HURT_SECONDS := .22
const ISO_Y := .70

## Veste do Senu (scripts/progression/senu_skins.gd): os mesmos atlas, em skins/<id>/. "" = a roupa de sempre.
static var skin := ""
static var _sheets: Dictionary = {}
static var _fx: Dictionary = {}

var current_clip := "repouso"
var current_direction := 2
var current_time := 0.0
var current_sheet := ""
var _owner_id := 0
var _gait_phase := 0.0
var _gait_distance := 0.0
var _clip_started := 0.0
var _previous_attack := 0.0
var _attack_kind := ""
var _attack_started := 0.0
var _attack_contact := .12
var _attack_total := .43
var _attack_second := -1.0
var _death_started := 0.0
var _previous_dead := false
var _fired_corte := false


## `who` desenha outra veste sem trocar a que está em uso (a prévia do caderno). Sem a arte dela, vale a de sempre.
static func sheet(name: String, who := skin):
	var key := who + "/" + name
	if not _sheets.has(key):
		var png := _path(name, who) + ".png"
		var json := _path(name, who) + ".json"
		if ResourceLoader.exists(png) and FileAccess.file_exists(json): _sheets[key] = Sheet.new(png, json)
		else: _sheets[key] = sheet(name, "") if who != "" else null
	return _sheets[key]


static func _path(name: String, who: String) -> String:
	return DIR + name if who == "" else "%sskins/%s/%s" % [DIR, who, name]


static func wear(id: String) -> void:
	skin = "" if id == "base" else id
	forget()


## Solta os atlas das vestes que não estão em uso.
static func forget() -> void:
	for key: String in _sheets.keys():
		if not key.begins_with("/") and not key.begins_with(skin + "/"): _sheets.erase(key)


## Primeiro atlas do conjunto que tem o clipe.
static func find(group: String, clip: String) -> String:
	for name in SETS.get(group, []):
		var s = sheet(name)
		if s != null and s.has_clip(clip):
			return name
	return ""


static func clip_duration(group: String, clip: String) -> float:
	var name := find(group, clip)
	return sheet(name).duration(clip) if not name.is_empty() else 1.0


static func available() -> bool:
	return sheet("senu_3d2d_v1") != null


static func direction_of(heading: Vector2) -> int:
	## `heading` no espaço do jogo (sem achatamento isométrico): 0 direita, 2 baixo, 4 esquerda, 6 cima.
	if heading.length_squared() < .0001:
		return 2
	return posmod(roundi(heading.angle() / (PI / 4.0)), 8)


## Desenha um clipe em `at` (pivô dos pés). `keep_above` > 0 corta o que fica abaixo dessa altura (linha d'água).
static func draw_clip(canvas: CanvasItem, group: String, clip: String, time: float, direction: int, at: Vector2,
		tint := Color.WHITE, keep_above := 0.0) -> bool:
	var name := find(group, clip)
	if name.is_empty():
		return false
	var s = sheet(name)
	var cel: Array = s.cel(clip, direction, s.frame_index(clip, time))
	var region: Rect2 = cel[0]
	var offset: Vector2 = cel[1]
	if keep_above > 0.0:
		var keep := clampf(-offset.y - keep_above, 0.0, region.size.y)
		if keep <= 0.0:
			return true
		region.size.y = keep
	canvas.draw_texture_rect_region(s.atlas, Rect2(at + offset, region.size), region, tint)
	return true


## Estado do jogo -> [grupo, clipe, tempo no clipe, direção].
func sample(actor: Node2D) -> Dictionary:
	var now := float(actor.get("_time"))
	if _owner_id != actor.get_instance_id():
		_owner_id = actor.get_instance_id()
		_clip_started = now
		_previous_attack = 0.0
		_previous_dead = false
	var weapon: Resource = actor.call("equipped_weapon")
	var group := str(weapon.get("category"))
	if not SETS.has(group):
		group = "espada"
	var dead := bool(actor.get("dead"))
	var hurt := float(actor.get("_hurt_visual"))
	var dodge := float(actor.get("_dodge_timer"))
	var parry := float(actor.get("parry_timer"))
	var attack_timer := float(actor.get("attack_timer"))
	var heading: Vector2 = actor.get("facing")
	var clip := "repouso"
	var time := 0.0
	if dead and not _previous_dead:
		_death_started = now
	_previous_dead = dead
	# Golpe novo: o attack_timer só cresce quando um golpe começa.
	if attack_timer > _previous_attack + .0001:
		_begin_attack(actor, group, now, attack_timer)
	_previous_attack = attack_timer
	if attack_timer <= 0.0:
		_attack_kind = ""
	if dead:
		clip = "morte"
		time = now - _death_started
	elif hurt > 0.0:
		clip = "dano"
		time = _scaled(group, clip, 1.0 - hurt / HURT_SECONDS)
	elif dodge > 0.0:
		var shadow := group == "leve" and bool(actor.get("_shadow_finish"))
		var window := float(actor.get("dodge_duration")) * (1.4 if shadow else 1.0)
		clip = "poder" if shadow else "esquiva"
		heading = actor.get("_dodge_direction")
		var progress := clampf(1.0 - dodge / maxf(.01, window), 0.0, 1.0)
		var s = sheet(find(group, clip))
		var end: float = s.event_time(clip, "janela_cancelar") if clip == "esquiva" and s != null else -1.0
		time = progress * (end if end > 0.0 else (s.duration(clip) if s != null else window))
	elif parry > 0.0:
		clip = "aparo"
		time = _scaled(group, clip, 1.0 - parry / maxf(.01, float(actor.get("parry_window")))) * .6
	elif not _attack_kind.is_empty():
		clip = _attack_kind
		heading = actor.get("_attack_direction") if group != "pesada" else heading
		time = _warp(group, clip, now - _attack_started)
	elif not str(actor.get("gesture")).is_empty() and not find(group, str(actor.get("gesture"))).is_empty():
		clip = str(actor.get("gesture"))
		var s = sheet(find(group, clip))
		var length := maxf(.01, float(actor.get("gesture_length")))
		var t := float(actor.get("gesture_time"))
		# Meditar é um laço de respiração ajoelhado; os outros gestos esticam ao comprimento do gesto.
		var loop_from: float = s.event_time(clip, "laco")
		if loop_from >= 0.0:
			# tocar_totem: chega e encosta a mão uma vez, depois repete o laço de respiração [laco, fim].
			var span := maxf(.01, s.duration(clip) - loop_from)
			time = t if t < s.duration(clip) else loop_from + fposmod(t - loop_from, span)
		else:
			time = t if s.is_loop(clip) else t / length * s.duration(clip)
	elif float(actor.get("_visual_speed")) > 8.0:
		clip = "corrida" if bool(actor.get("is_sprinting")) else "andar"
		var s = sheet(find(group, clip))
		var distance := float(actor.get("_visual_distance"))
		if clip == "andar" and bool(actor.call("aims_with_mouse")):
			# O mesmo relógio de passada para todos os passos: trocar de lado não pula o pé.
			var going: Vector2 = actor.get("move_direction")
			var step: String = STEPS[posmod(direction_of(going) - _steady_direction(heading), 8)] if going != Vector2.ZERO else "andar"
			if not find(group, step).is_empty(): clip = step
			s = sheet(find(group, clip))
			var stride := float(s.clips[clip].get("passada", STRIDE["andar"])) if s != null else float(STRIDE["andar"])
			_gait_phase = fposmod(_gait_phase + maxf(0.0, distance - _gait_distance) / stride, 1.0)
			time = _gait_phase * (s.duration(clip) if s != null else 1.0)
		else:
			_gait_phase = fposmod(distance, STRIDE[clip]) / STRIDE[clip]
			time = _gait_phase * (s.duration(clip) if s != null else 1.0)
	else:
		clip = "repouso"
		if current_clip != "repouso":
			_clip_started = now
		time = now - _clip_started
	_gait_distance = float(actor.get("_visual_distance"))
	var aiming := (clip in STEPS or clip == "repouso") and bool(actor.call("aims_with_mouse"))
	current_clip = clip
	current_time = time
	current_direction = _steady_direction(heading) if aiming else direction_of(heading)
	current_sheet = find(group, clip)
	return {"group": group, "clip": clip, "time": time, "direction": current_direction, "sheet": current_sheet}


func _steady_direction(heading: Vector2) -> int:
	var turn := absf(wrapf(heading.angle() - current_direction * PI / 4.0, -PI, PI))
	return current_direction if turn < TURN_SLACK else direction_of(heading)


func _begin_attack(actor: Node2D, group: String, now: float, attack_timer: float) -> void:
	_attack_started = now
	_attack_total = attack_timer
	_fired_corte = false
	var hit_delay := float(actor.get("_hit_delay"))
	_attack_contact = hit_delay if hit_delay >= 0.0 else attack_timer * .3
	_attack_second = float(actor.get("_second_hit_delay"))
	var visual := float(actor.get("_attack_visual"))
	if float(actor.get("_seal_cast_visual")) > 0.0 and visual <= 0.0:
		_attack_kind = "interagir"
		return
	if group == "pesada":
		var moves = actor.get("_key_spear")
		var id := str(moves.move_id) if moves != null else ""
		_attack_kind = {"heavy": "pesado", "power": "poder"}.get(id, _combo_clip(actor, group))
		return
	var power := float(actor.get("_power_visual")) > .3
	if group == "espada" and power:
		_attack_kind = "poder"
	elif visual > .27:
		_attack_kind = "pesado"
	else:
		_attack_kind = _combo_clip(actor, group)


static func _combo_clip(actor: Node2D, group: String) -> String:
	var step := int(actor.get("_combo_step"))
	if group == "leve":
		return "golpe_2" if step == 2 else "golpe_1"
	return {1: "golpe_1", 2: "golpe_2", 0: "golpe_3"}.get(step, "golpe_1")


## Tempo do jogo desde o início do golpe -> tempo do clipe, com contato sobre contato e fim sobre fim.
func _warp(group: String, clip: String, elapsed: float) -> float:
	var s = sheet(find(group, clip))
	if s == null:
		return elapsed
	var contact: float = s.event_time(clip, "contato")
	var end: float = s.event_time(clip, "fim")
	if contact <= 0.0:
		return elapsed / maxf(.01, _attack_total) * end
	if elapsed <= _attack_contact:
		return elapsed / maxf(.001, _attack_contact) * contact
	# Adagas: o segundo corte do clipe (contato_2) cai no segundo dano do jogo.
	var second: float = s.event_time(clip, "contato_2")
	if second > contact and _attack_second > _attack_contact:
		if elapsed <= _attack_second:
			return lerpf(contact, second, (elapsed - _attack_contact) / (_attack_second - _attack_contact))
		return lerpf(second, end, clampf((elapsed - _attack_second) / maxf(.001, _attack_total - _attack_second), 0.0, 1.0))
	return lerpf(contact, end, clampf((elapsed - _attack_contact) / maxf(.001, _attack_total - _attack_contact), 0.0, 1.0))


static func _scaled(group: String, clip: String, progress: float) -> float:
	var s = sheet(find(group, clip))
	return clampf(progress, 0.0, 1.0) * (s.duration(clip) if s != null else 1.0)


func draw(actor: Node2D) -> bool:
	if not available():
		return false
	var info := sample(actor)
	if str(info["sheet"]).is_empty():
		return false
	var s = sheet(info["sheet"])
	var clip: String = info["clip"]
	var dead := bool(actor.get("dead"))
	# Sombra de contato em pixels no pivô dos pés.
	var shade := Color(.01, .015, .02, .42)
	actor.draw_rect(Rect2(-8, -1, 17, 3), shade)
	actor.draw_rect(Rect2(-6, 2, 13, 1), shade)
	var alpha := 1.0
	if not dead and float(actor.get("_hurt_visual")) <= 0.0 and float(actor.get("invulnerability_timer")) > 0.0 and fmod(float(actor.get("_time")), .16) < .065:
		alpha = .62
	var tint := Color(1, 1, 1, alpha)
	if float(actor.get("_hurt_visual")) > 0.0 and not dead:
		tint = Color(1.3, 1.1, .95, alpha)
	var index: int = s.frame_index(clip, info["time"])
	var cel: Array = s.cel(clip, info["direction"], index)
	var region: Rect2 = cel[0]
	var offset: Vector2 = cel[1]
	if clip == "poder" and info["group"] == "leve":
		# Passo de Sombra: rastro violeta atrás do corpo.
		var dodge_direction: Vector2 = actor.get("_dodge_direction")
		var trail := Vector2(dodge_direction.x, dodge_direction.y * ISO_Y)
		for i in range(3):
			actor.draw_texture_rect_region(s.atlas, Rect2(offset - trail * float(3 - i) * 6.0, region.size), region, Color(.58, .51, .92, [.08, .12, .18][i]))
	elif clip == "esquiva":
		var dodge_direction: Vector2 = actor.get("_dodge_direction")
		var trail := Vector2(dodge_direction.x, dodge_direction.y * ISO_Y)
		for echo in range(1, 3):
			actor.draw_texture_rect_region(s.atlas, Rect2(offset - trail * float(echo * 8), region.size), region, Color(.55, .84, .85, .16 / float(echo)))
	actor.draw_texture_rect_region(s.atlas, Rect2(offset, region.size), region, tint)
	_spawn_smear(actor, info)
	return true


## Arco da lâmina (efeitos/smear*.png) no evento `corte`, como no laboratório.
func _spawn_smear(actor: Node2D, info: Dictionary) -> void:
	var clip: String = info["clip"]
	if _fired_corte or _attack_kind.is_empty() or clip != _attack_kind or info["group"] == "leve":
		return
	var s = sheet(info["sheet"])
	var at: float = s.event_time(clip, "corte")
	if at < 0.0 or float(info["time"]) < at:
		return
	_fired_corte = true
	var parent := actor.get_parent()
	if parent == null or not _load_fx():
		return
	var kinds: Array = ["smear_lanca"] if info["group"] == "pesada" else ["smear", "smear_atras"]
	for kind in kinds:
		if not _fx.has(kind):
			continue
		var fx: Dictionary = _fx[kind]
		var row: int = (fx["rows"] as Array).find("%s:%d" % [clip, info["direction"]])
		if row < 0:
			continue
		var fb := Flipbook.new()
		fb.setup(fx["tex"], fx["cell"], fx["pivot"], row, fx["ticks"], actor)
		fb.position = actor.position
		fb.z_index = actor.z_index + (-1 if kind == "smear_atras" or (kind == "smear_lanca" and int(info["direction"]) in [5, 6, 7]) else 1)
		parent.add_child(fb)


static func _load_fx() -> bool:
	if not _fx.is_empty():
		return true
	if not FileAccess.file_exists(FX_DIR + "efeitos.json"):
		return false
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FX_DIR + "efeitos.json"))
	for name in ["smear", "smear_atras", "smear_lanca"]:
		if meta.has(name):
			var info: Dictionary = meta[name]
			_fx[name] = {"tex": load(FX_DIR + info["arquivo"]), "cell": Vector2i(info["celula"][0], info["celula"][1]),
				"pivot": Vector2i(info["pivo"][0], info["pivo"][1]), "ticks": info["ticks"], "rows": info.get("linhas", [])}
	return not _fx.is_empty()
