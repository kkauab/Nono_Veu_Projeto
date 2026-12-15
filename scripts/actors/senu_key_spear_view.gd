extends RefCounted
## Adds this weapon's native cels to the existing Senu presentation observer.
const Moves=preload("res://scripts/actors/key_spear_moves.gd")
const PATH="res://assets/sprites/senu_key_spear_v1_manifest.json"
static var _data: Dictionary={}
static var _texture: Texture2D
static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(PATH):
		_data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_texture=load(str(_data["texture"])) as Texture2D
	return _data
static func sample(frame: Dictionary) -> Dictionary:
	var manifest:=data()
	if manifest.is_empty() or _texture==null:return {}
	var state: String=frame["state"]
	var sequence: Array=manifest["clips"].get(state,{}).get(frame["direction"],[])
	if sequence.is_empty():return {}
	var position:=mini(sequence.size()-1,int(frame["frame_position"]))
	if state in ["attack_light","attack_heavy","power"]:
		var id: String={"attack_light":"light","attack_heavy":"heavy","power":"power"}[state]
		var remaining:=maxf(0,float(frame["elapsed"]))
		position=0
		var seconds: Array=Moves.definition(id)["seconds"]
		while position<seconds.size()-1 and remaining+0.00001>=float(seconds[position]):remaining-=float(seconds[position]);position+=1
	var index:=int(sequence[position])
	var region: Array=manifest["frame_regions"][index]
	var offset: Array=manifest["frame_offsets"][index]
	var result:=frame.duplicate()
	result.merge({"frame":index,"frame_position":position,"frame_count":sequence.size(),"region":Rect2(region[0],region[1],region[2],region[3]),"offset":Vector2(offset[0],offset[1])*float(manifest["game_scale"]),"size":Vector2(region[2],region[3])*float(manifest["game_scale"]),"texture":_texture,"texture_path":_texture.resource_path,"modular_equipment":false,"embedded_equipment":true,"body_model_id":"senu_key_spear_v1","motion":{"upper_offset":Vector2.ZERO,"middle_offset":Vector2.ZERO}},true)
	return result
