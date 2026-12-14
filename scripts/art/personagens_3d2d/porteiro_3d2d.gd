extends Node2D
## Porteiro Sem Nome 3D+2D (laboratório): quadros do Blender + flipbooks 2D da Chave-Lança.
## Tempos, formas de acerto e danos vêm das mesmas fontes do chefe do jogo
## (resources/bosses/gatekeeper_attacks.json e gatekeeper_combat.json). Nada aqui toca a campanha.

signal attack_started(id: String, display_name: String)
signal player_hit(id: String, amount: int)
signal player_dodged(id: String)
signal phase_changed(phase: int)
signal staggered()
signal defeated()

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const Flipbook := preload("res://scripts/art/senu_3d2d_v1/flipbook.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const FLASH := preload("res://scripts/art/senu_3d2d_v1/flash.gdshader")
const ATLAS := "res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.png"
const MANIFEST := "res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1.json"
const FX_DIR := "res://assets/sprites/porteiro_3d2d_v1/efeitos/"
const COMBAT := "res://resources/bosses/gatekeeper_combat.json"
const ISO_Y := 0.70
const HIT_RADIUS := 6.0
const STAGGER_BY := {"warning": ["pesado", "poder"], "last_name": ["poder"]}
const SLAM_FX := {"register": 0, "warning": 0, "names": 0, "last_name": 1}

var sheet := Sheet.new(ATLAS, MANIFEST)
var combat: Dictionary = {}
var clip := "intro"
var t := 0.0
var direction := 3
var max_health := 720
var health := 720
var phase := 1
var target: Node2D
var effects_layer: Node2D
var bounds := Rect2(0, 0, 640, 360)
var freeze := 0.0
var forced_attack := ""
var invulnerable_player := false
var sprite: Sprite2D
var _fx := {}
var _attack := ""
var _aim := Vector2.RIGHT
var _gap := 0.4
var _hit_done := false
var _echo_done := false
var _pending_phase := false
var _flash := 0.0
var _uses := {}
var _contact_at := -1.0


func _ready() -> void:
	combat = JSON.parse_string(FileAccess.get_file_as_string(COMBAT))
	max_health = int(combat.get("health", 720))
	health = max_health
	sprite = Sprite2D.new()
	sprite.texture = sheet.atlas
	sprite.centered = false
	sprite.region_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = FLASH
	sprite.material = mat
	add_child(sprite)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FX_DIR + "efeitos.json"))
	for name in ["rastro", "brilho", "sino_onda", "nomes_zona", "corrente", "impacto"]:
		var info: Dictionary = meta[name]
		_fx[name] = {"tex": load(FX_DIR + info["arquivo"]), "cell": Vector2i(info["celula"][0], info["celula"][1]),
			"pivot": Vector2i(info["pivo"][0], info["pivo"][1]), "ticks": info["ticks"], "rows": info.get("linhas", []),
			"pos": info.get("posicoes", {}), "band": int(info.get("faixa", 0))}
	play("intro")


func play(name: String) -> void:
	clip = name
	t = 0.0
	for event in sheet.events_between(clip, -1.0, 0.0):
		_on_event(event)
	_show()


func restart() -> void:
	health = max_health
	phase = 1
	_pending_phase = false
	_attack = ""
	forced_attack = ""
	_uses.clear()
	freeze = 0.0
	play("intro")


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if freeze > 0.0:
		freeze = maxf(0.0, freeze - delta)
		_show()
		return
	var before := t
	t += delta
	for event in sheet.events_between(clip, before, t):
		_on_event(event)
	if _attack != "":
		_attack_tick(delta)
	_think(delta)
	_show()


func _ended() -> bool:
	return not sheet.is_loop(clip) and t >= sheet.duration(clip)


func _speed() -> float:
	return float(combat.get("move_speed", 46)) * (float(combat.get("phase_two_move_scale", 1.18)) if phase == 2 else 1.0)


func _to_target() -> Vector2:
	if not target:
		return Vector2.ZERO
	var to := target.global_position - global_position
	return Vector2(to.x, to.y / ISO_Y)


func _face(to: Vector2) -> void:
	if to.length_squared() > 1.0:
		direction = posmod(roundi(to.angle() / (PI / 4.0)), 8)


func _think(delta: float) -> void:
	match clip:
		"intro", "hurt", "settle":
			if _ended():
				play("idle_desperate" if phase == 2 else "idle")
		"transition":
			if _ended():
				phase = 2
				phase_changed.emit(2)
				play("idle_desperate")
		"stagger":
			if _ended():
				_gap = 0.5
				play("idle_desperate" if phase == 2 else "idle")
		"defeat":
			if _ended():
				play("dead")
		"dead":
			pass
		"idle", "idle_desperate", "walk":
			if _pending_phase:
				_pending_phase = false
				play("transition")
				return
			_gap -= delta
			var to := _to_target()
			_face(to)
			var choice := _choose(to.length())
			if choice != "" and _gap <= 0.0:
				_start_attack(choice, to)
			elif to.length() > 52.0 and target:
				if clip != "walk":
					play("walk")
				var step := to.normalized() * _speed() * delta
				position = (position + Vector2(step.x, step.y * ISO_Y)).clamp(bounds.position, bounds.end)
			elif clip == "walk":
				play("settle")
		_:
			if clip in Data.load_data()["order"] and _ended():
				_attack = ""
				_gap = float(combat.get("phase_two_gap" if phase == 2 else "recovery_gap", 0.28))
				if _pending_phase:
					_pending_phase = false
					play("transition")
				else:
					play("idle_desperate" if phase == 2 else "idle")


