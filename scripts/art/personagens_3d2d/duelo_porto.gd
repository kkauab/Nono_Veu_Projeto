extends Node
## Laboratório: Senu 3D+2D × os 4 inimigos comuns do porto 3D+2D (isolado: sem save, jornada ou campanha).
const Inputs := preload("res://scripts/core/input_bindings.gd")
const Senu := preload("res://scripts/art/senu_3d2d_v1/senu_3d2d.gd")
const Inimigo := preload("res://scripts/art/personagens_3d2d/inimigo_porto_3d2d.gd")
const KINDS := ["guard", "runner", "lancer", "keeper"]
const NAMES := {"guard": "Guarda", "runner": "Corredor", "lancer": "Lanceiro", "keeper": "Guardião"}
const HOMES := [Vector2(110, 150), Vector2(530, 150), Vector2(110, 300), Vector2(530, 300)]
const SENU_HOME := Vector2(320, 225)
const SENU_HP := 200

var world: SubViewport
var camera: Camera2D
var senu: Node2D
var enemies: Array = []
var god := true
var zoomed := false
var hold := false
var senu_hp := SENU_HP
var info: Label
var feedback: Label
var _hurt := 0.0
var _capture := false


class Floor extends Node2D:
	const STONE := preload("res://assets/world/ground_v8/stone.png")
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color("1a2124"))
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		draw_texture_rect(STONE, Rect2(0, 70, 640, 280), true)


class Bars extends Node2D:
	var lab: Node
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		for e in lab.enemies:
			if e.clip == "death":
				continue
			var p: Vector2 = e.position + Vector2(-10, -58)
			draw_rect(Rect2(p, Vector2(20, 2)), Color(0.1, 0.06, 0.06))
			draw_rect(Rect2(p, Vector2(20.0 * e.health / e.max_health, 2)), Color("b0473a"))


func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Senu × inimigos do porto (3D+2D)")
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
	senu.direction = 2
	senu.bounds = Rect2(24, 96, 592, 240)
	senu.effects_layer = effects
	actors.add_child(senu)
	for i in KINDS.size():
		var e := Inimigo.new()
		e.kind = KINDS[i]
		e.position = HOMES[i]
		e.bounds = Rect2(24, 96, 592, 240)
		e.target = senu
		actors.add_child(e)
		enemies.append(e)
		senu.targets.append(e)
		e.player_hit.connect(_on_player_hit)
		e.player_dodged.connect(func(k: String) -> void: _say("Esquivou do %s!" % NAMES[k]))
		e.died.connect(func(k: String) -> void: _say("%s caiu." % NAMES[k]))
	var bars := Bars.new()
	bars.lab = self
	bars.z_index = 5
	stage.add_child(bars)
	camera = Camera2D.new()
	camera.position = Vector2(320, 180)
	stage.add_child(camera)
	_build_ui()
	_capture = "--capturar" in OS.get_cmdline_user_args()
	if _capture:
		_run_capture.call_deferred()


func _on_player_hit(k: String, amount: int) -> void:
	_hurt = 0.25
	if not god:
		senu_hp = maxi(0, senu_hp - amount)
	_say("%s acertou o Senu · -%d%s" % [NAMES[k], amount, " (invulnerável: G)" if god else ""])


func _say(text: String) -> void:
	feedback.text = text


func _reset() -> void:
	senu.position = SENU_HOME
	senu.cancel_all()
	senu_hp = SENU_HP
	for i in enemies.size():
		enemies[i].position = HOMES[i]
		enemies[i].restart()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key: int = event.physical_keycode
	if key >= KEY_1 and key <= KEY_4:
		var e = enemies[key - KEY_1]
		e.hold = false
		e.attack_now()
		_say("%s: golpe agora" % NAMES[e.kind])
		return
	match key:
		KEY_H:
			hold = not hold
			for e in enemies:
				e.hold = hold
			_say("Inimigos parados: %s (1-4 golpeiam)" % ("sim" if hold else "não"))
		KEY_G:
			god = not god
			_say("Senu invulnerável: %s" % ("sim" if god else "não"))
		KEY_TAB:
			senu.equip("khopesh" if senu.weapon == "lanca" else "lanca")
			_say("Senu com %s" % ("a Chave-Lança" if senu.weapon == "lanca" else "o Khopesh"))
		KEY_Z:
			zoomed = not zoomed
		KEY_R:
			_reset()
		KEY_ESCAPE:
			get_tree().quit()


