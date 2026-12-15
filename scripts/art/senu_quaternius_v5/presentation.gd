extends Node2D
## Observes the real player; rendering never applies movement or damage.
const MODEL=preload("res://assets/models/senu_quaternius_v5/senu.glb")
const SPEC_PATH="res://assets/models/senu_quaternius_v5/motion_spec.json"
const PIVOT=Vector2(64,96)
const WEAPONS=["khopesh","daggers","spear"]
var viewport:SubViewport
var model:Node3D
var animator:AnimationPlayer
var sprite:Sprite2D
var atlas:Texture2D
var atlases:Array=[]
var manifest:Dictionary={}
var specification:Dictionary={}
var weapon_index:=0
var mode:=0
var clip:="idle"
var sample_time:=0.0
var phase:=0.0
var direction:=0
var foot_error:=0.0
var _last_distance:=0.0
var _last_speed:=0.0
var _gait:="walk"
var _stop_started:=-10.0
var _stop_clip:=""
var _action_clip:=""
var _action_started:=-10.0
var _action_duration:=0.0
var _action_group:=""
var _weapons:Array=[]
var blade_trail:Node2D
var _trail_effects:=true
class BladeTrail extends Node2D:
	var source:Node2D
	func _draw() -> void:source.draw_dagger_trails(self)
func _ready() -> void:
	specification=JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	viewport=SubViewport.new();viewport.size=Vector2i(128,128);viewport.transparent_bg=true;viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world:=Node3D.new();viewport.add_child(world)
	model=MODEL.instantiate();world.add_child(model)
	animator=_find_animator(model)
	_collect_weapons(model)
	_init_cloth(model)
	var camera:=Camera3D.new();world.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=5.2
	camera.position=Vector3(0,6.8384776,5);camera.look_at(Vector3(0,1.8384776,0));camera.current=true
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-35,-35,0);light.light_color=Color("ffe2b8");light.light_energy=1;world.add_child(light)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("a4b7c3");env.environment.ambient_light_energy=.65;env.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR;world.add_child(env)
	sprite=Sprite2D.new();sprite.centered=false;sprite.offset=-PIVOT;sprite.texture=viewport.get_texture();add_child(sprite)
	blade_trail=BladeTrail.new();blade_trail.source=self;add_child(blade_trail)
	if ResourceLoader.exists("res://assets/models/senu_quaternius_v5/poses_0.png"):
		for path in ["res://assets/models/senu_quaternius_v5/poses_0.png","res://assets/models/senu_quaternius_v5/poses_1.png","res://assets/models/senu_quaternius_v5/poses_2.png"]:atlases.append(load(path))
		manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/senu_quaternius_v5/poses.json"))
	set_weapon(0);set_mode(0)
func _find_animator(n:Node) -> AnimationPlayer:
	if n is AnimationPlayer:return n
	for child in n.get_children():
		var found:=_find_animator(child)
		if found:return found
	return null
func _collect_weapons(n:Node) -> void:
	if n is MeshInstance3D and str(n.name).begins_with("Weapon_"):_weapons.append(n)
	for child in n.get_children():_collect_weapons(child)
func set_weapon(index:int) -> void:
	weapon_index=clampi(index,0,2)
	for n in _weapons:
		n.visible=str(n.name).begins_with(["Weapon_Khopesh_","Weapon_Daggers_","Weapon_Spear_"][weapon_index])
	atlas=atlases[weapon_index] if atlases.size()==3 else null
	if sprite and mode==2 and atlas:sprite.texture=atlas
func set_mode(value:int) -> void:
	mode=value;visible=mode!=0
	if viewport:viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if mode==1 else SubViewport.UPDATE_DISABLED
	if sprite:
		sprite.texture=atlas if mode==2 and atlas else viewport.get_texture()
		sprite.region_enabled=mode==2 and atlas!=null
func begin_action(action:String,now:float,duration:float,group:String) -> void:
	_action_clip=action;_action_started=now;_action_duration=duration;_action_group=group
