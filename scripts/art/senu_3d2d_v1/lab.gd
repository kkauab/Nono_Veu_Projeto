extends Node
## Laboratório Senu 3D+2D v1 — isolado: sem save, jornada ou autoloads da campanha.
## Esquerda: Senu atual do jogo (mesmo script/sprites). Direita: Senu 3D+2D (quadros do Blender + flipbooks).
const Inputs := preload("res://scripts/core/input_bindings.gd")
const Fx := preload("res://scripts/actors/combat_fx.gd")
const Senu := preload("res://scripts/art/senu_3d2d_v1/senu_3d2d.gd")
const OldSenu := preload("res://scripts/art/senu_3d2d_v1/senu_atual.gd")
const Alvo := preload("res://scripts/art/senu_3d2d_v1/alvo.gd")
const MODES := ["LADO A LADO", "SÓ O NOVO (3D+2D)", "SÓ O ATUAL DO JOGO"]
const NEW_HOME := Vector2(432, 236)
const OLD_HOME := Vector2(112, 236)
const NEW_TARGET := Vector2(520, 236)
const OLD_TARGET := Vector2(200, 236)

var world: SubViewport
var camera: Camera2D
var senu: Node2D
var old_senu: CharacterBody2D
var new_target: Node2D
var old_target: Node2D
var mode := 0
var zoomed := false
var status: Label
var feedback: Label
var _hits := 0
var _capture := false


class Floor extends Node2D:
	const STONE := preload("res://assets/world/ground_v8/stone.png")
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color("1d2a2e"))
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		draw_texture_rect(STONE, Rect2(0, 96, 640, 240), true)
		draw_rect(Rect2(319, 96, 2, 240), Color(0.08, 0.1, 0.1, 0.8))


func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Senu 3D+2D v1")
	Inputs.install()
	Fx.hitstop_enabled = false  # o hitstop global do jogo atual congelaria os dois lados
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = Vector2(1280, 720)
	container.stretch_shrink = 2
	add_child(container)
	world = SubViewport.new()
	world.size = Vector2i(640, 360)
	world.handle_input_locally = false
	world.snap_2d_transforms_to_pixel = true
	world.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(world)
	var stage := Node2D.new()
	world.add_child(stage)
	var floor := Floor.new()
	floor.z_index = -10
	stage.add_child(floor)
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	stage.add_child(actors)
	var effects := Node2D.new()
	stage.add_child(effects)

	old_target = Alvo.new()
	old_target.position = OLD_TARGET
	actors.add_child(old_target)
	new_target = Alvo.new()
	new_target.position = NEW_TARGET
	actors.add_child(new_target)
	new_target.struck.connect(_on_new_hit)

	old_senu = OldSenu.new()
	old_senu.position = OLD_HOME
	actors.add_child(old_senu)
	senu = Senu.new()
	senu.position = NEW_HOME
	senu.direction = 0
	senu.bounds = Rect2(340, 112, 280, 216)
	senu.targets.append(new_target)
	senu.effects_layer = effects
	actors.add_child(senu)
	# Paredes simples prendem o Senu atual na metade esquerda.
	for rect in [Rect2(0, 104, 320, 4), Rect2(0, 330, 320, 4), Rect2(16, 104, 4, 230), Rect2(312, 104, 4, 230)]:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.position = rect.get_center()
		body.add_child(shape)
		stage.add_child(body)
	camera = Camera2D.new()
	camera.position = Vector2(320, 180)
	stage.add_child(camera)
	_build_ui()
	set_mode(0)
	_capture = "--capturar" in OS.get_cmdline_user_args()
	if _capture:
		_run_capture.call_deferred()


func set_mode(value: int) -> void:
	mode = posmod(value, 3)
	old_senu.visible = mode != 1
	old_target.visible = mode != 1
	senu.visible = mode != 2
	new_target.visible = mode != 2
	old_senu.controls_enabled = mode != 1
	_update_camera()
	status.text = MODES[mode] + ("   ·   lupa 2×" if zoomed else "")


func _update_camera() -> void:
	camera.zoom = Vector2(2, 2) if zoomed else Vector2.ONE
	if not zoomed:
		camera.position = Vector2(320, 180)
	elif mode == 2:
		camera.position = (old_senu.position + OLD_TARGET).round() / 2.0 + Vector2(0, -16)
	else:
		camera.position = (senu.position + NEW_TARGET).round() / 2.0 + Vector2(0, -16)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_V:
			set_mode(mode + 1)
		KEY_1:
			set_mode(0)
		KEY_2:
			set_mode(1)
		KEY_3:
			set_mode(2)
		KEY_Z:
			zoomed = not zoomed
			set_mode(mode)
		KEY_R:
			_reset()
		KEY_ESCAPE:
			get_tree().quit()