func _process(delta: float) -> void:
	if not _capture:
		senu.move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		for pair in [["attack", "ataque"], ["heavy_attack", "pesado"], ["dodge", "esquiva"], ["weapon_power", "poder"]]:
			if Input.is_action_just_pressed(pair[0]):
				senu.press(pair[1])
	_hurt = maxf(0.0, _hurt - delta)
	senu.modulate = Color(1.0, 0.45, 0.4) if _hurt > 0.0 and fmod(_hurt, 0.1) > 0.05 else Color.WHITE
	camera.zoom = Vector2(2, 2) if zoomed else Vector2.ONE
	camera.position = (senu.position + Vector2(0, -20)).round() if zoomed else Vector2(320, 180)
	var alive := enemies.filter(func(e) -> bool: return e.clip != "death").size()
	info.text = "Inimigos de pé: %d/4 · %s" % [alive, "Senu invulnerável" if god else "Senu %d/%d" % [senu_hp, SENU_HP]]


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
	_label(ui, Vector2(44, 18), "SENU × INIMIGOS DO PORTO · 3D+2D", 22, Color("e5cc98"))
	_label(ui, Vector2(44, 52), "WASD: mover   J: combo   F: pesado (atordoa)   Q: poder (atordoa)   Espaço: esquiva   Tab: Khopesh / Chave-Lança", 17)
	_label(ui, Vector2(44, 80), "1-4: golpe agora (guarda, corredor, lanceiro, guardião)   H: parar inimigos   G: invulnerável   Z: lupa   R: recomeçar   Esc: sair", 17)
	info = _label(ui, Vector2(880, 18), "", 17, Color("9baea7"))
	feedback = _label(ui, Vector2(40, 668), "Os quatro avançam. O arco no chão avisa o golpe; esquive no clarão.", 18, Color("f4e6c6"))


func _label(ui: Control, pos: Vector2, value: String, font_size: int, color := Color("c0c9bc")) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	ui.add_child(label)
	return label


# ------------------------------------------------------------------ captura de QA (--capturar)
# Cada inimigo vem até o Senu, golpeia (Senu invulnerável), leva um golpe pesado (atordoa) e um combo até cair.
func _run_capture() -> void:
	var out := ProjectSettings.globalize_path("res://qa/personagens_3d2d/inimigos/quadros")
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(out):
		DirAccess.remove_absolute(out.path_join(file))
	for e in enemies:
		e.hold = true
	var frame := 0
	var log: Array = []
	for i in enemies.size():
		var e = enemies[i]
		e.position = SENU_HOME + Vector2(-90 if i % 2 == 0 else 90, -30 if i < 2 else 30)
		e.hold = false
		var clock := 0.0
		var stage := 0
		while clock < 12.0:
			var to: Vector2 = e.position - senu.position
			senu.direction = posmod(roundi(Vector2(to.x, to.y / 0.7).angle() / (PI / 4.0)), 8)
			if stage == 0 and e.clip == "attack":
				stage = 1
				log.append(e.kind + ":golpe")
			elif stage == 1 and e.clip == "idle":
				e.hold = true
				senu.press("pesado")
				stage = 2
			elif stage == 2 and e.clip == "stagger":
				log.append(e.kind + ":atordoado")
				stage = 3
			elif stage == 3 and e.clip in ["stagger", "idle", "hurt"] and senu.clip == "repouso":
				senu.press("ataque")
			if e.clip == "death" and stage < 4:
				log.append(e.kind + ":morte")
				stage = 4
				clock = maxf(clock, 12.0 - 1.4)
			await get_tree().process_frame
			clock += 1.0 / 30.0
			await RenderingServer.frame_post_draw
			if frame % 2 == 0:
				world.get_texture().get_image().save_png(out.path_join("f_%04d.png" % (frame / 2)))
			frame += 1
		e.visible = false
	print("CAPTURA_INIMIGOS_OK quadros=%d %s" % [frame / 2, ",".join(log)])
	get_tree().quit()
