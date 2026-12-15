extends Node
## Self-contained lab. No save store, world progression, autoloads or save API.
const Player = preload("res://scripts/art/senu_quaternius_v5/player.gd")
const Inputs = preload("res://scripts/core/input_bindings.gd")
const Fx = preload("res://scripts/actors/combat_fx.gd")
const MODES := ["A · SENU ATUAL", "B · SENU 3D / OITO DIREÇÕES", "C · 3D EXPORTADO EM SPRITES"]
var player: CharacterBody2D
var target: Node2D
var world: SubViewport
var stage: Node2D
var mode := 0
var effects := true
var automation := false
var recording := false
var clock := 0.0
var status: Label
var feedback: Label
var metrics: Label
var _frames: Array[float] = []
var _hits: Array = []
var _script_step := 0
var _attack_started := 0.0
var _last_attack_visual := 0.0
var _last_input_us := 0
var _reaction_ms := 0.0
var wall: Node2D
var arsenal:Label

class Magnifier extends Node2D:
	var actor: Node2D
	var view = preload("res://scripts/actors/senu_supplied_view.gd").new()
	func _get(property: StringName) -> Variant: return actor.get(property) if actor else null
	func equipped_weapon() -> Resource: return actor.equipped_weapon()
	func _process(_delta: float) -> void: queue_redraw()
	func _draw() -> void:
		if actor.presentation.mode == 0:
			view.sample(self)
			view.gait_phase = actor._supplied_view.gait_phase
			view.draw(self)
		else:
			var p = actor.presentation
			draw_set_transform(Vector2.ZERO,0,Vector2(1,.4))
			draw_circle(Vector2.ZERO,11,Color(.01,.015,.02,.45))
			draw_set_transform(Vector2.ZERO)
			if p.mode == 2 and p.atlas:
				draw_texture_rect_region(p.atlas,Rect2(-p.PIVOT,Vector2(128,128)),p.sprite.region_rect)
			else: draw_texture(p.viewport.get_texture(),-p.PIVOT)

class Floor extends Node2D:
	const STONE = preload("res://assets/world/ground_v8/stone.png")
	func _draw() -> void:
		draw_rect(Rect2(0,0,640,360),Color("202e32"))
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		draw_texture_rect(STONE,Rect2(0,75,640,265),true,Color(.97,.99,.97))
		var path := PackedVector2Array([Vector2(100,270),Vector2(180,270),Vector2(215,245),Vector2(215,185),Vector2(295,185),Vector2(360,255),Vector2(440,255)])
		draw_polyline(path,Color(.82,.69,.43,.35),1)
		for p in path: draw_circle(p,2,Color("c5a76b"))

class Dummy extends Node2D:
	signal struck(amount: int)
	var dead := false
	var is_boss := false
	var flash := 0.0
	var hits := 0
	func _ready() -> void: add_to_group("enemies")
	func receive_hit(amount: int, _origin: Vector2, _stagger: bool) -> void:
		hits += 1
		flash = .16
		struck.emit(amount)
		queue_redraw()
	func _process(delta: float) -> void:
		flash = maxf(0,flash-delta)
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(-12,1),Vector2(12,1),Color("554536"),3)
		draw_line(Vector2.ZERO,Vector2(0,-32),Color("866641"),4)
		draw_line(Vector2(-12,-24),Vector2(12,-24),Color("a78959"),4)
		draw_circle(Vector2(0,-30),6,Color("f1d79c") if flash>0 else Color("a99a76"))
		draw_circle(Vector2(0,-21),7,Color("c3ab76"),false,2)

