extends Node2D
## Inimigo comum do porto 3D+2D (laboratório): guarda, corredor, lanceiro ou guardião.
## Mesmas regras de enemy.gd (vida, velocidade, alcance, preparação → golpe 0,22 s com dano na entrada →
## recuperação 0,78 s, atordoamento por golpe pesado), com os quadros do Blender e eventos do manifesto.
## Nada aqui toca a campanha.

signal player_hit(kind: String, amount: int)
signal player_dodged(kind: String)
signal died(kind: String)

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const Tempo := preload("res://scripts/actors/enemy_tempo.gd")
const FLASH := preload("res://scripts/art/senu_3d2d_v1/flash.gdshader")
const DIR := "res://assets/sprites/porto_3d2d_v1/"
const ISO_Y := 0.70
# Valores de scripts/actors/enemy.gd (_ready/_apply_strike)
const STATS := {
	"guard": {"health": 110, "speed": 52.0, "damage": 14, "reach": 42.0},
	"runner": {"health": 85, "speed": 70.0, "damage": 10, "reach": 42.0},
	"lancer": {"health": 135, "speed": 46.0, "damage": 17, "reach": 59.0},
	"keeper": {"health": 160, "speed": 38.0, "damage": 18, "reach": 42.0},
}
const STAGGER_BY := ["pesado", "poder"]

var kind := "guard"
var sheet
var clip := "idle"
var t := 0.0
var direction := 3
var health := 110
var max_health := 110
var dead := false
var target: Node2D
var bounds := Rect2(0, 0, 640, 360)
var freeze := 0.0
var detection := 155.0
var hold := false   ## parado (captura/teste): não persegue, só ataca se `attack_now`
var sprite: Sprite2D
var _flash := 0.0
var _aim := Vector2.RIGHT
var _hit_done := false
var _cooldown := 0.0
var _knock := Vector2.ZERO
var _combo_left := 0
var _tempo: Dictionary = {}


func _ready() -> void:
	sheet = Sheet.new(DIR + kind + ".png", DIR + kind + ".json")
	_tempo = Tempo.of(kind)
	max_health = int(STATS[kind]["health"])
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
	_show()


func play(name: String) -> void:
	clip = name
	t = 0.0
	if name == "attack":
		_hit_done = false
	_show()


func restart() -> void:
	dead = false
	health = max_health
	freeze = 0.0
	_cooldown = 0.0
	_knock = Vector2.ZERO
	visible = true
	play("idle")


func attack_now() -> void:
	if not dead and clip in ["idle", "walk"]:
		_start_attack()


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if freeze > 0.0:
		freeze = maxf(0.0, freeze - delta)
		_show()
		return
	var before := t
	t += delta
	var contact: float = sheet.event_time("attack", "contato")
	if clip == "attack":
		_attack_motion(delta, before, contact)
	if clip == "attack" and not _hit_done and before < contact and t >= contact:
		_strike()
	_cooldown = maxf(0.0, _cooldown - delta)
	if not _knock.is_zero_approx():
		position = (position + _knock * delta).clamp(bounds.position, bounds.end)
		_knock = _knock.move_toward(Vector2.ZERO, 280.0 * delta)
	_think(delta)
	_show()


func _ended() -> bool:
	return not sheet.is_loop(clip) and t >= sheet.duration(clip)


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
		"death":
			if _ended():
				dead = true
		"attack", "hurt", "stagger":
			if _ended():
				play("idle")
		"idle", "walk":
			if hold or not target:
				if clip != "idle":
					play("idle")
				return
			var to := _to_target()
			var distance := to.length()
			if distance > detection * 1.8:
				if clip != "idle":
					play("idle")
				return
			_face(to)
			if distance <= float(STATS[kind]["reach"]) - 10.0 and _cooldown <= 0.0:
				_start_attack()
			elif distance > float(STATS[kind]["reach"]) - 12.0:
				if clip != "walk":
					play("walk")
				var step := to.normalized() * float(_tempo["speed"]) * delta
				position = (position + Vector2(step.x, step.y * ISO_Y)).clamp(bounds.position, bounds.end)
			elif clip != "idle":
				play("idle")


func _start_attack() -> void:
	var to := _to_target()
	_aim = to.normalized() if to.length_squared() > 1.0 else Vector2.from_angle(direction * PI / 4.0)
	_face(_aim)
	_combo_left = int(_tempo.get("combo", 0))
	play("attack")


