extends RefCounted
## Native eight-view live atlas plus the preserved V5/V6 art-review atlases.
## This renderer never moves actors or applies damage.
## Missing directions return an empty sample; never mirror the handed key-spear.
const MANIFEST := "res://assets/sprites/porteiro_v5_manifest.json"
const WALK_MANIFEST := "res://assets/sprites/porteiro_walk_v6_manifest.json"
static var _data: Dictionary = {}
static var _texture: Texture2D
static var _walk_data: Dictionary = {}
static var _walk_texture: Texture2D
const LIVE_MANIFEST="res://assets/sprites/porteiro_live_v9_manifest.json"
static var _live_data: Dictionary={}
static var _live_texture: Texture2D

static func direction_name(aim: Vector2) -> String:
	return ["right","down_right","down","down_left","left","up_left","up","up_right"][posmod(roundi(aim.angle()/(PI/4)),8)]

static func live_data() -> Dictionary:
	if not _live_data.is_empty():return _live_data
	var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(LIVE_MANIFEST))
	if not parsed is Dictionary:return {}
	_live_texture=load(str(parsed["texture"])) as Texture2D
	if _live_texture!=null:_live_data=parsed
	return _live_data

## ---- Porteiro 3D+2D na campanha (chave "porteiro" de arte_3d2d.gd; `--porteiro-antigo` volta ao live v9).
## Só desenho: os tempos, contatos, fases e colisão continuam em gatekeeper_attack_data/nameless_gatekeeper.
## Cada golpe é reamostrado para o `contato` do manifesto cair no contato do JSON e o `fim` no fim do golpe.
const Arte3D2D=preload("res://scripts/core/arte_3d2d.gd")
const AttackData=preload("res://scripts/actors/gatekeeper_attack_data.gd")
const P3_MANIFEST:="res://assets/sprites/porteiro_3d2d_v1/porteiro_3d2d_v1_partes.json"
const P3_DIRS:={"right":0,"down_right":1,"down":2,"down_left":3,"left":4,"up_left":5,"up":6,"up_right":7}
## Clipes narrativos do encontro -> clipe 3D+2D [nome, modo]: "t" tempo corrido, "0" primeiro quadro, "meio" até a metade.
const P3_NARRATIVE:={"kneel":["intro","0"],"rise":["intro","t"],"despair":["transition","meio"],"idle_exhausted":["idle","t"],"walk_settle":["settle","t"]}
static var _p3: Dictionary={}
static var _p3_textures: Array=[]

static func use_3d2d() -> bool:
	return Arte3D2D.on("porteiro") and not p3_data().is_empty()

static func p3_data() -> Dictionary:
	if not _p3.is_empty():return _p3
	if not FileAccess.file_exists(P3_MANIFEST):return {}
	var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(P3_MANIFEST))
	if not parsed is Dictionary:return {}
	var textures: Array=[]
	for part in parsed["partes"]:
		var texture:=load("res://assets/sprites/porteiro_3d2d_v1/"+str(part["arquivo"])) as Texture2D
		if texture==null:return {}
		textures.append(texture)
	_p3_textures=textures
	_p3=parsed
	return _p3

## Clipe e tempo do 3D+2D para um estado do Porteiro; [] se não houver.
static func p3_clip(clip: String,elapsed: float,distance: float,moving: bool) -> Array:
	var clips: Dictionary=p3_data().get("clipes",{})
	var selected:="idle" if clip=="walk" and not moving else clip
	if selected.begins_with("settle_"):selected="walk_settle"
	if selected=="walk":
		var stride:=float(live_data().get("walk_stride",22.0))
		return ["walk",fposmod(distance,stride)/stride*float(clips["walk"]["duracao"])]
	if P3_NARRATIVE.has(selected):
		var rule: Array=P3_NARRATIVE[selected]
		var length:=float(clips[rule[0]]["duracao"])
		match str(rule[1]):
			"0":return [rule[0],0.0]
			"meio":return [rule[0],minf(elapsed,length*.5)]
		return [rule[0],elapsed]
	if not clips.has(selected):return []
	var definition:=AttackData.definition(selected)
	if definition.is_empty() or not clips[selected]["eventos"].has("contato"):return [selected,elapsed]
	var contact:=float(clips[selected]["eventos"]["contato"])
	var end:=float(clips[selected]["eventos"]["fim"])
	var game_contact:=AttackData.contact_time(definition)
	var game_end:=AttackData.duration(definition)
	if elapsed<=game_contact:return [selected,elapsed/maxf(.001,game_contact)*contact]
	return [selected,lerpf(contact,end,clampf((elapsed-game_contact)/maxf(.001,game_end-game_contact),0,1))]

