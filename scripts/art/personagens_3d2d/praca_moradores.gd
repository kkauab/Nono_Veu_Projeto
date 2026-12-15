extends Node
## Laboratório: praça com os 23 moradores/NPCs 3D+2D passeando e conversando; Senu 3D+2D passeia entre eles.
## Isolado: sem save, jornada ou campanha.
const Inputs := preload("res://scripts/core/input_bindings.gd")
const Senu := preload("res://scripts/art/senu_3d2d_v1/senu_3d2d.gd")
const Morador := preload("res://scripts/art/personagens_3d2d/morador_3d2d.gd")
const PEOPLE := ["estivador", "carregador", "peixeira", "mercador", "marinheiro", "remador", "escriba", "peregrina",
	"velho", "aguadeira", "padeira", "caravaneiro", "sacerdote", "alquimista", "sentinela", "mercadora",
	"hori", "sabu", "merit", "nakht", "adiam", "tarek", "ankhet"]
const NAMED := ["hori", "sabu", "merit", "nakht", "adiam", "tarek", "ankhet"]
const BOUNDS := Rect2(24, 100, 592, 236)
const SENU_HOME := Vector2(320, 230)

var world: SubViewport
var camera: Camera2D
var senu: Node2D
var people: Array = []
var zoomed := false
var names := true
var hold := false
var info: Label
var feedback: Label
var _capture := false


class Floor extends Node2D:
	const STONE := preload("res://assets/world/ground_v8/mosaic.png")
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color("1a2124"))
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		draw_texture_rect(STONE, Rect2(0, 70, 640, 280), true)


class Names extends Node2D:
	var lab: Node
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if not lab.names:
			return
		var font := ThemeDB.fallback_font
		for p in lab.people:
			var named: bool = p.who in lab.NAMED
			var text: String = p.who.capitalize()
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, p.position + Vector2(-w / 2.0, -52), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
				Color("e5cc98") if named else Color(0.85, 0.85, 0.8, 0.7))


func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Praça dos moradores (3D+2D)")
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
	senu.bounds = BOUNDS
	senu.effects_layer = effects
	actors.add_child(senu)
	for i in PEOPLE.size():
		var m := Morador.new()
		m.who = PEOPLE[i]
		m.position = _home(i)
		m.bounds = BOUNDS
		m.senu = senu
		actors.add_child(m)
		people.append(m)
	for i in range(0, people.size() - 1, 2):   # pares de conversa
		people[i].partner = people[i + 1]
		people[i + 1].partner = people[i]
	var labels := Names.new()
	labels.lab = self
	labels.z_index = 5
	stage.add_child(labels)
	camera = Camera2D.new()
	camera.position = Vector2(320, 180)
	stage.add_child(camera)
	_build_ui()
	_capture = "--capturar" in OS.get_cmdline_user_args()
	if _capture:
		_run_capture.call_deferred()


func _home(i: int) -> Vector2:
	var col := i % 6
	var row := i / 6
	return Vector2(70 + col * 100 + (row % 2) * 40, 132 + row * 56)


func _reset() -> void:
	senu.position = SENU_HOME
	senu.cancel_all()
	for i in people.size():
		people[i].position = _home(i)
		people[i].goal = people[i].position
		people[i].play("idle")


func _say(text: String) -> void:
	feedback.text = text


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_H:
			hold = not hold
			for p in people:
				p.hold = hold
			_say("Moradores parados: %s" % ("sim" if hold else "não"))
		KEY_T:
			for p in people:
				p.hold = true
				p.play("talk")
			_say("Todos conversando (H solta)")
			hold = true
		KEY_N:
			names = not names
		KEY_Z:
			zoomed = not zoomed
		KEY_R:
			_reset()
		KEY_ESCAPE:
			get_tree().quit()


func _process(_delta: float) -> void:
	if not _capture:
		senu.move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	camera.zoom = Vector2(2, 2) if zoomed else Vector2.ONE
	camera.position = (senu.position + Vector2(0, -20)).round() if zoomed else Vector2(320, 180)
	var walking := people.filter(func(p) -> bool: return p.clip == "walk").size()
	var talking := people.filter(func(p) -> bool: return p.clip == "talk").size()
	info.text = "%d moradores · andando %d · conversando %d" % [people.size(), walking, talking]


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
	_label(ui, Vector2(44, 18), "PRAÇA DOS MORADORES · 3D+2D", 22, Color("e5cc98"))
	_label(ui, Vector2(44, 52), "WASD: Senu passeia (quem estiver perto vira e conversa)   N: nomes   Z: lupa", 17)
	_label(ui, Vector2(44, 80), "H: parar/soltar moradores   T: todos conversando   R: recomeçar   Esc: sair", 17)
	info = _label(ui, Vector2(860, 18), "", 17, Color("9baea7"))
	feedback = _label(ui, Vector2(40, 668), "16 moradores do porto + Hori, Sabu, Merit, Nakht, Adiam, Tarek e Ankhet (nomes dourados).", 18, Color("f4e6c6"))


func _label(ui: Control, pos: Vector2, value: String, font_size: int, color := Color("c0c9bc")) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	ui.add_child(label)
	return label


# ------------------------------------------------------------------ captura de QA (--capturar)
# Senu passeia pela praça por um caminho fixo (~16 s); quem ele cruza vira e conversa.
func _run_capture() -> void:
	var out := ProjectSettings.globalize_path("res://qa/personagens_3d2d/moradores/quadros")
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(out):
		DirAccess.remove_absolute(out.path_join(file))
	names = false
	var path := [Vector2(320, 230), Vector2(140, 200), Vector2(140, 300), Vector2(480, 300), Vector2(500, 150), Vector2(320, 230)]
	var frame := 0
	var greeted := {}
	var walked := {}
	for k in range(1, path.size()):
		var clock := 0.0
		while senu.position.distance_to(path[k]) > 4.0 and clock < 6.0:
			senu.move_input = (path[k] - senu.position).normalized()
			for p in people:
				if p.clip == "walk":
					walked[p.who] = true
				if p.clip == "talk" and p.position.distance_to(senu.position) < p.GREET:
					greeted[p.who] = true
			await get_tree().process_frame
			clock += 1.0 / 30.0
			await RenderingServer.frame_post_draw
			if frame % 2 == 0:
				world.get_texture().get_image().save_png(out.path_join("f_%04d.png" % (frame / 2)))
			frame += 1
	senu.move_input = Vector2.ZERO
	print("CAPTURA_MORADORES_OK quadros=%d cumprimentaram=%d andaram=%d" % [frame / 2, greeted.size(), walked.size()])
	get_tree().quit()