func _reset() -> void:
	senu.position = NEW_HOME
	senu.direction = 0
	senu.cancel_all()
	old_senu.position = OLD_HOME
	old_senu.facing = Vector2.RIGHT


func _process(_delta: float) -> void:
	if not _capture:
		_feed_inputs()
	if zoomed:
		_update_camera()


func _feed_inputs() -> void:
	senu.move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if mode == 2:
		return
	if Input.is_action_just_pressed("attack"):
		senu.press("ataque")
	if Input.is_action_just_pressed("heavy_attack"):
		senu.press("pesado")
	if Input.is_action_just_pressed("dodge"):
		senu.press("esquiva")
	if Input.is_action_just_pressed("weapon_power"):
		senu.press("poder")


func _on_new_hit(amount: int) -> void:
	_hits += 1
	feedback.text = "Contato #%d · %s · dano %d · hitstop %d quadros (só Senu e alvo)" % [
		_hits, senu.clip, amount, senu.HITSTOP.get(senu.clip, 0)]


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	_panel(ui, Rect2(24, 16, 1232, 150))
	_label(ui, Vector2(44, 24), "SENU 3D+2D · V1", 24, Color("e5cc98"))
	status = _label(ui, Vector2(330, 28), "", 20, Color("f4e6c6"))
	_label(ui, Vector2(44, 64), "WASD: mover   J / clique: golpe (combo de 3)   F: pesado   Q: poder   Espaço: esquiva", 18)
	_label(ui, Vector2(44, 92), "V: alternar atual / novo / lado a lado   1/2/3: direto   Z: lupa 2×   R: reposicionar   Esc: sair", 18)
	_label(ui, Vector2(44, 122), "Esquerda: Senu atual do jogo.  Direita: Senu novo (render 3D do Blender quadro a quadro + efeitos 2D).", 16, Color("9baea7"))
	_panel(ui, Rect2(24, 662, 1232, 42))
	feedback = _label(ui, Vector2(44, 670), "Aproxime-se do boneco e ataque. Esquiva cancela a recuperação depois do contato.", 18, Color("e5cc98"))


func _panel(ui: Control, rect: Rect2) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = Color(0.04, 0.08, 0.095, 0.92)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(panel)


func _label(ui: Control, pos: Vector2, value: String, font_size: int, color := Color("c0c9bc")) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	ui.add_child(label)
	return label


# ------------------------------------------------------------------ captura de QA (--capturar)
# Roteiro fixo com as mesmas ações reais de entrada nos dois Senus. Rode com --fixed-fps 30.
const SCRIPT := [
	[0.70, "hold", "move_right"], [1.30, "release", "move_right"],
	[1.85, "tap", "attack"], [2.20, "tap", "attack"], [2.55, "tap", "attack"],
	[3.80, "hold", "move_left"], [3.82, "tap", "dodge"], [4.00, "release", "move_left"],
	[4.30, "hold", "move_right"], [4.75, "release", "move_right"],
	[5.10, "tap", "heavy_attack"], [6.10, "hold", "move_left"], [6.12, "tap", "dodge"], [6.30, "release", "move_left"],
	[6.60, "hold", "move_up"], [7.05, "release", "move_up"], [7.10, "hold", "move_down"], [7.55, "release", "move_down"],
	[8.30, "tap", "weapon_power"],
]
const CAPTURE_END := 10.2


func _run_capture() -> void:
	var out := ProjectSettings.globalize_path("res://qa/senu_3d2d_v1/quadros")
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(out):
		DirAccess.remove_absolute(out.path_join(file))
	var clock := 0.0
	var step := 0
	var frame := 0
	var stills := {2.32: "lado_a_lado_combo", 5.62: "lado_a_lado_pesado", 3.88: "lado_a_lado_esquiva", 9.15: "lado_a_lado_poder"}
	while clock < CAPTURE_END:
		while step < SCRIPT.size() and SCRIPT[step][0] <= clock:
			var entry: Array = SCRIPT[step]
			match entry[1]:
				"hold":
					Input.action_press(entry[2])
				"release":
					Input.action_release(entry[2])
				"tap":
					var ev := InputEventAction.new()
					ev.action = entry[2]
					ev.pressed = true
					Input.parse_input_event(ev)
					var up := InputEventAction.new()
					up.action = entry[2]
					up.pressed = false
					Input.parse_input_event.call_deferred(up)
			step += 1
		await get_tree().process_frame
		_feed_inputs()
		clock += 1.0 / 30.0
		await RenderingServer.frame_post_draw
		var image := world.get_texture().get_image()
		image.save_png(out.path_join("f_%04d.png" % frame))
		for at in stills:
			if absf(clock - at) < 0.5 / 30.0:
				get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://qa/senu_3d2d_v1/%s.png" % stills[at]))
		frame += 1
	print("CAPTURA_OK quadros=%d contatos=%d eventos=%d" % [frame, _hits, senu._fired_log.size()])
	get_tree().quit()