## Ritmo ágil (enemy_tempo.gd): mira acompanha Senu no começo, investida do corredor, combo do guarda
## (repete o golpe com preparação curta) e recuo do lanceiro na recuperação.
func _attack_motion(delta: float, before: float, contact: float) -> void:
	var to := _to_target()
	if t < contact * float(_tempo.get("track", 0.0)) and to.length_squared() > 1.0:
		_aim = to.normalized()
		_face(_aim)
	if _tempo.has("lunge") and t < contact and t >= contact - float(_tempo["lunge_time"]) and to.length() > 14.0:
		var step := _aim * float(_tempo["lunge"]) * delta
		position = (position + Vector2(step.x, step.y * ISO_Y)).clamp(bounds.position, bounds.end)
	var recover_at: float = sheet.event_time("attack", "recuperacao")
	if _combo_left > 0 and before < recover_at and t >= recover_at:
		_combo_left -= 1
		t = maxf(0.0, contact - float(_tempo["combo_windup"]))
		_hit_done = false
		if to.length_squared() > 1.0:
			_aim = to.normalized()
			_face(_aim)
	if _tempo.has("retreat") and _hit_done and t > recover_at and to.length() < float(STATS[kind]["reach"]) * 0.6 and to.length() > 0.5:
		var back := -to.normalized() * float(_tempo["retreat"]) * delta
		position = (position + Vector2(back.x, back.y * ISO_Y)).clamp(bounds.position, bounds.end)


## Dano na entrada do golpe (como enemy.gd): alcance e arco de 0,35 a partir da direção travada na preparação.
func _strike() -> void:
	_hit_done = true
	_cooldown = 0.25
	if not target:
		return
	var offset := _to_target()
	var in_arc := offset.length() < 7.0 or offset.normalized().dot(_aim) > 0.35
	if offset.length() <= float(STATS[kind]["reach"]) and in_arc:
		if str(target.get("clip")) == "esquiva" and float(target.get("t")) < 0.45:
			player_dodged.emit(kind)
		else:
			player_hit.emit(kind, int(STATS[kind]["damage"]))


## Golpe do Senu 3D+2D (mesma interface do boneco-alvo).
func take_hit(amount: int, from_position: Vector2, stop_seconds: float) -> void:
	if clip == "death":
		return
	health = maxi(0, health - amount)
	freeze = stop_seconds
	_flash = 2.0 / 24.0
	var away := (global_position - from_position)
	_knock = away.normalized() * 62.0 if away.length_squared() > 0.01 else Vector2.ZERO
	_face(Vector2(-away.x, -away.y / ISO_Y))
	if health <= 0:
		_knock = Vector2.ZERO
		play("death")
		died.emit(kind)
		return
	var source := str(target.get("clip")) if target else ""
	if source in STAGGER_BY:
		play("stagger")
	elif clip != "attack":
		play("hurt")


func _show() -> void:
	var info: Array = sheet.cel(clip, direction, sheet.frame_index(clip, t))
	sprite.region_rect = info[0]
	sprite.offset = info[1]
	(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0 if _flash > 0.0 else 0.0)
	queue_redraw()


func _draw() -> void:
	if clip == "death" and t > 0.3:
		return
	var shade := Color(0.02, 0.03, 0.03, 0.34)
	draw_rect(Rect2(-8, -1, 17, 3), shade)
	draw_rect(Rect2(-6, 2, 13, 1), shade)
	# Aviso do golpe durante a preparação (arco do alcance na direção travada), como o jogo desenha.
	if clip == "attack" and t < sheet.event_time("attack", "contato") + 0.22:
		var reach := float(STATS[kind]["reach"])
		var a := _aim.angle()
		var pts := PackedVector2Array()
		for i in 13:
			var ang := a - 1.2 + 2.4 * i / 12.0
			pts.append(Vector2(cos(ang), sin(ang) * ISO_Y) * reach)
		var p := clampf(t / maxf(0.01, sheet.event_time("attack", "contato")), 0.0, 1.0)
		var col := Color(0.95, 0.75, 0.35, 0.25 + 0.5 * p) if t < sheet.event_time("attack", "contato") else Color(1, 0.4, 0.25, 0.8)
		draw_polyline(pts, col, 1.0)
