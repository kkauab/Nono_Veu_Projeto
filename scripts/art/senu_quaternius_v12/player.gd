extends "res://scripts/actors/player.gd"
## Same physical/combat implementation. Arsenal unlocked only in this lab.
var presentation:Node2D
var accepted_attack_count:=0
func _ready() -> void:
	_fx.free();_fx=preload("res://scripts/art/senu_quaternius_v12/review_fx.gd").new()
	super._ready()
	weapon_unlocked=[true,true,true]
	presentation=_make_presentation();add_child(presentation)
	facing=Vector2.RIGHT
func _make_presentation() -> Node2D:
	return preload("res://scripts/art/senu_quaternius_v12/presentation.gd").new()
func _physics_process(delta:float) -> void:
	super._physics_process(delta)
	presentation.observe(self)
func _unhandled_input(event:InputEvent) -> void:
	if event is InputEventKey:super._unhandled_input(event)
func try_attack(heavy:bool=false,use_mouse:bool=false) -> bool:
	var accepted:=super.try_attack(heavy,use_mouse)
	if accepted:accepted_attack_count+=1
	if accepted and presentation:presentation.begin_action(presentation.WEAPONS[weapon_index]+("_heavy" if heavy else "_light"),_time,attack_timer,"attack")
	return accepted
func try_power(use_mouse:bool=false) -> bool:
	var accepted:=super.try_power(use_mouse)
	if accepted and presentation:presentation.begin_action(presentation.WEAPONS[weapon_index]+"_power",_time,_dodge_timer if weapon_index==1 else attack_timer,"dodge" if weapon_index==1 else "attack")
	return accepted
func try_dodge() -> bool:
	var accepted:=super.try_dodge()
	if accepted and presentation:presentation.begin_action("spear_dodge" if weapon_index==2 else "dodge",_time,_dodge_timer,"dodge")
	return accepted
func try_parry(use_mouse:bool=false) -> bool:
	var accepted:=super.try_parry(use_mouse)
	if accepted and presentation:presentation.begin_action("parry",_time,parry_timer,"parry")
	return accepted
func _draw() -> void:
	if not presentation or presentation.mode==0:super._draw()
