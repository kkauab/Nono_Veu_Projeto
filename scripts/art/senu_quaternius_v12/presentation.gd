extends Node2D
## Observes the real player; rendering never applies movement or damage.
const MODEL=preload("res://assets/models/senu_quaternius_v12/senu.glb")
const SPEC_PATH="res://assets/models/senu_quaternius_v12/motion_spec.json"
const PIVOT=Vector2(96,120)
const TILE_SIZE := Vector2i(192, 192)
const CAMERA_SIZE := 4.45
const COMPRESSION := Vector2(8.0 / 9.0, 1.0)
const TRAIL_SCALE := COMPRESSION * (5.2 / CAMERA_SIZE)
const WEAPONS=["khopesh","daggers","spear"]
var viewport:SubViewport
var model_viewport:SubViewport
var model:Node3D
var animator:AnimationPlayer
var camera: Camera3D
var skeleton: Skeleton3D
var foot_bones := PackedInt32Array()
var ground_contacts: Array[Vector3] = []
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
	viewport = SubViewport.new()
	viewport.size = TILE_SIZE
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	model_viewport = SubViewport.new()
	model_viewport.size = TILE_SIZE
	model_viewport.transparent_bg = true
	model_viewport.own_world_3d = true
	model_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(model_viewport)
	var ink_pass := Sprite2D.new()
	ink_pass.centered = false
	ink_pass.texture = model_viewport.get_texture()
	ink_pass.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ink_material := ShaderMaterial.new()
	ink_material.shader = preload("res://scripts/art/senu_quaternius_v12/scene_ink.gdshader")
	ink_pass.material = ink_material
	viewport.add_child(ink_pass)

	var world := Node3D.new()
	model_viewport.add_child(world)
	_setup_model(world, COMPRESSION.x)
	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = CAMERA_SIZE * TILE_SIZE.y / 128.0
	# The ground origin must still project to the same foot pivot.
	var focus := Vector3(0, camera.size * (PIVOT.y / TILE_SIZE.y - 0.5) / cos(PI / 4.0), 0)
	camera.position = focus + Vector3(0, 5, 5)
	camera.look_at(focus)
	camera.current = true
	sprite=Sprite2D.new();sprite.centered=false;sprite.offset=-PIVOT;sprite.texture=viewport.get_texture();add_child(sprite)
	blade_trail=BladeTrail.new();blade_trail.source=self;add_child(blade_trail)
	if ResourceLoader.exists("res://assets/models/senu_quaternius_v12/poses_0.png"):
		for path in ["res://assets/models/senu_quaternius_v12/poses_0.png","res://assets/models/senu_quaternius_v12/poses_1.png","res://assets/models/senu_quaternius_v12/poses_2.png"]:atlases.append(load(path))
		manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/senu_quaternius_v12/poses.json"))
	set_weapon(0);set_mode(0)