func observe(actor:Node2D) -> void:
	actor._supplied_view.sample(actor)
	_trail_effects=actor._fx.enabled
	if weapon_index!=actor.weapon_index:set_weapon(actor.weapon_index)
	var now:float=actor._time
	var distance:float=actor._visual_distance
	var gait:="run" if actor.is_sprinting else "walk"
	if actor._visual_speed>8 and actor.attack_timer<=0:phase=fposmod(phase+maxf(0,distance-_last_distance)/float(specification.stride_px[gait]),1)
	_last_distance=distance
	var aim:Vector2=actor.facing
	if actor._dodge_timer>0:aim=actor._dodge_direction
	elif actor.attack_timer>0:aim=actor._attack_direction
	direction=posmod(roundi(aim.angle()/(PI/4)),8)
	var prefix:="spear_" if weapon_index==2 else ""
	if _last_speed>8 and actor._visual_speed<=8 and clip in ["walk","run","spear_walk","spear_run"]:
		_stop_started=now;_stop_clip=prefix+"stop_%s_%02d"%[_gait,posmod(roundi(phase*8),8)]
	_last_speed=actor._visual_speed
	clip=prefix+"idle";sample_time=fposmod(now,1)
	var active:=now-_action_started<_action_duration
	if _action_group=="attack":active=active and actor.attack_timer>0
	elif _action_group=="dodge":active=active and actor._dodge_timer>0
	elif _action_group=="parry":active=active and actor.parry_timer>0
	if actor.dead:clip="death";sample_time=clampf(now-_action_started,0,1.2)
	elif actor._hurt_visual>0:clip="hurt";sample_time=clampf(.3-actor._hurt_visual,0,.3)
	elif active:clip=_action_clip;sample_time=maxf(0,now-_action_started)
	elif actor._visual_speed>8:clip=prefix+gait;_gait=gait;sample_time=phase
	elif now-_stop_started<.2 and not _stop_clip.is_empty():clip=_stop_clip;sample_time=now-_stop_started
	pose_at(clip,sample_time,direction)
func pose_at(action:String,at:float,view:int) -> void:
	clip=action;sample_time=at;direction=posmod(view,8)
	model.rotation.y=PI*.5-direction*PI*.25
	if mode==1 and animator.has_animation(action):
		animator.play(action);animator.seek(at,true);animator.pause()
		_pose_cloth(action,at)
	if mode==2 and atlas and manifest.has(str(weapon_index)):
		var frames:Array=manifest[str(weapon_index)][action][str(direction)]
		var selected:Array=frames[0]
		for entry:Array in frames:
			if float(entry[0])<=at+.00001:selected=entry
		var index:=int(selected[1]);sprite.region_rect=Rect2(index%32*128,index/32*128,128,128)
	queue_redraw()
	if blade_trail:blade_trail.queue_redraw()
var cloth_material:ShaderMaterial
var cloth_mesh:MeshInstance3D
var _cloth_bytes:PackedByteArray
var _cloth_skeleton:Skeleton3D
var _shoulder_bridge:ImmediateMesh
var _shoulder_fastener:MeshInstance3D
var _bridge_material:StandardMaterial3D
var _attachment_control:=Vector3.INF
func _find_skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=_find_skeleton(child)
		if found:return found
	return null
func _init_cloth(n:Node) -> void:
	if n is MeshInstance3D and str(n.name).begins_with("Senu_Left_Shoulder_Cape"):
		cloth_mesh=n
		var info:Dictionary=specification.cloth
		var source:StandardMaterial3D=n.get_active_material(0)
		cloth_material=ShaderMaterial.new()
		cloth_material.shader=preload("res://scripts/art/senu_quaternius_v5/cloth.gdshader")
		for pair in [["cloth_positions","res://assets/models/senu_quaternius_v5/cloth_positions.bin"],["cloth_normals","res://assets/models/senu_quaternius_v5/cloth_normals.bin"]]:
			var bytes:=FileAccess.get_file_as_bytes(pair[1])
			if pair[0]=="cloth_positions":_cloth_bytes=bytes
			assert(bytes.size()==int(info.width)*int(info.height)*16,"Incomplete cloth cache")
			var data:=Image.create_from_data(int(info.width),int(info.height),false,Image.FORMAT_RGBAF,bytes)
			cloth_material.set_shader_parameter(pair[0],ImageTexture.create_from_image(data))
		cloth_material.set_shader_parameter("cloth_albedo",source.albedo_texture)
		cloth_material.set_shader_parameter("cloth_color",source.albedo_color)
		cloth_material.set_shader_parameter("cloth_width",int(info.width))
		cloth_material.set_shader_parameter("cloth_vertex_count",int(info.vertex_count))
		n.material_override=cloth_material
		var lo:Array=info.bounds_min;var hi:Array=info.bounds_max
		var minimum:=Vector3(lo[0],lo[1],lo[2]);var maximum:=Vector3(hi[0],hi[1],hi[2])
		n.custom_aabb=AABB(minimum,maximum-minimum).grow(.1)
		_cloth_skeleton=_find_skeleton(model)
		_shoulder_bridge=ImmediateMesh.new()
		var bridge:=MeshInstance3D.new();bridge.mesh=_shoulder_bridge;n.get_parent().add_child(bridge)
		_bridge_material=StandardMaterial3D.new();_bridge_material.albedo_color=Color("194044")
		_bridge_material.cull_mode=BaseMaterial3D.CULL_DISABLED;_bridge_material.roughness=.95
		_shoulder_fastener=MeshInstance3D.new();var clasp:=SphereMesh.new()
		clasp.radius=.028;clasp.height=.056;clasp.radial_segments=8;clasp.rings=4;_shoulder_fastener.mesh=clasp
		var bronze:=StandardMaterial3D.new();bronze.albedo_color=Color("a27b43");bronze.roughness=.7
		_shoulder_fastener.material_override=bronze;n.get_parent().add_child(_shoulder_fastener)
	for child in n.get_children():_init_cloth(child)
