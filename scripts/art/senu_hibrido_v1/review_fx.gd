extends "res://scripts/actors/combat_fx.gd"
var enabled := true
func _listen_to_enemies() -> void:
	# Stationary training dummy has no enemy AI states to sonify.
	pass
func swing(category: String, heavy: bool) -> void:
	if enabled: super.swing(category,heavy)
func enemy_hit(enemy: Node2D, heavy: bool, killed: bool, quick: bool = false) -> void:
	if enabled: super.enemy_hit(enemy,heavy,killed,quick)
