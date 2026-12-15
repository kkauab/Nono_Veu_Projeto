extends Node2D
## Boneco-alvo do laboratório: quadros desenhados (repouso/atingido/volta), clarão por shader e hitstop local.
signal struck(amount: int)

const SHEET := preload("res://assets/sprites/senu_3d2d_v1/efeitos/alvo.png")
const FLASH := preload("res://scripts/art/senu_3d2d_v1/flash.gdshader")
const CELL := Vector2i(32, 50)
const PIVOT := Vector2(16, 46)

var dead := false
var is_boss := false
var hits := 0
var freeze := 0.0
var _flash := 0.0
var _react := 0.0
var _mirror := false
var sprite: Sprite2D


func _ready() -> void:
	add_to_group("enemies")
	sprite = Sprite2D.new()
	sprite.texture = SHEET
	sprite.centered = false
	sprite.offset = -PIVOT
	sprite.region_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ShaderMaterial.new()
	material.shader = FLASH
	sprite.material = material
	add_child(sprite)
	_show()


## Golpe vindo do Senu 3D+2D: congela junto do atacante e pisca em branco.
func take_hit(amount: int, from_position: Vector2, stop_seconds: float) -> void:
	hits += 1
	freeze = stop_seconds
	_flash = 2.0 / 24.0
	_react = 7.0 / 24.0
	_mirror = from_position.x > global_position.x
	struck.emit(amount)
	_show()


## Interface usada pelo jogador atual do jogo (combate real).
func receive_hit(amount: int, origin: Vector2, _stagger: bool = false) -> void:
	take_hit(amount, origin, 0.0)


func _process(delta: float) -> void:
	# O clarão conta em tempo real; a reação fica parada durante o hitstop.
	_flash = maxf(0.0, _flash - delta)
	if freeze > 0.0:
		freeze = maxf(0.0, freeze - delta)
	else:
		_react = maxf(0.0, _react - delta)
	_show()


func _show() -> void:
	if not sprite:
		return
	var index := 0
	if _react > 4.0 / 24.0:
		index = 1
	elif _react > 0.0:
		index = 2
	sprite.region_rect = Rect2(index * CELL.x, 0, CELL.x, CELL.y)
	sprite.flip_h = _mirror and index > 0
	(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0 if _flash > 0.0 else 0.0)