func _pose_cloth(action:String,at:float) -> void:
	if not cloth_material or not specification.cloth.frames.has(action):return
	var info:Dictionary=specification.cloth.frames[action]
	var value:=clampf(at/float(info.length),0,1)*float(int(info.count)-1)
	if info.get("nearest",false):value=roundf(value)
	var a:=floori(value);var b:=mini(a+1,int(info.count)-1)
	cloth_material.set_shader_parameter("cloth_frame_a",int(info.offset)+a)
	cloth_material.set_shader_parameter("cloth_frame_b",int(info.offset)+b)
	cloth_material.set_shader_parameter("cloth_blend",value-a)
	_attachment_control=Vector3.INF
	if info.has("attachment_controls"):
		var controls:Array=info.attachment_controls
		var index:=clampf(at/float(info.length),0,1)*(controls.size()-1)
		var previous:Array=controls[floori(index)];var next:Array=controls[mini(floori(index)+1,controls.size()-1)]
		_attachment_control=Vector3(previous[0],previous[1],previous[2]).lerp(Vector3(next[0],next[1],next[2]),index-floorf(index))
	_pose_attachment(int(info.offset)+a,int(info.offset)+b,value-a)
func _cloth_point(frame:int,index:int) -> Vector3:
	var offset:=(frame*int(specification.cloth.vertex_count)+index)*16
	return Vector3(_cloth_bytes.decode_float(offset),_cloth_bytes.decode_float(offset+4),_cloth_bytes.decode_float(offset+8))
func _pose_attachment(a:int,b:int,blend:float) -> void:
	if not _cloth_skeleton:return
	var index:=_cloth_skeleton.find_bone("spine_03")
	var pose:=cloth_mesh.global_transform.affine_inverse()*_cloth_skeleton.global_transform*_cloth_skeleton.get_bone_global_pose(index)*_cloth_skeleton.get_bone_global_rest(index).affine_inverse()
	var start:=pose*Vector3(.18,1.53,-.11)
	var end:=_cloth_point(a,12).lerp(_cloth_point(b,12),blend)
	var width:=pose.basis.x.normalized()*.032
	_shoulder_fastener.position=start
	_shoulder_bridge.clear_surfaces();_shoulder_bridge.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_bridge_material)
	var middle:=start.lerp(end,.5)+Vector3(0,.018,0)
	if _attachment_control.is_finite():middle=_attachment_control
	for segment in [[start,middle],[middle,end]]:
		var normal:Vector3=(segment[1]-segment[0]).cross(width).normalized()
		for vertex in [segment[0]-width,segment[1]-width,segment[1]+width,segment[0]-width,segment[1]+width,segment[0]+width]:
			_shoulder_bridge.surface_set_normal(normal);_shoulder_bridge.surface_add_vertex(vertex)
	_shoulder_bridge.surface_end()
func draw_dagger_trails(canvas:Node2D) -> void:
	if mode==0 or weapon_index!=1 or clip!="daggers_light" or not _trail_effects:return
	var paths:Dictionary=specification.get("dagger_trails",{}).get(str(direction),{})
	for info in [["r",.025,.075,.105],["l",.115,.17,.20]]:
		var start:float=info[1];var contact:float=info[2];var end:float=info[3]
		if sample_time<start or sample_time>end+.035:continue
		var points:=PackedVector2Array()
		var until:=minf(sample_time,end)
		for row:Array in paths.get(info[0],[]):
			if row[0]>=maxf(start,until-.045) and row[0]<=until+.00001:points.append(Vector2(row[1],row[2]).round())
		if points.size()<2:continue
		var alpha:=.65*(1-clampf((sample_time-contact)/.075,0,1))
		canvas.draw_polyline(points,Color(.80,.82,1,alpha),1,false)
func _draw() -> void:
	if mode==0:return
	var points:=PackedVector2Array()
	for i in range(24):points.append(Vector2(cos(i*TAU/24)*11,sin(i*TAU/24)*4.5))
	draw_colored_polygon(points,Color(.01,.015,.02,.45))
	if clip=="daggers_power":
		var aim:=Vector2.from_angle(direction*PI/4)
		for i in range(3):
			var offset:=-Vector2(aim.x,aim.y*.7)*float((3-i)*6)
			var tint:=Color(.58,.51,.92,[.08,.12,.18][i])
			if mode==2 and atlas:draw_texture_rect_region(atlas,Rect2(-PIVOT+offset,Vector2(128,128)),sprite.region_rect,tint)
			else:draw_texture(viewport.get_texture(),-PIVOT+offset,tint)
