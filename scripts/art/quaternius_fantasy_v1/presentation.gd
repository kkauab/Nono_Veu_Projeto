extends Node2D
## Three presentations observe one real SenuPlayer. This node never attacks.
const MODEL = preload("res://assets/models/quaternius_fantasy_v1/ranger.glb")
const MOTION_SPEC := "res://assets/models/quaternius_fantasy_v1/motion_spec.json"
const PIVOT := Vector2(64, 96)
const STRIDES := {"walk":35.2,"run":52.8}
var strides:Dictionary=STRIDES.duplicate()
const STOP_DURATION := .20
var viewport: SubViewport
var model: Node3D
var animator: AnimationPlayer
var sprite: Sprite2D
var atlas: Texture2D
var manifest: Dictionary = {}
var mode := 0
var clip := "idle"
var sample_time := 0.0
var phase := 0.0
var direction := 0
var foot_error := 0.0
var _last_attack := 0.0
var _started := -10.0
var _heavy := false
var _last_speed := 0.0
var _stop_started := -10.0
var _stop_phase := 0.0
var _last_distance := 0.0
var _last_gait := "walk"
var _stop_gait := "walk"

func _ready() -> void:
	if FileAccess.file_exists(MOTION_SPEC):
		var specification:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(MOTION_SPEC))
		strides=specification.get("stride_px",strides)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport = SubViewport.new()
	viewport.size = Vector2i(128,128)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	model = MODEL.instantiate()
	world.add_child(model)
	animator = _find_animator(model)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.2
	camera.position = Vector3(0,6.8384776,5)
	camera.look_at(Vector3(0,1.8384776,0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-35,0)
	light.light_color = Color("ffe2b8")
	light.light_energy = 1.0
	world.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("a4b7c3")
	env.environment.ambient_light_energy = .65
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.add_child(env)
	sprite = Sprite2D.new()
	sprite.texture = viewport.get_texture()
	sprite.centered = false
	sprite.offset = -PIVOT
	add_child(sprite)
	if ResourceLoader.exists("res://assets/models/quaternius_fantasy_v1/poses.png"):
		atlas = load("res://assets/models/quaternius_fantasy_v1/poses.png")
		manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/quaternius_fantasy_v1/poses.json"))
	set_mode(0)

func _find_animator(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var found := _find_animator(child)
		if found: return found
	return null

func set_mode(value: int) -> void:
	mode = value
	visible = mode != 0
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode == 1 else SubViewport.UPDATE_DISABLED
	# Keep the rig sampled even in A/C: switching cannot reset the supporting foot.
	if sprite:
		sprite.texture = atlas if mode == 2 and atlas else viewport.get_texture()
		sprite.region_enabled = mode == 2 and atlas != null

func observe(actor: Node2D) -> void:
	var now: float = actor._time
	# A keeps its original cadence. B/C share a distance-driven phase with
	# separate walk/run stride lengths; changing Shift never resets that phase.
	actor._supplied_view.sample(actor)
	var distance: float = actor._visual_distance
	var gait := "run" if actor.is_sprinting else "walk"
	if actor._visual_speed>8 and actor.attack_timer<=0:
		phase = fposmod(phase+maxf(0,distance-_last_distance)/float(strides[gait]),1.0)
	_last_distance = distance
	direction = 0 if absf(actor.facing.y) < .25 else 1
	if actor._attack_visual > _last_attack + .001:
		_heavy = actor._attack_visual > .27
		_started = now - maxf(0,(.36 if _heavy else .19)-actor._attack_visual)
	_last_attack = actor._attack_visual
	if _last_speed > 8 and actor._visual_speed <= 8 and clip in ["walk","run"]:
		_stop_started = now
		_stop_phase = phase
		_stop_gait = _last_gait
	_last_speed = actor._visual_speed
	clip = "idle"
	sample_time = fposmod(now,1.0)
	if actor.attack_timer > 0 and now - _started < 1:
		clip = "attack_heavy" if _heavy else "attack_light"
		sample_time = minf(now - _started, .75 if _heavy else .43)
	elif actor._visual_speed > 8:
		clip = gait
		_last_gait = gait
		sample_time = phase
	elif now - _stop_started < STOP_DURATION:
		clip = "stop_%s_%02d" % [_stop_gait,posmod(roundi(_stop_phase*16),16)]
		sample_time = now - _stop_started
	pose_at(clip, sample_time, direction)

func pose_at(action: String, at: float, view: int) -> void:
	clip = action
	sample_time = at
	direction = view
	# Blender forward -Y becomes Godot +Z. E and SE only in this first sample.
	model.rotation.y = PI * .5 if view == 0 else PI * .25
	var animation_name := ""
	for key in animator.get_animation_list():
		if key.get_file() == action or key.ends_with(action): animation_name = key
	if not animation_name.is_empty() and mode == 1:
		animator.play(animation_name)
		animator.seek(at,true)
		animator.pause()
	if mode == 2 and atlas and manifest.has(action):
		var frames: Array = manifest[action][str(view)]
		var selected: Array = frames[0]
		for entry: Array in frames:
			if float(entry[0]) <= at + .00001: selected = entry
		var index := int(selected[1])
		sprite.region_rect = Rect2(index % 16 * 128, index / 16 * 128,128,128)
	queue_redraw()

func _draw() -> void:
	if mode != 0:
		draw_ellipse_shadow()

func draw_ellipse_shadow() -> void:
	var points := PackedVector2Array()
	for i in range(24): points.append(Vector2(cos(i*TAU/24)*11,sin(i*TAU/24)*4.5))
	draw_colored_polygon(points,Color(.01,.015,.02,.45))
