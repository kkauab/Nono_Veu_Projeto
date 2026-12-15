extends "res://scripts/actors/player.gd"
## Isolated player subclass: only draw/input scope differs. Combat is inherited.
var presentation: Node2D
func _ready() -> void:
	_fx.free()
	_fx = preload("res://scripts/art/quaternius_fantasy_v1/review_fx.gd").new()
	super._ready()
	presentation = preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	add_child(presentation)
	facing = Vector2.RIGHT

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	presentation.observe(self)

func _unhandled_input(event: InputEvent) -> void:
	# This review only includes Khopesh light/heavy attacks; mouse aim is omitted.
	if event is InputEventKey and controls_enabled:
		if event.is_action_pressed("attack"): try_attack()
		elif event.is_action_pressed("heavy_attack"): try_attack(true)

func _draw() -> void:
	if not presentation or presentation.mode == 0: super._draw()