static func sample_3d2d(clip: String,direction: String,elapsed: float=0,distance: float=0,moving: bool=false) -> Dictionary:
	var pick:=p3_clip(clip,elapsed,distance,moving)
	if pick.is_empty():return {}
	var info: Dictionary=_p3["clipes"][pick[0]]
	var ticks: Array=info["ticks"]
	var total:=0
	for tick in ticks:total+=int(tick)
	var at:=int(floor(float(pick[1])*24.0+.01))  # eventos do manifesto têm 4 casas: 1.0833 s = tique 26
	at=posmod(at,total) if bool(info["loop"]) else mini(at,total-1)
	var index:=0
	var acc:=0
	for i in ticks.size():
		acc+=int(ticks[i])
		if at<acc:
			index=i
			break
	var row: Array=info["direcoes"][str(P3_DIRS.get(direction,1))][index]
	var contact_at:=float(info["eventos"].get("contato",-1.0))
	var start:=0
	for i in index:start+=int(ticks[i])
	var contact_tick:=int(round(contact_at*24.0))
	return {"frame":index,"pose":index,"clip":clip,"direction":direction,"texture":_p3_textures[int(row[6])],
		"region":Rect2(row[0],row[1],row[2],row[3]),"offset":Vector2(row[4],row[5]),"size":Vector2(row[2],row[3]),
		"contact_pose":contact_at>=0 and contact_tick>=start and contact_tick<start+int(ticks[index]),"arte":"3d2d","clipe_3d2d":pick[0],"tempo_3d2d":pick[1]}

static func sample_live(clip: String,direction: String,elapsed: float=0,distance: float=0,moving: bool=false) -> Dictionary:
	if use_3d2d():
		var frame:=sample_3d2d(clip,direction,elapsed,distance,moving)
		if not frame.is_empty():return frame
	var data:=live_data()
	if data.is_empty():return {}
	var selected:="idle" if clip=="walk" and not moving else clip
	var sequence: Array=data["clips"].get(selected,{}).get(direction,[])
	var position:=0
	if selected=="walk_settle":
		if not data["settle_sequences"].has(direction):return {}
		var phase:=posmod(floori(fposmod(distance,float(data["walk_stride"]))/float(data["walk_stride"])*16)+int(data["walk_start_phase"]),16)
		sequence=data["settle_sequences"][direction][str(phase)]
	if sequence.is_empty():return {}
	if selected=="walk":position=posmod(floori(fposmod(distance,float(data["walk_stride"]))/float(data["walk_stride"])*sequence.size())+int(data["walk_start_phase"]),sequence.size())
	else:
		var times: Array=[]
		for i in range(sequence.size()):times.append(float(data["settle_seconds"][i]) if selected=="walk_settle" else float(data["durations"][sequence[i]]))
		var seconds:=0.0
		for t in times:seconds+=float(t)
		var remaining:=fposmod(maxf(0,elapsed),seconds) if selected.begins_with("idle") or selected=="stagger" else maxf(0,elapsed)
		while position<sequence.size()-1 and remaining>=float(times[position]):remaining-=float(times[position]);position+=1
	var frame:=int(sequence[position])
	var region: Array=data["frame_regions"][frame]
	var offset: Array=data["frame_offsets"][frame]
	return {"frame":frame,"pose":position,"clip":selected,"direction":direction,"texture":_live_texture,"region":Rect2(region[0],region[1],region[2],region[3]),"offset":Vector2(offset[0],offset[1]),"size":Vector2(region[2],region[3]),"contact_pose":data["contact_poses"].has(selected) and position==int(data["contact_poses"][selected])}

