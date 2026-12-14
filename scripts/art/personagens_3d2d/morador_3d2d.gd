extends Node2D
## Morador/NPC 3D+2D (laboratório): passeia entre pontos, para em repouso, conversa com um par
## e vira para o Senu quando ele chega perto. Quadros do Blender (assets/sprites/moradores_3d2d_v1).
## Nada aqui toca a campanha.

const Sheet := preload("res://scripts/art/personagens_3d2d/manifest_sheet.gd")
const DIR := "res://assets/sprites/moradores_3d2d_v1/"
const ISO_Y := 0.70
const SPEED := 24.0
const GREET := 44.0   ## distância em que o morador vira para o Senu e conversa

var who := "estivador"
var sheet
var clip := "idle"
var t := 0.0
var direction := 2
var bounds := Rect2(0, 0, 640, 360)
var senu: Node2D
var partner: Node2D          ## par de conversa (opcional)
var hold := false            ## parado (teste/captura)
var sprite: Sprite2D
var goal := Vector2.ZERO
var _wait := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	sheet = Sheet.new(DIR + who + ".png", DIR + who + ".json")
	_rng.seed = hash(who)
	sprite = Sprite2D.new()
	sprite.texture = sheet.atlas
	sprite.centered = false
	sprite.region_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	goal = position
	_wait = _rng.randf_range(0.5, 3.0)
	t = _rng.randf_range(0.0, 1.0)   # dessincroniza o repouso
	_show()


func play(name: String) -> void:
	if name != clip:
		clip = name
		t = 0.0
	_show()


static func dir_of(v: Vector2) -> int:
	return posmod(roundi(Vector2(v.x, v.y / ISO_Y).angle() / (PI / 4.0)), 8)


func face(to: Vector2) -> void:
	if to.length() > 0.5:
		direction = dir_of(to)


func _process(delta: float) -> void:
	t += delta
	if hold:
		_show()
		return
	var near := senu != null and (senu.position - position).length() < GREET
	if near:
		face(senu.position - position)
		play("talk")
	elif partner != null and (partner.position - position).length() < 40.0 and partner.clip == "talk" and clip != "walk":
		face(partner.position - position)
		play("talk")
		_wait -= delta
		if _wait <= 0.0:
			_pick_goal()
	else:
		var to := goal - position
		if to.length() > 2.0:
			var step := to.normalized() * SPEED * delta
			position += step if step.length() < to.length() else to
			position = position.clamp(bounds.position, bounds.end)
			face(to)
			play("walk")
		else:
			play("talk" if partner != null and (partner.position - position).length() < 40.0 else "idle")
			if clip == "talk":
				face(partner.position - position)
			_wait -= delta
			if _wait <= 0.0:
				_pick_goal()
	_show()


func _pick_goal() -> void:
	_wait = _rng.randf_range(2.0, 5.0)
	if partner != null and _rng.randf() < 0.45:
		goal = partner.position + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * 26.0
	else:
		goal = position + Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-40, 40))
	goal = goal.clamp(bounds.position, bounds.end)


func _show() -> void:
	var info: Array = sheet.cel(clip, direction, sheet.frame_index(clip, t))
	sprite.region_rect = info[0]
	sprite.offset = info[1]
	queue_redraw()


func _draw() -> void:
	var shade := Color(0.02, 0.03, 0.03, 0.30)
	draw_rect(Rect2(-7, -1, 15, 3), shade)
	draw_rect(Rect2(-5, 2, 11, 1), shade)
