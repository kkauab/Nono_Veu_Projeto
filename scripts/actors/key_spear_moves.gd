extends RefCounted
## Weapon-specific moves use the player's attack clock, defenses and hit rules.
const PATH="res://resources/weapons/key_spear_moves.json"
static var _definitions: Dictionary={}
var move_id:=""
var started:=0.0
var _wave_elapsed:=-1.0
var _wave_origin:=Vector2.ZERO
var _wave_hits: Dictionary={}
var _wave_damage:=0

static func definitions() -> Dictionary:
	if _definitions.is_empty():_definitions=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _definitions

static func definition(id: String) -> Dictionary:return definitions()["moves"].get(id,{})
static func duration(id: String) -> float:
	var seconds:=0.0
	for t in definition(id)["seconds"]:seconds+=float(t)
	return seconds
static func contact_time(id: String) -> float:
	var seconds:=0.0
	for i in range(int(definitions()["contact_pose"])):seconds+=float(definition(id)["seconds"][i])
	return seconds

func start(actor: Node2D,id: String) -> void:
	move_id=id;started=float(actor.get("_time"))
	var move:=definition(id)
	actor.set("attack_timer",duration(id))
	actor.set("_attack_visual",duration(id))
	actor.set("_hit_delay",contact_time(id))
	actor.set("_second_hit_delay",-1.0)
	actor.set("_attack_stagger",bool(move["stagger"]) or bool(actor.get("_attack_stagger")))
	actor.set("_attack_direction",actor.get("facing"))
	if id!="power":
		actor.set("_attack_range",float(move["range"]))
		actor.set("_attack_arc",deg_to_rad(float(move["arc"])))

func contact(actor: Node2D) -> bool:
	if move_id=="power":
		_wave_elapsed=0;_wave_origin=actor.global_position;_wave_hits.clear()
		_wave_damage=int(definition("power")["damage"])+int(actor.get("damage_bonus"))
		actor.get("_fx").resonance(_wave_origin,float(definition("power")["radius"]),float(definition("power")["wave_seconds"]),get_instance_id())
		return true
	if move_id=="heavy":
		var aim: Vector2=actor.get("_attack_direction")
		actor.get("_fx").ground_impact(actor.global_position+Vector2(aim.x,aim.y*.7)*39,1.1,aim,get_instance_id())
	return false

func advance(actor: Node2D,delta: float) -> void:
	if _wave_elapsed<0:return
	_wave_elapsed+=delta
	var data:=definition("power")
	var radius:=float(data["radius"])*minf(1,_wave_elapsed/float(data["wave_seconds"]))
	if actor.has_signal("blow_swept"):actor.emit_signal("blow_swept",_wave_origin,radius,TAU,Vector2.RIGHT)
	for enemy in actor.get_tree().get_nodes_in_group("enemies"):
		if not enemy is Node2D or bool(enemy.get("dead")) or _wave_hits.has(enemy.get_instance_id()):continue
		var offset: Vector2=actor.call("_metric",enemy.global_position-_wave_origin)
		if offset.length()<=radius+(18 if bool(enemy.get("is_boss")) else 11):
			if actor.call("_damage_enemy",enemy,_wave_damage,true,_wave_origin):_wave_hits[enemy.get_instance_id()]=true
	if _wave_elapsed>=float(data["wave_seconds"]):_wave_elapsed=-1;_wave_hits.clear()

func cancel(actor: Node2D) -> void:
	_wave_elapsed=-1;_wave_hits.clear();move_id=""
	if is_instance_valid(actor.get("_fx")):actor.get("_fx").clear_source(get_instance_id())