static func draw_live(canvas: CanvasItem,clip: String,direction: String,elapsed: float=0,distance: float=0,moving: bool=false) -> bool:
	var frame:=sample_live(clip,direction,elapsed,distance,moving)
	if frame.is_empty():return false
	canvas.draw_texture_rect_region(frame["texture"],Rect2(frame["offset"],frame["size"]),frame["region"])
	return true

static func walk_settings() -> Dictionary:
	if not _walk_data.is_empty():return _walk_data
	var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(WALK_MANIFEST))
	if not parsed is Dictionary:return {}
	_walk_texture=load(str(parsed["texture"])) as Texture2D
	if _walk_texture!=null:_walk_data=parsed
	return _walk_data

static func settle_duration() -> float:
	var seconds:=0.0
	for value in walk_settings()["settle_seconds"]:seconds+=float(value)
	return seconds

static func _load_art() -> bool:
	if _texture != null: return true
	if not FileAccess.file_exists(MANIFEST): return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary: return false
	var path := str(parsed.get("texture", ""))
	if not path.begins_with("res://assets/sprites/") or path.contains("..") or not ResourceLoader.exists(path): return false
	_texture = load(path) as Texture2D
	_data = parsed
	return _texture != null

static func sample(clip: String, direction: String, elapsed: float = 0.0, distance: float = 0.0, moving: bool = false) -> Dictionary:
	if not _load_art(): return {}
	var selected := "idle" if clip == "walk" and not moving else clip
	var settings := walk_settings() if selected in ["walk","walk_settle"] else _data
	var texture := _walk_texture if selected in ["walk","walk_settle"] else _texture
	var clips: Dictionary = settings.get("clips", {})
	var directions: Dictionary = clips.get(selected, {})
	var sequence: Array = directions.get(direction, [])
	if selected=="walk_settle" and direction=="down_right":
		var phase:=posmod(floori(fposmod(distance,float(settings["walk_stride"]))/float(settings["walk_stride"])*16)+int(settings["walk_start_phase"]),16)
		sequence=settings["settle_sequences"][str(phase)]
	if sequence.is_empty(): return {}
	var position := 0
	if selected == "walk":
		var stride := float(settings["walk_stride"])
		position = posmod(floori(fposmod(distance,stride)/stride*sequence.size())+int(settings["walk_start_phase"]),sequence.size())
	elif selected != "idle":
		var remaining := maxf(0.0, elapsed)
		var times: Array = settings["settle_seconds"] if selected=="walk_settle" else []
		while position < sequence.size() - 1:
			var seconds:=float(times[position] if selected=="walk_settle" else settings["durations"][sequence[position]])
			if remaining<seconds:break
			remaining -= seconds
			position += 1
	var frame := int(sequence[position])
	var bounds: Array = settings["frame_regions"][frame]
	var pivot: Array = settings["pivot"]
	var contacts: Dictionary = settings.get("contact_frames", {"thrust": settings.get("contact_frame", -1)})
	return {"frame": frame, "pose": position, "clip": selected, "direction": direction,
		"region": Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3])),
		"offset": -Vector2(float(pivot[0]), float(pivot[1])), "texture": texture,
		"contact_pose": contacts.has(selected) and frame == int(contacts[selected])}

static func draw_actor(canvas: CanvasItem, clip: String, direction: String, elapsed: float = 0.0, distance: float = 0.0, moving: bool = false) -> bool:
	var frame := sample(clip, direction, elapsed, distance, moving)
	if frame.is_empty(): return false
	canvas.draw_texture_rect_region(frame["texture"], Rect2(frame["offset"], Vector2(160, 160)), frame["region"])
	return true