func _setup_model(world: Node3D, width_scale := 1.0) -> void:
	model=MODEL.instantiate();world.add_child(model)
	animator=_find_animator(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for name in ["ball_l", "ball_r"]:
		var bone := skeleton.find_bone(name)
		assert(bone >= 0)
		foot_bones.append(bone)
	_apply_scene_materials(width_scale)
	_collect_weapons(model)

func _apply_scene_materials(width_scale: float) -> void:
	var adapted := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.mesh:
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if not original:
				continue
			if not adapted.has(original):
				var material := ShaderMaterial.new()
				material.shader = preload("res://scripts/art/senu_quaternius_v12/scene_material.gdshader")
				material.set_shader_parameter("pigment", original.albedo_color)
				material.set_shader_parameter("width_scale", width_scale)
				material.set_shader_parameter("has_fabric", original.albedo_texture != null)
				if original.albedo_texture:
					material.set_shader_parameter("fabric", original.albedo_texture)
				adapted[original] = material
			mesh.set_surface_override_material(surface, adapted[original])

func _sample_ground_contacts() -> void:
	ground_contacts.clear()
	for bone in foot_bones:
		var foot := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
		var contact := clampf((0.29 - foot.y) / 0.21, 0.0, 1.0)
		var pixel := ((camera.unproject_position(Vector3(foot.x, 0, foot.z)) - PIVOT) * COMPRESSION).round()
		ground_contacts.append(Vector3(pixel.x, pixel.y, contact))

func draw_ground_contacts(canvas: CanvasItem) -> void:
	var tint := Color(0.015, 0.025, 0.03, 0.12)
	canvas.draw_rect(Rect2(-7, -1, 17, 3), tint)
	canvas.draw_rect(Rect2(-5, 2, 15, 1), tint)
	for foot in ground_contacts:
		if foot.z < 0.05:
			continue
		var at := Vector2(foot.x, foot.y)
		tint.a = 0.40 * foot.z
		canvas.draw_rect(Rect2(at + Vector2(-3, -1), Vector2(8, 3)), tint)
		canvas.draw_rect(Rect2(at + Vector2(-2, -2), Vector2(6, 1)), tint)
		canvas.draw_rect(Rect2(at + Vector2(-1, 2), Vector2(6, 1)), tint)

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
	if viewport and model_viewport:
		var update := SubViewport.UPDATE_ALWAYS if mode == 1 else SubViewport.UPDATE_DISABLED
		viewport.render_target_update_mode = update
		model_viewport.render_target_update_mode = update
	if sprite:
		sprite.texture=atlas if mode==2 and atlas else viewport.get_texture()
		sprite.region_enabled=mode==2 and atlas!=null
		if mode != 2:
			sprite.offset = -PIVOT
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
		_sample_ground_contacts()
	if mode==2 and atlas and manifest.has(str(weapon_index)):
		var frames:Array=manifest[str(weapon_index)][action][str(direction)]
		var selected:Array=frames[0]
		for entry:Array in frames:
			if float(entry[0])<=at+.00001:selected=entry
		var region: Array = selected[1]
		sprite.region_rect = Rect2(region[0], region[1], region[2], region[3])
		sprite.offset = -PIVOT + Vector2(selected[2][0], selected[2][1])
		ground_contacts.clear()
		for foot in selected[3]:
			ground_contacts.append(Vector3(foot[0], foot[1], foot[2]))
	queue_redraw()
	if blade_trail:blade_trail.queue_redraw()
func draw_dagger_trails(canvas:Node2D) -> void:
	if mode==0 or weapon_index!=1 or clip!="daggers_light" or not _trail_effects:return
	var paths:Dictionary=specification.get("dagger_trails",{}).get(str(direction),{})
	for info in [["r",.025,.075,.105],["l",.115,.17,.20]]:
		var start:float=info[1];var contact:float=info[2];var end:float=info[3]
		if sample_time<start or sample_time>end+.035:continue
		var points:=PackedVector2Array()
		var until:=minf(sample_time,end)
		for row:Array in paths.get(info[0],[]):
			if row[0]>=maxf(start,until-.045) and row[0]<=until+.00001:points.append((Vector2(row[1], row[2]) * TRAIL_SCALE).round())
		if points.size()<2:continue
		var alpha:=.65*(1-clampf((sample_time-contact)/.075,0,1))
		canvas.draw_polyline(points,Color(.80,.82,1,alpha),1,false)
func _draw() -> void:
	if mode==0:return
	draw_ground_contacts(self)
	if clip=="daggers_power":
		var aim:=Vector2.from_angle(direction*PI/4)
		for i in range(3):
			var offset:=-Vector2(aim.x,aim.y*.7)*float((3-i)*6)
			var tint:=Color(.58,.51,.92,[.08,.12,.18][i])
			if mode==2 and atlas:draw_texture_rect_region(atlas,Rect2(sprite.offset + offset, sprite.region_rect.size),sprite.region_rect,tint)
			else:draw_texture(viewport.get_texture(),-PIVOT+offset,tint)
