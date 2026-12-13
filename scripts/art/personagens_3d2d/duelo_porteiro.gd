extends Node
## Laboratório: Senu 3D+2D × Porteiro Sem Nome 3D+2D (isolado: sem save, jornada ou autoloads da campanha).
## Teclas 1-9 forçam o próximo golpe do Porteiro; F2 vai para a fase 2; G alterna Senu invulnerável.
const Inputs := preload("res://scripts/core/input_bindings.gd")
const Senu := preload("res://scripts/art/senu_3d2d_v1/senu_3d2d.gd")
const Porteiro := preload("res://scripts/art/personagens_3d2d/porteiro_3d2d.gd")
const Data := preload("res://scripts/actors/gatekeeper_attack_data.gd")
const SENU_HOME := Vector2(220, 250)
const BOSS_HOME := Vector2(430, 220)
const SENU_HP := 300

var world: SubViewport
var camera: Camera2D
var senu: Node2D
var boss: Node2D
var zoomed := false
var god := true
var senu_hp := SENU_HP
var info: Label
var feedback: Label
var bars: Control
var _hurt := 0.0
var _capture := false
var _log: Array = []


class Floor extends Node2D:
	const STONE := preload("res://assets/world/ground_v8/stone.png")
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color("1a2124"))
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		draw_texture_rect(STONE, Rect2(0, 70, 640, 280), true)


class Bars extends Control:
	var lab: Node
	func _draw() -> void:
		var boss: Node2D = lab.boss
		var w := 560.0
		draw_rect(Rect2(360, 640, w, 14), Color(0.1, 0.06, 0.06))
		draw_rect(Rect2(360, 640, w * float(boss.health) / float(boss.max_health), 14), Color("8a2b2b"))
		draw_rect(Rect2(360 + w * 0.5, 636, 2, 22), Color("e5cc98"))
		draw_rect(Rect2(40, 640, 220, 14), Color(0.06, 0.1, 0.1))
		draw_rect(Rect2(40, 640, 220.0 * lab.senu_hp / lab.SENU_HP, 14), Color("3f9e8f"))


func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Senu × Porteiro Sem Nome (3D+2D)")
	Inputs.install()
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
	senu = Senu.new()
	senu.position = SENU_HOME
	senu.direction = 0
	senu.bounds = Rect2(24, 96, 592, 240)
	senu.effects_layer = effects
	actors.add_child(senu)
	boss = Porteiro.new()
	boss.position = BOSS_HOME
	boss.bounds = Rect2(40, 110, 560, 220)
	boss.target = senu
	boss.effects_layer = effects
	actors.add_child(boss)
	senu.targets.append(boss)
	boss.attack_started.connect(_on_attack)
	boss.player_hit.connect(_on_player_hit)
	boss.player_dodged.connect(func(id: String) -> void: _say("Esquivou de %s!" % Data.definition(id).get("name", id)))
	boss.phase_changed.connect(func(p: int) -> void: _say("FASE %d — o Porteiro desespera; golpes da fase 2 liberados." % p))
	boss.staggered.connect(func() -> void: _say("STAGGER! A Última Advertência foi quebrada."))
	boss.defeated.connect(func() -> void: _say("O Porteiro caiu. R para recomeçar."))
	senu.hit_landed.connect(func(c: String, _t: Node) -> void: _say("Senu acertou (%s) · Porteiro %d/%d" % [c, boss.health, boss.max_health]))
	camera = Camera2D.new()
	camera.position = Vector2(320, 180)
	stage.add_child(camera)
	_build_ui()
	_capture = "--capturar" in OS.get_cmdline_user_args()
	if _capture:
		_run_capture.call_deferred()


func _on_attack(id: String, display_name: String) -> void:
	var def := Data.definition(id)
	_say("%s · dano %d · aparar: %s" % [display_name, int(def.get("damage", 0)), def.get("parry", "normal")])
	_log.append(id)


func _on_player_hit(id: String, amount: int) -> void:
	_hurt = 0.25
	if not god:
		senu_hp = maxi(0, senu_hp - amount)
	_say("Senu atingido por %s · -%d%s" % [Data.definition(id).get("name", id), amount, " (invulnerável: G)" if god else ""])


func _say(text: String) -> void:
	feedback.text = text


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var order: Array = Data.load_data()["order"]
	var key: int = event.physical_keycode
	if key >= KEY_1 and key <= KEY_9:
		var id: String = order[key - KEY_1]
		if int(Data.definition(id).get("phase", 1)) > boss.phase:
			boss.phase = 2
		boss.forced_attack = id
		_say("Próximo golpe: %s" % Data.definition(id).get("name", id))
		return
	match key:
		KEY_F2:
			if boss.phase == 1:
				boss.health = mini(boss.health, boss.max_health / 2)
				boss.play("transition")
		KEY_TAB:
			senu.equip("khopesh" if senu.weapon == "lanca" else "lanca")
			_say("Senu com %s" % ("a Chave-Lança (lendária)" if senu.weapon == "lanca" else "o Khopesh"))
		KEY_G:
			god = not god
			_say("Senu invulnerável: %s" % ("sim" if god else "não"))
		KEY_Z:
			zoomed = not zoomed
		KEY_R:
			senu.position = SENU_HOME
			senu.cancel_all()
			boss.position = BOSS_HOME
			boss.restart()
			senu_hp = SENU_HP
		KEY_ESCAPE:
			get_tree().quit()


