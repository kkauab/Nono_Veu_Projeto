extends "res://scripts/actors/combat_fx.gd"
var enabled:=true
func _listen_to_enemies() -> void:pass
func swing(category:String,heavy:bool) -> void:
	if enabled:super.swing(category,heavy)
func enemy_hit(enemy:Node2D,heavy:bool,killed:bool,quick:bool=false) -> void:
	if enabled:super.enemy_hit(enemy,heavy,killed,quick)
func dodge() -> void:
	if enabled:super.dodge()
func power(power_id:String) -> void:
	if enabled:super.power(power_id)
func resonance(at:Vector2,radius:float,seconds:float,source_id:int) -> void:
	if enabled:super.resonance(at,radius,seconds,source_id)
func ground_impact(at:Vector2,strength:float=1,direction:Vector2=Vector2.RIGHT,source_id:int=0) -> void:
	if enabled:super.ground_impact(at,strength,direction,source_id)