func _choose(distance: float) -> String:
	if forced_attack != "":
		return forced_attack
	var best := ""
	var best_uses := 1 << 30
	for id: String in Data.load_data()["order"]:
		var def := Data.definition(id)
		if int(def.get("phase", 1)) > phase:
			continue
		var cfg: Dictionary = combat["attacks"].get(id, {})
		if distance < float(cfg.get("min_distance", 0)) or distance > float(cfg.get("max_distance", 80)):
			continue
		var uses := int(_uses.get(id, 0))
		if uses < best_uses:
			best = id
			best_uses = uses
	return best


func _start_attack(id: String, to: Vector2) -> void:
	forced_attack = ""
	_uses[id] = int(_uses.get(id, 0)) + 1
	_attack = id
	_aim = to.normalized() if to.length_squared() > 1.0 else Vector2.from_angle(direction * PI / 4.0)
	_face(_aim)
	_hit_done = false
	_echo_done = false
	_contact_at = sheet.event_time(id, "contato")
	play(id)
	attack_started.emit(id, str(Data.definition(id).get("name", id)))


func _attack_tick(delta: float) -> void:
	var cfg: Dictionary = combat["attacks"].get(_attack, {})
	# deslocamento das investidas (mesma distância/tempo do chefe do jogo)
	if cfg.has("motion_distance"):
		var start := _contact_at - float(cfg.get("motion_lead", 0.08))
		var secs := float(cfg.get("motion_seconds", 0.3))
		# para a ~30 px do alvo: os corpos não se sobrepõem (o golpe ainda alcança)
		if t > start and t <= start + secs and (not target or _to_target().length() > 30.0 or _to_target().dot(_aim) < 0.0):
			var step := _aim * float(cfg["motion_distance"]) / secs * delta
			position = (position + Vector2(step.x, step.y * ISO_Y)).clamp(bounds.position, bounds.end)
	var since := t - _contact_at
	var def := Data.definition(_attack)
	if not _hit_done and since >= 0.0 and since <= _active_window(def, cfg):
		_check_hit(def, since, int(def.get("damage", 20)))
	# Ecos da Investida: a segunda passada fantasma
	for cue in def.get("events", []):
		if cue.get("kind") == "echo" and not _echo_done and since >= float(cue["after_contact"]):
			_echo_done = true
			_spawn_echo()
			_check_hit(def, 0.0, int(cue.get("damage", 18)), true)


func _active_window(def: Dictionary, cfg: Dictionary) -> float:
	var shape: Dictionary = def.get("shape", {})
	match str(shape.get("kind", "")):
		"ring":
			return float(shape["wave_seconds"])
		"zones":
			return float(shape["delay"]) + float(shape["active_seconds"])
	return float(cfg.get("active_seconds", 0.2))


func _check_hit(def: Dictionary, since: float, amount: int, echo := false) -> void:
	if not target:
		return
	var local: Vector2 = target.global_position - global_position
	if not Data.contains_point(def, local, _aim, since, HIT_RADIUS):
		return
	if not echo:
		_hit_done = true
	if str(target.get("clip")) == "esquiva" and float(target.get("t")) < 0.45:
		player_dodged.emit(_attack)
		return
	freeze = 6.0 / 60.0
	player_hit.emit(_attack, amount)


func _on_event(event: String) -> void:
	if _attack == "" or clip != _attack:
		return
	var key := "%s:%d" % [_attack, direction]
	match event:
		"antecipacao":
			var pos: Array = _fx["brilho"]["pos"].get(key, [0, -60])
			_spawn("brilho", 0, position + Vector2(pos[0], pos[1]), 2)
		"corte":
			_spawn("rastro", _fx["rastro"]["rows"].find(key), position, -1 if direction in [5, 6, 7] else 1)
		"contato":
			_contact_fx()


func _contact_fx() -> void:
	var def := Data.definition(_attack)
	if _attack == "bell":
		_spawn("sino_onda", 0, position, -1)
	elif _attack == "chains":
		_spawn("corrente", direction, position, 1)
	if SLAM_FX.has(_attack):
		var shape: Dictionary = def.get("shape", {})
		var off := Data.orient(Data.vector(shape.get("offset", [32, 0])), _aim) if shape.has("offset") else Data.orient(Vector2(30, 0), _aim)
		_spawn("impacto", SLAM_FX[_attack], position + off, -1)
	if _attack == "names":
		var shape: Dictionary = def.get("shape", {})
		for zone in shape.get("zones", []):
			_spawn("nomes_zona", 0, position + Data.orient(Data.vector(zone), _aim), -1)