func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Senu v5 · capa e combate corporal")
	Inputs.install()
	# Full directional review with the actual player and arsenal.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = Vector2(1280,720)
	container.stretch_shrink = 2
	add_child(container)
	world = SubViewport.new()
	world.size = Vector2i(640,360)
	world.handle_input_locally = false
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(world)
	stage = Node2D.new()
	world.add_child(stage)
	stage.add_child(Floor.new())
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	stage.add_child(actors)
	for spec in [["wall",Vector2(175,170)],["pillar",Vector2(360,160)],["crate",Vector2(145,175)]]:
		var prop := preload("res://scripts/world/world_prop.gd").new()
		prop.kind = spec[0]
		prop.position = spec[1]
		actors.add_child(prop)
		if prop.kind == "wall": wall = prop
	player = Player.new()
	player.position = Vector2(390,255)
	actors.add_child(player)
	var camera := Camera2D.new()
	camera.position = Vector2(320,180)
	stage.add_child(camera)
	target = Dummy.new()
	target.position = Vector2(430,255)
	actors.add_child(target)
	target.struck.connect(_on_hit)
	# Keep the review area bounded with ordinary 2D colliders.
	for rect in [Rect2(0,85,640,4),Rect2(0,335,640,4),Rect2(45,85,4,250),Rect2(475,85,4,250)]:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.position = rect.get_center()
		body.add_child(shape)
		stage.add_child(body)
	_build_ui()
	set_mode(1)
	get_viewport().size_changed.connect(_resize)
	_resize()
	if "--senu-smoke" in OS.get_cmdline_user_args(): _export_smoke.call_deferred()

func _export_smoke() -> void:
	# Release runtime cannot take --script; exercise the actual exported entry.
	player.set_physics_process(false)
	for value in range(3):
		set_mode(value)
		for i in range(20): await get_tree().process_frame
		assert(player.presentation.atlas != null)
		assert(player.presentation.animator.has_animation("run"))
		for weapon in range(3):
			assert(player.equip_weapon(weapon))
			player.presentation.set_weapon(weapon)
			assert(player.presentation.animator.has_animation(["khopesh_power","daggers_power","spear_power"][weapon]))
			player.presentation.pose_at(["khopesh_power","daggers_power","spear_power"][weapon],.1,weapon*2)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://qa")
		get_viewport().get_texture().get_image().save_png("user://qa/senu_lab_export_%d.png"%value)
	print("SENU_EXPORT_SMOKE_OK A B C")
	get_tree().quit()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	_panel(ui,Rect2(24,20,1232,133))
	_label(ui,Vector2(44,29),"SENU / CAPA · GOLPES COM O CORPO INTEIRO",24,Color("e5cc98"))
	status = _label(ui,Vector2(44,65),"",21,Color("f4e6c6"))
	_label(ui,Vector2(44,101),"1/2/3: apresentação   WASD: mover   Shift: correr   Espaço: esquiva   J/F: golpes",18)
	_label(ui,Vector2(44,125),"Tab: trocar arma   Q: especial   K: aparar   V: percurso   X: efeitos   R: posição   Esc: fechar",16)
	_panel(ui,Rect2(976,172,280,399))
	_label(ui,Vector2(992,182),"LUPA · DIAGNÓSTICO",18,Color("e5cc98"))
	var frame := Control.new()
	frame.position = Vector2(988,214)
	frame.size = Vector2(256,240)
	frame.clip_contents = true
	ui.add_child(frame)
	var magnifier := Magnifier.new()
	magnifier.actor = player
	magnifier.position = Vector2(128,215)
	magnifier.scale = Vector2(5,5)
	magnifier.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(magnifier)
	_label(ui,Vector2(992,465),"Mapa na escala do jogo.\nOito direções de verdade.\nTab: Khopesh / Adagas / Chave.",15)
	metrics = _label(ui,Vector2(992,528),"",15)
	_panel(ui,Rect2(24,600,1232,98))
	feedback = _label(ui,Vector2(44,611),"Alvo de treino: aproxime-se e use J ou F. O contato usa o combate real.",18,Color("e5cc98"))
	arsenal=_label(ui,Vector2(44,640),"",17)
	_label(ui,Vector2(44,668),"Base/animações: Quaternius CC0 · figurino/armas: O Nono Véu · laboratório sem jornadas",15,Color("9baea7"))

func _panel(ui: Control, rect: Rect2) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = Color(.04,.08,.095,.96)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(panel)

func _label(ui: Control, pos: Vector2, value: String, font_size: int, color := Color("c0c9bc")) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	ui.add_child(label)
	return label

func _resize() -> void:
	# Root canvas keeps the same 1280×720 framing as the main game.
	pass

func set_mode(value: int) -> void:
	mode = posmod(value,3)
	player.presentation.set_mode(mode)
	player.queue_redraw()
	status.text = MODES[mode] + ("    |    efeitos ligados" if effects else "    |    efeitos desligados")