func _process(delta: float) -> void:
	if not _capture:
		senu.move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Input.is_action_just_pressed("attack"):
			senu.press("ataque")
		if Input.is_action_just_pressed("heavy_attack"):
			senu.press("pesado")
		if Input.is_action_just_pressed("dodge"):
			senu.press("esquiva")
		if Input.is_action_just_pressed("weapon_power"):
			senu.press("poder")
	_hurt = maxf(0.0, _hurt - delta)
	senu.modulate = Color(1.0, 0.45, 0.4) if _hurt > 0.0 and fmod(_hurt, 0.1) > 0.05 else Color.WHITE
	camera.zoom = Vector2(2, 2) if zoomed else Vector2.ONE
	camera.position = ((senu.position + boss.position) * 0.5 + Vector2(0, -20)).round() if zoomed else Vector2(320, 180)
	info.text = "Porteiro: %s · fase %d · %s" % [boss.clip, boss.phase, "Senu invulnerável" if god else "Senu %d/%d" % [senu_hp, SENU_HP]]
	bars.queue_redraw()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var top := ColorRect.new()
	top.position = Vector2(24, 12)
	top.size = Vector2(1232, 104)
	top.color = Color(0.04, 0.08, 0.095, 0.92)
	ui.add_child(top)
	_label(ui, Vector2(44, 18), "SENU × PORTEIRO SEM NOME · 3D+2D", 22, Color("e5cc98"))
	_label(ui, Vector2(44, 52), "WASD: mover   J: combo   F: pesado (quebra a Última Advertência)   Q: poder   Espaço: esquiva", 17)
	_label(ui, Vector2(44, 80), "1-9: força o próximo golpe do Porteiro   F2: fase 2   G: invulnerável   Tab: Khopesh / Chave-Lança   Z: lupa   R: recomeçar   Esc: sair", 17)
	info = _label(ui, Vector2(820, 18), "", 17, Color("9baea7"))
	bars = Bars.new()
	bars.lab = self
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bars)
	_label(ui, Vector2(360, 612), "O PORTEIRO SEM NOME", 16, Color("e5cc98"))
	_label(ui, Vector2(40, 612), "SENU", 16, Color("e5cc98"))
	feedback = _label(ui, Vector2(40, 668), "O Porteiro desperta. Observe o brilho da Chave-Lança: ele avisa o golpe.", 18, Color("f4e6c6"))


func _label(ui: Control, pos: Vector2, value: String, font_size: int, color := Color("c0c9bc")) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	ui.add_child(label)
	return label


# ------------------------------------------------------------------ captura de QA (--capturar)
# O Porteiro mostra os 9 golpes em ordem diante do Senu parado (invulnerável), troca de fase e derrota.
func _run_capture() -> void:
	var out := ProjectSettings.globalize_path("res://qa/personagens_3d2d/porteiro/quadros")
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(out):
		DirAccess.remove_absolute(out.path_join(file))
	senu.position = Vector2(300, 236)
	boss.position = Vector2(360, 206)
	var order: Array = Data.load_data()["order"]
	var frame := 0
	var index := 0
	var clock := 0.0
	var phase_done := false
	var defeat_at := -1.0
	while true:
		if boss.clip in ["idle", "idle_desperate", "walk", "settle"] and boss.forced_attack == "" and index < order.size():
			var id: String = order[index]
			if int(Data.definition(id).get("phase", 1)) > boss.phase and not phase_done:
				phase_done = true
				boss.health = boss.max_health / 2
				boss.play("transition")
			else:
				boss.forced_attack = id
				boss._gap = minf(boss._gap, 0.35)
				index += 1
		if _log.size() >= order.size() and boss.clip in ["idle_desperate", "settle", "walk"] and defeat_at < 0.0:
			defeat_at = clock
			boss.take_hit(9999, senu.position, 0.0)
		if defeat_at >= 0.0 and clock > defeat_at + 3.0:
			break
		await get_tree().process_frame
		clock += 1.0 / 30.0
		await RenderingServer.frame_post_draw
		if frame % 2 == 0:
			world.get_texture().get_image().save_png(out.path_join("f_%04d.png" % (frame / 2)))
		frame += 1
		if clock > 150.0:
			break
	print("CAPTURA_PORTEIRO_OK quadros=%d golpes=%s fase=%d clipe=%s" % [frame / 2, ",".join(_log), boss.phase, boss.clip])
	get_tree().quit()