func _spawn_echo() -> void:
	if not effects_layer:
		return
	var ghost := Sprite2D.new()
	var info := sheet.cel("charge", direction, 11)
	ghost.texture = sheet.atlas
	ghost.region_enabled = true
	ghost.region_rect = info[0]
	ghost.centered = false
	ghost.offset = info[1]
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.modulate = Color(0.55, 1.0, 0.9, 0.55)
	ghost.position = position - Vector2(_aim.x, _aim.y * ISO_Y) * 30.0
	effects_layer.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "position", position + Vector2(_aim.x, _aim.y * ISO_Y) * 70.0, 0.24)
	tw.parallel().tween_property(ghost, "modulate:a", 0.0, 0.24)
	tw.tween_callback(ghost.queue_free)


func _spawn(kind: String, row: int, at: Vector2, layer: int) -> void:
	if row < 0 or not effects_layer or not _fx.has(kind):
		return
	var info: Dictionary = _fx[kind]
	var tex: Texture2D = info["tex"]
	var band: int = info["band"]
	if band > 0 and row >= band:
		# Folha em faixas lado a lado (linha r → faixa r / band); recorta a faixa com um AtlasTexture.
		var piece := AtlasTexture.new()
		piece.atlas = tex
		var width: int = info["cell"].x * (info["ticks"] as Array).size()
		piece.region = Rect2(width * (row / band), 0, width, band * info["cell"].y)
		tex = piece
		row = row % band
	var fb := Flipbook.new()
	fb.setup(tex, info["cell"], info["pivot"], row, info["ticks"], self)
	fb.position = at.round()
	fb.z_index = layer
	effects_layer.add_child(fb)


## Golpe do Senu 3D+2D (mesma interface do boneco-alvo).
func take_hit(amount: int, _from_position: Vector2, stop_seconds: float) -> void:
	var source_clip := str(target.get("clip")) if target else ""
	if clip in ["defeat", "dead", "intro", "transition"]:
		return
	health = maxi(0, health - amount)
	freeze = stop_seconds
	_flash = 2.0 / 24.0
	if health <= 0:
		_attack = ""
		play("defeat")
		defeated.emit()
		return
	if phase == 1 and health <= max_health / 2:
		_pending_phase = true
	if _attack != "" and t < _contact_at and source_clip in STAGGER_BY.get(_attack, []):
		_attack = ""
		play("stagger")
		staggered.emit()
	elif clip in ["idle", "idle_desperate", "walk", "settle"]:
		play("hurt")


func receive_hit(amount: int, origin: Vector2, _stagger := false) -> void:
	take_hit(amount, origin, 0.0)


func _show() -> void:
	var info: Array = sheet.cel(clip, direction, sheet.frame_index(clip, t))
	sprite.region_rect = info[0]
	sprite.offset = info[1]
	(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0 if _flash > 0.0 else 0.0)
	queue_redraw()


func _draw() -> void:
	var shade := Color(0.02, 0.03, 0.03, 0.36)
	draw_rect(Rect2(-12, -1, 25, 3), shade)
	draw_rect(Rect2(-9, 2, 19, 1), shade)
	_draw_telegraph()


## Aviso da área de perigo (mesmas formas do jogo) entre a pegada e o fim da janela ativa.
func _draw_telegraph() -> void:
	if _attack == "" or clip != _attack:
		return
	var grip := sheet.event_time(_attack, "pegada")
	if t < grip:
		return
	var def := Data.definition(_attack)
	var shape: Dictionary = def.get("shape", {})
	var since := t - _contact_at
	var k := clampf((t - grip) / maxf(0.01, _contact_at - grip), 0.0, 1.0)
	var col := Color(0.95, 0.35, 0.22, 0.20 + 0.45 * k) if since < 0.0 else Color(1.0, 0.85, 0.5, 0.55)
	if since > _active_window(def, combat["attacks"].get(_attack, {})):
		return
	match str(shape.get("kind", "")):
		"line":
			var reach := float(shape["reach"])
			var w := float(shape["width"])
			var pts := PackedVector2Array([Vector2(0, -w), Vector2(reach, -w), Vector2(reach, w), Vector2(0, w), Vector2(0, -w)])
			_poly(pts, col)
		"arc":
			var r := float(shape["reach"])
			var half := deg_to_rad(float(shape["degrees"]) * 0.5)
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 13:
				pts.append(Vector2.from_angle(-half + 2.0 * half * i / 12.0) * r)
			pts.append(Vector2.ZERO)
			_poly(pts, col)
		"disc":
			_circle(Data.metric(Data.vector(shape.get("offset", [0, 0]))), float(shape["radius"]), col)
		"ring":
			_circle(Vector2.ZERO, float(shape["reach"]), col)
		"zones":
			for zone in shape.get("zones", []):
				_circle(Data.metric(Data.vector(zone)), float(shape["radius"]), col)


func _poly(points: PackedVector2Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(Data.ground(p.rotated(_aim.angle())).round())
	draw_polyline(out, col, 1.0)


func _circle(center: Vector2, radius: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(center + Vector2.from_angle(TAU * i / 24.0) * radius)
	_poly(pts, col)