func toggle_effects() -> void:
	effects = not effects
	Fx.hitstop_enabled = effects
	player._fx.enabled = effects
	if not effects: Fx.end_hitstop()
	player._fx.visible = effects
	player._fx.set_process(effects)
	AudioServer.set_bus_mute(0,not effects)
	set_mode(mode)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	match event.physical_keycode:
		KEY_1: set_mode(0)
		KEY_2: set_mode(1)
		KEY_3: set_mode(2)
		KEY_X: toggle_effects()
		KEY_V:
			automation = not automation
			clock = 0
			_script_step = -1
			player.controls_enabled = not automation
			_release_inputs()
		KEY_R: player.position = Vector2(390,255); player.facing = Vector2.RIGHT
		KEY_ESCAPE: get_tree().quit()
		KEY_J, KEY_F: _last_input_us = Time.get_ticks_usec()

func _process(delta: float) -> void:
	clock += delta
	if arsenal:
		arsenal.text=player.equipped_weapon().display_name+"  |  Q: "+player.equipped_weapon().power_name+(" · %.1f s"%player.power_cooldown_remaining if player.power_cooldown_remaining>0 else " · pronto")
	_frames.append(delta*1000)
	if _frames.size() > 600: _frames.pop_front()
	var sum := 0.0
	for value in _frames: sum += value
	metrics.text = "%d FPS · %.2f ms · 1280×720\n%s · GL Compatibility" % [Engine.get_frames_per_second(),sum/maxi(1,_frames.size()),"FX sim" if effects else "FX não"]
	if recording: metrics.text = "Vídeo: 60 quadros/s\nMedição separada no relatório."
	if automation: _auto_route()
	if player._attack_visual > _last_attack_visual:
		_attack_started = player._time
		_reaction_ms = (Time.get_ticks_usec()-_last_input_us)/1000.0 if _last_input_us>0 else 0
	_last_attack_visual = player._attack_visual

func _auto_route() -> void:
	# One 14-second tour per weapon: all headings and each requested action.
	var tour:=int(clock/14.0)
	var t:=fmod(clock,14.0)
	var step:=int(t/.5) if t<8 else (16+int((t-8)/1.0))
	var token:=tour*32+step
	if token==_script_step:return
	_script_step=token
	_release_inputs()
	player.controls_enabled=true
	if step==0:
		player.cancel_actions()
		player.equip_weapon(tour%3)
		player.presentation._action_duration=0
		player.position=Vector2(300,250)
	if step<16:
		var direction:=posmod(step,8)
		var angle:=direction*PI/4
		var aim:=Vector2.from_angle(angle)
		player.facing=aim
		if aim.x>.2:Input.action_press("move_right")
		if aim.x<-.2:Input.action_press("move_left")
		if aim.y>.2:Input.action_press("move_down")
		if aim.y<-.2:Input.action_press("move_up")
		if step>=8:Input.action_press("sprint")
	else:
		if step==16:
			player.position=Vector2(325,255);player.facing=Vector2.RIGHT
			target.position=Vector2(365,255)
			player.try_dodge()
		elif step==17:
			player.position=Vector2(325,255);player.facing=Vector2.RIGHT
			player.try_attack()
		elif step==18:player.try_attack(true)
		elif step==20:
			player.facing=Vector2(1,-1).normalized()
			target.position=player.position+Vector2(28,-19.6)
			player.try_power()

func _release_inputs() -> void:
	for action in ["move_left","move_right","move_up","move_down","sprint"]: Input.action_release(action)

func _on_hit(amount: int) -> void:
	var elapsed: float = maxf(0,player._time - player.presentation._action_started)
	_hits.append({"mode":mode,"time":player._time,"contact_elapsed":elapsed,"damage":amount})
	feedback.text = "Contato real #%d · dano %d · %.3f s após início" % [target.hits,amount,elapsed]
	if player.weapon_index==1 and player.attack_timer>0 and player.presentation._action_clip=="daggers_light":
		feedback.text="Adagas · corte %d/2 · dano %d · %.3f s"%[1 if elapsed<.125 else 2,amount,elapsed]
	feedback.text += " · percurso automático" if automation else " · resposta observada %.1f ms"%_reaction_ms

func _exit_tree() -> void:
	_release_inputs()
	Fx.hitstop_enabled = true
	Fx.end_hitstop()
