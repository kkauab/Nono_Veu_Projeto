extends Node
## Visual test arena. Actual 2D movement and combat drive a single 3D render.
const Stage = preload("res://scripts/art/arena_3d/stage.gd")
const Player = preload("res://scripts/art/arena_3d/player.gd")
const Lancer = preload("res://scripts/art/arena_3d/lancer.gd")
const Inputs = preload("res://scripts/core/input_bindings.gd")
const Fx = preload("res://scripts/actors/combat_fx.gd")
const SPAWN := Vector2(280, 238)
const ENEMY_SPAWN := Vector2(402, 189)
var view: SubViewport
var stage: Stage
var player: Player
var lancer: Lancer
var arms: Label
var phase: Label
var message: Label
var senu_life: ProgressBar
var enemy_life: ProgressBar

func _ready() -> void:
	DisplayServer.window_set_title("O Nono Véu · Arena 3D · Lanceiro do Porto")
	Inputs.install()
	var container := SubViewportContainer.new()
	container.size = Vector2(1280, 720)
	container.stretch = true
	container.stretch_shrink = 2
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(container)
	view = SubViewport.new()
	view.size = Stage.VIEW_SIZE
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.own_world_3d = true
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(view)
	var plane := Node2D.new()
	view.add_child(plane)
	stage = Stage.new()
	stage.collision_plane = plane
	view.add_child(stage)
	player = Player.new()
	player.stage = stage
	player.position = SPAWN
	plane.add_child(player)
	lancer = Lancer.new()
	lancer.stage = stage
	lancer.position = ENEMY_SPAWN
	lancer.target = player
	lancer.facing = Vector2(-1, 1).normalized()
	plane.add_child(lancer)
	_build_ui()
	lancer.exchange.connect(_feedback)
	player.died.connect(func() -> void: _feedback("Senu caiu · R para tentar de novo", Color("ef9b79")))
	reset_round()
	_update_hud()
	if "--arena-smoke" in OS.get_cmdline_user_args():
		_smoke.call_deferred()

func reset_round() -> void:
	Fx.end_hitstop()
	player.reset_at(SPAWN)
	player.facing = Vector2(1, -1).normalized()
	lancer.reset_enemy()
	_feedback("Aproxime-se do Lanceiro. Use Espaço ou K quando ele atacar.", Color("e9cb99"))

func _process(_delta: float) -> void:
	_update_hud()

func _update_hud() -> void:
	senu_life.value = player.health
	enemy_life.value = lancer.health
	phase.text = lancer.phase_text()
	arms.text = player.equipped_weapon().display_name + ("  ·  Especial %.1f s" % player.power_cooldown_remaining if player.power_cooldown_remaining > 0 else "  ·  Especial pronto")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_R: reset_round()
		KEY_ESCAPE: get_tree().quit()

func _feedback(value: String, tint: Color) -> void:
	message.text = value
	message.add_theme_color_override("font_color", tint)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	_panel(hud, Rect2(26, 20, 1228, 113))
	_label(hud, Vector2(48, 28), "O NONO VÉU    /    ARENA 3D", 23, Color("e8c997"))
	_label(hud, Vector2(48, 66), "SENU", 16)
	_label(hud, Vector2(741, 66), "LANCEIRO DO PORTO", 16)
	senu_life = _bar(hud, Vector2(48, 92), player.max_health, Color("a4b481"))
	enemy_life = _bar(hud, Vector2(741, 92), lancer.max_health, Color("ca845e"))
	arms = _label(hud, Vector2(280, 82), "", 16)
	phase = _label(hud, Vector2(975, 82), "", 16, Color("e8c997"))
	_panel(hud, Rect2(26, 609, 1228, 88))
	message = _label(hud, Vector2(48, 617), "", 19)
	_label(hud, Vector2(48, 650), "WASD/setas: mover    Shift: correr    Espaço: esquivar    J/F: atacar    K: aparar", 17)
	_label(hud, Vector2(48, 672), "Tab: trocar arma    Q: especial    R: repetir    Esc: sair", 15, Color("aeb7a5"))

func _panel(hud: Control, rect: Rect2) -> void:
	var backing := ColorRect.new()
	backing.position = rect.position
	backing.size = rect.size
	backing.color = Color("a08a61")
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(backing)
	var fill := ColorRect.new()
	fill.position = rect.position + Vector2(1, 1)
	fill.size = rect.size - Vector2(2, 2)
	fill.color = Color("1a231f")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(fill)

func _label(hud: Control, at: Vector2, value: String, font: int, tint := Color("d8dcc7")) -> Label:
	var label := Label.new()
	label.position = at
	label.text = value
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", font)
	hud.add_child(label)
	return label

func _bar(hud: Control, at: Vector2, maximum: float, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = at
	bar.size = Vector2(210, 13)
	bar.show_percentage = false
	bar.max_value = maximum
	var fill := StyleBoxFlat.new()
	fill.bg_color = tint
	var background := StyleBoxFlat.new()
	background.bg_color = Color("3c4236")
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", background)
	hud.add_child(bar)
	return bar

func _smoke() -> void:
	get_window().mode = Window.MODE_MINIMIZED
	Fx.hitstop_enabled = false
	player.invulnerability_timer = 0
	lancer.position = player.position + Vector2(31, 0)
	for i in range(270):
		await get_tree().physics_frame
		if player.health == 61:
			RenderingServer.force_draw(false)
			if view.get_texture().get_image().get_size() == Stage.VIEW_SIZE:
				print("ARENA_EXPORT_SMOKE_OK THRUST SWEEP")
				get_tree().quit()
				return
	get_tree().quit(1)

func _exit_tree() -> void:
	Fx.hitstop_enabled = true
	Fx.end_hitstop()
