extends "res://scripts/actors/player.gd"
## Senu atual do jogo (mesmo script e sprites da campanha) para comparação lado a lado.
## Sem jornada/save; o hitstop global do jogo fica desligado no laboratório.
const QuietFx := preload("res://scripts/art/senu_3d2d_v1/senu_atual_fx.gd")

func _ready() -> void:
	_fx.free()
	_fx = QuietFx.new()
	super._ready()
	facing = Vector2.RIGHT

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		super._unhandled_input(event)
